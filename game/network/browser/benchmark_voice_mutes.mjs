// SPDX-License-Identifier: MIT
// node game/network/browser/benchmark_voice_mutes.mjs WEB_ROOT PLAYWRIGHT_INDEX LIVEKIT_EXE CHROMIUM_EXE [--turns]
// Compare one locally silenced remote out of three against unsubscribing.
// Synthetic Chrome microphones on loopback. No recording or uploaded media.
import assert from 'node:assert/strict';
import {spawn,execFileSync} from 'node:child_process';
import {randomBytes} from 'node:crypto';
import {mkdtemp,writeFile,rm,readFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createServer} from 'node:net';
import {createSocket} from 'node:dgram';
import {once} from 'node:events';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';

const [webRoot,playwright,relay,browserExe]=process.argv.slice(2);
if(!browserExe)throw Error('Pass WEB_ROOT PLAYWRIGHT_INDEX LIVEKIT_EXE CHROMIUM_EXE');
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
 app=await startLocalServer({port:0,source,accountsDir,webRoot,seedAccounts,voiceConfig:{url:'ws://127.0.0.1:'+port,file:policy,key,secret}});
 const origin='http://127.0.0.1:'+app.address.port;

 const pid=processRelay.pid;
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
 await page.evaluate(async ({accounts,turns})=>{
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
   const room=new LivekitClient.Room({publishDefaults:{dtx:turns}});
   await room.connect(m.url,m.token);
   await room.localParticipant.setMicrophoneEnabled(true);
   return {room,ask,send};
  }));
 },{accounts:seedAccounts,turns:process.argv.includes('--turns')});
 await page.waitForFunction(()=>clients.every(c=>[...c.room.remoteParticipants.values()].filter(p=>[...p.audioTrackPublications.values()].some(t=>t.isSubscribed)).length===3));
 const turns=process.argv.includes('--turns');
 await page.evaluate(()=>{
  const listener=clients[0].room;
  window.target=[...listener.remoteParticipants.get(clients[1].room.localParticipant.identity).audioTrackPublications.values()][0];
  const audio=target.track.attach();
  audio.muted=true;document.body.append(audio);
  window.inbound=async()=>{
   let bytes=0;
   for(const peer of listener.remoteParticipants.values()){
    for(const pub of peer.audioTrackPublications.values()){
     if(!pub.isSubscribed)continue;
     for(const s of (await pub.track.receiver.getStats()).values()){
      if(s.type==='inbound-rtp')bytes+=s.bytesReceived||0;
     }
    }
   }
   return bytes;
  };
 });
 for(const unsubscribe of [false,true,false]){
  await page.evaluate(off=>target.setSubscribed(!off),unsubscribe);
  await page.waitForFunction(off=>target.isSubscribed!==off,unsubscribe);
  await wait(1100);
  const cpuStart=await cpu();
  const first=await page.evaluate(()=>inbound());
  const start=performance.now();
  await page.evaluate(async turns=>{
   for(const active of [1,2,3,0]){
    for(const [index,c] of clients.entries()){
     const pub=[...c.room.localParticipant.audioTrackPublications.values()][0];
     pub.track.mediaStreamTrack.enabled=!turns||index===active;
    }
    await new Promise(ok=>setTimeout(ok,1800));
   }
  },turns);
  const bytes=(await page.evaluate(()=>inbound()))-first;
  const duration=performance.now()-start;
  const relayCpuMs=(await cpu())-cpuStart;
  assert(bytes>0);
  console.log({turns,unsubscribe,bytes,bytesPerSec:Math.round(1000*bytes/duration),relayCpuMs,ms:Math.round(duration)});
 }
}finally{
 await browser?.close();
 await app?.close();
 processRelay.kill();
 await rm(dir,{recursive:true,force:true,maxRetries:3});
 await rm(accountsDir,{recursive:true,force:true,maxRetries:3});
}
