import assert from 'node:assert/strict';
import {acrossLane,cedarLots,worldPoint} from './cedar_lane.mjs';
import {createVehicleWorld} from './vehicle_world_preview.mjs';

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
const grove={zone:'neighborhood',housingBlock:0,cedarLane:true,x:36,z:1};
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
Object.assign(body,{zone:'neighborhood',housingBlock:0,x:-39,z:0,yaw:Math.PI/2,speed:0});
for(const p of [driver,passenger])Object.assign(p,{zone:'neighborhood',housingBlock:0,mapleLane:true,mapleReady:true});
drive(1,30);
assert.equal(body.housingBlock,0);
while(homes.length<22)homes.push({id:homes.length});
passenger.mapleReady=false;
Object.assign(body,{x:-40,speed:0});
drive(1,25);
assert.equal(body.housingBlock,0);
passenger.mapleReady=true;
drive(1,30);
assert.equal(body.housingBlock,1);
const maple={...grove,mapleLane:true,housingBlock:1,x:39};
const gate={...grove,mapleLane:true,x:-39};
assert(acrossLane(gate,maple)&&acrossLane(maple,gate));
assert(!acrossLane({...gate,mapleLane:false},maple));
assert(!acrossLane(gate,{...maple,zone:'private'}));
drive(-1,125);
assert.equal(body.housingBlock,0);
assert.equal(driver.vehicleSeat.seat,'driver');
assert.equal(passenger.vehicleSeat.seat,'passenger');
console.log('PASS Maple bend in both directions, passenger readiness, private isolation and seat continuity');
