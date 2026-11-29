import assert from 'node:assert/strict';
import {fork} from 'node:child_process';
import {once} from 'node:events';
import {mkdtemp,realpath,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {dirname,join} from 'node:path';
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
 const server=await startLocalServer({port:0,accountsDir:spec.dir,maxConnections:spec.count,
  seedAccounts:Array.from({length:spec.count},(_,i)=>({username:user(i),password:spec.password}))});
 const jitter=monitorEventLoopDelay({resolution:10});jitter.enable();
 let cpu=process.cpuUsage(),start=performance.now();
 const shutdown=async()=>{jitter.disable();await server.close();process.exit(0)};
 process.once('disconnect',shutdown);
 process.on('message',m=>{
  if(m==='start'){cpu=process.cpuUsage();start=performance.now();jitter.reset();}
  if(m==='sample'){
   const used=process.cpuUsage(cpu),elapsed=performance.now()-start;
   process.send({cpuPercent:(used.user+used.system)/10/elapsed,rssMiB:process.memoryUsage().rss/1048576,
    loopP95ms:jitter.percentile(95)/1e6,loopP99ms:jitter.percentile(99)/1e6});
  }
 });
 process.send({port:server.address.port});
}else{
 const count=Number(process.argv[2]??16),seconds=Number(process.argv[3]??20);
 if(!Number.isSafeInteger(count)||count<2||count>64||!Number.isSafeInteger(seconds)||seconds<5||seconds>180||process.argv.length>4)
  throw Error('Usage: node benchmark_world_preview.mjs [players 2–64] [seconds 5–180]');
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
  const ready=childReady();child.send({dir,count,password});const {port}=await ready;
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
  let start=performance.now(),frames=0,bytes=0,last=null,saveAt,reportedSave=false;
  const gaps=[];
  function observe(raw){
   const m=JSON.parse(raw);
   if(m.type!=='world'||m.zone!=='town'||m.players.length!==count-1)return;
   const now=performance.now();frames++;bytes+=raw.length;
   if(last!==null)gaps.push(now-last);
   last=now;
  }
  sockets[0].on('message',observe);
  function tick(){
   const t=(performance.now()-start)/1000;
   sockets.forEach((ws,i)=>{
    if(ws.readyState!==WebSocket.OPEN)return;
    const phase=i*Math.PI*2/count+t*.35;
    send(ws,{type:'move',zone:'town',x:Math.cos(phase)*12,y:0,z:Math.sin(phase)*12,
     yaw:phase%(Math.PI*2),moving:true,grounded:true});
   });
  }
  const gathered=expect(sockets[0],m=>m.type==='world'&&m.zone==='town'&&m.players.length===count-1);
  ticker=setInterval(tick,100);await gathered;
  start=performance.now();frames=0;bytes=0;last=null;gaps.length=0;child.send('start');
  await wait(Math.floor(seconds*500));
  const saved=expect(sockets[0],m=>m.type==='progress'&&m.action==='skateQuest');
  saveAt=performance.now();
  send(sockets[0],{type:'progress',action:'skateQuest',operation:'sync',epoch:0,skate:{...EMPTY_SKATE,started:true}});
  const result=await saved;reportedSave=result.ok===true;
  const saveAckMs=+(performance.now()-saveAt).toFixed(2);
  await wait(Math.floor(seconds*500));
  const sampled=childReady();child.send('sample');const server=await sampled;
  const elapsed=(performance.now()-start)/1000;
  assert.ok(reportedSave&&frames>=seconds*3,'Save acknowledgment or snapshot check failed');
  console.log(JSON.stringify({count,elapsedSec:+elapsed.toFixed(2),snapshotCount:frames,
   snapshotMedianMs:quantile(gaps,.5),snapshotP95Ms:quantile(gaps,.95),snapshotP99Ms:quantile(gaps,.99),
   observerBytesPerSecond:Math.round(bytes/elapsed),saveAckMs,...server},null,2));
 }finally{
  clearTimeout(timeout);clearInterval(ticker);for(const ws of sockets)ws.terminate();
  if(child.connected)child.disconnect();
  if(child.exitCode==null&&child.signalCode==null)await Promise.race([once(child,'exit'),wait(5000).then(()=>child.kill())]);
  await rm(dir,{recursive:true,force:true});
 }
}
