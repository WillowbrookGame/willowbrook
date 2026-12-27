import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {nurseryLog,nurseryOpen,nurseryPrizes,visitNursery} from './reef_nursery.mjs';
const {arch,flight,valves}=JSON.parse(await readFile(new URL('./reef_nursery.json',import.meta.url)));
const lit=1<<18;
const store={save(){}};
const [x,y,z]=arch[0];
const pilot={zone:'reef',x,y,z,updated:10,profile:{username:'probe',cityLog:lit,stars:11}};
const first={previous:0,command:0};
assert(!visitNursery({save(){throw Error('fixture');}},pilot,first,15));
assert.equal(nurseryLog(pilot.profile),0);
assert(!visitNursery(store,pilot,first,3000));
assert(!visitNursery(store,{...pilot,seaScooter:'ride'},first,15));
assert(!visitNursery(store,pilot,{...first,command:1},15));
assert(!visitNursery(store,pilot,{...first,previous:3},15));
assert.equal(nurseryPrizes(pilot.profile),0);
const solutions=[];
for(let i=0;i<16;i++){
 const n=3+i*16;
 if(Array.from({length:600},(_,k)=>nurseryOpen(n,k*10)).some(Boolean))solutions.push(n);
}
assert.deepEqual(solutions,[179]);
assert.equal(nurseryLog({nurseryLog:20}),0);

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'manta-web-'));
await writeFile(join(webRoot,'index.html'),'Nursery fixture');
const accountsDir=await mkdtemp(join(tmpdir(),'manta-accounts-'));
const seeds=['qa_ripple','qa_reef'].map(username=>({username,password:'temporary nursery fixture'}));
const options={webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const peers=[];
async function until(test){
 for(let i=0;i<140;i++){if(test())return;await wait(40);}
 throw Error('Missing nursery update');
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
  if(m.type==='progress'&&m.action==='mantaRescue')state.progress=m;
 });
 await once(ws,'open');
 state.send({type:'login',...seed});
 await until(()=>state.progress);
 state.pose=([x,y,z],seaScooter)=>state.send({type:'move',zone:'reef',x,y,z,yaw:0,grounded:false,moving:true,seaScooter});
 state.act=async(command=0,ok=true,previous=state.progress.nurseryLog)=>{
  const prior=state.progress;
  state.send({type:'progress',action:'mantaRescue',previous,command,nurseryLog:8,stars:99999});
  await until(()=>state.progress!==prior);
  assert.equal(state.progress.ok,ok,'Step '+previous+' command '+command);
  return state.progress.nurseryLog;
 };
 return state;
}
async function restart(){
 for(const ws of peers)ws.terminate();
 await server.close();
 server=await startLocalServer(options);
}
async function call(player,i,time){
 await wait((6000+time-Date.now()%6000)%6000);
 player.pose(arch[i]);
 return player.act();
}
try{
 await server.close();
 const path=join(accountsDir,'preview-accounts-v1.json');
 const data=JSON.parse(await readFile(path,'utf8'));
 data.profiles.qa_ripple.cityLog=lit;
 await writeFile(path,JSON.stringify(data));
 server=await startLocalServer(options);
 let a=await login(seeds[0]),b=await login(seeds[1]);
 b.pose(arch[0]);
 await b.act(0,false);
 a.pose(arch[2],'manta');
 await until(()=>b.world?.players.some(p=>p.x===arch[2][0]));
 assert(!b.world.players.some(p=>p.seaScooter==='manta'));
 await a.act(0,false);
 a.pose(arch[0]);
 assert.equal(await a.act(),1);
 await a.act(0,false,0);
 await wait((6000+4300-Date.now()%6000)%6000);
 a.pose(arch[1]);
 assert.equal(await a.act(0,false),1);
 assert.equal(await call(a,1,1400),2);
 assert.equal(await call(a,2,1240),3);
 a.pose(arch[3]);
 await a.act(0,false);
 a.pose(valves[0]);
 await a.act(2,false);
 for(let i=0;i<3;i++)await a.act(1);
 await restart();
 a=await login(seeds[0]);
 b=await login(seeds[1]);
 assert.equal(a.progress.nurseryLog,51);
 assert.equal(a.progress.stars,10);
 a.pose(valves[1]);
 await a.act(2);
 assert.equal(await a.act(2),179);
 assert.equal(await call(a,3,980),4);
 assert.equal(a.progress.stars,25);
 b.pose(arch[0]);
 a.pose(flight[0]);
 await a.act(0,false);
 a.pose(flight[2],'manta');
 await a.act(0,false);
 await until(()=>b.world?.players.some(p=>p.seaScooter==='manta'));
 for(let i=0;i<4;i++){
  a.pose(flight[i],'manta');
  assert.equal(await a.act(),5+i);
 }
 await a.act(0,false);
 b.send({type:'move',zone:'dive_shop',x:0,y:0,z:0,yaw:0,grounded:true,moving:false});
 await until(()=>b.world?.presence?.some(p=>p.nurseryPrizes===15));
 assert(!b.world.presence.some(p=>'nurseryLog' in p));
 await restart();
 a=await login(seeds[0]);
 assert.equal(a.progress.stars,35);
 assert.equal(a.progress.nurseryLog,8);
 assert.equal((await login(seeds[1])).progress.nurseryLog,0);
 console.log('PASS nursery tide, rollback, prerequisite, sluice reload, riding, visitor shelf and rewards');
}finally{
 for(const ws of peers)ws.terminate();
 await server.close();
}
