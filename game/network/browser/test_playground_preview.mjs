import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {selectRuntime} from './runtime_source.mjs';
import {boarding,createPlayground,SLIDE_DURATION_MS,SWING_BACK_ENTRY} from './playground_preview.mjs';
import {startLocalServer} from './server.mjs';
let now=25_000;
const local=()=>({zone:'town',x:51,z:49.8,y:0,grounded:true,updated:now,admitted:true});
const q=createPlayground({admitted:p=>p.admitted}),p=local(),p2={...local(),x:SWING_BACK_ENTRY[0],z:SWING_BACK_ENTRY[1]};
const board=(target,onFoot=true)=>({type:'playground',action:'board',target,onFoot});
const exit={type:'playground',action:'exit'};
assert.ok(q.handle({...p,grounded:false},board('swing-0'),now).error);
assert.ok(q.handle({...p,updated:now-2200},board('swing-0'),now).error);
assert.ok(q.handle({...p,x:55},board('swing-0'),now).error);
assert.ok(q.handle({...p,carId:1},board('swing-0'),now).error);
assert.ok(q.handle(p,board('swing-0',false),now).error);
assert.ok(q.handle({...p,zone:'private'},board('swing-0'),now).error);
assert.equal(q.handle(p,board('swing-0'),now).error,undefined);
assert.match(q.handle(p2,board('swing-0'),now).error,/using/);
assert.equal(q.active(now).length,1);
assert.equal(q.handle(p,board('swing-0'),now).error,undefined);
assert.equal(q.active(now+3510).length,0);
Object.assign(p,{x:43.15,z:45.1,updated:now});
assert.equal(q.handle(p,board('slide'),now).error,undefined);
assert.ok(q.handle(p,exit,now).error);
assert.equal(SLIDE_DURATION_MS,3280);
p.updated=now+SLIDE_DURATION_MS-1;
assert.match(q.handle(p,exit,now+SLIDE_DURATION_MS-1).error,/finish first/);
assert.equal(q.active(now+SLIDE_DURATION_MS-1).length,1);
assert.equal(q.active(now+SLIDE_DURATION_MS).length,0);
const runtime=await selectRuntime(process.argv[2]);
const {WebSocket}=runtime.webSockets(), root=runtime.root;
const dir=await mkdtemp(join(tmpdir(),'willowbrook-playground-test-'));
const users=[{username:'qa_ride_one',password:'Disposable ride test one'},{username:'qa_ride_two',password:'Disposable ride test two'}];
const server=await startLocalServer({source:root,port:0,accountsDir:dir,seedAccounts:users});
const http='http://127.0.0.1:'+server.address.port;
const sockets=[];
const testWait=ms=>new Promise(r=>setTimeout(r,ms));
async function peer(i){
 const ws=new WebSocket('ws'+http.slice(4)+'/play',{origin:http});sockets.push(ws);
 const messages=[];ws.on('message',b=>messages.push(JSON.parse(b)));
 await new Promise((res,rej)=>{ws.once('open',res);ws.once('error',rej)});
 const send=m=>ws.send(JSON.stringify(m));
 async function wait(f,from=0){const end=Date.now()+4000;while(Date.now()<end){const m=messages.slice(from).find(f);if(m)return m;await testWait(20);}throw Error('missing message');}
 send({type:'login',...users[i]});await wait(m=>m.type==='welcome');
 const move=(target,zone='town')=>{const at=target==='swing-back-test'?SWING_BACK_ENTRY:boarding[target];send({type:'move',zone,x:at?.[0]??0,y:0,z:at?.[1]??0,yaw:0,grounded:true});};
 const attempt=(packet)=>{const n=messages.length;send(packet);return wait(m=>m.type==='playground',n);};
 return {ws,send,wait,move,attempt,messages};
}
try{
 const [a,b]=await Promise.all([peer(0),peer(1)]);
 a.move('swing-0');b.move('swing-back-test');
 const results=await Promise.all([a.attempt(board('swing-0')),b.attempt(board('swing-0'))]);
 assert.equal(results.filter(x=>x.ok).length,1);
 assert.match(results.find(x=>!x.ok).error,/using/);
 const [hold,lose]=results[0].ok?[a,b]:[b,a];
 await lose.wait(m=>m.type==='world'&&m.playground?.active.some(row=>row.target==='swing-0')&&m.playground.self==='');
 hold.ws.close();
 await lose.wait(m=>m.type==='world'&&m.playground?.active.length===0,lose.messages.length);
 assert.equal((await lose.attempt(board('swing-0'))).ok,true);
 assert.equal((await lose.attempt(exit)).ok,true);
 const other=await peer(hold===a?0:1);
 other.move('seesaw-0');lose.move('seesaw-1');
 assert.equal((await other.attempt(board('seesaw-0'))).ok,true);
 assert.equal((await lose.attempt(board('seesaw-1'))).ok,true);
 await lose.wait(m=>m.type==='world'&&m.playground?.active.length===2);
 other.move(null,'private');await other.wait(m=>m.type==='world'&&m.zone==='private'&&!Object.hasOwn(m,'playground'));
 await lose.wait(m=>m.type==='world'&&m.playground?.active.length===1,lose.messages.length);
 assert.equal((await lose.attempt(exit)).ok,true);
 // Both signed-in players see the shared slide timer and can only take turns.
 other.move('slide');lose.move('slide');
 const begin=lose.messages.length;
 assert.equal((await other.attempt(board('slide'))).ok,true);
 const age=m=>m.playground?.active.find(r=>r.target==='slide')?.ageMs;
 await lose.wait(m=>m.type==='world'&&m.playground?.self===''&&age(m)>=0&&age(m)<SLIDE_DURATION_MS,begin);
 assert.match((await lose.attempt(board('slide'))).error,/using/);
 assert.match((await other.attempt(exit)).error,/finish first/);
 const frameIndex=lose.messages.length;
 // Keep both peers fresh while the owner's lease arrives at its normal cutoff.
 const refresh=setInterval(()=>{other.move('slide');lose.move('slide');},450);
 try {
   await lose.wait(m=>m.type==='world'&&age(m)>=1955&&age(m)<SLIDE_DURATION_MS,frameIndex);
   await lose.wait(m=>m.type==='world'&&m.playground?.active.length===0,lose.messages.length);
 } finally {clearInterval(refresh);}
 lose.move('slide');
 assert.equal((await lose.attempt(board('slide'))).ok,true);
 console.log('PASS playground authority: invalid/range/grounded/vehicle/stale, two disposable accounts compete, release/retry, split seesaw, expiry, slide finish and no private-zone payload.');
}finally{for(const s of sockets)s.terminate();await server.close();await rm(dir,{recursive:true,force:false});}