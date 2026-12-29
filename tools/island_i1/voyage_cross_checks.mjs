import assert from 'node:assert/strict';
import {Crossing} from './voyage_cross.mjs';
import {loadSea} from './helm_world.mjs';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';

const sea=loadSea(process.argv[2]);
const survey=JSON.parse(readFileSync(join(process.argv[2],'survey.json')));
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
let minCable=Infinity,minBridge=Infinity,minPeak=Infinity,minVillage=Infinity;
function clearance(){
  const b=w.air.plane,q=w.pier.local(b);
  const height=b.y-4.34;
  // Lowest cabin floor near the centerline is just above 20 m.
  if(Math.abs(q.z+42)<5)minCable=Math.min(minCable,20-height-3);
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
  for(let i=0;i<=20;i++){
    for(let j=0;j<60;j++)w.advance();
    cmd(p,'walk',{x:5-2*i,z:5-7*i,y:-4.04*i/20,yaw:0});
  }
}
cmd(pilot,'board');
assert(pilot.boat);
cmd(guest,'board');
assert(!guest.boat);
assert.match(w.view(guest).notice,/Pier in use/);
cmd(guest,'home');
assert.equal(guest.port,'home');
cmd(pilot,'tow',{boat:pilot.boat.id});
assert(!pilot.boat && !w.boats.size && !w.berths.size && !w.air.pilot);
console.log('PASS full pier refusal, independent rescue and release');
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
console.log('PASS seven late wave-offs, cabin gap over 3 m aircraft (m)',minCable);
assert(minCable>0);
assert(minBridge>4 && minVillage>2 && minPeak>4);
console.log('Bridge and village vertical, peaks horizontal after 6 m buffer (m)', {minBridge,minVillage,minPeak});
