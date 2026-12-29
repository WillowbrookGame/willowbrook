import assert from 'node:assert/strict';
import {loadSea} from './helm_world.mjs';
import {Fleet} from './voyage_fleet.mjs';

const sea=loadSea(process.argv[2]);
const f=new Fleet(sea);
const a=f.join(), r=f.join(), other=f.join(), kid=f.join();
const people=[a,r,other,kid];
const initial=people.map(p=>structuredClone(p.profile));
function send(p,op,data={}) { f.command(p,{op,boat:p.boat?.id,...data}); }
function pair(p,q) {
  send(p,'board');
  assert.equal(p.boat.captain,p);
  send(q,'ride',{boat:p.boat.id});
  assert.equal(q.boat,null);
  send(p,'invite');
  send(q,'ride',{boat:p.boat.id});
  assert.equal(q.boat,p.boat);
}
function step(n,ready=[]) {
  for (let i=0;i<n;i++) {
    if (i%20===0) for (const p of ready) send(p,'ready',{port:p.boat?.pending});
    f.advance();
    const seats=[...f.boats].flatMap(b=>[b.captain,b.rider]).filter(Boolean);
    assert.equal(new Set(seats).size,seats.length);
    for (const p of people) assert.equal(seats.includes(p),!!p.boat);
  }
}
function restore(p) {
  assert.equal(f.join(p.key),p);
  assert.equal(f.join(p.key),null);
  const rows=f.view(p).riders;
  assert.equal(new Set(rows.map(row=>row.id)).size,rows.length);
  assert.equal(rows.filter(row=>row.id===p.id).length,1);
}
function leavePier(p) {
  for (let i=0;i<60;i++) {
    send(p,'input',{throttle:-1,steer:0,brake:false});
    step(6);
  }
  assert.ok(!p.boat.launch);
}
function approach(p) {
  const b=p.boat;
  Object.assign(b.sim.boat,b.sim.world(-35,-160),{speed:0,yaw:b.sim.yaw});
}
pair(a,r);
const one=a.boat;
send(other,'board');
send(r,'input',{throttle:-1,steer:1,brake:false});
send(r,'swap');
step(6);
assert.equal(one.sim.boat.speed,0);
assert.equal(other.boat,null);
assert.equal(one.captain,a);
leavePier(a);
pair(other,kid);
leavePier(other);
assert.equal(f.boats.size,2);
assert.notEqual(a.boat.id,other.boat.id);
send(a,'swap');
assert.equal(one.captain,r);
send(r,'input',{throttle:-1,steer:0,brake:false});
step(10);
f.leave(r);
assert.equal(one.sim.boat.speed,0);
assert.ok(f.view(a).adrift);
send(a,'take');
restore(r);
assert.equal(r.boat,null);
assert.equal(one.captain,a);
assert.equal(r.port,'home');
send(r,'tow',{boat:one.id});
assert.equal(a.boat,one);
console.log('PASS two free charters, berth exclusion, captain takeover, displaced captain safely home');
f.leave(kid);
step(20);
restore(kid);
assert.equal(kid.boat,other.boat);
f.leave(other);
assert.ok(f.view(kid).adrift);
send(kid,'tow');
assert.equal(kid.boat,null);
step(905);
restore(other);
assert.equal(other.boat,null);
assert.equal(f.boats.size,1);
send(a,'tow');
pair(a,r);
leavePier(a);
pair(other,kid);
leavePier(other);
console.log('PASS rider reconnect, independent tow, abandoned boat reclaimed after grace');
approach(a);
approach(other);
send(a,'dock');
send(other,'dock');
assert.ok(!other.boat.pending);
step(100,[a]);
assert.equal(a.boat.sim.assist,null);
assert.equal(r.port,'home');
step(100,[a,r]);
assert.equal(a.boat.sim.assist,'snow');
step(120,[a]);
const stopped={...a.boat.sim.boat};
step(50,[a]);
assert.deepEqual(a.boat.sim.boat,stopped);
step(400,[a,r]);
assert.equal(r.port,'snow');
assert.equal(a.port,'snow');
assert.equal(a.visits,1);
assert.equal(a.boat,null);
send(other,'dock');
step(450,[other,kid]);
assert.equal(kid.port,'snow');
console.log('PASS second docking request, delayed ground, expired readiness, atomic arrival');
f.leave(a);
restore(a);
assert.equal(a.port,'snow');
send(r,'board');
leavePier(r);
send(a,'home');
send(a,'home');
assert.equal(a.port,'home');
assert.equal(a.visits,2);
f.leave(a);
restore(a);
send(r,'tow');
assert.equal(r.port,'snow');
send(other,'walk',{x:1,y:0,z:1,yaw:1});
assert.equal(other.foot.z,-145);
for(let i=1;i<=10;i++){
  step(5);
  send(other,'walk',{x:-39.4,y:-4.04,z:-145+.64*i,yaw:0});
}
send(other,'board');
assert.equal(other.boat,null);
send(other,'home');
send(kid,'home');
send(r,'home');
for (const [i,p] of people.entries()) {
  assert.deepEqual(p.profile,initial[i]);
  assert.equal(p.writes,0);
}
console.log('PASS proximity, server ports at both ends, independent rescue, no profile writes or rewards');
pair(a,r);
step(1505);
assert.equal(f.boats.size,0);
assert.equal(f.berths.size,0);
pair(a,r);
leavePier(a);
f.leave(a);
f.leave(r);
step(905);
assert.equal(f.boats.size,0);
restore(a);
restore(r);
pair(a,r);
leavePier(a);
approach(a);
send(a,'dock');
send(a,'cancel');
assert.equal(f.berths.size,0);
send(a,'dock');
step(440,[a,r]);
const update={...initial[0].activitySaves.snowbell,gas:true};
send(a,'garage',{value:update});
f.leave(a);
restore(a);
send(a,'garage',{value:update});
assert.equal(a.writes,1);
assert.equal(r.writes,0);
assert.deepEqual(r.profile,initial[1]);
console.log('PASS berth lease, simultaneous disconnect, cancellation, idempotent garage save after reconnect');
pair(a,r);
leavePier(a);
Object.assign(a.boat.sim.boat,{x:-48,z:166,yaw:Math.PI,speed:0});
send(a,'dock');
step(450,[a,r]);
assert.equal(a.port,'home');
assert.equal(r.port,'home');
assert.equal(a.writes,1);
assert.equal(r.writes,0);
assert.equal(f.berths.size,0);
assert.equal(f.boats.size,0);
console.log('PASS shared Willowbrook docking, seats and charter released, garage unchanged');
