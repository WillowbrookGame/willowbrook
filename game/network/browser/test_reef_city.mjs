import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {cityLog,cityPrizes,turnSeal} from './reef_city.mjs';

const {sites}=JSON.parse(await readFile(new URL('./reef_city.json',import.meta.url)));
function at(i){
 const [x,y,z]=sites[i].at;
 return {x,y,z};
}
const pilot={...at(0),zone:'reef',profile:{username:'probe',stars:7},updated:12};
const first={previous:0,button:0,site:0};
assert.equal(turnSeal({save(){throw Error('fixture');}},pilot,first,18),false);
assert.equal(cityLog(pilot.profile),0);
assert.equal(pilot.profile.stars,7);
const store={save(){}};
assert.equal(turnSeal(store,pilot,first,4000),false);
assert.equal(turnSeal(store,pilot,{...first,button:2},14),false);
assert.equal(turnSeal(store,pilot,{...first,site:-1},14),false);
assert.equal(turnSeal(store,{...pilot,seaScooter:'echo'},first,14),false);
assert.equal(turnSeal(store,{...pilot,x:0},first,14),false);
assert.equal(turnSeal(store,{...pilot,...at(3)},{...first,site:3,button:1},14),false);
// All 64 pairs of ring positions on each carving can reach the target.
// A solved pair locks. Replaying a successful request never pays twice.
for(let i=0;i<3;i++){
 const seen=new Set([0]);
 for(const previous of seen){
  for(const button of [0,1]){
   const p={...pilot,...at(i),profile:{stars:0,cityLog:previous}};
   const ok=turnSeal(store,p,{previous,site:i,button},14);
   assert.equal(ok,!cityPrizes({cityLog:previous}));
   if(ok)seen.add(p.profile.cityLog);
   assert.equal(p.profile.stars,ok&&cityPrizes(p.profile)?sites[i].stars:0);
  }
 }
 assert.equal(seen.size,64);
}

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'city-web-'));
await writeFile(join(webRoot,'index.html'),'City fixture');
const accountsDir=await mkdtemp(join(tmpdir(),'city-accounts-'));
const seeds=['qa_light','qa_beam','qa_diver'].map(username=>({username,password:'temporary carving fixture'}));
const options={webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const peers=[];
async function until(test){
 for(let i=0;i<140;i++){if(test())return;await wait(40);}
 throw Error('Missing carving update');
}
async function login(seed){
 const base='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+base+'/play',{origin:'http://'+base});
 peers.push(ws);
 const state={send:m=>ws.send(JSON.stringify(m))};
 ws.on('message',bytes=>{
  const m=JSON.parse(bytes);
  if(m.type==='welcome')state.progress=m.progress;
  if(m.type==='world')state.world=m;
  if(m.type==='progress'&&m.action==='turnSeal')state.progress=m;
 });
 await once(ws,'open');
 state.send({type:'login',...seed});
 await until(()=>state.progress);
 state.pose=(i)=>state.send({type:'move',zone:'reef',...at(i),yaw:0,grounded:false,moving:false});
 state.turn=async(site,button,ok=true,previous=state.progress.cityLog)=>{
  const prior=state.progress;
  state.send({type:'progress',action:'turnSeal',previous,button,site,stars:9999,cityLog:262144});
  await until(()=>state.progress!==prior);
  assert.equal(state.progress.ok,ok);
  return state.progress.cityLog;
 };
 return state;
}
async function restart(){
 for(const ws of peers)ws.terminate();
 await server.close();
 server=await startLocalServer(options);
}
try{
 let a=await login(seeds[0]);
 await a.turn(0,1,false);
 a.pose(1);
 await a.turn(0,1,false);
 a.pose(0);
 assert.equal(await a.turn(0,0),1);
 assert.equal(await a.turn(0,0,false,0),1);
 assert.equal(await a.turn(0,1),9);
 await restart();
 a=await login(seeds[0]);
 const b=await login(seeds[1]);
 assert.equal(a.progress.cityLog,9);
 assert.equal(b.progress.cityLog,0);
 b.pose(0);
 for(const [site,outer,inner,total] of [[2,4,3,7],[0,2,3,12],[1,4,2,18]]){
  a.pose(site);
  if(site===2){
   await until(()=>b.world?.players.some(p=>p.x===-66&&p.z===-155));
   await until(()=>a.world?.players.some(p=>p.x===-84&&p.z===-113));
  }
  for(let j=0;j<outer;j++)await a.turn(site,0);
  if(site===1){
   const friend=await login(seeds[2]);
   friend.pose(site);
   await until(()=>friend.world?.players.some(p=>p.x===-103&&p.z===-138));
   assert.equal(await friend.turn(site,0),576);
   assert.equal(a.progress.cityLog,239907);
  }
  for(let j=0;j<inner;j++)await a.turn(site,1);
  await a.turn(site,1,false);
  assert.equal(a.progress.stars,total);
 }
 assert.equal(a.progress.cityLog,240931);
 a.pose(3);
 await a.turn(3,0,false);
 assert.equal(await a.turn(3,1),262144);
 await a.turn(3,1,false);
 assert.equal(a.progress.stars,30);
 b.send({type:'move',zone:'dive_shop',x:0,y:0,z:0,yaw:0,grounded:true,moving:false});
 await until(()=>b.world?.presence?.some(p=>p.cityPrizes===15));
 assert(!b.world.presence.some(p=>'cityLog' in p));
 await restart();
 a=await login(seeds[0]);
 assert.equal(a.progress.cityLog,262144);
 assert.equal(a.progress.stars,30);
 assert.equal((await login(seeds[1])).progress.stars,0);
 console.log('PASS 192 ring settings, proximity, rollback, duplicate turns, opposite approaches, late join and two server restarts');
}finally{
 for(const ws of peers)ws.terminate();
 await server.close();
}
