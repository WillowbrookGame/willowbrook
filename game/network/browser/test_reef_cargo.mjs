import assert from 'node:assert/strict';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {createReefCargo} from './reef_cargo.mjs';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';

const cargo=createReefCargo();
const start={zone:'reef',x:5,y:-16.25,z:-16.65};
const pilot={...start,updated:0,profile:{id:1}}, buddy={...start,updated:0,profile:{id:2}};
const inlet=createReefCargo();
inlet.request({...pilot,x:-3,z:73},'ping',1,0);
assert.deepEqual(inlet.view(pilot).ping,{});
inlet.request({...pilot,x:44,y:-3,z:61.5},'ping',1,0);
assert.equal(inlet.view(pilot).ping.z,61.5);
const kingdom=createReefCargo();
kingdom.request({...pilot,x:-44,y:-4,z:48},'ping',1,0);
assert.equal(kingdom.view(pilot).ping.x,-44);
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
 const pose=(x=5,y=-16.25,z=-16.65,zone='reef',seaScooter)=>send({type:'move',zone,x,y,z,yaw:0,moving:!!seaScooter,grounded:false,seaScooter});
 async function until(check) {
  for(let i=0;i<320;i++){
   if(last && check(last.reefCargo,last))return last.reefCargo;
   await wait(20);
  }
  throw Error('No matching snapshot for '+alias+' '+JSON.stringify(last));
 }
 send({type:'join',alias,code:server.invite});
 await until((c,m)=>m.zone==='private' && !c);
 pose();
 const id=(await until(c=>!!c)).viewer;
 return {id,pose,until,ws,latest:()=>last?.reefCargo,action:(action,round=1)=>send({type:'reefCargo',action,round})};
}
try {
 const a=await diver('Diver'), b=await diver('Buddy');
 a.pose(101,-13,-18,'reef','boost');
 await b.until((c,m)=>m.players.some(p=>p.id===a.id&&p.x===101&&p.seaScooter==='boost'));
 a.action('ping');
 await b.until(c=>c?.ping.id===a.id&&c.ping.x===101);
 a.pose();
 await b.until((c,m)=>m.players.some(p=>p.id===a.id&&p.x===5&&!('seaScooter' in p)));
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
 let elapsed;
 await b.until((c,m)=>{elapsed=m.reefElapsedMs;return Number.isInteger(elapsed)&&elapsed>0;});
 const late=await diver('Observer');
 await late.until((c,m)=>c?.lead===b.id&&m.reefElapsedMs>=elapsed);
 late.pose(1,0,2,'town');
 await late.until((c,m)=>m.zone==='town'&&!c&&!('reefElapsedMs' in m));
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
 const wing=await late.until(c=>c?.round===2 && c.mode==='rest');
 assert.equal(wing.charged,false);
 b.pose(-5,-16,-21.8);
 b.action('attach',1);
 await wait(180);
 b.action('attach',2);
 await late.until(c=>c?.lead===b.id && !c.charged);
 b.pose(-5,-13,-21.8);
 await wait(220);
 await late.until(c=>c?.lead===b.id && c.y< -15 && !c.charged);
 for(let i=1;i<=14;i++){
  b.pose(-5-i*.74,-16,-21.8+i*.18);
  await wait(100);
 }
 await late.until(c=>c?.charged && c.lead===b.id);
 for(let i=1;i<=14;i++){
  b.pose(-14.9,-16+i*.845,-19.55);
  await wait(100);
 }
 await late.until(c=>c?.round===2 && c.mode==='delivered');
 await late.until(c=>c?.round===3 && c.mode==='rest');
 late.action('decoy',3);
 b.pose(12.8,-28,-60.5);
 await late.until((c,m)=>m.players.some(p=>p.id===b.id && p.y===-28));
 // Wait just outside the tube, then deliberately clip in during a pass.
 let watch;
 for(let i=0;i<120&&!watch;i++){
  b.pose(12.8,-28,-60.5);
  await wait(100);
  watch=b.latest()?.guard?.mode==='watch';
 }
 assert.ok(watch);
 assert.equal(b.latest().guard.cool,0);
 b.action('attach',3);
 await late.until(c=>c?.guard?.mode==='warning');
 await wait(950);
 b.pose(12.8,-28,-60.5);
 await b.until(c=>c?.guard?.mode==='chase'||c?.guard?.mode==='bump');
 const loose=await late.until(c=>c?.guard?.mode==='bump');
 assert.equal(loose.mode,'drift');
 assert.equal(loose.lead,0);
 b.pose(loose.x,loose.y,loose.z);
 b.action('attach',3);
 await late.until(c=>c?.lead===b.id);
 for(let i=0;i<6;i++){
  await wait(1000);
  b.pose(12.8,-28,-60.5);
 }
 await late.until(c=>c?.guard?.mode!=='bump' && c?.lead===b.id);
 b.action('ping',3);
 await late.until(c=>c?.ping.id===b.id && c.ping.y===-28);
 late.pose(10,-26,-63);
 late.action('decoy',3);
 const decoy=await b.until(c=>c?.guard?.mode==='bubbles');
 assert.deepEqual(decoy.guard.bait,[10,-26,-63]);
 b.action('decoy',3);
 const tow=await late.until(c=>c?.lead===b.id && c?.guard?.mode==='bubbles');
 assert.deepEqual(tow.guard.bait,decoy.guard.bait);
 for(let i=1;i<=40;i++){
  b.pose(14-i*.18,-28+i*.34,-61+i*.3);
  await wait(100);
 }
 await late.until(c=>c?.pulse>1 && c.lead===b.id);
 b.action('release',3);
 const drift=await late.until(c=>c?.mode==='drift');
 b.pose(drift.x,drift.y,drift.z);
 b.action('attach',3);
 await late.until(c=>c?.lead===b.id);
 for(let i=1;i<=30;i++){
  b.pose(drift.x+(4.2-drift.x)*i/30,drift.y+(-8.1-drift.y)*i/30,drift.z+(-43.2-drift.z)*i/30);
  await wait(100);
 }
 await late.until(c=>c?.mode==='delivered' && c.round===3);
 await late.until(c=>c?.replay && !c.ping.id);
 late.pose();
 late.action('replay',3);
 await wait(200);
 b.pose(4.2,-8.1,-43.2);
 b.action('replay',3);
 await late.until(c=>c?.round===4 && c.mode==='rest' && c.x===5);
 console.log('PASS browser cargo, helper, handoff, disconnect, rejoin, zone isolation, deep ping, shark bump, recatch, buddy decoy, all three deliveries and replay');
}finally{
 for(const ws of connections)ws.terminate();
 await server.close();
}
