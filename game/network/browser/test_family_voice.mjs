// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {createHmac} from 'node:crypto';
import {createServer} from 'node:http';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {once} from 'node:events';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {readVoicePolicy,voiceConfigFromEnv} from './family_voice.mjs';

const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const {WebSocket}=createRequire(join(source,'package.json'))('./vendor/ws');
const dir=await mkdtemp(join(tmpdir(),'willowbrook-voice-test-'));
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-voice-accounts-'));
const file=join(dir,'policy.json');
const key='disposable_test_key',secret='disposable_test_voice_secret_0'.repeat(2);
const names=['voice_alex','voice_bailey','voice_casey','voice_drew'];
const rooms={first_family:names.slice(0,2),other_family:[names[2]]};
const state=(enabled,groups=rooms)=>writeFile(file,JSON.stringify({version:1,enabled,rooms:groups}));
await state(false);
const secretFile=join(dir,'relay-secret');
const env={WILLOWBROOK_VOICE_URL:'wss://voice.example.net',WILLOWBROOK_VOICE_KEY:key,WILLOWBROOK_VOICE_SECRET:'not-the-file-value',WILLOWBROOK_VOICE_SECRET_FILE:secretFile};
assert.equal(voiceConfigFromEnv(undefined,env),null);
assert.equal(voiceConfigFromEnv(file,env),null);
await writeFile(secretFile,'short\n');
assert.equal(voiceConfigFromEnv(file,env),null);
await writeFile(secretFile,secret+'\n');
assert.deepEqual(voiceConfigFromEnv(file,env),{file,url:'wss://voice.example.net',key,secret});
assert.equal(voiceConfigFromEnv(file,{WILLOWBROOK_VOICE_SECRET:secret}).secret,secret);
const kicked=[];
const api=createServer(async(req,res)=>{
 try{
  assert.equal(req.url,'/twirp/livekit.RoomService/RemoveParticipant');
  const admin=decode(req.headers.authorization.slice(7));
  let raw='';for await(const data of req)raw+=data;
  const body=JSON.parse(raw);
  assert.deepEqual(admin.video,{roomAdmin:true,room:body.room});
  kicked.push(body);
  res.writeHead(200);res.end('{}');
 }catch{res.writeHead(403);res.end();}
});
api.listen(0,'127.0.0.1');await once(api,'listening');
const seeds=names.map(username=>({username,password:'disposable voice test password'}));
let app;
const sockets=[];
function decode(token){
 const [head,payload,mac]=token.split('.');
 assert.equal(mac,createHmac('sha256',secret).update(head+'.'+payload).digest('base64url'));
 return JSON.parse(Buffer.from(payload,'base64url'));
}
async function eventually(predicate){
 for(let i=0;i<250;i++){const value=predicate();if(value)return value;await wait(20);}
 throw Error('Timed out waiting for voice test event');
}
async function connect(index){
 const origin='http://127.0.0.1:'+app.address.port;
 const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 sockets.push(ws);
 const inbox=[];
 ws.on('message',data=>{const m=JSON.parse(data);if(m.type!=='world')inbox.push(m);});
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 const take=filter=>eventually(()=>{const i=inbox.findIndex(filter);return i>=0?inbox.splice(i,1)[0]:null;});
 if(index!=null)send({type:'login',...seeds[index]});
 return {ws,send,take,inbox,welcome:index==null?null:await take(m=>m.type==='welcome'),
  voice(action){send({type:'voice',action});},
  answer(action){return take(m=>m.type==='voice'&&m.action===action);}};
}
try{
 app=await startLocalServer({port:0,source,accountsDir,seedAccounts:seeds,
   voiceConfig:{url:'ws://127.0.0.1:'+api.address().port,file,key,secret}});
 const anonymous=await connect(null);
 anonymous.voice('join');
 await anonymous.take(m=>m.type==='denied');
 const [a,b,c,d]=await Promise.all(names.map((_,i)=>connect(i)));
 for(const p of [a,b,c,d])assert.notEqual(p.welcome.voiceEnabled,true);
 a.voice('join');await a.answer('stop');
 await state(true);
 for(const p of [a,b,c])assert.equal((await p.answer('availability')).available,true);
 d.voice('join');await d.answer('stop');
 a.send({type:'voice',action:'join',room:'other_family',user:'voice_casey'});
 await wait(70);
 assert.ok(!a.inbox.some(m=>m.action==='credential'));
 const tickets=[];
 for(const p of [a,b,c]){
  p.voice('join');
  const ticket=await p.answer('credential');
  tickets.push(decode(ticket.token));
  assert.equal(ticket.url,'ws://127.0.0.1:'+api.address().port);
 }
 for(const ticket of tickets){
  assert.equal(ticket.iss,key);
  assert.ok(ticket.exp-ticket.nbf<=47);
  assert.deepEqual(ticket.video,{roomJoin:true,room:ticket.video.room,canSubscribe:true,canPublish:true,canPublishData:false,canPublishSources:['microphone']});
 }
 assert.equal(tickets[0].video.room,tickets[1].video.room);
 assert.notEqual(tickets[0].sub,tickets[1].sub);
 assert.notEqual(tickets[0].video.room,tickets[2].video.room);
 a.send({type:'move',zone:'beach',x:0,y:0,z:0,yaw:0});
 a.voice('keep');await a.answer('ok');
 a.send({type:'move',zone:'rapids',x:0,y:0,z:0,yaw:0});
 a.send({type:'rapids',action:'solo',cmd:0});
 await a.take(m=>m.type==='rapids'&&m.action==='step');
 a.voice('keep');await a.answer('ok');
 a.send({type:'move',zone:'dino',x:0,y:0,z:0,yaw:0});
 a.send({type:'dino',action:'solo',cmd:0});
 await a.take(m=>m.type==='dino'&&m.action==='step');
 a.voice('keep');await a.answer('ok');
 b.voice('leave');await eventually(()=>kicked.some(k=>k.identity===tickets[1].sub));
 c.send({type:'logout'});await eventually(()=>kicked.some(k=>k.identity===tickets[2].sub));
 await state(true,{first_family:[names[0]],other_family:[names[2]]});
 await a.answer('stop');
 assert.equal((await b.answer('availability')).available,false);
 b.voice('join');await b.answer('stop');
 await eventually(()=>kicked.some(k=>k.identity===tickets[0].sub));
 await wait(2100);
 a.voice('join');
 const replacement=decode((await a.answer('credential')).token);
 assert.notEqual(replacement.video.room,tickets[1].video.room,'A removed member cannot have a credential for the replacement room');
 await state(false);
 await a.answer('stop');
 assert.equal((await a.answer('availability')).available,false);
 await eventually(()=>kicked.some(k=>k.identity===replacement.sub));
 assert.equal(a.ws.readyState,WebSocket.OPEN);
 await state(true,{first_family:[names[0]]});
 assert.equal((await a.answer('availability')).available,true);
 await wait(2100);
 a.voice('join');
 assert.notEqual(decode((await a.answer('credential')).token).video.room,replacement.video.room,'The kill switch retires the old room even when the same members are later restored');
 await state(true,{first_family:Array.from({length:16},(_,i)=>'person_'+i)});
 assert.equal(readVoicePolicy(file).size,16);
 await state(true,{first_family:Array.from({length:17},(_,i)=>'person_'+i)});
 assert.equal(readVoicePolicy(file).size,0);
 await state(true,{first_family:['same_user'],other_family:['same_user']});
 assert.equal(readVoicePolicy(file).size,0);
 console.log('PASS voice signaling: default off, anonymous and unapproved denied, microphone-only, separate rooms, map travel, logout/kill switch, and 16-account limit.');
}finally{
 for(const ws of sockets)ws.terminate();
 await app?.close();
 api.closeAllConnections();
 await new Promise(resolve=>api.close(resolve));
}
