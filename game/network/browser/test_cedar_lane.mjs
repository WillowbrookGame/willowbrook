import assert from 'node:assert/strict';
import {acrossLane,cedarLots,nearbyStreets,worldPoint,streetX,addressX,streetZ,addressZ} from './cedar_lane.mjs';
import {atHomeZone} from './housing_addresses.mjs';
import {createVehicleWorld,loopGround,neighborhoodDriveway} from './vehicle_world_preview.mjs';

const profiles={driver:{id:1,username:'driver',ownedCar:{tier:0,x:-72,z:-12,yaw:-Math.PI/2}},
 passenger:{id:2,username:'passenger'}};
const homes=Array.from({length:6},(_,id)=>({id,owner:20+id}));
const lots=cedarLots(homes);
assert.equal(lots.length,8);
assert(lots.every(row=>!row.occupied));
assert.equal(homes.length,6);
homes.push({id:6,owner:1,locked:true,variant:'family',paint:'default',furniture:['private']});
assert.deepEqual(cedarLots(homes)[0],{lot:0,occupied:true,variant:'family',paint:'default',trees:false,fence:false,decor:false});

const [driver,passenger]=Object.values(profiles).map(profile=>({profile,zone:'town',cedarLane:true,x:-72,y:0,z:-12,grounded:true,updated:0}));
const grove={zone:'neighborhood',housingBlock:0,cedarLane:true,x:60,z:1};
assert(acrossLane(driver,grove)&&acrossLane(grove,driver));
assert(!acrossLane({...driver,cedarLane:false},grove));
assert(!acrossLane(driver,{...grove,housingBlock:1}));
assert(!acrossLane(driver,{...grove,zone:'private'}));
assert(!acrossLane(driver,{...grove,x:0}));
const world=createVehicleWorld({state:{homes,profiles},save(){}},()=>[driver,passenger],()=>false,()=>true,true);
world.sync(driver);
for(const [p,seat] of [[driver,'driver'],[passenger,'passenger']]){
 assert(!world.call(p,{operation:'enter',seat,car:'a1'},0).error);
}
const body=world.get(driver);
const x=()=>worldPoint(body,body).x;
let now=0;
function drive(throttle,n){
 for(let step=0;step<n;step++){
  const before=x();
  world.input(driver,{throttle,steer:0},now+=50);
  world.tick(now,.05);
  assert(Math.abs(x()-before)<.51);
  for(const p of [driver,passenger]){
   assert.equal(p.zone,body.zone);
   assert.equal(world.get(p),body);
   assert.equal(world.view(p).rows.find(r=>r.id==='a1').x,x());
  }
 }
}
passenger.cedarLane=false;
drive(1,40);
assert.equal(body.zone,'town');
passenger.cedarLane=true;
drive(1,30);
assert.equal(body.zone,'neighborhood');
assert.equal(body.housingBlock,0);
assert.equal(world.view({...grove,profile:{id:3},cedarLane:false}).rows.find(r=>r.id==='a1').x,body.x);
drive(-1,115);
assert.equal(body.zone,'town');
assert.equal(driver.vehicleSeat.seat,'driver');
assert.equal(passenger.vehicleSeat.seat,'passenger');
console.log('PASS Cedar public lots, private and legacy isolation, driver and passenger both ways without a coordinate jump');

