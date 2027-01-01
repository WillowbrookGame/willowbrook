import assert from 'node:assert/strict';
import {mkdtemp,rm,writeFile,unlink} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const source=process.argv[2],runtime=await selectRuntime(source);
const {makeStore}=await runtime.load('world-store.mjs');
const {WebSocket}=runtime.webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-neighborhood-wire-'));
const users=Array.from({length:39},(_,i)=>({username:'qa_neighborhood_'+i,password:'disposable neighborhood fixture '+i}));
const opts={source,port:0,accountsDir,enableHomeVisits:true};
const field=process.env.WILLOWBROOK_TEST_MAINLAND;
if(field)opts.mainland=(await import('../../../tools/mainland_m3a/land.mjs')).mainland(field);
let server, sockets=[];
async function start(extra={}){server=await startLocalServer({...opts,...extra});}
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
 const mark=()=>messages.length;
 function send(m){ws.send(JSON.stringify(m));}
 async function get(pred,index=0){
  for(let tries=0;tries<180;tries++){
   const found=messages.slice(index).find(pred);if(found)return found;
   await wait(20);
  }
  throw Error('Timed out waiting for server response');
 }
 async function move(zone,{x=0,z=0,housingBlock}={}){
  await wait(45);
  const start=mark();
  send({type:'move',zone,x,y:0,z,yaw:0,grounded:true,...(housingBlock==null?{}:{housingBlock})});
  return get(m=>m.type==='world'&&m.zone===zone&&(housingBlock==null||m.housingBlock===housingBlock),start);
 }
 async function house(operation,fields={}){
  const start=mark();
  send({type:'progress',action:'housing',operation,...fields});
  return get(m=>m.type==='progress'&&m.action==='housing'&&m.operation===operation,start);
 }
 async function progress(action,operation,fields={}){
  const start=mark();
  send({type:'progress',action,operation,...fields});
  return get(m=>m.type==='progress'&&m.action===action&&m.operation===operation,start);
 }
 async function visit(action,fields={}){
  const start=mark();
  send({type:'homeVisit',action,...fields});
  return get(m=>m.type==='homeVisit'&&m.action===action,start);
 }
 send({type:'login',...user});
 return {welcome:await get(m=>m.type==='welcome'),send,get,mark,move,house,visit,progress};
}
const door={x:-27,z:-12.42},mailbox={x:-24.8,z:-8.6};
try{
 await start({seedAccounts:users,maxConnections:users.length});
 await stop();
 const file=join(accountsDir,'preview-accounts-v1.json');
 const store=makeStore(file);
 const bank={interiorBusiness:'bank',x:-54,z:-48};
 for(let i=0;i<users.length;i++){
  const profile=store.state.profiles[users[i].username];
  profile.hasJob=true;
  if(i>=6)profile.stars=1000;
  if(i<6)assert.equal(store.bank(profile,{action:'apply',home:i},bank),null);
 }
 store.save();
 const originalHomes=structuredClone(store.state.homes);
 await start();
 const disabled=await connect(users[6]);
 await disabled.move('bank');
 assert.equal((await disabled.house('claimNeighborhood',{requestId:'qa-preview-disabled'})).ok,false);
 await stop();

 await start({enableNeighborhoods:true});
 const peers=[];
 for(const user of users.slice(6,15))peers.push(await connect(user));
 assert.equal(peers[0].welcome.progress.housingBlocks,1);
 const empty=await peers[0].move('neighborhood',{x:37,z:0,housingBlock:0});
 assert.deepEqual(empty.neighborhoodLots,[]);
 assert.equal(empty.housingBlocks,1);
 assert.equal(makeStore(file).state.homes.length,6);
 assert.equal(peers[0].welcome.neighborhoodsEnabled,true);
 assert.equal((await peers[0].house('claimNeighborhood',{requestId:'qa-preview-bad-location'})).ok,false);
 for(const peer of peers)await peer.move('bank');
 const claimed=(await Promise.all(peers.map((p,i)=>p.house('claimNeighborhood',{requestId:'qa-preview-claim-'+i})))).map(r=>{
  assert.equal(r.ok,true);
  return r.home;
 });
 assert.deepEqual(claimed.map(x=>x.plot).sort((a,b)=>a-b),[6,7,8,9,10,11,12,13,14]);
 const owner=peers[claimed.findIndex(x=>x.plot===6)];
 const otherBlock=peers[claimed.findIndex(x=>x.plot===14)];
 const guest=await connect(users[0]);
 await owner.move('neighborhood',{...door,housingBlock:0});
 await otherBlock.move('neighborhood',{...door,housingBlock:1});
 const isolated=await guest.move('neighborhood',{...door,housingBlock:1});
 assert.deepEqual(isolated.players.map(p=>p.id),[otherBlock.welcome.id]);
 assert.equal((await guest.visit('enter',{plot:6})).ok,false);
 const together=await guest.move('neighborhood',{...door,housingBlock:0});
 assert.deepEqual(together.players.map(p=>p.id),[owner.welcome.id]);
 assert.equal((await owner.house('enter',{plot:6})).ok,true);
 assert.equal((await owner.move('private')).homeScene.owner,true);
 assert.equal((await guest.visit('enter',{plot:6})).ok,true);
 const inside=await guest.move('private');
 assert.equal(inside.homeScene.owner,false);
 assert.equal(inside.homeScene.variant,'starter');
 assert.equal((await guest.visit('leave')).ok,true);
 await guest.move('neighborhood',{x:-27,z:-10.7,housingBlock:0});
 await owner.house('leave');
 await owner.move('store',{z:-4});
 const bought=await owner.progress('furniture','buy',{kind:'chair',quantity:1,requestId:'neighborhood-buy-chair'});
 assert.equal(bought.ok,true,JSON.stringify(bought));
 const deliveryId=bought.furniture.deliveries[0].id;
 const pickup={deliveryId,requestId:'neighborhood-pickup-chair'};
 await owner.move('neighborhood',{...mailbox,housingBlock:1});
 assert.equal((await owner.progress('furniture','pickup',pickup)).ok,false);
 await owner.move('neighborhood',{...mailbox,housingBlock:0});
 assert.equal((await owner.progress('furniture','pickup',pickup)).ok,true);
 await owner.move('bank');
 let status=await owner.house('claimNeighborhood',{requestId:'neighborhood-retry-claim'});
 for(const variant of ['cottage','family']){
  const paid=await owner.house('repay',{loanId:status.mortgage.id,amount:status.mortgage.balance,requestId:'neighborhood-repay-'+variant});
  assert.equal(paid.ok,true);
  status=await owner.house('upgrade',{plot:6,variant,loanId:paid.mortgage.id,requestId:'neighborhood-upgrade-'+variant});
  assert.equal(status.ok,true);
 }
 status=await owner.house('repay',{loanId:status.mortgage.id,amount:status.mortgage.balance,requestId:'neighborhood-repay-family-final'});
 assert.equal(status.ok,true);
 await owner.move('neighborhood',{...door,housingBlock:1});
 const yard={kind:'fence',requestId:'neighborhood-yard-fence'};
 assert.equal((await owner.progress('yard','buy',yard)).ok,false);
 await owner.move('neighborhood',{...door,housingBlock:0});
 assert.equal((await owner.progress('yard','buy',yard)).ok,true);
 const publicLot=await guest.get(m=>m.type==='world'&&m.neighborhoodLots?.some(l=>l.lot===0&&l.variant==='family'&&l.fence));
 assert.equal(publicLot.housingBlock,0);
 const ownerUser=users.slice(6)[peers.indexOf(owner)];
 await stop();

 const saved=makeStore(file,{enableNeighborhoods:true});
 assert.deepEqual(saved.state.homes.slice(0,6),originalHomes);
 for(const h of claimed)assert.deepEqual(saved.state.homes[h.plot].address,h.address);
 await start({enableNeighborhoods:true});
 const back=await connect(ownerUser);
 assert.deepEqual(back.welcome.progress.home,{plot:6,variant:'family',address:{zone:'neighborhood',block:0,lot:0}});
 assert.equal(saved.state.homes[6].yardUpgrades.fence,true);
 assert.equal(back.welcome.progress.furniture.stock.find(row=>row.kind==='chair').quantity,1);
 const mapleOwner=await connect(users.slice(6)[peers.indexOf(otherBlock)]);
 assert.deepEqual(mapleOwner.welcome.progress.home.address,{zone:'neighborhood',block:1,lot:0});
 const late=await connect(users[1]);
 async function observe(peer,block,x){
  const mark=peer.mark();
  peer.send({type:'move',zone:'neighborhood',housingBlock:block,x,y:0,z:0,yaw:0,grounded:true,cedarLane:true,mapleLane:true});
  const m=await peer.get(v=>v.type==='world'&&v.housingBlock===block&&v.mapleLots,mark);
  assert.equal(m.housingBlocks,2);
  assert.equal(m.mapleLots.length,8);
  assert.deepEqual(m.mapleLots.map(r=>r.occupied),[true,false,false,false,false,false,false,false]);
  assert(m.cedarLots.every(r=>r.occupied));
  return m;
 }
 await observe(mapleOwner,1,60);
 const view=await observe(late,0,-50);
 assert.deepEqual(view.players.filter(p=>p.id===mapleOwner.welcome.id).map(p=>p.x),[-218]);
 assert.equal((await late.move('neighborhood',{...door,housingBlock:1})).mapleLots,undefined);
 assert.equal((await late.visit('enter',{plot:6})).ok,false);
 assert.equal((await late.visit('enter',{plot:14})).ok,true);
 console.log('PASS Maple owner reconnect, late join, seven vacancies, shared seam and matching Lot 1 isolation');
 console.log('PASS neighborhood claims, scope, visits, mailbox pickup, home upgrades, and restart');

 // Watch two empty loops, then the first extension from Birch's end cap.
 const disk=()=>makeStore(file,{enableNeighborhoods:true}).state;
 const ownerBefore=disk().homes[14].owner;
 for(const [block,key] of [[2,'fernLots'],[3,'birchLots'],[4,'nearbyStreets']]){
  await stop();
  const fixture=makeStore(file,{enableNeighborhoods:true});
  const first=6+8*block;
  // Fill to the final vacancy. The next street must stay empty.
  for(let i=first-7;i<first-1;i++){
   const p=fixture.state.profiles[users[i].username];
   assert.equal(fixture.bank(p,{action:'claimNeighborhood'},bank),null);
   assert.equal(p.mortgage.homeId,i);
  }
  assert.equal(fixture.state.homes.length,first);
  await start({enableNeighborhoods:true});
  const observers=await Promise.all([connect(users[0]),connect(users[1])]);
  const buyers=await Promise.all([connect(users[first-1]),connect(users[first])]);
  const lotsFor=m=>block===4?m.nearbyStreets?.[0]:m[key];
  async function watch(peer,at=Math.min(3,block)){
   const index=peer.mark();
   peer.send({type:'move',zone:'neighborhood',housingBlock:at,cedarLane:true,mapleLane:true,
    fourStreets:true,growingLane:true,firstStreet:at-1,readyStreet:at,residential:block!==4,x:block===4?-46:-27,z:0,y:0,yaw:0,grounded:true});
   return peer.get(m=>m.type==='world'&&m.fourStreets&&m.housingBlock===at,index);
  }
  for(const observer of observers)assert.equal(lotsFor(await watch(observer)),undefined);
  const claim=(peer,i)=>peer.house('claimNeighborhood',{requestId:'h5b-bank-'+block+'-'+i});
  await Promise.all(buyers.map(p=>p.move('bank')));
  if(block===2){
   assert.equal((await claim(buyers[0],0)).home.plot,first-1);
   for(const observer of observers)assert.equal(lotsFor(await watch(observer)),undefined);
   // Occupy the exclusive temp filename in this disposable account directory.
   await writeFile(file+'.tmp','fixture',{flag:'wx'});
   try{
    const failed=await claim(buyers[1],1);
    assert.equal(failed.ok,false);
    assert.match(failed.error,/could not save/i);
    assert.equal(failed.mortgage,null);
    assert.equal(failed.home,null);
    assert.equal(disk().homes.length,first);
    for(const observer of observers)assert.equal(lotsFor(await watch(observer)),undefined);
   }finally{await unlink(file+'.tmp');}
  }
  // A walker may already be standing beyond the end cap when the
  // next address is created. No neighborhood claim or vehicle is needed.
  async function explorer(){
   const peer=await connect(users[4]);
   peer.send({type:'move',zone:'town',x:-723,z:-98,y:0,yaw:0,grounded:true,
    mainland:true,cedarLane:true,mapleLane:true,fourStreets:true,growingLane:true});
   return peer;
  }
  const walker=field&&block===4?await explorer():null;
  if(walker)assert.deepEqual((await walker.get(m=>m.landFocus===3)).nearbyStreets,[]);
  const marks=observers.map(p=>p.mark());
  // Race the final vacancy against the next block's first purchase.
  const replies=block===2?[await claim(buyers[1],1)]:await Promise.all(buyers.map(claim));
  const winner=replies.findIndex(r=>r.home?.plot===first);
  assert(winner>=0);
  if(block>=3)assert.deepEqual(replies.map(r=>r.home.plot).sort((a,b)=>a-b),[first-1,first]);
  const receipt=replies[winner];
  assert.deepEqual(receipt.home.address,{zone:'neighborhood',block,lot:0});
  assert.equal(receipt.mortgage.homeId,first);
  for(const [i,peer] of observers.entries()){
   const m=await peer.get(m=>m.type==='world'&&lotsFor(m),marks[i]);
   assert.equal(m.housingBlocks,block+1);
   assert.deepEqual(lotsFor(m).map(r=>r.occupied),[true,false,false,false,false,false,false,false]);
   assert(lotsFor(m).every((r,j)=>r.lot===j&&!('owner' in r)&&!('mortgage' in r)));
  }
  if(walker){
   const world=await walker.get(m=>m.landFocus===4);
   assert.deepEqual(lotsFor(world).map(r=>r.occupied),[true,false,false,false,false,false,false,false]);
   assert.equal(world.zone,'town');
  }
  const idx=block===2?1:winner;
  await buyers[idx].move('bank');
  assert.equal((await claim(buyers[idx],idx)).mortgage.id,receipt.mortgage.id);
  await stop();
  assert.equal(disk().homes.length,first+8);
  assert.equal(disk().homes[14].owner,ownerBefore);
  await start({enableNeighborhoods:true});
  if(walker){
   const back=await explorer();
   const view=await back.get(m=>m.landFocus===4);
   assert.equal(lotsFor(view)[0].occupied,true);
   console.log('PASS mainland walker at future fifth street before, during and after growth and restart');
  }
  const reconnect=await connect(users[first-1+idx]);
  assert.equal(reconnect.welcome.progress.home.plot,first);
  const late=await watch(await connect(users[2]),block);
  assert.equal(lotsFor(late).filter(r=>!r.occupied).length,7);
  console.log('PASS',key,'two observers, stable address, retry, restart, seven vacancies,',
   block===2?'failed save and successful retry':'concurrent last and first purchases');
 }
}finally{await stop();await rm(accountsDir,{recursive:true,force:true});}
