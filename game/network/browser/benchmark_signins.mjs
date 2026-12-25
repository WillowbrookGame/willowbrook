// SPDX-License-Identifier: MIT
// Local fixture only. Eight active observers, four concurrent correct sign-ins.
import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
const {WebSocket}=(await selectRuntime()).webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'login-qa-'));
const seedAccounts=Array.from({length:12},(_,i)=>({username:'signin_'+i,password:'disposable password only 987'}));
const app=await startLocalServer({accountsDir,port:0,seedAccounts});
const origin='http://127.0.0.1:'+app.address.port;
const sockets=[];
const login=i=>new Promise((ok,fail)=>{
 const timer=setTimeout(()=>fail(Error('Sign-in timed out')),5000);
 const ws=sockets[i];
 ws.on('message',function receive(raw){
  const m=JSON.parse(raw);
  if(m.type==='welcome'||m.type==='denied'){
   ws.off('message',receive);
   clearTimeout(timer);
   m.type==='welcome'?ok():fail(Error(m.error));
  }
 });
 ws.send(JSON.stringify({type:'login',...seedAccounts[i]}));
});
let moving,heartbeat;
try{
 for(let i=0;i<12;i++){
  const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
  sockets.push(ws);
  await once(ws,'open');
  if(i<8)await login(i);
 }
 moving=setInterval(()=>sockets.slice(0,8).forEach((ws,i)=>ws.send(JSON.stringify({type:'move',zone:'town',x:i,z:3,y:0,yaw:0,moving:true,grounded:true}))),100);
 await wait(350);
 let last=performance.now(),maxTimer=0,world=0,maxGap=0;
 heartbeat=setInterval(()=>{const now=performance.now();maxTimer=Math.max(maxTimer,now-last);last=now;},10);
 sockets[0].on('message',raw=>{
  if(JSON.parse(raw).type!=='world')return;
  const now=performance.now();
  if(world)maxGap=Math.max(maxGap,now-world);
  world=now;
 });
 await wait(290);
 const start=performance.now();
 await Promise.all([8,9,10,11].map(login));
 const loginMs=performance.now()-start;
 await wait(350);
 assert(world>0);
 console.log({loginMs:Math.round(loginMs),maxTimerMs:Math.round(maxTimer),maxWorldMs:Math.round(maxGap)});
}finally{
 clearInterval(moving);clearInterval(heartbeat);
 for(const ws of sockets)ws.terminate();
 await app.close();
 await rm(accountsDir,{recursive:true,force:true});
}
