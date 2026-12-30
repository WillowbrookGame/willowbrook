// node ocean_entry_checks.mjs <staged Web project>
// Synchronous local fixtures use the real crossing, messages and fleet.
import assert from 'node:assert/strict';
import {islandTravel} from './connected_host.mjs';
import {Crossing} from './voyage_cross.mjs';
import {exitSide,swimWater,reefPoint} from './ocean_entry.mjs';
let world,credit=0;
const join=Crossing.prototype.join;
Crossing.prototype.join=function(...args){world=this;return join.apply(this,args);};
const profiles={}, sent=[];
const adapter=islandTravel(process.argv[2],{oceanEntry:true,movingJumps:true})({
  accounts:{state:{profiles},save(){}},pets:{companion:()=>null},character:()=>'female-b',
  admitted:()=>true,send:(_,m)=>sent.push(m),fishing:{close(){}},rally:{leave(){}},
  progress:()=>({}),logDive:()=>credit++
});
const cmd=(p,op,fields={})=>adapter.handle(p,{op,...fields});
function player(id,intro){
  const profile=profiles[id]={id,username:id,islandPort:'reef',diveIntroduction:intro,diveStyle:{dives:8,look:'11001'}};
  const p={profile,zone:'town'};
  cmd(p,'resume');
  return [p,[...world.players.values()].at(-1)];
}
try{
  const [a,p]=player('one',true), [b,r]=player('two',false),d=world.sea.ports.get('reef');
  const foot={...p.foot};
  const atLocker={x:d.deck.locker[0],z:d.deck.locker[1]};
  r.foot=atLocker;
  cmd(b,'wear',{look:'11001'});
  assert.equal(sent.at(-1).ok,false);
  p.foot=atLocker;
  cmd(a,'wear',{look:'11001'});
  assert.equal(sent.at(-1).ok,true);
  p.foot=r.foot=foot;
  cmd(a,'board');
  const boat=p.boat, id=boat.id;
  cmd(a,'invite',{boat:id});
  cmd(b,'ride',{boat:id});
  assert.equal(r.boat?.id,id);
  cmd(a,'jump',{side:-1,boat:id});
  assert.equal(sent.at(-1).status,'blocked');
  world.release(boat);
  const pose=boat.sim.boat;
  Object.assign(pose,{x:d.x,z:d.z+39,yaw:Math.PI/2,speed:8});
  boat.sim.input={throttle:1,steer:1,tick:boat.sim.tick,brake:false};
  world.advance();
  assert.notEqual(pose.yaw,Math.PI/2);
  assert.equal(exitSide(world,p,false),null);
  const side=exitSide(world,r,true).side;
  cmd(b,'jump',{boat:id,side:-side});
  assert.equal(sent.at(-1).status,'blocked');
  cmd(b,'jump',{boat:id,side,x:9000,z:9000});
  assert.ok(r.rest?.kind==='swim' && swimWater(r.rest.x,r.rest.z));
  assert.ok(boat.captain===p && pose.speed>7);
  cmd(b,'reboard');
  assert.equal(r.boat,null);
  world.stop(boat);
  cmd(b,'reboard');
  assert.equal(r.boat?.id,id);
  console.log('PASS locker gate, berth, turning passenger, untrusted pose, stopped pickup');
  pose.speed=6;
  const jump=()=>cmd(a,'jump',{boat:id,side:exitSide(world,p,true).side});
  jump();
  assert.ok(adapter.diving(a)&&p.suit&&a.profile.platformGear);
  assert.ok(!boat.captain && !pose.speed && boat.rider===r);
  cmd(b,'take',{boat:id});
  assert.equal(boat.captain?.id,r.id);
  Object.assign(a,{zone:'reef',updated:Date.now(),x:0,y:-.5,z:0});
  assert.equal(adapter.surface(a,{reboard:true,op:'surface'}),false);
  Object.assign(a,reefPoint(world.sea,pose.x-d.x,pose.z-d.z));
  assert.equal(adapter.surface(a,{reboard:true,op:'surface'}),true);
  assert.ok(boat.rider===p && boat.captain===r && credit===1);
  console.log('PASS moving captain, helm takeover, reject distant pickup, rejoin as rider');
  cmd(a,'jump',{boat:id,side:exitSide(world,p,true).side,float:true});
  assert.ok(p.rest && !adapter.diving(a));
  cmd(a,'reboard');
  assert.ok(p.boat && credit===1);
  cmd(a,'jump',{boat:id,side:exitSide(world,p,true).side,float:true});
  cmd(a,'submerge');
  assert.ok(adapter.diving(a)&&!p.rest);
  adapter.leave(a);
  assert.ok(!p.anchor&&a.profile.islandPort==='reef'&&a.profile.platformGear);
  cmd(a,'resume');
  assert.ok(!p.rest&&!p.diving&&p.suit);
  console.log('PASS unavailable Reef, late Reef, dry reconnect with saved gear');
  cmd(b,'jump',{boat:id,side:exitSide(world,r,true).side});
  assert.ok(r.rest.z>34.3 || Math.abs(r.rest.x)>3.3);
  cmd(b,'stand');
  assert.ok(r.rest);
  const start={...r.rest};
  world.tick+=20;
  cmd(b,'paddle',{x:start.x+1,z:start.z,yaw:0});
  assert.equal(r.rest.x,start.x+1);
  adapter.leave(b);
  assert.ok(r.returnSeat && world.boats.size===1);
  cmd(b,'resume');
  assert.ok(r.boat===boat);
  cmd(b,'tow',{boat:id});
  assert.equal(world.boats.size,0);
  p.foot={x:1.9,z:7.5};
  cmd(a,'slip',{side:-1});
  assert.equal(sent.at(-1).status,'blocked');
  cmd(a,'slip',{side:1});
  assert.ok(adapter.diving(a));
  Object.assign(a,{x:-6.8,z:22.4,y:-.6,zone:'reef'});
  assert.ok(adapter.surface(a,{op:'surface'}));
  p.foot=atLocker;
  cmd(a,'change');
  assert.ok(!p.suit&&!a.profile.platformGear);
  console.log('PASS beyond former ropes, no remote ladder, anchor cleanup, pier to ladder, change');
}finally{
  adapter.close();
  Crossing.prototype.join=join;
}
