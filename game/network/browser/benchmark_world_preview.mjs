// With --writers=N, send the same burst to all Town players. N changes
// require durable saves, the rest sync the identical empty state (control).
// Example: 12 6 --paintball /absolute/godot /absolute/project --writers=8
import assert from 'node:assert/strict';
import {execFileSync,fork} from 'node:child_process';
import {readFileSync} from 'node:fs';
import {once} from 'node:events';
import {mkdtemp,realpath,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {dirname,isAbsolute,join} from 'node:path';
import {monitorEventLoopDelay,performance} from 'node:perf_hooks';
import {setTimeout as wait} from 'node:timers/promises';
import {fileURLToPath} from 'node:url';
import {randomBytes} from 'node:crypto';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {EMPTY_SKATE} from './skate_progress.mjs';

const password='benchmark-'+randomBytes(16).toString('hex');
const user=i=>'bench_player_'+i;

if(process.argv[2]==='--internal-child'){
 if(!process.send)throw Error('Run the benchmark without internal options.');
 const [spec]=await once(process,'message');
 const server=await startLocalServer({port:0,accountsDir:spec.dir,maxConnections:spec.count,enablePaintballLobbyTransport:!!spec.paintballWorker,paintballWorker:spec.paintballWorker,
  seedAccounts:Array.from({length:spec.count},(_,i)=>({username:user(i),password:spec.password}))});
 const jitter=monitorEventLoopDelay({resolution:10});jitter.enable();
 let cpu=process.cpuUsage(),start=performance.now(),workerStart=null;
 const pid=server.paintballWorkerPid;
 const hz=pid&&process.platform==='linux'?Number(execFileSync('getconf',['CLK_TCK'],{encoding:'utf8'})):null;
 function workerStats(){
  if(!hz)return null;
  const result={cpuSecs:0,rssMiB:0};
  // Some Linux installs use a shell wrapper with real POSIX pipes for Godot.
  // Include descendants so the wrapper's tiny CPU usage is not mistaken for the game.
  const nodes=[pid],seen=new Set();
  while(nodes.length&&seen.size<24){
   const child=nodes.shift();
   if(!Number.isSafeInteger(child)||child<1||seen.has(child))continue;
   seen.add(child);
   try{
    const stat=readFileSync('/proc/'+child+'/stat','utf8');
    const fields=stat.slice(stat.lastIndexOf(')')+2).split(' ');
    const status=readFileSync('/proc/'+child+'/status','utf8');
    result.cpuSecs+=(Number(fields[11])+Number(fields[12]))/hz;
    result.rssMiB+=Number(/^VmRSS:\s+(\d+)/m.exec(status)?.[1]??0)/1024;
    const children=readFileSync('/proc/'+child+'/task/'+child+'/children','utf8').trim();
    if(children)nodes.push(...children.split(/\s+/).map(Number));
   }catch{if(child===pid)return null;}
  }
  return result;
 }
 const shutdown=async()=>{jitter.disable();await server.close();process.exit(0)};
 process.once('disconnect',shutdown);
 process.on('message',m=>{
  if(m==='start'){cpu=process.cpuUsage();start=performance.now();workerStart=workerStats();jitter.reset();}
  if(m==='sample'){
   const used=process.cpuUsage(cpu),elapsed=performance.now()-start;
   const worker=workerStats();
   process.send({...(worker&&workerStart?{paintballCpuPercent:100000*(worker.cpuSecs-workerStart.cpuSecs)/elapsed,paintballRssMiB:worker.rssMiB}:{}),cpuPercent:(used.user+used.system)/10/elapsed,rssMiB:process.memoryUsage().rss/1048576,
    loopMaxMs:jitter.max/1e6,loopP95ms:jitter.percentile(95)/1e6,loopP99ms:jitter.percentile(99)/1e6});
  }
 });
 process.send({port:server.address.port});
}else{
 const count=Number(process.argv[2]??16),seconds=Number(process.argv[3]??20);
 const flag=process.argv.at(-1);
 const burst=/^--writers=\d+$/.test(flag);
 const writers=burst?Number(process.argv.pop().split('=')[1]):1;
 const mixed=process.argv[4]==='--paintball';
 const paintballWorker=mixed?{exe:process.argv[5],project:process.argv[6]}:null;
 if(!Number.isSafeInteger(count)||count<(mixed?3:2)||count>64||!Number.isSafeInteger(seconds)||seconds<5||seconds>180||
    (mixed?(process.argv.length!==7||!isAbsolute(paintballWorker.exe)||!isAbsolute(paintballWorker.project)):process.argv.length>4))
  throw Error('Usage: node benchmark_world_preview.mjs [players 2–64] [seconds 5–180] [--paintball /absolute/godot /absolute/project]');
 const arena=mixed?(burst?4:2):0;
 if(writers>count-arena||count-arena<1)throw Error('Need at least one Town player and enough for all writers');
 const base=await realpath(tmpdir()),dir=await mkdtemp(join(base,'willowbrook-world-benchmark-'));
 assert.equal(dirname(await realpath(dir)),base);
 const child=fork(fileURLToPath(import.meta.url),['--internal-child'],{stdio:['ignore','inherit','inherit','ipc']});
 const sockets=[];
 const {WebSocket}=(await selectRuntime()).webSockets();
 const secondsMax=seconds+50;
 const timeout=setTimeout(()=>{child.kill();for(const ws of sockets)ws.terminate();},secondsMax*1000);
 const childReady=()=>Promise.race([once(child,'message').then(([m])=>m),once(child,'exit').then(()=>{throw Error('Benchmark server exited');})]);
 let ticker;
 const originFor=port=>'http://127.0.0.1:'+port;
 const urlFor=port=>'ws://127.0.0.1:'+port+'/play';
 const send=(socket,data)=>socket.send(JSON.stringify(data));
 const quantile=(data,q)=>{
  if(!data.length)return null;
  const sorted=[...data].sort((a,b)=>a-b);
  return +sorted[Math.min(sorted.length-1,Math.ceil(sorted.length*q)-1)].toFixed(2);
 };
 function expect(ws,predicate,ms=8000){
  return new Promise((resolve,reject)=>{
   const limit=setTimeout(()=>{clean();reject(Error('Timed out waiting for expected benchmark response'));},ms);
   const onMessage=raw=>{const m=JSON.parse(raw);if(predicate(m)){clean();resolve(m);}};
   const onClose=()=>{clean();reject(Error('A benchmark connection closed unexpectedly'));};
   function clean(){clearTimeout(limit);ws.off('message',onMessage);ws.off('close',onClose);}
   ws.on('message',onMessage);ws.on('close',onClose);
  });
 }
 try{
  const ready=childReady();child.send({dir,count,password,paintballWorker});const {port}=await ready;
  for(let i=0;i<count;i++){
   const ws=new WebSocket(urlFor(port),{origin:originFor(port)});
   sockets.push(ws);await once(ws,'open');
   const joined=expect(ws,m=>['welcome','denied'].includes(m.type));
   send(ws,{type:'login',username:user(i),password});
   assert.equal((await joined).type,'welcome');
  }
  // One extra handshake verifies admission is bounded without sending login traffic.
  const extra=new WebSocket(urlFor(port),{origin:originFor(port)});
  const full=await new Promise((ok,fail)=>{
   extra.once('unexpected-response',(_,res)=>{res.resume();ok(res.statusCode);});
   extra.once('open',()=>{extra.terminate();fail(Error('Server exceeded the configured cap'));});
   extra.once('error',fail);
  });
  assert.equal(full,503);
  const activeMatch=new Map(),inputGaps=[];
  let paintballFrames=0,sequence=0;
  if(mixed){
   const racers=sockets.slice(-arena);
   for(const ws of racers){
    let joined=false,lastError='';
    for(let i=0;i<45&&!joined;i++){
     send(ws,{type:'move',zone:'town',x:36,y:0,z:-46,yaw:0,grounded:true,moving:false});
     const reply=expect(ws,m=>m.type==='paintballLobby'&&m.action==='join');
     send(ws,{type:'paintballLobby',action:'join'});const response=await reply;joined=response.ok===true;lastError=response.error||'';
     if(!joined)await wait(250);
    }
    assert.ok(joined,'Could not join the isolated Paintball match: '+lastError);
   }
   const entries=racers.map(ws=>expect(ws,m=>m.type==='paintballMatch'&&m.action==='enter'&&m.ok,15000));
   for(const ws of racers)send(ws,{type:'paintballLobby',action:'ready',ready:true});
   for(const [i,entry] of (await Promise.all(entries)).entries()){
    const ws=racers[i];
    const ready=expect(ws,m=>m.type==='paintballMatch'&&m.action==='ready'&&m.ok);
    send(ws,{type:'paintballMatch',action:'ready',epoch:entry.epoch});await ready;
    activeMatch.set(ws,entry.epoch);
    ws.on('message',raw=>{const m=JSON.parse(raw);if(m.type==='paintballMatch'&&m.action==='input'&&m.ok&&m.view){
      const now=performance.now();
      if(ws===racers[0]&&ws.lastInput)inputGaps.push(now-ws.lastInput);
      ws.lastInput=now;
      paintballFrames++;
     }});
   }
  }
  const expectedTown=count-activeMatch.size-1;
  let start=performance.now(),frames=0,bytes=0,last=null,saveAt,reportedSave=false;
  const gaps=[],saveGaps=[];
  function observe(raw){
   const m=JSON.parse(raw);
   if(m.type!=='world'||m.zone!=='town'||m.players.length!==expectedTown)return;
   const now=performance.now();frames++;bytes+=raw.length;
   if(last!==null){
    gaps.push(now-last);
    if(saveAt&&now>=saveAt&&last<saveAt+500)saveGaps.push(now-last);
   }
   last=now;
  }
  sockets[0].on('message',observe);
  function tick(){
   const t=(performance.now()-start)/1000;
   sockets.forEach((ws,i)=>{
    if(ws.readyState!==WebSocket.OPEN)return;
    const epoch=activeMatch.get(ws);
    if(epoch){
     send(ws,{type:'paintballMatch',action:'input',epoch,frame:{sequence:++sequence,
      x:Math.sin(t+i)*0.45,z:.55,yaw:Math.sin(t*.4+i),pitch:0,jump:false,paint:false}});
     return;
    }
    const phase=i*Math.PI*2/count+t*.35;
    send(ws,{type:'move',zone:'town',x:Math.cos(phase)*12,y:0,z:Math.sin(phase)*12,
     yaw:phase%(Math.PI*2),moving:true,grounded:true});
   });
  }
  const gathered=expect(sockets[0],m=>m.type==='world'&&m.zone==='town'&&m.players.length===expectedTown);
  ticker=setInterval(tick,100);await gathered;
  start=performance.now();frames=0;bytes=0;last=null;gaps.length=0;inputGaps.length=0;child.send('start');
  await wait(Math.floor(seconds*500));
  const town=sockets.slice(0,burst?count-arena:1);
  const saved=town.map(ws=>expect(ws,m=>m.type==='progress'&&m.action==='skateQuest'));
  saveAt=performance.now();
  town.forEach((ws,i)=>send(ws,{type:'progress',action:'skateQuest',operation:'sync',epoch:0,skate:{...EMPTY_SKATE,started:i<writers}}));
  reportedSave=(await Promise.all(saved)).every(result=>result.ok===true);
  const saveAckMs=+(performance.now()-saveAt).toFixed(2);
  await wait(Math.floor(seconds*500));
  const sampled=childReady();child.send('sample');const server=await sampled;
  const elapsed=(performance.now()-start)/1000;
  assert.ok(reportedSave&&frames>=seconds*3,'Save acknowledgment or snapshot check failed');
  if(mixed)assert.ok(paintballFrames>=seconds*3,'Not enough Paintball input frames were acknowledged');
  const disk=readFileSync(join(dir,'preview-accounts-v1.json'));
  const {profiles}=JSON.parse(disk);
  for(let i=0;i<town.length;i++)assert.equal(profiles[user(i)].skateQuest?.progress.started??false,i<writers);
  console.log(JSON.stringify({count,writers,syncRequests:town.length,accountBytes:disk.length,
   maxGapAroundSaveMs:quantile(saveGaps,1),paintballMaxGapMs:quantile(inputGaps,1),paintballPlayers:activeMatch.size,paintballFrames,elapsedSec:+elapsed.toFixed(2),snapshotCount:frames,
   snapshotMedianMs:quantile(gaps,.5),snapshotP95Ms:quantile(gaps,.95),snapshotP99Ms:quantile(gaps,.99),
   observerBytesPerSecond:Math.round(bytes/elapsed),saveAckMs,...server},null,2));
 }finally{
  clearTimeout(timeout);clearInterval(ticker);for(const ws of sockets)ws.terminate();
  if(child.connected)child.disconnect();
  if(child.exitCode==null&&child.signalCode==null)await Promise.race([once(child,'exit'),wait(5000,null,{ref:false}).then(()=>child.kill())]);
  await rm(dir,{recursive:true,force:true});
 }
}
