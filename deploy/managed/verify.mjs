// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {randomBytes,createHash} from 'node:crypto';
import {mkdir,writeFile,mkdtemp,rm,stat,readFile} from 'node:fs/promises';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';
import {once} from 'node:events';
import {digest} from './releases.mjs';
import {mediaCheck} from './voice-check.mjs';

async function asset(origin,web,name){
 const file=join(web,name),size=(await stat(file)).size;
 const r=await fetch(origin+'/'+(name==='index.html'?'':name),{redirect:'error',cache:'no-store',signal:AbortSignal.timeout(90000)});
 assert.equal(r.status,200);
 if(name.endsWith('.js'))assert.match(r.headers.get('content-type')??'',/^(text|application)\/javascript\b/i);
 if(name.endsWith('.wasm'))assert.match(r.headers.get('content-type')??'',/^application\/wasm\b/i);
 const hash=createHash('sha256');
 let total=0;
 for await(const chunk of r.body){
  total+=chunk.length;
  assert(total<=size);
  hash.update(chunk);
 }
 assert.equal(hash.digest('hex'),await digest(file));
}
function packet(socket,type){
 return new Promise((resolve,reject)=>{
  const timer=setTimeout(fail,10000);
  function end(){
   clearTimeout(timer);
   socket.off('message',receive);socket.off('close',fail);socket.off('error',fail);
  }
  function fail(){end();reject(Error('Player connection failed'));}
  function receive(bytes){
   try{
    const m=JSON.parse(bytes);
    if(m.type==='denied')return fail();
    if(m.type===type){end();resolve(m);}
   }catch{fail();}
  }
  socket.on('message',receive);socket.once('close',fail);socket.once('error',fail);
 });
}

// Route only these two clients to an isolated account store, through the
// configured public /play endpoint. No real player credentials are involved.
export async function verifyService({root,home,origin,app,controls,voiceConfig,env,media=mediaCheck}){
 const load=name=>import(pathToFileURL(join(root,'game/network/browser',name+'.mjs')));
 const site=origin||'http://127.0.0.1:'+app.address.port;
 const web=join(root,'web-export');
 const temp=await mkdtemp(join(home,'probe-'));
 const peers=[],tag=randomBytes(24).toString('hex');
 let shadow,keep,phase='website';
 try{
  const health=await fetch(site+'/health',{redirect:'error',signal:AbortSignal.timeout(12000)});
  assert(health.ok&&(await health.json()).ok);
  if(origin){
   for(const name of ['index.html','index.js','index.wasm','index.pck','parent.html','family-desk.js','family-voice.js']){
    await asset(site,web,name);
   }
   phase='Parent Desk';
   const res=await fetch(site+'/api/family-desk/state',{redirect:'error',signal:AbortSignal.timeout(10000),
    headers:{origin:site,'X-Willowbrook-Desk':'1'}});
   assert(res.ok);
   const desk=await res.json();
   assert(desk.ok===true&&desk.role===null);
  }
  phase='voice settings';
  let voice=null;
  const players=['check_one','check_two'].map(username=>({username,password:randomBytes(28).toString('hex')}));
  if(voiceConfig){
   const {voicePolicyStatus}=await load('family_voice');
   const enabled=voicePolicyStatus(voiceConfig.file);
   if(enabled){
    const {verifyPublicVoice}=await import(pathToFileURL(join(root,'browser-preview/check-family-voice-release.mjs')));
    if(origin){
     assert.equal(new URL(voiceConfig.url).protocol,'wss:','Remote players need a secure voice relay');
     await verifyPublicVoice(site);
    }
    const file=join(temp,'policy.json');
    await writeFile(file,JSON.stringify({version:1,enabled:true,rooms:{probe:players.map(p=>p.username)}}));
    voice={...voiceConfig,file};
   }
  }
  phase='player sign-in';
  const shared=(await readFile(join(web,'index.html'),'utf8')).includes('name="willowbrook-chart"');
  const {startLocalServer}=await load('server');
  const {selectRuntime}=await load('runtime_source');
  const {WebSocket}=(await selectRuntime()).webSockets();
  const accountsDir=join(temp,'willowbrook-family-desk-check'),parentDeskFile=join(accountsDir,'.willowbrook-family-desk-opt-in');
  await mkdir(accountsDir,{mode:0o700});
  await writeFile(parentDeskFile,'willowbrook-local-family-desk-v1\n',{mode:0o600,flag:'wx'});
  shadow=await startLocalServer({port:0,accountsDir,parentDeskFile,privateHttpsOrigin:origin,
   webRoot:web,seedAccounts:players,voiceConfig:voice});
  controls.routeCheck=(req,socket,head)=>{
   if(req.headers['x-willowbrook-check']!==tag)return false;
   if(!origin){req.headers.host='127.0.0.1:'+shadow.address.port;req.headers.origin='http://'+req.headers.host;}
   shadow.acceptCheck(req,socket,head);
   return true;
  };
  const credentials=[];
  for(const player of players){
   phase='player sign-in';
   const ws=new WebSocket(site.replace(/^http/,'ws')+'/play',{origin:site,headers:{'X-Willowbrook-Check':tag},handshakeTimeout:10000});
   peers.push(ws);
   ws.on('error',()=>{});
   await once(ws,'open');
   const hello=packet(ws,'welcome');
   ws.send(JSON.stringify({type:'login',...player}));
   const game=await hello;
   assert(game.alias===player.username&&game.progress);
   if(shared)assert(game.islandTravel && game.progress.openOcean && Number.isFinite(game.worldClock?.serverMs),
    'Shared world export requires travel, ocean and clock services');
   if(voice){
    phase='voice sign-in';
    assert(game.voiceEnabled);
    const reply=packet(ws,'voice');
    ws.send(JSON.stringify({type:'voice',action:'join'}));
    const grant=await reply;
    assert(grant.action==='credential'&&grant.url===voice.url&&grant.token);
    credentials.push({url:grant.url,token:grant.token});
   }
  }
  if(voice){
   phase='voice media';
   keep=setInterval(()=>{for(const ws of peers)if(ws.readyState===1)ws.send('{"type":"voice","action":"keep"}');},5000);
   await media({root,temp,credentials,env});
  }
  assert(peers.every(ws=>ws.readyState===1));
 }catch{
  throw Object.assign(Error('Connection check failed during '+phase),{check:phase});
 }finally{
  clearInterval(keep);
  delete controls.routeCheck;
  for(const ws of peers)ws.terminate();
  if(shadow)await shadow.close();
  await rm(temp,{recursive:true,force:true,maxRetries:5,retryDelay:200});
 }
}
