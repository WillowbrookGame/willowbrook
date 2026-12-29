// Local fixtures only. Only the test harness can seed poses or close a route.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {Voyage} from './voyage_world.mjs';
import {Crossing} from './voyage_cross.mjs';
import {loadSea} from './helm_world.mjs';
import {createPreviewNeighborQuests} from '../../game/network/browser/neighbor_quest_preview.mjs';
import {questDefinitions,workReward} from '../../game/network/browser/standalone-runtime/world-store.mjs';
import {businessDefinitions} from '../../game/network/browser/standalone-runtime/public/business-interiors.js';

const path=process.argv[2], sea=loadSea(path,true), base=loadSea(path);
const w=new Crossing(sea), p=w.join(), r=w.join();
const [d]=sea.ports.values();
const step=n=>{for(let i=0;i<n;i++)w.advance()};
const cmd=(who,op,opts={})=>w.command(who,{op,boat:who.boat?.id,...opts});
for(const k of ['snow','reef','reefCenter'])assert.deepEqual(sea.chart[k],base.chart[k]);
assert(!base.ports.size);
assert(sea.edge({x:275,z:475,yaw:0,speed:0}).gap>25);
assert(base.edge({x:275,z:475,yaw:0,speed:0}).gap<0);
assert(sea.blocked({x:d.center[0],z:d.center[1],yaw:0}));
assert(!sea.blocked(d));
assert.equal(d.transport.join(','),'boat');
console.log('PASS fixed poses, extra eastern water, solid island and clear berth');

// Sail by sight, deliberately coasting right up to the solid edge. The
// original surveyed path alone misses the invisible runway obstacles.
for (const [start,aim] of [
  [{x:-48,z:174},[0,0]], [{x:d.x,z:d.z-21},[-35,-145]],
  [w.pier.world(0,-300),[0,0]], [w.pier.world(0,-300),[-12,-150]]
]) {
  const sim=new Voyage(sea), captain=sim.join();
  sim.command(captain,{op:'board'});
  const goal=sim.world(...aim);
  Object.assign(sim.boat,start,{yaw:Math.atan2(goal.x-start.x,goal.z-start.z)});
  const drive=steer=>sim.command(captain,{op:'input',throttle:1,steer,brake:false});
  drive(.25);
  for(const bad of [Infinity,NaN,'0',1.01,-1.01])drive(bad);
  assert.equal(sim.input.steer,.25);
  for(let i=0;i<3000&&!sim.obstacle;i++){drive(0);sim.advance();}
  assert(['marina','village'].includes(sim.obstacle),sim.obstacle);
  assert(sim.ready && sim.dockPort==='snow');
  sim.command(captain,{op:'dock',safe:'snow'});
  for(let i=0;i<900&&!sim.ashore;i++){
    sim.advance();
    assert(!sim.sea.blocked(sim.boat));
  }
  assert(sim.ashore && captain.port==='snow');
}
assert(sea.blocked({...w.pier.world(-87,-157),yaw:0})); // real mountain
assert(base.blocked({...w.pier.world(0,-214),yaw:0})); // original I1 chart
console.log('PASS analog rudder validation, clear channel, close-in docking and solid land');

// Only the physical platform and its pier can interrupt the Reef surface.
const deck=sea.ports.get('reef');
const [ox,oz,angle]=sea.chart.reef, cos=Math.cos(angle*Math.PI/180), sin=Math.sin(angle*Math.PI/180);
function point(x,z){return {x:ox+x*cos-z*sin,z:oz+x*sin+z*cos,yaw:0,speed:0}}
const bounds=[[-58,58,-78,72],[58,116,-108,24],[-116,0,-234,-78]];
for(const [file,key] of [['reef_deep','bounds'],['reef_events','sound']]){
  bounds.push(JSON.parse(readFileSync(join(path,'game/network/browser',file+'.json')))[key]);
}
let samples=0,margin=Infinity;
for(const [left,right,top,bottom] of bounds){
  for(let x=left;x<=right;x+=2)for(let z=top;z<=bottom;z+=2){
    const b=point(x,z);
    if(sea.blocked(b)){
      assert(deck && sea.blocked(b)==='shore' &&
        (Math.hypot(b.x-deck.x,b.z-deck.center[1])<deck.radius+5.5 ||
         sea.overlaps(b,[deck.x,deck.z+13,5,16])),'blocked water '+[x,z]);
    }
    margin=Math.min(margin,sea.edge(b).gap);
    samples++;
  }
}
assert(margin>0);
assert(!sea.blocked(point(0,14.6)));
assert.equal(!!sea.blocked(point(-6.8,22.4)),!!deck);
console.log('PASS five Reef zones at 2m spacing, samples',samples,'min boundary clearance',margin);

