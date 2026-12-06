import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile,mkdir,rmdir,rm} from 'node:fs/promises';
import {dirname,join,resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {spawnSync} from 'node:child_process';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime,projectRoot} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const runtime=await selectRuntime();
const {makeStore}=await runtime.load('world-store.mjs');
const {WebSocket}=runtime.webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-house-paint-'));
const file=join(accountsDir,'preview-accounts-v1.json');
const users=Array.from({length:7},(_,i)=>({username:'qa_house_paint_'+i,password:'disposable house paint fixture '+i}));
const bank={interiorBusiness:'bank',x:-54,z:-48};
const opts={port:0,accountsDir,enableNeighborhoods:true,enableHomeVisits:true};
const sockets=[];
let server,requests=0;
async function start(extra={}){server=await startLocalServer({...opts,...extra});}
async function stop(){
 for(const ws of sockets.splice(0))ws.terminate();
 if(server)await server.close();
 server=null;
}
async function connect(user,supportsPaint=true){
 const host='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+host+'/play',{origin:'http://'+host});
 sockets.push(ws);
 const messages=[];
 ws.on('message',raw=>messages.push(JSON.parse(raw)));
 await new Promise((ok,fail)=>{ws.once('open',ok);ws.once('error',fail);});
 const send=packet=>ws.send(JSON.stringify(packet));
 const mark=()=>messages.length;
 async function get(match,after=0){
  for(let i=0;i<160;i++){
   const packet=messages.slice(after).find(match);
   if(packet)return packet;
   await wait(20);
  }
  throw Error('Timed out waiting for a Willowbrook packet');
 }
 async function move(zone,{x=0,z=0,housingBlock}={}){
  await wait(50);
  const after=mark();
  send({type:'move',zone,x,y:0,z,yaw:0,grounded:true,...(housingBlock==null?{}:{housingBlock})});
  return get(p=>p.type==='world'&&p.zone===zone&&(housingBlock==null||p.housingBlock===housingBlock),after);
 }
 async function house(operation,fields={}){
  const after=mark(),requestId='paint-qa-'+(++requests);
  send({type:'progress',action:'housing',operation,requestId,...fields});
  const reply=await get(p=>p.type==='progress'&&p.action==='housing'&&p.operation===operation,after);
  assert.equal(reply.requestId,requestId);
  return reply;
 }
 if(!user)return {send,get};
 send({type:'login',...user,...(supportsPaint?{housePaint:true}:{})});
 return {welcome:await get(p=>p.type==='welcome'),mark,get,move,house};
}
const townPaint=(p,paint)=>p.type==='world'&&p.zone==='town'&&p.homeExteriors?.find(row=>row.plot===0&&row.paint===paint);
const neighborhoodPaint=(p,paint)=>p.type==='world'&&p.zone==='neighborhood'&&p.housingBlock===0&&p.neighborhoodLots?.find(row=>row.lot===0&&row.paint===paint);
const readSave=async()=>JSON.parse(await readFile(file,'utf8'));