// A new block must exist and both seats must acknowledge its approach.
Object.assign(body,{zone:'neighborhood',housingBlock:0,x:-51,z:0,yaw:Math.PI/2,speed:0});
for(const p of [driver,passenger])Object.assign(p,{zone:'neighborhood',housingBlock:0,mapleLane:true,mapleReady:true});
drive(1,30);
assert.equal(body.housingBlock,0);
Object.assign(body,{x:-46,z:6,speed:0,yaw:0,residential:false});
drive(1,8);
assert(body.z>4);
while(homes.length<22)homes.push({id:homes.length});
drive(1,15);
assert(Math.abs(body.z)<3.6);
passenger.mapleReady=false;
Object.assign(body,{x:-52,z:0,yaw:Math.PI/2,speed:0});
drive(1,25);
assert.equal(body.housingBlock,0);
passenger.mapleReady=true;
drive(1,30);
assert.equal(body.housingBlock,1);
const maple={...grove,mapleLane:true,housingBlock:1,x:63};
const gate={...grove,mapleLane:true,x:-51};
assert(acrossLane(gate,maple)&&acrossLane(maple,gate));
assert(!acrossLane({...gate,mapleLane:false},maple));
assert(!acrossLane(gate,{...maple,zone:'private'}));
drive(-1,125);
assert.equal(body.housingBlock,0);
assert.equal(driver.vehicleSeat.seat,'driver');
assert.equal(passenger.vehicleSeat.seat,'passenger');
// Follow the centre line directly over the former roundabout island.
Object.assign(body,{housingBlock:0,x:-39,z:0,yaw:Math.PI/2,speed:0,residential:false});
drive(1,51);
assert.equal(body.housingBlock,1);
assert(Math.abs(body.z)<1e-6);
console.log('PASS Maple bend in both directions, passenger readiness, private isolation and seat continuity');

// Keep the original lot and vehicle frames even at the deepest part of a bend.
for(const area of [grove,maple]){
 const side=area.housingBlock===0?1:-1;
 assert.equal(streetZ(area,4.8,0),8.5*side);
 for(const x of [-53.2,-46,-27,37,64.8])assert.equal(streetZ(area,x,0),0);
 for(let x=-54;x<66;x+=.5){
  assert(Math.abs(addressX(streetX(x))-x)<1e-8);
  let last=-Infinity;
  for(const z of [-28,-16,-12.42,-11,-10.6,-8.6,-6,-3,0,3,6,8.6,10.6,11,12.42,16,28]){
   const projected=streetZ(area,x,z);
   assert(projected>last);
   assert(Math.abs(addressZ(area,x,projected)-z)<1e-8);
   last=projected;
  }
 }
 for(const direction of [-1,1]){
  const start=direction===1?-25:34;
  Object.assign(body,{housingBlock:area.housingBlock,x:start,z:0,speed:0,yaw:-direction*Math.PI/2});
  for(const p of [driver,passenger])p.housingBlock=body.housingBlock;
  for(let step=0;step<280&&direction*(body.x-start)<58;step++){
   const before=worldPoint(body,body);
   const dx=direction*4.3;
   const want=Math.atan2(-dx,before.z+12-streetZ(area,addressX(streetX(body.x)+dx),0));
   const steer=Math.max(-1,Math.min(1,(body.yaw-want)*3.8));
   world.input(driver,{throttle:Math.max(-1,Math.min(1,(6.8-body.speed)*.7)),steer},now+=50);
   world.tick(now,.05);
   const after=worldPoint(body,body);
   assert(Math.hypot(after.x-before.x,after.z-before.z)<.51);
   assert(Math.abs(body.z)<2);
   for(const p of [driver,passenger]){
    const seat=worldPoint(p,p);
    assert(Math.abs(Math.hypot(seat.x-after.x,seat.z-after.z)-.5)<1e-6);
   }
  }
  assert(direction*(body.x-start)>=58);
 }
}
console.log('PASS winding lanes, unchanged anchors, round trips and steering with both seats in both directions');

