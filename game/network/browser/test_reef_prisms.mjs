import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {prismLog,turnMirror} from './reef_prisms.mjs';

const {rooms,height}=JSON.parse(await readFile(new URL('./reef_prisms.json',import.meta.url)));
function at(i,k){
 const r=rooms[i];
 return {x:r.center[0]+r.mirrors[k][0],y:height,z:r.center[1]+r.mirrors[k][1]};
}
const pilot={...at(0,0),zone:'reef',profile:{username:'probe',stars:7},updated:12};
const first={previous:0,turn:-1,mirror:0};
assert.equal(turnMirror({save(){throw Error('fixture');}},pilot,first,18),false);
assert.equal(prismLog(pilot.profile),0);
assert.equal(pilot.profile.stars,7);
const store={save(){}};
assert.equal(turnMirror(store,pilot,first,4000),false);
assert.equal(turnMirror(store,pilot,{...first,turn:0},14),false);
assert.equal(turnMirror(store,pilot,{...first,mirror:-1},14),false);
assert.equal(turnMirror(store,{...pilot,seaScooter:'echo'},first,14),false);
// Enumerate all settings, including return paths and parallel beams.
for(const [i,room] of rooms.entries()){
 let solutions=0;
 for(let n=0;n<8**room.mirrors.length;n++){
  const previous=(i<<9)|(n&~7)|((n+7)&7);
  const p={...pilot,...at(i,0),profile:{stars:0,prismLog:previous}};
  assert(turnMirror(store,p,{previous,mirror:0,turn:1},14));
  if((p.profile.prismLog>>9)!==i){
   solutions++;
   assert.equal(p.profile.stars,room.stars);
  }else assert.equal(p.profile.prismLog,(i<<9)|n);
 }
 assert.ok(solutions>0&&solutions<=4);
}

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'prisms-web-'));
await writeFile(join(webRoot,'index.html'),'Prisms fixture');
const accountsDir=await mkdtemp(join(tmpdir(),'prisms-accounts-'));
const seeds=['qa_light','qa_beam'].map(username=>({username,password:'temporary mirror fixture'}));
const options={webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const peers=[];
async function until(test){
 for(let i=0;i<140;i++){if(test())return;await wait(40);}
 throw Error('Missing mirror update');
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
  if(m.type==='progress'&&m.action==='turnMirror')state.progress=m;
 });
 await once(ws,'open');
 state.send({type:'login',...seed});
 await until(()=>state.progress);
 state.pose=(i,k)=>state.send({type:'move',zone:'reef',...at(i,k),yaw:0,grounded:false,moving:false});
 state.turn=async(mirror,turn,ok=true,previous=state.progress.prismLog)=>{
  const prior=state.progress;
  state.send({type:'progress',action:'turnMirror',previous,turn,mirror,stars:9999,prismLog:1536});
  await until(()=>state.progress!==prior);
  assert.equal(state.progress.ok,ok);
  return state.progress.prismLog;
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
 a.pose(1,0);
 await a.turn(0,-1,false);
 a.pose(0,0);
 for(let i=0;i<3;i++)await a.turn(0,-1);
 assert.equal(a.progress.stars,4);
 assert.equal(await a.turn(0,-1,false,6),512);
 a.pose(1,0);
 for(let j=0;j<3;j++)await a.turn(0,1);
 assert.equal(a.progress.prismLog,515);
 await restart();
 a=await login(seeds[0]);
 const b=await login(seeds[1]);
 assert.equal(a.progress.prismLog,515);
 assert.equal(b.progress.prismLog,0);
 b.pose(0,0);
 a.pose(1,1);
 await until(()=>b.world?.players.some(p=>p.z===-120));
 for(let j=0;j<3;j++)await a.turn(1,-1);
 assert.equal(a.progress.stars,10);
 for(const k of [0,1,2]){
  a.pose(2,k);
  for(let j=0;j<3;j++)await a.turn(k,k===0?-1:1);
  if(k<2)assert.equal(a.progress.stars,10);
 }
 assert.equal(await a.turn(0,1,false),1536);
 assert.equal(a.progress.stars,20);
 b.send({type:'move',zone:'dive_shop',x:0,y:0,z:0,yaw:0,grounded:true,moving:false});
 await until(()=>b.world?.presence?.some(p=>p.prismPrizes===15));
 assert(!b.world.presence.some(p=>'prismLog' in p));
 await restart();
 a=await login(seeds[0]);
 assert.equal(a.progress.prismLog,1536);
 assert.equal(a.progress.stars,20);
 assert.equal((await login(seeds[1])).progress.stars,0);
 console.log('PASS 584 layouts, proximity, rollback, duplicate turns, two accounts and two server restarts');
}finally{
 for(const ws of peers)ws.terminate();
 await server.close();
}
