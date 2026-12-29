import assert from 'node:assert/strict';
import {loadSea} from './helm_world.mjs';
import {Voyage} from './voyage_world.mjs';

const world = new Voyage(loadSea(process.argv[2]));
const captain = world.join(), angler = world.join();
const untouched = structuredClone(captain.profile);
const command = (op,extra={})=>world.command(captain,{op,...extra});
const input = (throttle,steer=0,brake=false)=>{
  command('input',{throttle,steer,brake});
  world.advance();
  assert.ok(!world.sea.blocked(world.boat));
  assert.ok(world.sea.edge(world.boat).gap>=0);
};
for (const [name,points] of Object.entries(world.sea.routes.paths)) {
  for (let i=0;i<points.length;i++) {
    const [x,z]=points[i], [a,b]=points[i+1]||points[i-1];
    assert.equal(world.sea.blocked({x,z,yaw:Math.atan2(a-x,b-z)}),'',name+' '+i);
  }
  console.log('PASS surveyed hull clearance',name,points.length);
}
command('board');
assert.equal(world.captain,captain);
for (const side of [-1,1]) {
  Object.assign(world.boat,world.world(-35+side*8,-160),{yaw:side*Math.PI/2,speed:0});
  command('dock');
  assert.equal(world.assist,null);
  command('dock',{safe:'home'});
  assert.equal(world.assist,null);
  for (let i=0;i<60;i++) input(0,1);
  assert.ok(!world.ashore);
  command('dock',{safe:'snow'});
  for (let i=0;i<480 && !world.ashore;i++) world.advance();
  assert.ok(world.ashore && world.captain===captain);
  assert.equal(captain.port,'snow');
  world.command(angler,{op:'board'});
  world.command(angler,{op:'tow'});
  assert.equal(world.captain,captain);
  const docked=structuredClone(world.boat);
  input(1);
  assert.deepEqual(docked,world.boat);
  command('board');
  for (let i=0;i<180;i++) input(-1);
  assert.ok(world.local(world.boat).z<-155);
  command('tow');
  assert.ok(world.ashore);
  assert.deepEqual(docked,world.boat);
  command('board');
}
console.log('PASS no unsafe landing, both approaches, exclusive helm, tow to last safe port');
assert.deepEqual(captain.profile,untouched);
assert.equal(world.writes,0);
command('tow');
const update={...untouched.activitySaves.snowbell,gas:true,kit:0,badges:0,cups:0,medals:[0,0,0],records:[0,0,0,0]};
command('garage',{value:update});
command('garage',{value:update});
assert.equal(world.writes,1);
assert.deepEqual(captain.profile.activitySaves.snowbell,{...untouched.activitySaves.snowbell,gas:true,kit:0});
assert.deepEqual(captain.profile.pets,untouched.pets);
assert.deepEqual(angler.profile,untouched);
console.log('PASS server garage, settings, best laps, badges, cups, pet and isolation');
world.leave(captain);
assert.equal(world.captain,null);
assert.equal(world.ashore,false);
console.log('PASS helm release');
