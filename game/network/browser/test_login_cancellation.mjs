// SPDX-License-Identifier: MIT
// Hold the real scrypt completion in this process until the server has
// consumed a logout or a Desk edit. No sleeps or production test hooks.
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import {syncBuiltinESMExports} from 'node:module';
import {once} from 'node:events';
import {mkdtemp,rm,writeFile,readFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setImmediate as turn} from 'node:timers/promises';
import {createFamilyDesk} from './family_desk_preview.mjs';
import {openPreviewAccounts} from './preview_accounts.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const runtime=await selectRuntime();
const {WebSocket}=runtime.webSockets();
const {makeStore,characters}=await runtime.load('world-store.mjs');
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-family-desk-cancel-'));
const parentDeskFile=join(accountsDir,'.willowbrook-family-desk-opt-in');
const accountFile=join(accountsDir,'preview-accounts-v1.json');
const password=crypto.randomBytes(18).toString('hex');
const username='login_fixture';
const load=async()=>JSON.parse(await readFile(accountFile,'utf8'));
const scrypt=crypto.scrypt;
let app,origin,id;
const sockets=[];
const timeout=()=>({signal:AbortSignal.timeout(5000)});
async function openPeer(){
 const socket=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 sockets.push(socket);
 await once(socket,'open',timeout());
 const messages=[];
 socket.on('message',raw=>messages.push(JSON.parse(raw)));
 const send=packet=>socket.send(JSON.stringify(packet));
 return {socket,messages,send,login:()=>send({type:'login',username,password})};
}
async function hold(){
 const peer=await openPeer();
 const gate=Promise.withResolvers();
 crypto.scrypt=(pass,salt,len,done)=>scrypt(pass,salt,len,(error,key)=>{
  gate.resolve(()=>done(error,key));
 });
 syncBuiltinESMExports();
 try{
  peer.login();
  const finish=await gate.promise;
  return {...peer,finish};
 }finally{crypto.scrypt=scrypt;syncBuiltinESMExports();}
}
async function post(action,data,auth={}){
 const r=await fetch(origin+'/api/family-desk/'+action,{method:'POST',
  headers:{origin,'content-type':'application/json','x-willowbrook-desk':'1',...auth},
  body:JSON.stringify(data)});
 assert.equal(r.status,200);
 return {cookie:r.headers.get('set-cookie')?.split(';')[0],body:await r.json()};
}
async function empty(peer){
 await turn();
 assert(!peer.messages.some(m=>m.type==='welcome'));
 assert.deepEqual((await load()).sessions,{});
}
try{
 await writeFile(parentDeskFile,'willowbrook-local-family-desk-v1\n',{mode:0o600});
 const accounts=await openPreviewAccounts({accountsDir,source:runtime.root,site:null,makeStore,allowEmpty:true,parentDeskEnabled:true});
 try{
  const desk=createFamilyDesk({accounts,accountFile,makeStore,characters});
  desk.bootstrapOwner('qa_owner',password);
  const actor=desk.login('qa_owner',password).actor;
  id=desk.action('create-player',actor,{nickname:username,avatar:'male-a',password}).player.id;
 }finally{accounts.releaseWriter();}
 app=await startLocalServer({port:0,accountsDir,parentDeskFile});
 origin='http://127.0.0.1:'+app.address.port;
 const owner=await post('login',{username:'qa_owner',password});
 const auth={cookie:owner.cookie,'x-willowbrook-csrf':owner.body.csrf};

 const cancelled=await hold();
 const closed=once(cancelled.socket,'close',timeout());
 cancelled.send({type:'logout'});
 const [code]=await closed;
 cancelled.finish();
 assert.equal(code,1000);
 await empty(cancelled);
 console.log('PASS pending logout closes the connection and leaves no saved session');

 const active=await openPeer();
 const welcome=once(active.socket,'message',timeout());
 active.login();
 const {session}=JSON.parse((await welcome)[0]);
 assert(session);
 const kicked=once(active.socket,'close',timeout());
 const revoked=await hold();
 const denied=once(revoked.socket,'close',timeout());
 await post('player-permissions',{id,playEnabled:false},auth);
 await kicked;
 await post('player-permissions',{id,playEnabled:true},auth);
 revoked.finish();
 await denied;
 await empty(revoked);
 const old=await openPeer();
 const reply=once(old.socket,'message',timeout());
 old.send({type:'resume',session});
 assert.equal(JSON.parse((await reply)[0]).type,'denied');
 console.log('PASS disable/re-enable invalidates pending and active logins and old resume');

 const changed=await hold();
 const rejected=once(changed.socket,'close',timeout());
 await post('reset-player',{id},auth);
 changed.finish();
 await rejected;
 await empty(changed);
 console.log('PASS Desk reset cancels the outstanding check');
}finally{
 for(const socket of sockets)socket.terminate();
 await app?.close();
 await rm(accountsDir,{recursive:true,force:true});
}