// Public ground is independent of address allocation. Keep a fresh store
// at six Town plots, with the same driver and passenger throughout.
homes.splice(6);
for(const p of [driver,passenger])Object.assign(p,{fourStreets:true,readyStreet:3});
for(let i=0;i<3;i++){
 const east={...gate,housingBlock:i,fourStreets:true},west={...maple,housingBlock:i+1,fourStreets:true};
 assert(acrossLane(east,west)&&acrossLane(west,east));
 assert(!acrossLane(east,{...west,housingBlock:i+2}));
 Object.assign(body,{housingBlock:i,x:-52,z:0,yaw:Math.PI/2,speed:0,residential:false});
 for(const p of [driver,passenger])p.housingBlock=i;
 passenger.readyStreet=i;
 drive(1,25);
 assert.equal(body.housingBlock,i);
 passenger.readyStreet=3;
 drive(1,30);
 assert.equal(body.housingBlock,i+1);
 drive(-1,125);
 assert.equal(body.housingBlock,i);
 assert.equal(passenger.vehicleSeat.seat,'passenger');
}
console.log('PASS three public seams, passenger readiness, seat continuity and adjacent visibility');

// Drive past the point where the approach changes to local lot coordinates.
// Reusing a door's coordinates on the through road must never allow entry.
for(let block=0;block<4;block++){
 const area={...maple,fourStreets:true,housingBlock:block},sign=block%2?1:-1;
 const loop={...area,residential:true},street={...area,residential:false};
 const address={zone:'neighborhood',block};
 assert(!atHomeZone(street,address)&&atHomeZone(loop,address)&&atHomeZone(area,address));
 for(let i=0;i<8;i++){
  const pad=neighborhoodDriveway(i,block);
  // The entire flared lip must land on the straight, with at least
  // four more metres of curb before the nearest bend.
  assert(streetX(pad.x)-2.84>=-52+4&&streetX(pad.x)+2.84<=42-4);
  for(let d=12;d<=22.61;d+=.1){
   const z=sign*58+Math.sign(pad.z)*d;
   const local=addressZ(loop,pad.x,z);
   assert(Math.abs(streetZ(loop,pad.x,local)-z)<1e-8);
   assert(loopGround(pad.x,local));
  }
 }
 for(let i=0;i<360;i++){
  const angle=i*Math.PI/180,dx=Math.cos(angle),dz=Math.sin(angle);
  const x=addressX((dx<0?-52:42)+9*dx),z=sign*58+(dz<0?-3:3)+9*dz;
  assert(loopGround(x,addressZ(loop,x,z)));
 }
 assert(!loopGround(0,0));
 Object.assign(body,{housingBlock:block,x:0,z:0,speed:0,yaw:sign===1?Math.PI:0,residential:false});
 for(const p of [driver,passenger])p.housingBlock=block;
 for(const direction of [1,-1]){
  for(let step=0;step<360;step++){
   const before=worldPoint(body,body);
   world.input(driver,{throttle:direction,steer:0},now+=50);
   world.tick(now,.05);
   const after=worldPoint(body,body);
   assert(Math.hypot(after.x-before.x,after.z-before.z)<.51);
   for(const p of [driver,passenger]){
    assert.equal(p.residential,body.residential);
    const seat=worldPoint(p,p);
    assert(Math.abs(Math.hypot(seat.x-after.x,seat.z-after.z)-.5)<1e-6);
   }
   if(direction===1?sign*(after.z+12)>45:sign*(after.z+12)<-7)break;
  }
  assert.equal(body.residential,direction===1);
  assert(direction===1?sign*streetZ(body,body.x,body.z)>45:sign*body.z<2);
 }
}
assert.equal(homes.length,6);
for(const pad of [neighborhoodDriveway(0,1),neighborhoodDriveway(6,3)]){
 assert(!loopGround(pad.x,pad.z,false));
 assert(loopGround(pad.x,pad.z,true));
}
console.log('PASS four residential junctions with both seats, corners, all driveways and address separation');

