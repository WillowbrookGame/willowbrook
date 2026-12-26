import assert from 'node:assert/strict';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {createReefCargo} from './reef_cargo.mjs';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';

const cargo=createReefCargo();
const start={zone:'reef',x:5,y:-16.25,z:-16.65};
const pilot={...start,updated:0,profile:{id:1}}, buddy={...start,updated:0,profile:{id:2}};
cargo.advance([pilot,buddy],0);
cargo.request({...pilot,x:14},'attach',1,0);
assert.equal(cargo.view(pilot).mode,'rest');
cargo.request(pilot,'attach',1,0);
cargo.request(buddy,'attach',1,0);
assert.equal(cargo.view(buddy).lead,1);
cargo.request(buddy,'help',1,0);
cargo.advance([buddy],90);
assert.equal(cargo.view(buddy).lead,2);
cargo.advance([],180);
assert.equal(cargo.view(pilot).mode,'drift');
for(let i=3;i<=105;i++)cargo.advance([],90*i);
assert.equal(cargo.view(pilot).mode,'rest');

const {WebSocket}=(await selectRuntime()).webSockets();
const server=await startLocalServer({port:0});
const connections=[];
async function diver(alias) {
 const ws=new WebSocket('ws://127.0.0.1:'+server.address.port+'/play');
 connections.push(ws);
 let last;
 ws.on('message',bytes=>{
  const m=JSON.parse(bytes);
  if(m.type==='world')last=m;
 });
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 const pose=(x=5,y=-16.25,z=-16.65,zone='reef')=>send({type:'move',zone,x,y,z,yaw:0,moving:false,grounded:false});
 async function until(check) {
  for(let i=0;i<150;i++){
   if(last && check(last.reefCargo,last))return last.reefCargo;
   await wait(20);
  }
  throw Error('No matching snapshot for '+alias+' '+JSON.stringify(last));
 }
 send({type:'join',alias,code:server.invite});
 await until((c,m)=>m.zone==='private' && !c);
 pose();
 const id=(await until(c=>!!c)).viewer;
 return {id,pose,until,ws,action:(action,round=1)=>send({type:'reefCargo',action,round})};
}
try {
 const a=await diver('Diver'), b=await diver('Buddy');
 a.action('attach');
 await b.until(c=>c?.lead===a.id);
 b.action('help');
 await a.until(c=>c?.helper===b.id);
 a.action('release');
 await b.until(c=>c?.lead===b.id&&!c.helper);
 b.action('release');
 await a.until(c=>c?.mode==='drift');
 a.action('attach');
 await b.until(c=>c?.lead===a.id);
 b.action('help');
 await a.until(c=>c?.helper===b.id);
 a.ws.terminate();
 await b.until(c=>c?.lead===b.id && !c.helper);
 const late=await diver('Observer');
 await late.until(c=>c?.lead===b.id);
 late.pose(1,0,2,'town');
 await late.until((c,m)=>m.zone==='town'&&!c);
 for(let i=1;i<=19;i++){
  b.pose(5+i*.25,-16.25+i*.63,-16.65-i*.19);
  await wait(100);
 }
 const receipt=await b.until(c=>c?.mode==='delivered');
 assert.equal(receipt.lead,0);
 assert.equal(receipt.helper,0);
 b.action('attach');
 late.pose();
 await late.until(c=>c?.mode==='delivered' && c.round===1 && !c.lead);
 console.log('PASS browser cargo, handshake, helper, handoff, disconnect, rejoin, zone isolation and delivery');
}finally{
 for(const ws of connections)ws.terminate();
 await server.close();
}
