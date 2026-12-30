// Pure chart and visibility checks. No sessions or account data.
import assert from 'node:assert/strict';
import {nearestCharter,nearestSwimmer} from './connected_host.mjs';
import {loadSea} from './helm_world.mjs';

const sea=loadSea(process.argv[2],true);
const [cx,cz]=sea.ports.get('reef').center;
const diver={zone:'reef',x:-13.22787,y:-5,z:14.73956};
const crew=(id,x,z,yaw)=>({id,captain:{online:true},sim:{boat:{x,z,yaw,speed:14}}});
const west=crew(3,cx-37,cz+18,Math.PI/2);
const east=crew(4,cx+8,cz+18,-Math.PI/2);
const one=p=>nearestCharter(sea,[west,east],p);
assert.equal(one({...diver,zone:'private'}),null);
assert.equal(one({...diver,y:-23}),null);
assert.equal(nearestCharter(sea,[west],diver),null);
assert.equal(one(diver).id,east.id);
west.sim.boat.x=cx;
for(const yaw of [Math.PI/2,-Math.PI/2]){
  west.sim.boat.yaw=yaw;
  const seen=one(diver);
  assert.deepEqual(Object.keys(seen).sort(),['id','x','yaw','z']);
  assert.equal(seen.id,west.id);
  assert(Math.hypot(seen.x-diver.x,seen.z-diver.z)<.01);
  // Transform the Reef forward vector back to Town, independent of yaw wrap.
  const angle=sea.chart.reef[2]*Math.PI/180;
  const x=Math.sin(seen.yaw)*Math.cos(angle)-Math.cos(seen.yaw)*Math.sin(angle);
  assert(Math.abs(x-Math.sign(yaw))<.001);
}
Object.assign(west.captain,{avatar:'female-b',suit:'11001',profile:{private:true}});
west.rider={avatar:'male-a',online:true};
const seats=()=>nearestCharter(sea,[west],diver,true)?.seats;
assert.deepEqual(seats(),[{seat:1,character:'female-b',suit:'11001'},{seat:2,character:'male-a'}]);
assert.equal(nearestCharter(sea,[west],{...diver,y:-12},true).seats,undefined);
west.sim.boat.x+=24;
assert.equal(seats(),undefined);
west.sim.boat.x-=24;
west.rider.online=false;
assert.equal(seats().length,1);
assert.equal(nearestCharter(sea,[east,west],diver,true,west.id).id,east.id);
assert.equal(nearestCharter(sea,[west],diver,true,west.id),null);
west.captain.online=false;
assert.equal(one(diver).id,east.id);
west.rider={online:true};
assert.equal(one(diver).id,west.id);
west.rider.online=false;
east.captain.online=false;
assert.equal(one(diver),null);
console.log('PASS two headings, chart, nearest boat, depth, range, zone, passenger, disconnect and field allowlist');

// Keep the surface representation independent of the rider roster and
// snapshot only a fresh, admitted dive. Test with the real charter chart.
const now=5000;
const observer={x:cx,z:cz+18};
const swimmer={...diver,updated:now,yaw:Math.PI/2+sea.chart.reef[2]*Math.PI/180,moving:true};
const trip={id:6,online:true,diving:true,avatar:"female-b",suit:"11001"};
const view=(pose={},session={},at=observer)=>nearestSwimmer(sea,[[{...swimmer,...pose},{...trip,...session}]],at,now);
const visible=view();
assert.deepEqual(Object.keys(visible).sort(),['depth','id','moving','x','yaw','z']);
assert.equal(visible.id,trip.id);
assert.equal(visible.depth,5);
assert(Math.hypot(visible.x-cx,visible.z-cz-18)<.01);
assert(Math.abs(visible.yaw-Math.PI/2)<.001);
assert.equal(view({zone:'private'}),null);
assert.equal(view({updated:now-651}),null);
assert.equal(view({},{online:false}),null);
assert.equal(view({},{diving:false}),null);
assert.equal(view({}, {}, {x:cx+30,z:cz+18}),null);
assert.equal(view({y:-8}),null);
assert.equal(view({y:-.35}).depth,.35);
assert.equal(nearestSwimmer(sea,[[{...swimmer,x:swimmer.x+3},{...trip,id:8}],[swimmer,trip]],observer,now).id,trip.id);
const [ox,oz,degrees]=sea.chart.reef;
const angle=degrees*Math.PI/180;
const town=(x,z)=>({x:ox+Math.cos(angle)*x-Math.sin(angle)*z,z:oz+Math.sin(angle)*x+Math.cos(angle)*z});
const cavern=town(-31,-120);
assert.equal(view({x:-31,z:-120,y:-11.5},{},cavern),null);
assert.equal(view({x:-31,z:-120,y:-2},{},cavern).id,trip.id);
console.log('PASS swimmer placement, heading, selection, range, stale pose, deck, depth, cavern, disconnect and fields');

const rig=nearestSwimmer(sea,[[swimmer,trip]],observer,now,true);
assert.deepEqual(rig,{...visible,character:'female-b',diveLook:'11001'});
assert.equal(nearestSwimmer(sea,[[swimmer,{...trip,diving:false}]],observer,now,true),null);
console.log('PASS animated view adds only the public character and equipped dive look');
