// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {makeStore} from './standalone-runtime/world-store.mjs';
const store=makeStore(null);
const credentials={username:'async_qa',password:'disposable fixture 1234'};
store.setSettings({registrationEnabled:true,chatEnabled:false});
const initial=store.auth({...credentials,type:'register'});
store.logout(initial.session);
const login=(change={},ok=()=>true)=>store.loginAsync({...credentials,type:'login',...change},ok);
const signed=await login();
assert.equal(store.auth({type:'resume',session:signed.session}).profile,initial.profile);
store.logout(signed.session);
assert((await login({password:'wrong password'})).error);
assert((await login({},()=>false)).error);
assert((await login({type:'register'})).error);
const disabled=login();
store.setPlayerEnabled(credentials.username,false);
assert((await disabled).error);
store.setPlayerEnabled(credentials.username,true);
const revoked=login();
store.setPlayerEnabled(credentials.username,false);
store.setPlayerEnabled(credentials.username,true);
assert((await revoked).error,'Re-enabling must not revive an old password check');
const active=await login();
const pending=login();
store.logout(active.session);
assert((await pending).error,'A logout invalidates pending verification for the same account');
assert.equal(Object.keys(store.state.sessions).length,0);
const reset=login();
store.resetPassword(credentials.username,'reset fixture password');
assert((await reset).error);
assert((await login({password:'reset fixture password'})).error);
assert.equal(Object.keys(store.state.sessions).length,0);
console.log('Async verification, cancellation and account races passed');

// Nineteen failures plus one pending failure must block the next login.
const {startLocalServer}=await import('./server.mjs');
const {selectRuntime}=await import('./runtime_source.mjs');
const {WebSocket}=(await selectRuntime()).webSockets();
const {mkdtemp,rm}=await import('node:fs/promises');
const {join}=await import('node:path');
const {tmpdir}=await import('node:os');
const {once}=await import('node:events');
const accountsDir=await mkdtemp(join(tmpdir(),'throttle-'));
const app=await startLocalServer({accountsDir,port:0,seedAccounts:[credentials]});
const origin='http://127.0.0.1:'+app.address.port;
async function connect(){
 const socket=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 await once(socket,'open');
 return socket;
}
async function attempt(socket,username,password){
 const reply=once(socket,'message');
 socket.send(JSON.stringify({type:'login',username,password}));
 const [message]=await reply;
 socket.terminate();
 return JSON.parse(message);
}
try{
 for(let i=0;i<19;i++)assert.equal((await attempt(await connect(),'no_such_user','invalid-password')).type,'denied');
 const one=await connect(),two=await connect();
 const [wrong,blocked]=await Promise.all([
  attempt(one,credentials.username,'wrong password'),
  attempt(two,credentials.username,credentials.password)
 ]);
 assert.match(wrong.error,/incorrect/);
 assert.match(blocked.error,/Too many sign-in attempts/);
 console.log('Pending sign-ins count towards the failed-attempt limit');
}finally{
 await app.close();
 await rm(accountsDir,{recursive:true,force:true});
}
