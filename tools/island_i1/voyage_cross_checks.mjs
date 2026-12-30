import assert from 'node:assert/strict';
import {onSnow} from './voyage_world.mjs';
import {Crossing} from './voyage_cross.mjs';
import {loadSea} from './helm_world.mjs';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';

const sea=loadSea(process.argv[2]);
const survey=JSON.parse(readFileSync(join(process.argv[2],'survey.json')));
const layout=JSON.parse(readFileSync(new URL('./voyage_basin.json',import.meta.url)));
const w=new Crossing(sea), pilot=w.join(), guest=w.join(), observer=w.join();
function cmd(p,op,extra={}){w.command(p,{op,flight:w.flight,...extra})}
function ready(p,port=p.port){cmd(p,'strip',{port})}
function service(){
  for(const p of [pilot,guest,observer]){
    if(!p.online)continue;
    if(!w.seat(p)){ready(p);continue}
    const b=w.air.plane;
    ready(p,Math.hypot(b.x+321,b.z-771)<405?'snow':'home');
  }
}
let minRail=Infinity,minCable=Infinity,minBridge=Infinity,minPeak=Infinity,minVillage=Infinity;
function clearance(){
  const b=w.air.plane,q=w.pier.local(b);
  const height=b.y-4.34;
  // The entire aircraft must clear the highest lift support on a late escape.
  if(Math.abs(q.z-layout.liftZ)<6)minCable=Math.min(minCable,height-27);
  if(Math.abs(q.z-layout.rail[2])<62)minRail=Math.min(minRail,Math.abs(q.x-layout.rail[0])-10);
  for(const [i,[x,z,r,h]] of survey.peaks.entries()){
    if([0,1,2,36].includes(i))continue;
    minPeak=Math.min(minPeak,Math.hypot(q.x-x,q.z-z)-r-6);
  }
  for(const [a] of survey.track){
    if(Math.hypot(q.x-a[0],q.z-a[2])<16)minBridge=Math.min(minBridge,height-a[1]);
  }
  if(q.z>=-80&&q.z<=-37)minVillage=Math.min(minVillage,height-6);
}
function until(predicate,n=10000){
  while(n-- && !predicate()){
    service();
    w.advance();
    if(['climb','descent','escape'].includes(w.air.phase))clearance();
  }
  assert(predicate(),'timed out at '+JSON.stringify(w.air.plane)+' '+w.air.phase);
}
service();
cmd(guest,'fly',{airMail:3});
assert(!w.air.pilot);
for(const target of ['snow','home']){
  service();
  cmd(guest,'guideRide');
  assert(w.guided && w.air.pilot===guest);
  until(()=>!w.air.pilot);
  assert.equal(guest.port,target);
  assert.equal(guest.profile.airMail,0);
  console.log('PASS guided',target,w.tick);
}
service();cmd(pilot,'fly');
cmd(pilot,'invite');
cmd(guest,'airRide');
assert(w.air.rider===guest);
cmd(pilot,'launch');
until(()=>w.air.phase==='fly');
cmd(observer,'guideRide');
assert(!w.seat(observer));
w.leave(guest);
until(()=>w.tick>=guest.expires-400);
assert.equal(w.join(guest.key),guest);
assert(w.air.rider===guest);
console.log('PASS guest seat recovered while flying, other pilot excluded');
function approach(x=0,z=-340){
  Object.assign(w.air.plane,w.pier.world(x,z),{y:98,yaw:w.pier.yaw+Math.PI});
  service();
}
approach(76);
cmd(pilot,'touchdown');
assert.equal(w.air.phase,'fly');
approach(0,-220);
cmd(pilot,'touchdown');
assert.equal(w.air.phase,'fly');
approach();
ready(guest,'');
cmd(pilot,'touchdown');
assert.equal(w.air.phase,'fly');
service();
cmd(pilot,'touchdown');
assert.equal(w.air.phase,'descent');
until(()=>w.air.plane.y<22);
ready(guest,'');
w.advance();
assert.equal(w.air.phase,'escape');
until(()=>w.air.phase==='fly');
assert.equal(pilot.port,'home');
console.log('PASS missed pass, delayed strip, aborted descent, climb clear');
approach();
cmd(pilot,'touchdown');
until(()=>!w.air.pilot);
assert([pilot,guest].every(p=>p.port==='snow'&&!p.boat));
assert(!w.reserved);
cmd(pilot,'board');
assert(!pilot.boat);
for(const p of [pilot,guest]){
  for(const [x,z] of [[8,5],[8,23],[15,45],[0,57],[-20,46],[-32,14],[-30,-35],[-25,-80],[-35,-96],[-35,-136],[-39.4,-136],[-39.4,-145]]){
    const start=p.foot,n=Math.ceil(Math.hypot(start.x-x,start.z-z)/6);
    for(let i=1;i<=n;i++){
      for(let j=0;j<60;j++)w.advance();
      const v=start.z+(z-start.z)*i/n;
      cmd(p,'walk',{x:start.x+(x-start.x)*i/n,z:v,y:-4.04*Math.max(0,Math.min(1,(-80-v)/16)),yaw:0});
    }
  }
}
assert.equal(w.view(guest).busy,false);
assert.deepEqual(w.view(guest).boat,w.ports.snow);
cmd(pilot,'board');
assert(pilot.boat);
assert(w.view(guest).busy && w.view(guest).ships.length===1);
cmd(pilot,'invite',{boat:pilot.boat.id});
assert.equal(w.view(guest).invite,pilot.boat.id);
cmd(guest,'board');
assert(!guest.boat);
assert.match(w.view(guest).notice,/Pier in use/);
cmd(guest,'home');
assert.equal(guest.port,'home');
cmd(pilot,'tow',{boat:pilot.boat.id});
assert(!pilot.boat && !w.boats.size && !w.berths.size && !w.air.pilot);
assert(!w.view(pilot).busy && !w.view(pilot).ships.length);
console.log('PASS free charter, occupied berth, invitation, independent rescue and release');
for(const [x,z] of [[-121,42],[110,76],[-22,139],[-19,102],[1,78]]){
  assert(onSnow({x,y:0,z}));
  assert(w.pier.sea.blocked(w.pier.world(x,z)));
}
for(const [x,y,z] of [[0,0,170],[-35,0,-110],[-35,-4.04,-141],[183,0,0]]){
  assert(!onSnow({x,y,z}));
}
console.log('PASS park, outer basin, viaduct, shoreline and low marina bounds');
cmd(pilot,'home');
if(!pilot.field)cmd(pilot,'transfer');
// Sample lateral limits and both ends of the accepted approach window.
for(const x of [-45.99,45.99])for(const z of [-379.99,-265.01])for(const y of [68,116]){
  service();
  cmd(pilot,'fly');
  cmd(pilot,'launch');
  until(()=>w.air.phase==='fly');
  approach(x,z);
  w.air.plane.y=y;
  cmd(pilot,'touchdown');
  assert.equal(w.air.phase,'descent');
  until(()=>!w.air.pilot);
  assert.equal(pilot.port,'snow');
  cmd(pilot,'home');
}
console.log('PASS eight edge approaches');
for(const z of [-160,-130,-63,-45,-37,-29,-2]){
  service();cmd(pilot,'fly');cmd(pilot,'launch');
  until(()=>w.air.phase==='fly');
  approach();cmd(pilot,'touchdown');
  until(()=>w.pier.local(w.air.plane).z>=z);
  ready(pilot,'');w.advance();
  assert.equal(w.air.phase,'escape');
  until(()=>w.air.phase==='fly');
  cmd(pilot,'rescue');
  assert(!w.air.pilot && pilot.port==='home');
}
console.log('PASS seven late wave-offs, vertical lift and lateral rail clearance (m)',minCable,minRail);
assert(minCable>4 && minCable<Infinity && minRail>10 && minRail<Infinity);
assert(minBridge>4 && minVillage>2 && minPeak>4);
console.log('Bridge and village vertical, peaks horizontal after 6 m buffer (m)', {minBridge,minVillage,minPeak});

