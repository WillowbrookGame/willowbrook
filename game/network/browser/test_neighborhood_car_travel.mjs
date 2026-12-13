import assert from 'node:assert/strict';
import {mkdir,mkdtemp,readFile,rm,rmdir} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';
import {createVehicleWorld,neighborhoodDriveway,neighborhoodVehicleGround} from './vehicle_world_preview.mjs';

const runtime=await selectRuntime(process.argv[2]);
const {makeStore}=await runtime.load('world-store.mjs');
const {WebSocket}=runtime.webSockets();
const dir=await mkdtemp(join(tmpdir(),'willowbrook-car-neighborhood-'));
const file=join(dir,'preview-accounts-v1.json');
const users=Array.from({length:17},(_,i)=>({username:'qa_car_route_'+i,password:'disposable car route fixture '+i}));
const options={source:process.argv[2],port:0,accountsDir:dir,enableHomeVisits:true,enableNeighborhoods:true,maxConnections:24};
let server;
let sockets=[];
async function stop(){
 for(const ws of sockets)ws.terminate();
 sockets=[];
 if(server)await server.close();
 server=null;
}
async function connect(user){
 const host='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+host+'/play',{origin:'http://'+host});
 sockets.push(ws);
 const messages=[];
 ws.on('message',data=>messages.push(JSON.parse(data)));
 await new Promise((ok,fail)=>{ws.once('open',ok);ws.once('error',fail);});
 const send=m=>ws.send(JSON.stringify(m));
 const mark=()=>messages.length;
 async function get(pred,index=0){
  const end=Date.now()+5000;
  while(Date.now()<end){
   const found=messages.slice(index).find(pred);
   if(found)return found;
   await wait(20);
  }
  throw Error('Missing packet after '+index+': '+JSON.stringify(messages.slice(-2)));
 }
 send({type:'login',...user});
 const welcome=await get(m=>m.type==='welcome');
 async function move(zone,x,z,housingBlock){
  const start=mark();
  send({type:'move',zone,x,z,y:0,yaw:0,grounded:true,moving:false,...(housingBlock==null?{}:{housingBlock})});
  return get(m=>m.type==='world'&&m.zone===zone&&(housingBlock==null||m.housingBlock===housingBlock),start);
 }
 async function action(operation,fields={}){
  const start=mark();
  send({type:'vehicleAction',operation,...fields});
  return get(m=>m.type==='vehicleEvent',start);
 }
 return {welcome,send,mark,get,move,action};
}
try{
 server=await startLocalServer({...options,seedAccounts:users});
 await stop();
 const store=makeStore(file,{enableNeighborhoods:true});
 const bank={interiorBusiness:'bank',x:-54,z:-48};
 for(let i=0;i<=14;i++){
  const p=store.state.profiles[users[i].username];
  p.hasJob=true;
  assert.equal(store.bank(p,i<6?{action:'apply',home:i}:{action:'claimNeighborhood'},bank),null);
 }
 const seeded=store.state.profiles[users[14].username];
 assert.equal(store.state.homes.find(h=>h.owner===seeded.id).address.block,1);
 const townCar={x:16,z:12,yaw:Math.PI/2};
 seeded.ownedCar={tier:0,...townCar};
 seeded.previewVehicleParkingV1={x:-75.8,z:-12,yaw:Math.PI/2,legacy:townCar};
 store.save();
 server=await startLocalServer(options);
 const driver=await connect(users[14]), passenger=await connect(users[15]), observer=await connect(users[16]);
 const car='a'+driver.welcome.id;
 await Promise.all([driver.move('town',-75.8,-10),passenger.move('town',-75.8,-14),observer.move('neighborhood',38,0,0)]);
 assert.equal((await driver.action('enter',{car,seat:'driver'})).ok,true);
 assert.equal((await passenger.action('enter',{car,seat:'passenger'})).ok,true);
 assert.equal((await passenger.action('travel')).ok,false);
 assert.equal((await driver.action('travel',{housingBlock:2})).ok,false);
 const passengerMark=passenger.mark();
 const going=await driver.action('travel',{housingBlock:1});
 assert.equal(going.ok,true,going.text);
 assert.equal(going.travel.housingBlock,1);
 assert.deepEqual((await passenger.get(m=>m.type==='vehicleEvent'&&m.travel,passengerMark)).travel,going.travel);
 const world=peer=>peer.get(m=>m.type==='world'&&m.zone==='neighborhood'&&m.housingBlock===1&&m.vehicles?.self?.car===car);
 const [d,p]=await Promise.all([world(driver),world(passenger)]);
 assert.equal(d.vehicles.self.seat,'driver');
 assert.equal(p.vehicles.self.seat,'passenger');
 assert.equal(d.players[0].vehicleSeat.seat,'passenger');
 assert.equal(p.players[0].vehicleSeat.seat,'driver');
 const elsewhere=await observer.move('neighborhood',38,0,0);
 assert.equal(elsewhere.vehicles.rows.some(row=>row.id===car),false);
 assert.equal((await observer.action('enter',{car,seat:'passenger'})).ok,false);

 // The driver backs a short way to the marked exit, then stops.
 const start=driver.mark();
 for(let i=0;i<11;i++){driver.send({type:'vehicleInput',throttle:-1,steer:0});await wait(65);}
 await driver.get(m=>m.type==='world'&&m.vehicles?.rows.some(row=>row.id===car&&row.x>=37.6&&row.speed===0),start);
 const returning=passenger.mark();
 const back=await driver.action('travel');
 assert.equal(back.ok,true,back.text);
 assert.equal(back.travel.zone,'town');
 assert.deepEqual((await passenger.get(m=>m.type==='vehicleEvent'&&m.travel,returning)).travel,back.travel);
 for(const [peer,seat] of [[driver,'driver'],[passenger,'passenger']]){
  const snap=await peer.get(m=>m.type==='world'&&m.zone==='town'&&m.vehicles?.self?.car===car&&m.vehicles.self.seat===seat);
  assert.equal(snap.vehicles.self.seat,seat);
 }
 assert.equal((await passenger.action('exit')).ok,true);
 assert.equal((await driver.action('exit')).ok,true);
 // Can turn completely around the park; no access through the island or old stubs.
 for(let i=0;i<72;i++){
  const a=i*Math.PI/36;
  assert.equal(neighborhoodVehicleGround(-34+5.9*Math.cos(a),5.9*Math.sin(a)),true);
 }
 assert.equal(neighborhoodVehicleGround(-34,0),false);
 assert.equal(neighborhoodVehicleGround(36,7),false);
 for(let i=0;i<8;i++){
  const pad=neighborhoodDriveway(i,1);
  for(let z=3;z<=10.6;z+=.1)assert.equal(neighborhoodVehicleGround(pad.x,Math.sign(pad.z)*z),true);
 }
 // Run the same server vehicle simulation through a complete turn.
 const demo={id:1,username:'loop_driver',ownedCar:{tier:0,x:16,z:12,yaw:Math.PI/2}};
 demo.previewVehicleParkingV1={x:-34,z:5.9,yaw:Math.PI/2,zone:'neighborhood',housingBlock:0,legacy:{x:16,z:12,yaw:Math.PI/2}};
 const demoPeer={profile:demo,zone:'neighborhood',housingBlock:0,x:-34,z:5.9,y:0,grounded:true,updated:0};
 const loop=createVehicleWorld({state:{homes:[],profiles:{loop_driver:demo}},save(){}},()=>[demoPeer],()=>false,()=>true,true);
 loop.sync(demoPeer);
 assert.ok(!loop.call(demoPeer,{operation:'enter',car:'a1',seat:'driver'},0).error);
 const body=loop.get(demoPeer);
 body.speed=3;
 let traveled=0;
 for(let i=1;i<=252;i++){
  const k=(body.speed-2)/8;
  const steerRate=1.8+(.85-1.8)*k*k*(3-2*k);
  loop.input(demoPeer,{throttle:.001,steer:body.speed/5.9/steerRate},i*50);
  const {x,z}=body;
  loop.tick(i*50,.05);
  traveled+=Math.hypot(body.x-x,body.z-z);
  assert.ok(body.speed>2.9);
 }
 assert.ok(traveled>Math.PI*11.8&&Math.hypot(body.x+34,body.z-5.9)<2);
 const pad=neighborhoodDriveway(0,1);
 await observer.move('neighborhood',pad.x,pad.z,0);
 assert.equal((await observer.action('recall',{destination:'home'})).ok,false);
 await driver.move('neighborhood',pad.x,pad.z+2.3,1);
 assert.equal((await driver.action('recall',{destination:'home'})).ok,true);
 assert.equal((await driver.action('enter',{car,seat:'driver'})).ok,true);
 await driver.get(m=>m.type==='world'&&m.zone==='neighborhood'&&m.vehicles?.parkHome===true);
 // Move off the exact pad so a failed park cannot silently teleport the car.
 const pullingOut=driver.mark();
 for(let i=0;i<6;i++){driver.send({type:'vehicleInput',throttle:-1,steer:0});await wait(65);}
 const stoppedNearHome=await driver.get(m=>m.type==='world'&&m.vehicles?.rows.some(row=>
  row.id===car&&row.speed===0&&row.z>pad.z+.5&&row.z<pad.z+5),pullingOut);
 // Save the off-pad position on a normal exit, then get back in. The
 // failed write must not be confused with an already durable pad position.
 const offPad=stoppedNearHome.vehicles.rows.find(row=>row.id===car);
 assert.equal((await driver.action('exit')).ok,true);
 const reentering=driver.mark();
 assert.equal((await driver.action('enter',{car,seat:'driver'})).ok,true);
 const before=(await driver.get(m=>m.type==='world'&&m.vehicles?.self?.car===car,reentering)).vehicles.rows.find(row=>row.id===car);
 assert.equal(before.z,offPad.z);
 const saved=await readFile(file,'utf8');
 const failingWrite=file+'.tmp';
 await mkdir(failingWrite);
 try{
  const failed=await driver.action('park');
  assert.equal(failed.ok,false,failed.text);
  assert.match(failed.text,/could not save.*parking/i);
  assert.equal(failed.exit,undefined);
  const after=await driver.get(m=>m.type==='world',driver.mark());
  assert.deepEqual(after.vehicles.self,{car,seat:'driver'});
  assert.deepEqual(after.vehicles.rows.find(row=>row.id===car),before);
  assert.equal(after.vehicles.parkHome,true);
  assert.equal(await readFile(file,'utf8'),saved);
 }finally{await rmdir(failingWrite);}
 const parked=await driver.action('park');
 assert.equal(parked.ok,true,parked.text);
 assert.equal(parked.text,'Parked at your home.');
 assert.ok(parked.exit);
 await stop();
 server=await startLocalServer(options);
 const rejoined=await connect(users[14]);
 const afterRestart=await rejoined.move('neighborhood',pad.x,pad.z+2.3,1);
 const stowed=afterRestart.vehicles.rows.find(row=>row.id===car);
 assert.ok(stowed);
 assert.ok(Math.abs(stowed.x-pad.x)<.01&&Math.abs(stowed.z-pad.z)<.01);
 assert.equal(stowed.driver,null);
 console.log('PASS turnaround ring, eight connected driveways, owner-only recall, failed home parking retains driver and pose, and retry persists across restart');
 console.log('PASS Town to owner block and back in the same car/seats, passenger cannot trigger, other block cannot see or enter, and both can dismount');
}finally{await stop();await rm(dir,{recursive:true,force:true,maxRetries:4});}
