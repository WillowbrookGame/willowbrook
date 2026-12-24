// SPDX-License-Identifier: MIT
import {createServer} from 'node:http';
import {randomBytes} from 'node:crypto';
import {readFile,access} from 'node:fs/promises';
import {join,isAbsolute} from 'node:path';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {pathToFileURL} from 'node:url';

// Runs only in an isolated headless browser with fake capture devices.
// Nothing is played, recorded or published to household rooms.
async function testRoom(){
 const nonce=location.hash.slice(1);
 const result=ok=>fetch('/result',{method:'POST',headers:{'X-Check':nonce,'X-Result':String(ok)}});
 const rooms=[],pcs=[];
 try{
  const credentials=await (await fetch('/grants',{headers:{'X-Check':nonce}})).json();
  window.RTCPeerConnection=new Proxy(window.RTCPeerConnection,{construct(Ctor,args){
   const pc=new Ctor(...args);pcs.push(pc);return pc;
  }});
  for(const grant of credentials){
   const room=new LivekitClient.Room({publishDefaults:{dtx:false}});
   rooms.push(room);
   await room.connect(grant.url,grant.token);
   await room.localParticipant.setMicrophoneEnabled(true);
  }
  for(let attempt=0;attempt<45;attempt++){
   let receiving=0;
   for(const pc of pcs){
    const stats=await pc.getStats();
    if([...stats.values()].some(s=>s.type==='inbound-rtp'&&s.kind==='audio'&&s.packetsReceived>5&&s.bytesReceived>0))receiving++;
   }
   if(receiving>=2){await result(true);return;}
   await new Promise(r=>setTimeout(r,400));
  }
  await result(false);
 }catch{await result(false);}
 finally{for(const room of rooms)await room.disconnect();}
}
async function chromium(env){
 const defaults=process.platform==='win32'?
  ['C:/Program Files/Google/Chrome/Application/chrome.exe','C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe']:
  ['/usr/bin/google-chrome','/usr/bin/chromium','/usr/bin/chromium-browser','/snap/bin/chromium'];
 for(const path of env.WILLOWBROOK_CHECK_BROWSER?[env.WILLOWBROOK_CHECK_BROWSER]:defaults){
  if(!isAbsolute(path))continue;
  try{await access(path);return path;}catch{}
 }
 throw Error('Voice checks require an installed Chromium browser.');
}
export async function mediaCheck({temp,root,credentials,env}){
 const exe=await chromium(env);
 const {sdkDirectory}=await import(pathToFileURL(join(root,'browser-preview/check-family-voice-release.mjs')));
 const sdk=await readFile(join(root,'web-export',sdkDirectory,'livekit-client.umd.min.js'));
 const nonce=randomBytes(24).toString('hex');
 let child,finish,host,timer;
 const done=new Promise(resolve=>{finish=resolve;});
 const server=createServer((req,res)=>{
  res.setHeader('Cache-Control','no-store');
  if(req.headers.host!==host)return res.writeHead(403).end();
  if(req.url==='/')return res.writeHead(200,{'Content-Type':'text/html'}).end(
   '<script src="/sdk.js"></script><script>('+testRoom.toString()+')()</script>');
  if(req.url==='/sdk.js')return res.writeHead(200,{'Content-Type':'text/javascript'}).end(sdk);
  if(req.headers['x-check']!==nonce)return res.writeHead(403).end();
  if(req.url==='/grants')return res.writeHead(200,{'Content-Type':'application/json'}).end(JSON.stringify(credentials));
  if(req.url==='/result'&&req.method==='POST'){
   res.writeHead(204).end();finish(req.headers['x-result']==='true');return;
  }
  res.writeHead(404).end();
 });
 server.listen(0,'127.0.0.1');
 await once(server,'listening');
 try{
  host='127.0.0.1:'+server.address().port;
  timer=setTimeout(()=>finish(false),45000);
  child=spawn(exe,['--headless','--no-first-run','--no-default-browser-check','--disable-background-networking',
   '--user-data-dir='+join(temp,'browser'),'--use-fake-device-for-media-stream','--use-fake-ui-for-media-stream',
   'http://'+host+'/#'+nonce],{stdio:'ignore',windowsHide:true,
   env:Object.fromEntries(Object.entries(process.env).filter(([key])=>!key.startsWith('WILLOWBROOK_')))});
  child.once('error',()=>finish(false));
  child.once('exit',()=>finish(false));
  if(!await done)throw Error('Voice media failed');
 }finally{
  clearTimeout(timer);
  server.close();server.closeAllConnections();
  if(child?.pid&&child.exitCode===null&&child.signalCode===null){
   const exit=once(child,'exit');child.kill();await exit;
  }
 }
}
