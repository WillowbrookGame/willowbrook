// Synthetic crew and boat positions are local test fixtures only.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {loadSea} from './helm_world.mjs';
import {Crossing} from './voyage_cross.mjs';

const stage=process.argv[2],sea=loadSea(stage,true),w=new Crossing(sea);
const d=sea.ports.get('reef'), {launch,spawn}=JSON.parse(readFileSync(join(stage,'survey.json')));
const cmd=(p,op,args={})=>w.command(p,{op,boat:p.boat?.id,...args});
const step=n=>{for(let i=0;i<n;i++)w.advance()};
function guest(){
  const p=w.join();
  cmd(p,'transfer');
  return p;
}
function approach(captain,rider,x=0,z=-12,yaw=0){
  cmd(captain,'board');
  const b=captain.boat;
  assert(b);
  if(rider){
    cmd(captain,'invite');
    cmd(rider,'ride',{boat:b.id});
    assert.equal(rider.boat,b);
  }
  Object.assign(b.sim.boat,{x:d.x+x,z:d.z+z,speed:0,yaw});
  step(1);
  assert(!sea.blocked(b.sim.boat));
  return b;
}
function finish(b){
  for(let i=0;i<700 && w.boats.has(b) && b.pending;i++){
    for(const p of [b.captain,b.rider])if(p)cmd(p,'ready',{port:d.id});
    step(1);
    assert(!sea.blocked(b.sim.boat));
  }
  assert(!w.boats.has(b) || !b.pending);
}
assert(Math.hypot(d.x-launch[0],d.center[1]+d.radius-launch[2])<.001);
assert(!sea.blocked({x:spawn[0],z:spawn[2],yaw:0}));
let gap=Infinity;
for(const [x,z] of sea.routes.paths.outbound){
  gap=Math.min(gap,Math.hypot(x-d.x,z-d.center[1]));
  assert(Math.hypot(x-d.x,z-d.z)>30);
}
assert(gap>70);
console.log('PASS ladder matches launch, spawn clear, outbound closest to center (m)',gap);
const a=guest(),r=guest(),c=guest();
const first=approach(a,r),second=approach(c,null,7,-17);
first.sim.boat.speed=9;
cmd(a,'dock');
assert(!first.pending);
Object.assign(first.sim.boat,{speed:0,x:d.x-12});
cmd(a,'dock');
assert(!first.pending);
first.sim.boat.x=d.x;
cmd(a,'dock');cmd(c,'dock');
assert(first.pending && !second.pending && w.berths.get('reef')===first);
cmd(a,'ready',{port:d.id});
step(15);
assert(!first.sim.assist);
cmd(r,'stay');
finish(first);
assert(!a.boat && a.port==='reef' && w.atPier(a));
assert(r.boat===first && first.captain===r && r.port==='reef' && w.view(r).helm);
assert(!w.departures.length && w.view(a).busy);
for(let i=0;i<260;i++){cmd(r,'input',{throttle:-1,steer:0,brake:false});step(1)}
assert(!first.lease && !w.view(a).busy);
cmd(c,'dock');finish(second);
assert(c.port==='reef' && !c.boat && !w.berths.size);
const exit=w.view(a).departures[0];
assert.equal(exit.id,second.id);
assert.deepEqual(w.view(r).departures,[exit]);
assert(!w.view(c).ships.some(s=>s.id===exit.id));
cmd(a,'ride',{boat:exit.id});assert(!a.boat);
cmd(a,'board');assert(a.boat && a.boat.id!==exit.id);
console.log('PASS missed/fast approach, two crews wait and retry, safe rider handoff, shared departure and immediate fresh charter');
cmd(r,'tow');assert(!r.boat && r.port==='reef');
cmd(a,'invite');cmd(r,'ride',{boat:a.boat.id});
w.leave(a);
assert(w.view(r).adrift && w.view(r).boat.speed===0);
cmd(r,'take');assert(w.view(r).helm);
assert(w.join(a.key)===a && !a.boat && w.atPier(a));
cmd(r,'tow');step(481);
assert(!w.departures.length && !w.boats.size);
const original={...r.foot};
cmd(r,'walk',{x:original.x,z:1,yaw:0});
assert.deepEqual(r.foot,original);
cmd(r,'home');assert(r.port==='home');
console.log('PASS disconnected captain, take helm, safe reconnect, emergency tow, walk limits and rescue');
for(const [z,yaw] of [[.09,0],[2.5,Math.PI/2],[-.15,Math.PI]]){
  const b=approach(r,null,0,z,yaw);
  cmd(r,'dock');assert(b.pending);
  finish(b);assert(!r.boat && r.port===d.id);
  cmd(r,'home');
}
cmd(a,'home');step(481);
const b=approach(a,r,0,-.5);
cmd(a,'dock');
for(const p of [a,r])cmd(p,'ready',{port:d.id});
step(30);assert(b.pending && r.boat===b);
cmd(a,'cancel');assert(!b.pending && !b.sim.ashore && !w.berths.size);
cmd(a,'dock');finish(b);
assert([a,r].every(p=>p.port===d.id && !p.boat && w.atPier(p)));
assert.equal(w.departures.length,1);
console.log('PASS end-on, broadside and stern approaches, cancellation during rider choice, both ashore and single empty hull');
