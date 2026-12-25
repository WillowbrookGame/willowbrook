// SPDX-License-Identifier: MIT
// Test real media locally. Pass an isolated Web export, installed Playwright,
// a checked LiveKit server executable, and a local Chromium executable.
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {randomBytes} from 'node:crypto';
import {mkdtemp,writeFile} from 'node:fs/promises';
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
const seedAccounts=['voice_alpha','voice_bravo','voice_blocked'].map(username=>({username,password:'disposable voice browser password 7'}));
const loadAccounts=process.env.WB_VOICE_LOAD==='1'?Array.from({length:14},(_,i)=>({username:'voice_load_'+i,password:'disposable listener password 7'})):[];
seedAccounts.push(...loadAccounts);
const switchVoice=enabled=>writeFile(policy,JSON.stringify({version:1,enabled,rooms:{test_family:['voice_alpha','voice_bravo',...loadAccounts.map(a=>a.username)]}}));
await switchVoice(true);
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
 app=await startLocalServer({port:0,source,accountsDir,webRoot,seedAccounts,maxConnections:loadAccounts.length?17:16,voiceConfig:{url:'ws://127.0.0.1:'+port,file:policy,key,secret}});
 const origin='http://127.0.0.1:'+app.address.port;
 const missingSdk=await fetch(origin+'/voice-sdk/nonexistent.js');
 assert.equal(missingSdk.status,404);
 assert.equal(missingSdk.headers.get('cache-control'),'no-store','A missing voice file must not leave a cached 404');
 browser=await chromium.launch({executablePath:browserExe,headless:true,args:['--use-fake-device-for-media-stream','--use-fake-ui-for-media-stream','--autoplay-policy=no-user-gesture-required','--enable-unsafe-swiftshader','--disable-background-timer-throttling']});
 const errors=[];
 async function play(account){
  const ctx=await browser.newContext({permissions:['microphone'],viewport:{width:1130,height:780}});
  const page=await ctx.newPage();
  page.on('pageerror',error=>{errors.push(error.message);console.error('Browser error:',error.message);});
  page.on('requestfailed',req=>{if(req.url().includes('voice-sdk'))console.error('Voice SDK load failed:',req.failure());});
  page.on('console',msg=>{if(msg.type()==='error'||msg.type()==='warning')console.error('Browser',msg.type(),msg.text().slice(0,250));});
  page.on('console',msg=>{if(msg.type()==='error'&&/SCRIPT ERROR|Parse Error/.test(msg.text()))errors.push(msg.text());});
  await page.addInitScript(()=>{
   window.voiceCaptureCount=0;
   const capture=navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
   navigator.mediaDevices.getUserMedia=(...args)=>{window.voiceCaptureCount++;return capture(...args);};
   window.voiceTestPeers=[];
   const PC=window.RTCPeerConnection;
   window.RTCPeerConnection=new Proxy(PC,{construct(target,args){const pc=new target(...args);window.voiceTestPeers.push(pc);return pc;}});
  });
  await page.goto(origin,{waitUntil:'domcontentloaded'});
  await page.locator('#signin-user').fill(account.username,{timeout:90000});
  await page.locator('#signin-pass').fill(account.password);
  await page.locator('#signin-submit').click();
  await page.locator('#signin-form').waitFor({state:'hidden',timeout:90000});
  assert.equal(await page.evaluate(()=>window.voiceCaptureCount),0,'No microphone use just for loading or signing in');
  return page;
 }
 const blocked=await play(seedAccounts[2]);
 assert.equal(await blocked.getByRole('button',{name:'Join Voice'}).isVisible(),false);
 await blocked.context().close();
 const a=await play(seedAccounts[0]),b=await play(seedAccounts[1]);
 await a.getByRole('button',{name:'Join Voice'}).click();
 await a.getByText('Mic on',{exact:true}).waitFor({timeout:24000}).catch(async error=>{
  console.error(await a.locator('#family-voice').innerText(),await a.evaluate(()=>({sdk:!!window.LivekitClient,capture:window.voiceCaptureCount,visibility:document.visibilityState})));
  throw error;
 });
 assert.equal(await a.locator('#family-voice .voice-people button').count(),0);
 await a.getByRole('button',{name:'Leave Voice'}).click();
 await a.getByRole('button',{name:'Join Voice'}).waitFor({timeout:12000});
 await a.getByRole('button',{name:'Join Voice'}).click();
 await a.getByText('Mic on',{exact:true}).waitFor({timeout:24000});
 await b.getByRole('button',{name:'Join Voice'}).click();
 await b.getByText('Mic on',{exact:true}).waitFor({timeout:24000});
 await a.locator('#family-voice .voice-people button').first().waitFor({timeout:12000});
 await b.locator('#family-voice .voice-people button').first().waitFor({timeout:12000});
 async function packets(page){
  return page.evaluate(async()=>{
   let amount=0;
   for(const pc of window.voiceTestPeers){
    for(const s of (await pc.getStats()).values()){
     if(s.type==='inbound-rtp'&&(s.kind==='audio'||s.mediaType==='audio'))amount+=s.packetsReceived||0;
    }
   }
   return amount;
  });
 }
 const pair=await Promise.all([packets(a),packets(b)]);
 for(let i=0;i<16;i++){
  await wait(400);
  if(await packets(a)>pair[0]&&await packets(b)>pair[1])break;
  if(i===15)throw Error('Did not receive overlapping audio in both game sessions');
 }
 if(process.env.WB_VOICE_LOAD==='1'){
  const listeners=await a.evaluate(async ({accounts,origin})=>{
   const out=[];
   await Promise.all(accounts.map(account=>new Promise((resolve,reject)=>{
    const socket=new WebSocket(origin.replace('http','ws')+'/play');
    const alarm=setTimeout(()=>reject(Error('16-player listener timed out')),20000);
    let client;
    socket.onopen=()=>socket.send(JSON.stringify({type:'login',...account}));
    socket.onmessage=async({data})=>{
     try{
      const m=JSON.parse(data);
      if(m.type==='welcome')socket.send(JSON.stringify({type:'voice',action:'join'}));
      if(m.type==='denied')reject(Error('Load listener was denied'));
      if(m.type==='voice'&&m.action==='stop')reject(Error(m.text));
      if(m.type==='voice'&&m.action==='credential'){
       client=new window.LivekitClient.Room();
       client.on(window.LivekitClient.RoomEvent.TrackSubscribed,track=>{
        if(track.kind==='audio'&&client.remoteParticipants.size>=2){
         const element=track.attach();
         element.muted=true;
         document.body.append(element);
         clearTimeout(alarm);resolve();
        }
       });
       out.push([socket,client]);
       await client.connect(m.url,m.token);
      }
     }catch(err){reject(err);}
    };
   })));
   window.voiceLoadListeners=out;
   return out.length;
  },{accounts:loadAccounts,origin});
  assert.equal(listeners,14);
  console.log('PASS 16 concurrent relay participants (two full game clients and fourteen lightweight audio listeners).');
  await a.evaluate(()=>{for(const [socket,client] of window.voiceLoadListeners){void client.disconnect();socket.close();}});
 }
 await a.getByRole('button',{name:/^mute voice_bravo$/i}).click();
 const remote=a.locator('#family-voice audio').first();
 await remote.waitFor({state:'detached',timeout:8000});
 const quiet=await packets(a);
 await wait(800);
 assert((await packets(a))<=quiet+3,'Muted mic still sending audio');
 await a.getByRole('button',{name:/^unmute voice_bravo$/i}).click();
 await remote.waitFor({state:'attached',timeout:8000});
 assert.equal(await remote.evaluate(el=>el.muted),false);
 const resumed=await packets(a);
 await wait(1200);
 assert((await packets(a))>resumed,'Unmuting did not restore audio');
 assert.equal(await b.getByText('Mic on',{exact:true}).isVisible(),true);
 await a.getByRole('button',{name:'Mute Mic',exact:true}).click();
 await a.getByText('Mic muted',{exact:true}).waitFor();
 // Verify a policy change through ordinary game controls with disposable accounts.
 await writeFile(policy,JSON.stringify({version:1,enabled:true,rooms:{test_family:['voice_alpha']}}));
 await b.getByRole('region',{name:'Family voice'}).waitFor({state:'hidden',timeout:7000});
 await a.getByRole('button',{name:'Join Voice'}).waitFor({timeout:7000});
 assert.equal(await b.locator('#family-voice audio').count(),0);
 await a.getByRole('button',{name:'Join Voice'}).click();
 await a.getByText('Mic on',{exact:true}).waitFor({timeout:24000});
 assert.equal(await a.locator('#family-voice .voice-people button').count(),0);
 await switchVoice(false);
 await a.getByRole('region',{name:'Family voice'}).waitFor({state:'hidden',timeout:7000});
 await b.getByRole('region',{name:'Family voice'}).waitFor({state:'hidden',timeout:7000});
 assert.equal(await a.locator('#family-voice audio').count(),0);
 assert.equal(await b.locator('#family-voice audio').count(),0);
 assert.equal(await a.locator('#signin-form').isVisible(),false);
 assert.equal(await b.locator('#signin-form').isVisible(),false);
 assert.deepEqual(errors,[]);
 console.log('PASS actual Willowbrook export: unapproved account hidden, no auto-mic, solo leave/rejoin, overlapping audio through LiveKit, local mute, and live kill switch without disconnecting gameplay.');
}catch(error){
 console.error(relayLog.replaceAll(secret,'[redacted]'));
 throw error;
}finally{
 await browser?.close();
 await app?.close();
 processRelay.kill();
}