// Append-only synthetic catalog. No extra profiles or increased player limit.
for(const p of [driver,passenger])Object.assign(p,{growingLane:true,firstStreet:2,readyStreet:12});
for(let block=3;block<12;block++){
 const first=6+(block+1)*8;
 while(homes.length<first)homes.push({id:homes.length,owner:1000+homes.length});
 for(const p of [driver,passenger])p.housingBlock=block;
 Object.assign(body,{housingBlock:block,x:-52,z:0,yaw:Math.PI/2,speed:0,residential:false});
 // A claimed readiness index must never open a street that is not in the save.
 drive(1,24);
 assert.equal(body.housingBlock,block);
 for(let lot=0;lot<8;lot++)homes.push({id:first+lot,owner:lot?null:1000+first,address:{zone:'neighborhood',block:block+1,lot}});
 passenger.readyStreet=block+1;
 const visible=nearbyStreets(homes,driver);
 assert(visible.length<=3);
 assert.deepEqual(visible.at(-1).map(r=>r.occupied),[true,false,false,false,false,false,false,false]);
 Object.assign(body,{x:-46,z:6,speed:0,yaw:0});
 drive(1,20);
 assert(Math.abs(body.z)<3.6);
 Object.assign(body,{x:-52,z:0,yaw:Math.PI/2,speed:0});
 passenger.readyStreet=block;
 drive(1,24);
 assert.equal(body.housingBlock,block);
 passenger.readyStreet=block+1;
 drive(1,24);
 assert.equal(body.housingBlock,block+1);
 const witness={...driver,vehicleSeat:null,housingBlock:block,x:-52,z:0,profile:{id:400}};
 assert(acrossLane(witness,driver));
 assert.equal(world.view(witness).rows.filter(r=>r.id==='a1').length,1);
 passenger.firstStreet=block+1;
 drive(-1,115);
 assert.equal(body.housingBlock,block+1);
 passenger.firstStreet=block;
 drive(-1,24);
 assert.equal(body.housingBlock,block);
 assert.equal(passenger.vehicleSeat.seat,'passenger');
}
const final={...driver,housingBlock:12,residential:true};
assert.equal(nearbyStreets(homes,final).length,2);
assert.equal(worldPoint(final,{x:27,z:12.42}).x,-1725);
assert(!acrossLane({...final,housingBlock:11,growingLane:false},final));
console.log('PASS Brookside to Willow Bend, all 9 new seams, blocked early crossings, old ring escape, seat continuity, observer and reverse readiness');

// Reopen a saved car on Birch's former ring. Then call and park the
// same car at the last address without changing any capacity limits.
const ownedCar={tier:0,x:16,z:12,yaw:0};
const profile={id:700,ownedCar,previewVehicleParkingV1:{legacy:{...ownedCar},zone:'neighborhood',
 housingBlock:3,residential:false,x:-46,z:6,yaw:0}};
const walker={...final,profile,vehicleSeat:null,housingBlock:3,residential:false,x:-46,z:2.5,y:0,grounded:true,updated:now};
const parkingStore={state:{homes,profiles:{owner:profile}},save(){}};
homes[109].owner=profile.id;
const restart=()=>createVehicleWorld(parkingStore,()=>[walker],()=>false,()=>true,true);
const parkingWorld=restart();
parkingWorld.sync(walker);
const restored=parkingWorld.view(walker).rows.find(r=>r.id==='a700');
assert.equal(restored.x,-608);
assert.equal(restored.z,-9.5);
assert.equal(profile.previewVehicleParkingV1.z,6);
const pad=neighborhoodDriveway(7,12);
Object.assign(walker,pad,{residential:true});
assert(!parkingWorld.call(walker,{operation:'recall',destination:'home'},now).error);
assert(!parkingWorld.call(walker,{operation:'enter',seat:'driver',car:'a700'},now).error);
assert(!parkingWorld.call(walker,{operation:'park'},now).error);
assert.equal(profile.previewVehicleParkingV1.housingBlock,12);
assert.equal(profile.previewVehicleParkingV1.residential,true);
const reopened=restart();
reopened.sync(walker);
assert.equal(reopened.view(walker).rows.find(r=>r.id==='a700').x,worldPoint(final,pad).x);
console.log('PASS saved Birch ring parking restore and Willow Bend Lot 8 recall, park and reconnect');
