// SPDX-License-Identifier: MIT
// Run from an imported checkout, once without and once with --deltas.
// node game/network/browser/benchmark_paintball_events.mjs WEB_ROOT PLAYWRIGHT_INDEX LIVEKIT_EXE CHROMIUM_EXE GODOT_EXE [--deltas]
// Use the Godot binary directly (no wrapper) to measure worker process CPU.
import assert from 'node:assert/strict';
import {spawn,execFileSync} from 'node:child_process';
import {randomBytes} from 'node:crypto';
import {mkdtemp,writeFile,rm,readFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {createServer} from 'node:net';
import {createSocket} from 'node:dgram';
import {once} from 'node:events';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';

const [webRoot,playwright,relay,browserExe,exe]=process.argv.slice(2);
if(!exe)throw Error('Pass WEB_ROOT PLAYWRIGHT_INDEX LIVEKIT_EXE CHROMIUM_EXE GODOT_EXE');
const {chromium}=await import(pathToFileURL(playwright).href);
const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const dir=await mkdtemp(join(tmpdir(),'willowbrook-voice-media-'));
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-voice-isolated-'));
const policy=join(dir,'policy.json'), yaml=join(dir,'relay.yml');
const key='pilot_key',secret=randomBytes(32).toString('hex');
const network=createServer();
async function freePort(){
 network.listen(0,'127.0.0.1');await once(network,'listening');
 const port=network.address().port;
 await new Promise(resolve=>network.close(resolve));
 return port;
}
async function freeUdpPort(){
 const socket=createSocket('udp4');
 socket.bind(0,'127.0.0.1');await once(socket,'listening');
 const port=socket.address().port;
 await new Promise(resolve=>socket.close(resolve));
 return port;
}
const port=await freePort(), tcp=await freePort(), udp=await freeUdpPort();
const seedAccounts=Array.from({length:4},(_,i)=>({username:'arena_qa_'+i,password:randomBytes(12).toString('hex')}));
await writeFile(policy,JSON.stringify({version:1,enabled:true,rooms:{arena:seedAccounts.map(a=>a.username)}}));
await writeFile(yaml,'port: '+port+'\nbind_addresses: [127.0.0.1]\nrtc:\n  node_ip: 127.0.0.1\n  tcp_port: '+tcp+'\n  udp_port: '+udp+'\n  use_external_ip: false\n  enable_loopback_candidate: true\n  ips:\n    includes: [127.0.0.1/32]\nkeys:\n  '+key+': '+secret+'\n');
const processRelay=spawn(relay,['--config',yaml],{windowsHide:true});
let relayLog='',app,browser;
processRelay.stderr.on('data',data=>{relayLog=(relayLog+data).slice(-8000);});
processRelay.stdout.on('data',data=>{relayLog=(relayLog+data).slice(-8000);});
try{
 for(let i=0;;i++){
  if(processRelay.exitCode!==null)throw Error('Local relay exited: '+relayLog.replaceAll(secret,'[redacted]'));
  try{await fetch('http://127.0.0.1:'+port);break;}catch{}
  if(i>=55)throw Error('Local relay did not start');
  await wait(150);
 }
 app=await startLocalServer({port:0,source,accountsDir,webRoot,seedAccounts,enablePaintballLobbyTransport:true,paintballWorker:{exe,project:resolve('.')},voiceConfig:{url:'ws://127.0.0.1:'+port,file:policy,key,secret}});
 const origin='http://127.0.0.1:'+app.address.port;

 const pid=app.paintballWorkerPid;
 assert(pid);
 async function cpu(){
  if(process.platform==='win32')return Number(execFileSync('powershell.exe',['-NoProfile','-Command','(Get-Process -Id '+pid+').TotalProcessorTime.TotalMilliseconds'],{windowsHide:true}));
  const stat=(await readFile('/proc/'+pid+'/stat','utf8')).split(') ')[1].split(' ');
  return 1000*(Number(stat[11])+Number(stat[12]))/Number(execFileSync('getconf',['CLK_TCK']));
 }
 browser=await chromium.launch({executablePath:browserExe,headless:true,args:['--use-fake-device-for-media-stream','--use-fake-ui-for-media-stream','--autoplay-policy=no-user-gesture-required','--disable-background-timer-throttling']});
 const page=await browser.newPage({permissions:['microphone']});
 await page.goto(origin+'/manifest.json');
 await page.addScriptTag({url:origin+'/voice-sdk/2.26.2/livekit-client.umd.min.js'});
 await page.evaluate(async accounts=>{
  window.clients=await Promise.all(accounts.map(async account=>{
   const ws=new WebSocket(location.origin.replace('http','ws')+'/play');
   const ask=(packet,type,action)=>new Promise((ok,fail)=>{
    const timer=setTimeout(()=>fail(Error('Timeout '+type+' '+action)),15000);
    function receive({data}){
     const m=JSON.parse(data);
     if(m.type===type&&(!action||m.action===action)){
      clearTimeout(timer);ws.removeEventListener('message',receive);
      ok({m,bytes:new TextEncoder().encode(data).length});
     }
    }
    ws.addEventListener('message',receive);
    if(packet)ws.send(JSON.stringify(packet));
   });
   const send=m=>ws.send(JSON.stringify(m));
   await new Promise(ok=>ws.onopen=ok);
   await ask({type:'login',...account},'welcome');
   const {m}=await ask({type:'voice',action:'join'},'voice','credential');
   setInterval(()=>send({type:'voice',action:'keep'}),4000);
   const room=new LivekitClient.Room({publishDefaults:{dtx:false}});
   await room.connect(m.url,m.token);
   await room.localParticipant.setMicrophoneEnabled(true);
   return {room,ask,send};
  }));
 },seedAccounts);
 await page.waitForFunction(()=>clients.every(c=>[...c.room.remoteParticipants.values()].filter(p=>[...p.audioTrackPublications.values()].some(t=>t.isSubscribed)).length===3));
 await page.evaluate(async()=>{
  for(const c of clients){
   c.send({type:'move',zone:'town',x:36,y:0,z:-46,yaw:0,grounded:true,moving:false});
   const {m}=await c.ask({type:'paintballLobby',action:'join'},'paintballLobby','join');
   if(!m.ok)throw Error(m.error);
  }
  await Promise.all(clients.map(async c=>{
   const {m}=await c.ask({type:'paintballLobby',action:'ready',ready:true},'paintballMatch','enter');
   c.epoch=m.epoch;
   c.match=(action,fields={})=>c.ask({type:'paintballMatch',epoch:c.epoch,action,...fields},'paintballMatch',action);
   await c.match('ready');
  }));
 });
 const workerStart=await cpu(),nodeStart=process.cpuUsage(),start=performance.now();
 const result=await page.evaluate(async deltas=>{
  const gaps=[];
  let bytes=0,shots=0;
  const start=performance.now();
  for(let seq=1;seq<=1370;seq++){
   await new Promise(r=>setTimeout(r,Math.max(0,start+55*(seq-1)-performance.now())));
   await Promise.all(clients.map(async(c,i)=>{
    const t=performance.now(),paint=seq%6===0;
    if(paint)shots++;
    const {m,bytes:len}=await c.match('input',{frame:{sequence:seq,x:Math.sin(seq/40+i),z:.45,yaw:Math.sin(seq/53)*3,pitch:0,jump:seq%100===0,paint},...(deltas?{afterEvent:c.cursor??0}:{})});
    if(!m.ok||m.view.players.length!==4)throw Error('Incomplete round at '+seq);
    gaps.push(performance.now()-t);
    bytes+=len;
    c.cursor=m.view.events.at(-1)?.eid??c.cursor;
   }));
  }
  gaps.sort((a,b)=>a-b);
  return {deltas,inputs:gaps.length,shots,bytesPerInput:Math.round(bytes/gaps.length),p95:gaps[Math.floor(.95*gaps.length)]};
 },process.argv.includes('--deltas'));
 const ms=performance.now()-start,node=process.cpuUsage(nodeStart),worker=await cpu()-workerStart;
 const final=await page.evaluate(async()=>{
  for(let i=0;i<50;i++){
   const {m}=await clients[0].match('view');
   if(m.view.phase==='between')return m.view.ranking.length;
   await new Promise(r=>setTimeout(r,120));
  }
 });
 assert.equal(final,4);
 console.log({...result,rankings:final,elapsedMs:Math.round(ms),nodeCpuMs:(node.user+node.system)/1000,workerCpuMs:worker});
}finally{
 await browser?.close();
 await app?.close();
 processRelay.kill();
 await rm(dir,{recursive:true,force:true,maxRetries:3});
 await rm(accountsDir,{recursive:true,force:true,maxRetries:3});
}