try{
 await start({seedAccounts:users});
 await stop();
 const store=makeStore(file,{enableNeighborhoods:true});
 for(let i=0;i<users.length;i++){
  const p=store.state.profiles[users[i].username];
  p.hasJob=true;p.stars=500;
  assert.equal(store.bank(p,i<6?{action:'apply',home:i}:{action:'claimNeighborhood'},bank),null);
 }
 // Model the previous version by removing every paint field before startup.
 for(const h of store.state.homes)delete h.paint;
 store.save();
 assert.ok(!Object.hasOwn((await readSave()).homes[0],'paint'));
 await start();

 const unsigned=await connect(null);
 unsigned.send({type:'progress',action:'housing',operation:'paint',plot:0,paint:'slate',requestId:'unsigned-qa'});
 assert.match((await unsigned.get(p=>p.type==='denied')).error,/Sign in/);

 const owner=await connect(users[0]),observer=await connect(users[1]),neighborhoodOwner=await connect(users[6]);
 assert.deepEqual(owner.welcome.progress.home,{plot:0,variant:'starter',paint:'default'});
 assert.equal(neighborhoodOwner.welcome.progress.home.paint,'default');
 await owner.move('town');
 const beforeTown=await observer.move('town');
 const oldPeer=await connect(users[2],false);
 assert.equal(Object.hasOwn(oldPeer.welcome.progress.home,'paint'),false);
 const legacyTown=await oldPeer.move('town');
 assert.deepEqual(legacyTown.homeExteriors,[],'old client still receives old-compatible Town shape');
 assert.deepEqual(beforeTown.homeExteriors.find(row=>row.plot===0),{plot:0,variant:'starter',paint:'default'});
 assert.equal(observer.welcome.progress.home.plot,1);

 assert.equal((await observer.house('paint',{plot:0,paint:'slate'})).ok,false);
 assert.equal((await owner.house('paint',{plot:1,paint:'slate'})).ok,false);
 assert.equal((await owner.house('paint',{plot:0,paint:'#123456'})).ok,false);
 assert.equal((await owner.house('paint',{plot:0,paint:'sky',owner:owner.welcome.id})).ok,false);

 const mark=observer.mark(), painted=await owner.house('paint',{plot:0,paint:'sage'});
 assert.equal(painted.ok,true);
 assert.equal(painted.home.paint,'sage');
 assert.equal(painted.stars,owner.welcome.progress.stars);
 assert.deepEqual(painted.mortgage,owner.welcome.progress.mortgage);
 const afterTown=await observer.get(p=>townPaint(p,'sage'),mark);
 assert.deepEqual(afterTown.homeExteriors.find(row=>row.plot===0),{plot:0,variant:'starter',paint:'sage'});
 assert.equal(afterTown.home,undefined);assert.equal(afterTown.mortgage,undefined);
 assert.equal((await owner.house('paint',{plot:0,paint:'sage'})).ok,true);

 // Block the atomic write itself, so a failed save cannot be shown publicly.
 await mkdir(file+'.tmp');
 try{
  const failed=await owner.house('paint',{plot:0,paint:'slate'});
  assert.equal(failed.ok,false);
  assert.equal(failed.home.paint,'sage');
  assert.equal((await readSave()).homes[0].paint,'sage');
 }finally{await rmdir(file+'.tmp');}

 assert.equal((await neighborhoodOwner.house('paint',{plot:6,paint:'sky'})).ok,false);
 const route={x:-27,z:-12.42,housingBlock:0};
 await observer.move('neighborhood',route);
 await neighborhoodOwner.move('neighborhood',route);
 assert.equal((await observer.house('paint',{plot:6,paint:'slate'})).ok,false);
 const nearMark=observer.mark();
 const nearPainted=await neighborhoodOwner.house('paint',{plot:6,paint:'sky'});
 assert.equal(nearPainted.ok,true);
 assert.equal(nearPainted.home.paint,'sky');
 const afterNear=await observer.get(p=>neighborhoodPaint(p,'sky'),nearMark);
 assert.deepEqual(afterNear.neighborhoodLots.find(row=>row.lot===0),
  {lot:0,variant:'starter',paint:'sky',fence:false,trees:false,decor:false});
 assert.equal(afterNear.home,undefined);assert.equal(afterNear.mortgage,undefined);

 await owner.move('bank');
 const paid=await owner.house('repay',{loanId:painted.mortgage.id,amount:painted.mortgage.balance});
 assert.equal(paid.ok,true);
 const upgraded=await owner.house('upgrade',{loanId:paid.mortgage.id,plot:0,variant:'cottage'});
 assert.equal(upgraded.ok,true);
 assert.deepEqual(upgraded.home,{plot:0,variant:'cottage',paint:'sage'});

 await stop();
 const disk=await readSave();
 assert.equal(disk.homes[0].paint,'sage');assert.equal(disk.homes[6].paint,'sky');
 assert.equal(disk.homes[1].paint,'default');
 await start();
 const reconnected=await connect(users[0]),neighborBack=await connect(users[6]),peerBack=await connect(users[1]);
 assert.deepEqual(reconnected.welcome.progress.home,{plot:0,variant:'cottage',paint:'sage'});
 assert.equal(neighborBack.welcome.progress.home.paint,'sky');
 const townAgain=await peerBack.move('town');
 assert.deepEqual(townAgain.homeExteriors.find(row=>row.plot===0),{plot:0,variant:'cottage',paint:'sage'});
 const blockAgain=await peerBack.move('neighborhood',route);
 assert.equal(blockAgain.neighborhoodLots.find(row=>row.lot===0).paint,'sky');
 await reconnected.move('town');
 const reset=await reconnected.house('paint',{plot:0,paint:'default'});
 assert.equal(reset.ok,true);assert.equal(reset.home.paint,'default');
 assert.equal((await readSave()).homes[0].paint,'default');

 if(process.env.WILLOWBROOK_PAINT_GODOT){
  const capture=join(accountsDir,'packets.json');
  await writeFile(capture,JSON.stringify([{...owner.welcome,session:'disposable-test-session'},legacyTown,beforeTown,afterTown,painted,
   afterNear,nearPainted,upgraded,townAgain,blockAgain,reset]));
  const result=spawnSync(process.env.WILLOWBROOK_PAINT_GODOT,[
   '--headless','--path',projectRoot,'--log-file',join(accountsDir,'godot.log'),
   '--script','res://game/network/browser/test_house_paint_packets.gd','--',capture,
  ],{windowsHide:true,encoding:'utf8',timeout:60000});
  if(result.stdout)process.stdout.write(result.stdout);
  if(result.stderr)process.stderr.write(result.stderr);
  assert.equal(result.status,0,result.error?.message);
  assert.doesNotMatch(result.stderr??'',/SCRIPT ERROR:|ERROR: Failed to load script/);
 }
 console.log('PASS: signed-out and cross-lot rejection, both public appearance packets, paint without costs, failed-write rollback, same-house upgrades and restart persistence.');
}finally{
 await stop();
 assert.equal(dirname(resolve(accountsDir)),resolve(tmpdir()));
 await rm(accountsDir,{recursive:true,force:true});
}
