import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {inDeep,deepLog,deepPrizes,visitDeep,trackThermal,reefMinimum} from './reef_deep.mjs';
const {vents,pockets,den,fans,answers}=JSON.parse(await readFile(new URL('./reef_deep.json',import.meta.url)));
const [x,y,z]=pockets[0];
const probe={zone:'reef',profile:{username:'diver',stars:2},x,y,z,updated:10};
assert(!visitDeep({save(){throw Error('fixture');}},probe,{previous:0},15));
assert.equal(probe.profile.stars,2);
assert.equal(deepLog(probe.profile),0);
assert(!visitDeep({},probe,{previous:0},2599));
assert.equal(deepPrizes({deepLog:99}),0);
assert(inDeep(27,-108));
assert(!inDeep(27,-107.9));
assert.equal(reefMinimum(82,-180),-60);
assert.equal(reefMinimum(-91,-199),-30);
assert.equal(reefMinimum(44,-118),-30);
assert.equal(reefMinimum(119,-165),-30);
Object.assign(probe.profile,{deepLog:1});
for(const [x,y,z] of [vents[0][0],den,vents[0][1],vents[0][2]]){
 Object.assign(probe,{x,y,z});
 trackThermal(probe);
}
assert(!visitDeep({save(){}},probe,{previous:1},20));

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'trench-web-'));
await writeFile(join(webRoot,'index.html'),'Deep fixture');
const accountsDir=await mkdtemp(join(tmpdir(),'trench-accounts-'));
const seeds=['qa_trench','qa_visitor'].map(username=>({username,password:'test account locally'}));
const options={webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const peers=[];
async function until(test){
 for(let i=0;i<130;i++){if(test())return;await wait(30);}
 throw Error('Missing Deep update');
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
  if(m.type==='progress'&&m.action==='deepVisit')state.progress=m;
 });
 await once(ws,'open');
 state.send({type:'login',...seed});
 await until(()=>state.progress);
 state.pose=async([x,y,z],seaScooter)=>{
  await wait(55);
  state.send({type:'move',zone:'reef',x,y,z,yaw:0,grounded:false,moving:true,seaScooter});
 };
 state.act=async(ok=true,previous=state.progress.deepLog)=>{
  const prior=state.progress;
  state.send({type:'progress',action:'deepVisit',previous,deepLog:8,stars:99999});
  await until(()=>state.progress!==prior);
  assert.equal(state.progress.ok,ok,'Step '+previous);
  assert.equal(state.progress.deepLog,prior.deepLog+(ok?1:0));
 };
 return state;
}
async function close(){
 for(const ws of peers)ws.terminate();
 await server.close();
}
try{
 let a=await login(seeds[0]);
 const b=await login(seeds[1]);
 await b.pose(pockets[1]);
 await a.pose(den);
 await a.act(false);
 await until(()=>b.world?.players.some(p=>p.y===den[1]));
 await a.pose(pockets[0]);
 await a.act();
 await a.act(false,0);
 await a.pose(vents[0][2]);
 await a.act(false);
 for(const vent of vents){
  for(const at of vent)await a.pose(at);
  await a.act();
 }
 await a.pose(pockets[1]);
 await a.act();
 await a.pose(den,'boost');
 await a.act(false);
 await a.pose(den);
 await a.act();
 await a.pose(fans[0][2]);
 await a.act(false);
 await a.pose(fans[0][answers[0]]);
 await a.act();
 await close();
 server=await startLocalServer(options);
 a=await login(seeds[0]);
 assert.equal(a.progress.deepLog,6);
 assert.equal(a.progress.stars,24);
 for(let i=1;i<3;i++){
  await a.pose(fans[i][answers[i]]);
  await a.act();
 }
 await a.act(false);
 const visitor=await login(seeds[1]);
 assert.equal(visitor.progress.deepLog,0);
 visitor.send({type:'move',zone:'dive_shop',x:0,y:0,z:0,yaw:0,grounded:true,moving:false});
 await until(()=>visitor.world?.presence?.some(p=>p.deepPrizes===15));
 assert(!visitor.world.presence.some(p=>'deepLog' in p));
 await close();
 server=await startLocalServer(options);
 a=await login(seeds[0]);
 assert.equal(a.progress.deepLog,8);
 assert.equal(a.progress.stars,40);
 console.log('PASS The Deep, depth, current continuity, decoys, rollback, rewards, visitor shelf and two restarts');
}finally{await close();}
