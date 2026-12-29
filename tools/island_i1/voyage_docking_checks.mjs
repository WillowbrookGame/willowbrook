// Check the actual hull swept by assisted arrivals, not just the end pose.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {loadSea} from './helm_world.mjs';
import {Fleet} from './voyage_fleet.mjs';

const stage=process.argv[2], sea=loadSea(stage,true), fleet=new Fleet(sea);
const {hull_min:lo,hull_max:hi}=JSON.parse(readFileSync(join(stage,'survey.json')));
const {finger}=JSON.parse(readFileSync(new URL('./voyage_basin.json',import.meta.url)));
const width=Math.max(-lo[0],hi[0]), length=Math.max(-lo[2],hi[2]);
const sim=fleet.pier;
const captain=sim.join();
sim.command(captain,{op:'board'});
for(const [id,pose] of Object.entries(fleet.ports)){
  const d=sea.ports.get(id);
  const snow=id==='snow';
  const pier=snow?finger:d?[d.x,d.z+9,5,8]:sea.routes.fixed.charter_end;
  const [x,z,w,l]=pier;
  const pos=snow?sim.local(pose):pose;
  assert(!sim.sea.blocked(pose));
  assert(Math.abs(Math.sin(pose.yaw-(snow?sim.yaw:0)))<.001);
  const gap=Math.abs(pos.x-x)-width-w/2;
  const overlap=Math.min(pos.z+length,z+l/2)-Math.max(pos.z-length,z-l/2);
  assert(gap>0 && gap<(id==='home'?1.7:.5) && overlap>=4.99);
  console.log('PASS alongside',id,'hull clearance (m)',gap.toFixed(2),'side overlap (m)',overlap.toFixed(2));
  if(id==='home')continue;
  let count=0;
  for(const dx of [-8,0,8])for(const dz of [-18,-6,0,2.5,8])for(let i=0;i<8;i++){
    const point=snow?sim.world(-35+dx,-152+dz):{x:d.x+dx,z:d.z+dz};
    const start={...point,speed:0,yaw:(snow?sim.yaw:0)+i*Math.PI/4};
    if(sim.sea.blocked(start))continue;
    sim.boat=start;
    assert(sim.ready && sim.dockPort===id);
    sim.command(captain,{op:'dock',safe:id});
    for(let j=0;j<900 && !sim.ashore;j++){
      const old={...sim.boat};
      sim.advance();
      assert(!sim.sea.blocked(sim.boat));
      assert(Math.hypot(old.x-sim.boat.x,old.z-sim.boat.z)<.101);
      assert(Math.abs(Math.sin(old.yaw-sim.boat.yaw))<.027);
      assert(sim.ashore||sim.assist,id+' failed to clear '+[dx,dz,i]);
    }
    assert(sim.ashore);
    assert.deepEqual(sim.boat,pose);
    sim.command(captain,{op:'board'});
    for(let j=0;j<260;j++){
      sim.command(captain,{op:'input',throttle:-1,steer:0,brake:false});
      sim.advance();
      assert(!sim.obstacle);
    }
    assert(Math.hypot(sim.boat.x-pose.x,sim.boat.z-pose.z)>18);
    count++;
  }
  assert(count>=70);
  console.log('PASS',id,count,'clear approaches, berth poses and reverse exits');
}