// Drop the pilot during each committed approach. Recovery must leave the
// departure gate usable, without crediting a landing or holding the strip.
for(const destination of ['snow','home']){
  const route=new Crossing(sea), p=route.join();
  function send(op, extra={}){
    route.command(p,{op,flight:route.flight,...extra});
  }
  function depart(){
    send('strip',{port:p.port});
    send('guideRide');
    assert.equal(route.air.pilot,p);
  }
  function advanceTo(predicate){
    for(let i=0;i<10000 && !predicate();i++){
      const b=route.air.plane;
      send('strip',{port:Math.hypot(b.x+321,b.z-771)<405?'snow':'home'});
      route.advance();
    }
    assert(predicate(),route.air.phase);
  }
  if(destination==='home'){
    depart();
    advanceTo(()=>!route.seat(p));
  }
  const origin=p.port, visits=p.visits;
  depart();
  advanceTo(()=>route.air.phase===(destination==='snow'?'descent':'final'));
  assert.equal(route.reserved,destination);
  route.leave(p);
  assert.equal(route.reserved,null);
  assert.equal(route.join(p.key),p);
  send('touchdown');
  assert(!route.seat(p) && route.atGate(p));
  assert.equal(p.port,origin);
  assert.equal(p.visits,visits);
  depart();
  advanceTo(()=>!route.seat(p));
  assert.equal(p.port,destination);
  assert.equal(p.visits,visits+1);
  console.log('PASS disconnect on approach, recover at',origin,'and land at',destination);
}
