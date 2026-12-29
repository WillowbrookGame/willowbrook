// Pure chart and visibility checks. No sessions or account data.
import assert from 'node:assert/strict';
import {nearestCharter} from './connected_host.mjs';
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
west.captain.online=false;
assert.equal(one(diver).id,east.id);
west.rider={online:true};
assert.equal(one(diver).id,west.id);
west.rider.online=false;
east.captain.online=false;
assert.equal(one(diver),null);
console.log('PASS two headings, chart, nearest boat, depth, range, zone, passenger, disconnect and field allowlist');
