import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {canyonPrizes,visitCanyon,observeCanyon} from './reef_canyon.mjs';

const {sites}=JSON.parse(await readFile(new URL('./reef_canyon.json',import.meta.url)));
const [x,y,z]=sites[0];
const p={profile:{username:'probe',stars:1},x,y,z,zone:'reef',updated:0};
const store={save(){throw Error('storage fixture');}};
observeCanyon(p,0);
assert.equal(visitCanyon(store,p,0,800),false);
assert.equal(p.profile.canyonLog,undefined);
assert.equal(p.profile.stars,1);
assert.equal(canyonPrizes({canyonLog:63}),15);
assert.equal(canyonPrizes({canyonLog:14}),0);

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'canyon-web-'));
await writeFile(join(webRoot,'index.html'),'Canyon fixture');
const accountsDir=await mkdtemp(join(tmpdir(),'canyon-accounts-'));
const seeds=['qa_kelp','qa_echo'].map(username=>({username,password:'temporary canyon fixture'}));
const options={webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const peers=[];
async function until(test){
 for(let i=0;i<100;i++){if(test())return;await wait(40);}
 throw Error('Missing canyon update');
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
  if(m.type==='progress'&&m.action==='canyonVisit')state.reply=m;
 });
 await once(ws,'open');
 state.send({type:'login',...seed});
 await until(()=>state.progress);
 state.pose=(i,seaScooter)=>{const [x,y,z]=sites[i];state.send({type:'move',zone:'reef',x,y,z,yaw:0,grounded:false,moving:true,seaScooter});};
 state.visit=async(site,ok,log)=>{
  state.reply=null;
  state.send({type:'progress',action:'canyonVisit',site,stars:8000,canyonLog:63});
  await until(()=>state.reply);
  assert.equal(state.reply.ok,ok,'Site '+site);
  assert.equal(state.reply.canyonLog,log);
  return state.reply.stars;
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
 assert.equal(a.progress.canyonLog,0);
 await a.visit(6,false,0);
 a.pose(0);await a.visit(0,false,0);
 await a.visit(7,false,0);
 for(let i=0;i<7;i++){
  if(i===3){
   await restart();
   a=await login(seeds[0]);
   assert.equal(a.progress.canyonLog,3);
   await a.visit(3,false,3);
  }
  a.pose(i);
  if(i<3)await wait(710);
  const stars=await a.visit(i,true,i+1);
  assert.equal(stars,i===6?15:0);
  assert.equal(await a.visit(i,true,i+1),stars);
 }
 const b=await login(seeds[1]);
 b.pose(0,'echo');
 a.pose(7);
 await a.visit(7,false,7);
 a.pose(8,'echo');
 await until(()=>b.world?.players?.some(q=>q.seaScooter==='echo'));
 assert.equal(await a.visit(8,true,23),19);
 await a.visit(7,false,23);
 a.pose(9,'echo');
 assert.equal(await a.visit(9,true,55),23);
 a.pose(7,'echo');
 assert.equal(await a.visit(7,true,63),35);
 assert.equal(await a.visit(7,true,63),35);
 assert.equal(b.world.presence.some(q=>'canyonPrizes' in q),false);
 b.send({type:'move',zone:'dive_shop',x:0,y:0,z:0,yaw:0,grounded:true,moving:false});
 await until(()=>b.world?.presence?.some(q=>q.canyonPrizes===15));
 await restart();
 a=await login(seeds[0]);
 const guest=await login(seeds[1]);
 assert.equal(a.progress.stars,35);
 assert.equal(a.progress.canyonLog,63);
 assert.equal(guest.progress.canyonLog,0);
 assert.equal(guest.progress.stars,0);
 console.log('PASS rescue order, distance, dwell, ride, rollback, retries, two accounts, awards and two restarts');
}finally{
 for(const ws of peers)ws.terminate();
 await server.close();
}
