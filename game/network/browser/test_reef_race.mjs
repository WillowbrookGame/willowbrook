import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {createReefRace} from './reef_race.mjs';

const cfg=JSON.parse(readFileSync(new URL('./reef_race.json',import.meta.url)));
const rider=name=>({profile:{username:name,stars:0},zone:'reef',seaScooter:'ride',x:51,y:-3.3,z:10,updated:0});
const a=rider('Rider'),b=rider('Pilot');
let saves=0,notices=0;
const store={save(){saves++;}};
const race=createReefRace(store,()=>notices++);
const route=[...cfg.gates,[52,-16,-38],...cfg.gates.slice(0,-1).reverse(),[52,-3.3,10]];
function* course(start,speed){
 let prev=start;
 for(const gate of route){
  const n=Math.ceil(Math.hypot(...gate.map((v,i)=>v-prev[i]))/speed);
  for(let j=1;j<=n;j++)yield gate.map((v,i)=>prev[i]+(v-prev[i])*j/n);
  prev=gate;
 }
}
function solo(speed){
 Object.assign(a,{x:51,y:-3.3,z:10,updated:0});
 race.request(a,'solo',0);
 let now=3000;
 for(const [x,y,z] of course([51,-3.3,10],speed)){
  now+=100;
  Object.assign(a,{x,y,z,updated:now});
  race.observe(a,now);
 }
 const result=race.view(a,now);
 assert.equal(result.phase,'finish');
 race.observe(a,now+100);
 assert.equal(race.view(a,now+100).ms,result.ms);
 race.leave(a);
 return result;
}
assert.equal(solo(.88).reward.earned,5);
assert.equal(solo(1.3).reward.earned,3);
assert.equal(solo(1.1).reward.earned,1);
assert.equal(a.profile.reefRace.cups,7);
assert.equal(saves,3);
const before=JSON.stringify(a.profile);
store.save=()=>{throw Error('fixture');};
assert.equal(solo(1.52).reward,undefined);
assert.equal(JSON.stringify(a.profile),before);
assert.equal(notices,3);
race.request(b,'solo',0);
b.x=99;
race.observe(b,3100);
assert.equal(race.view(b,3100).phase,'idle');
assert.equal(b.profile.stars,0);
b.x=51;
race.request(b,'join',0);
race.request(b,'start',5);
assert.equal(race.view(b,5).phase,'lobby');
race.advance([],100);
assert.equal(race.view(b,100).open,0);

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'scooter-web-'));
await writeFile(join(webRoot,'index.html'),'Scooter fixture');
const accountsDir=await mkdtemp(join(tmpdir(),'scooter-accounts-'));
const seeds=['qa_wave','qa_jet'].map(username=>({username,password:'temporary race fixture'}));
const options={webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const peers=[];
async function login(seed){
 const base='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+base+'/play',{origin:'http://'+base});
 peers.push(ws);
 const state={send:m=>ws.send(JSON.stringify(m))};
 ws.on('message',bytes=>{
  const m=JSON.parse(bytes);
  if(m.type==='welcome')state.progress=m.progress;
  if(m.type==='world')state.world=m;
  if(m.type==='progress'&&m.action==='reefRace')state.progress=m;
 });
 await once(ws,'open');
 state.send({type:'login',...seed});
 await until(()=>state.progress);
 state.pose=([x,y,z])=>state.send({type:'move',zone:'reef',x,y,z,yaw:0,grounded:false,moving:true,seaScooter:'ride'});
 state.cmd=action=>state.send({type:'reefRace',action});
 return state;
}
async function until(test){
 for(let j=0;j<180;j++){if(test())return;await wait(40);}
 throw Error('Missing race update');
}
try{
 const [x,y]=await Promise.all(seeds.map(login));
 const grid=[[51,-3.3,10],[51,-3.3,9.34]];
 x.pose(grid[0]);y.pose(grid[1]);
 x.cmd('join');
 await until(()=>x.world?.reefRace?.phase==='lobby');
 y.cmd('join');
 await until(()=>x.world.reefRace.rows.length===2);
 x.cmd('start');
 await until(()=>x.world.reefRace.phase==='count');
 for(let i=0;i<35&&x.world.reefRace.phase!=='run';i++){
  x.pose(grid[0]);y.pose(grid[1]);await wait(100);
 }
 assert.equal(x.world.reefRace.phase,'run');
 const first=course(grid[0],1.35),second=course(grid[1],1.20);
 let leading=false;
 for(let i=0;i<280;i++){
  const p=first.next(),q=second.next();
  if(p.done&&q.done)break;
  if(x.progress.reefRace.finishes&&x.world.reefRace.phase==='finish')x.cmd('leave');
  x.pose(p.value??[52,-3.3,10]);y.pose(q.value??[52,-3.3,10]);
  if(y.world.reefRace.rank===2&&x.world.reefRace.steps>3)leading=true;
  await wait(90);
 }
 await until(()=>x.progress.reefRace.wins===1&&y.progress.reefRace.finishes===1);
 assert.ok(leading);
 await until(()=>y.world.reefRace.phase==='finish');
 assert.equal(y.world.reefRace.rank,2);
 assert.equal(y.world.reefRace.rows[0].time,x.progress.reefRace.best);
 assert.equal(x.progress.stars,8);
 assert.equal(y.progress.stars,5);
 assert.equal(x.progress.reefRace.cups,11);
 assert.equal(y.progress.reefRace.cups,3);
 assert.ok(x.progress.reefRace.best<y.progress.reefRace.best);
 x.cmd('leave');y.cmd('leave');
 y.send({type:'move',zone:'dive_shop',x:0,y:0,z:0,yaw:0,grounded:true,moving:false});
 await until(()=>y.world?.presence?.some(row=>row.raceCups===11));
 const saved=x.progress.reefRace;
 x.send({type:'reefRace',action:'finish',steps:19,ms:1,stars:999});
 await wait(150);
 for(const ws of peers)ws.terminate();
 await server.close();
 server=await startLocalServer(options);
 const again=await login(seeds[0]);
 assert.deepEqual(again.progress.reefRace,saved);
 assert.equal(again.progress.stars,8);
 console.log('PASS solo PB, rollback, order, quit, two account racers, live positions, trophies, Stars and server restart',saved);
}finally{
 for(const ws of peers)ws.terminate();
 await server.close();
}
