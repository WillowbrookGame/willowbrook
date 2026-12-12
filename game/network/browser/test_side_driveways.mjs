
import assert from 'node:assert/strict';
import {mkdtemp} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {createVehicleWorld,drivewayPlot,driveways,validVehicleGround} from './vehicle_world_preview.mjs';

const load=path=>import(pathToFileURL(resolve(process.argv[2],path)).href);
const [{makeStore},{validCarSpot}]=await Promise.all([load('world-store.mjs'),load('public/car-economy.js')]);
const folder=await mkdtemp(join(tmpdir(),'willowbrook-side-driveway-preview-'));
const accountFile=join(folder,'preview-accounts-v1.json');
const open=()=>Object.assign(makeStore(accountFile),{accountFile});
const makePeer=profile=>({profile,x:0,z:0,zone:'town',grounded:true,y:0,updated:Date.now()});
let store=open();store.setSettings({registrationEnabled:true});
const seeds=['keeperqa','otherqa'].map(username=>store.auth({type:'register',username,password:'all-fixture-only-do-not-use'}).profile);
const [a,b]=seeds;
store.state.homes[0].owner=a.id;store.state.homes[0].paidOff=true;store.state.homes[0].variant='family';
store.state.homes[1].owner=b.id;store.state.homes[1].paidOff=true;store.state.homes[1].variant='family';
a.stars=90;b.stars=20;
a.ownedCar={x:-40.1,z:-19.6,yaw:-Math.PI/2,tier:2}; // Former pad on this owner's plot.
b.ownedCar={x:40.1,z:4.4,yaw:Math.PI/2,tier:1}; // Former pad belonging to a different plot.
assert.ok(validCarSpot(a.ownedCar)&&validCarSpot(b.ownedCar));
store.save();
let pa=makePeer(a),pb=makePeer(b),team=[pa,pb],service=createVehicleWorld(store,()=>team,()=>false,validCarSpot);
service.sync(pa);service.sync(pb);
const row=(p)=>service.view(p).rows.find(x=>x.id==='a'+p.profile.id);
for(let i=0;i<6;i++){
 const d=driveways[i];
 assert.ok((d.x-d.houseX)*d.side>=8.5);
 for(let z=d.z;z<=d.row+12;z+=.11)assert.ok(validVehicleGround(d.x,z));
 assert.equal(drivewayPlot(d.x,d.z),i);
 assert.ok(validVehicleGround(d.x+2.3,d.z));
 assert.equal(drivewayPlot(d.x+2.6,d.z),-1);
 if(d.side<0)assert.ok(!validVehicleGround(d.side*40.1,d.row+4.4));
 assert.ok(validCarSpot({x:d.x,z:d.row+12,yaw:0}));
}
const slot=driveways[0];
assert.equal(row(pa).x,slot.x);assert.equal(row(pa).z,slot.z);
assert.notEqual(row(pb).x,b.ownedCar.x);
assert.equal(a.ownedCar.tier,2);assert.equal(b.ownedCar.tier,1);
Object.assign(pa,{x:slot.x,z:slot.z+2.1,updated:Date.now()});
const board=service.call(pa,{operation:'enter',car:row(pa).id,seat:'driver'},Date.now());
assert.equal(board.error,undefined);
for(let i=0;i<49;i++){
 const n=Date.now();
 service.input(pa,{throttle:1,steer:0},n);
 service.tick(n,.05);
}
assert.ok(row(pa).z>slot.row+8.4 && validVehicleGround(row(pa).x,row(pa).z),'Actual driver must reach the street from its side pad.');
service.release(pa,true);
Object.assign(pa,{x:slot.x,z:slot.z+1.1,grounded:true,updated:Date.now()});
assert.equal(service.call(pa,{operation:'recall',destination:'home'},Date.now()).error,undefined);
const compat={...a.ownedCar};
assert.equal(compat.tier,2);assert.equal(compat.z,slot.row+12);assert.ok(validCarSpot(compat));
assert.equal(a.previewVehicleParkingV1.z,slot.z);
store=open();pa=makePeer(store.state.profiles.keeperqa);team=[pa];
service=createVehicleWorld(store,()=>team,()=>false,validCarSpot);service.sync(pa);
assert.equal(row(pa).z,slot.z);assert.equal(row(pa).tier,2);assert.equal(pa.profile.stars,90);
// An older version legitimately parks it elsewhere; do not overwrite that newer activity with the side-lane mirror.
Object.assign(pa.profile.ownedCar,{x:24,z:12,yaw:Math.PI/2});
store.save();store=open();pa=makePeer(store.state.profiles.keeperqa);team=[pa];
service=createVehicleWorld(store,()=>team,()=>false,validCarSpot);service.sync(pa);
assert.equal(row(pa).x,24);assert.equal(row(pa).z,12);
console.log('PASS six continuous side lanes, real legacy store won’t sanitize current parking, own retired pad relocates, foreign retired pad clears, drive on/off street, recall and restart, changed legacy parking wins, wallet/tier preserved');
const eastStore=open();
const eastProfile=eastStore.state.profiles.keeperqa;
eastStore.state.homes[0].owner=null;
eastStore.state.homes[3].owner=eastProfile.id;
eastStore.state.homes[3].paidOff=true;
const east=driveways[3];
eastProfile.ownedCar={x:42.35,z:east.row+12,yaw:0,tier:2};
eastProfile.previewVehicleParkingV1={x:42.35,z:east.z,yaw:Math.PI,legacy:{...eastProfile.ownedCar}};
eastStore.save();
const eastReload=open(), eastPeer=makePeer(eastReload.state.profiles.keeperqa);
const eastService=createVehicleWorld(eastReload,()=>[eastPeer],()=>false,validCarSpot);
eastService.sync(eastPeer);
const eastRow=eastService.view(eastPeer).rows.find(x=>x.id==='a'+eastPeer.profile.id);
assert.equal(eastRow.x,59.65,'An old east parking pose follows the driveway to the same lot');
assert.equal(eastRow.z,east.z);
assert.equal(eastRow.tier,2);
assert.equal(eastPeer.profile.stars,90);
assert.equal(drivewayPlot(42.35,east.z),-1);
console.log('PASS east driveway moves off vertical sidewalk; saved car keeps its owner, lot, and tier');

const curbZ=east.row+8.8;
eastPeer.profile.ownedCar={x:42.35,z:east.row+12,yaw:0,tier:2};
eastPeer.profile.previewVehicleParkingV1={x:42.35,z:curbZ,yaw:Math.PI,legacy:{...eastPeer.profile.ownedCar}};
const curbService=createVehicleWorld(eastReload,()=>[eastPeer],()=>false,validCarSpot);
curbService.sync(eastPeer);
const curbRow=curbService.view(eastPeer).rows.find(x=>x.id==='a'+eastPeer.profile.id);
assert.equal(curbRow.x,42.35,'Parking already on the public road does not move');
assert.equal(curbRow.z,curbZ);
console.log('PASS retained street parking at the former east driveway mouth');
