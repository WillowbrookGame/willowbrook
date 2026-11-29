import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const source=process.argv[2],runtime=await selectRuntime(source);
const {makeStore}=await runtime.load('world-store.mjs');
const {WebSocket}=runtime.webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-neighborhood-wire-'));
const users=Array.from({length:15},(_,i)=>({username:'qa_neighborhood_'+i,password:'disposable neighborhood fixture '+i}));
const opts={source,port:0,accountsDir,enableHomeVisits:true};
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
 async function visit(action,fields={}){
  const start=mark();
  send({type:'homeVisit',action,...fields});
  return get(m=>m.type==='homeVisit'&&m.action===action,start);
 }
 send({type:'login',...user});
 return {welcome:await get(m=>m.type==='welcome'),send,get,mark,move,house,visit};
}
const door={x:-27,z:-12.42};
try{
 await start({seedAccounts:users});
 await stop();
 const file=join(accountsDir,'preview-accounts-v1.json');
 const store=makeStore(file);
 const bank={interiorBusiness:'bank',x:-54,z:-48};
 for(let i=0;i<users.length;i++){
  const profile=store.state.profiles[users[i].username];
  profile.hasJob=true;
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
 for(const user of users.slice(6))peers.push(await connect(user));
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
 const ownerUser=users.slice(6)[peers.indexOf(owner)];
 await stop();

 const saved=makeStore(file,{enableNeighborhoods:true});
 assert.deepEqual(saved.state.homes.slice(0,6),originalHomes);
 for(const h of claimed)assert.deepEqual(saved.state.homes[h.plot].address,h.address);
 await start({enableNeighborhoods:true});
 const back=await connect(ownerUser);
 assert.deepEqual(back.welcome.progress.home,{plot:6,variant:'starter',address:{zone:'neighborhood',block:0,lot:0}});
 console.log('PASS neighborhood socket claims, cross-block isolation, owner/guest visits, exit, and restart');
}finally{await stop();await rm(accountsDir,{recursive:true,force:true});}