// The same memory-only profile backs the charter, license and quest receipts.
Object.assign(p.profile,{username:'guest_fixture',stars:12,quest:{name:null,step:0,completed:{}},
  classes:{},homes:[{id:'cedar-1',furniture:['chair']}],inventory:['rod','shell']});
const store={state:{profiles:{guest_fixture:p.profile}},writes:0,writeState(){this.writes++}};
const quests=createPreviewNeighborQuests({store,questDefinitions,businessDefinitions,workReward});
const quest=i=>{
  const s=questDefinitions.librarian[Math.max(0,i-1)];
  return quests.apply({profile:p.profile,zone:'town',grounded:true,x:s.x,z:s.z,y:0,updated:5000+i},
    {type:'progress',action:'neighborQuest',operation:i?'step':'start',route:'librarian',
      revision:i,requestId:'library_job_'+i},5000+i);
};
for(let i=0;i<3;i++)assert(!quest(i).error);
const before=structuredClone(p.profile);
for(const person of [p,r])cmd(person,'transfer');
cmd(p,'board');
const b=p.boat;
cmd(p,'invite');cmd(r,'ride',{boat:b.id});
assert.equal(r.boat,b);
Object.assign(b.sim.boat,{x:d.x,z:d.z-15,yaw:0,speed:0});
step(2);
cmd(p,'dock');cmd(p,'ready',{port:d.id});cmd(r,'ready',{port:'snow'});
step(75);
assert(b.pending===d.id && !b.sim.assist);
assert([p,r].every(q=>q.port==='home'));
cmd(p,'cancel');assert(!b.pending && !w.berths.size);
cmd(p,'dock');
for(const q of [p,r])cmd(q,'ready',{port:d.id});
step(40);
const paused=b.sim.boat.z;
step(100);
assert(b.sim.boat.z>paused && b.sim.boat.z<d.z);
const held=b.sim.boat.z;
step(12);
assert.equal(held,b.sim.boat.z);
w.leave(r);
assert(!b.pending && !w.berths.size);
assert.equal(w.join(r.key),r);
assert.equal(r.boat,b);
cmd(p,'dock');
for(let i=0;i<10 && p.boat;i++){
  for(const q of [p,r])cmd(q,'ready',{port:d.id});
  step(50);
}
assert([p,r].every(q=>q.port===d.id&&!q.boat&&w.atPier(q)));
assert(!w.boats.size && !w.berths.size);
console.log('PASS delayed rider, cancellation, stale readiness, interrupted docking, reconnect, shared landing');
cmd(p,'fly');cmd(r,'guideRide');
assert(!w.air.pilot && !w.view(p).air.gate);
cmd(p,'garage',{value:{...p.profile.activitySaves.snowbell,gas:true}});
assert.deepEqual(before,p.profile);
step(30);cmd(p,'walk',{x:.6,z:9.9,yaw:0});
step(30);cmd(p,'walk',{x:.6,z:13,yaw:0});
cmd(p,'board');assert(!p.boat);
cmd(r,'home');
assert.equal(r.port,'home');
w.leave(p);
assert.equal(w.join(p.key),p);
assert(w.atPier(p));
cmd(p,'board');
assert(p.boat);
cmd(p,'tow');
assert(p.port===d.id&&!p.boat);
console.log('PASS no plane or garage on dock-only island, pier proximity, independent rescue and tow');
w.leave(p);
w.retire(d.id);
assert.equal(w.join(p.key),p);
assert(p.port==='home' && !w.boats.size && !w.berths.size && !w.view(p).stops?.includes(d.id));
assert.deepEqual(p.profile,before);
assert.equal(quest(3).earned,3);
w.leave(p);assert.equal(w.join(p.key),p);
const replay=quest(3);
assert(replay.replay && !replay.earned && store.writes===4 && p.profile.stars===15);
for(const k of ['inventory','homes','airMail','pets','activitySaves'])assert.deepEqual(p.profile[k],before[k]);
console.log('PASS retired while offline, inventory/home/garage/pet/license intact, one 3-star payout after reconnect');
cmd(p,'board');assert(p.boat);
cmd(p,'tow');assert(!p.boat);
const old=new Crossing(base);
assert.equal(old.view(old.join()).port,'home');
console.log('PASS charter after rollback and optional route off');
