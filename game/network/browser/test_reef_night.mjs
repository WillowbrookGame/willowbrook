import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {nightLog,observeBloom,lightBloom} from './reef_night.mjs';
const {sites}=JSON.parse(await readFile(new URL('./reef_night.json',import.meta.url)));
function point(site,a,r=4.4){
 const [cx,y,cz]=sites[site];
 return {x:cx+r*Math.cos(a),y,z:cz+r*Math.sin(a)};
}
let now=0;
const probe={profile:{stars:0,username:'probe'},zone:'reef',nightDive:true};
const request={site:0,previous:0};
const step=(a,r)=>{Object.assign(probe,point(0,a,r));observeBloom(probe,now+=120);};
const store={save(){}};
assert.equal(nightLog({nightLog:17}),0);
for(let j=0;j<=60;j++)step(Math.sin(j/6)*1.6);
assert(!lightBloom(store,probe,request,now),'backtracking');
for(let j=0;j<30;j++)step(j*.28,10);
assert(!lightBloom(store,probe,request,now),'too far');
for(let j=0;j<30;j++)step(j*.28,1);
assert(!lightBloom(store,probe,request,now),'too close');
for(let j=0;j<30;j++)step(j*1.32);
assert(!lightBloom(store,probe,request,now),'impossible jumps');
for(let j=0;j<30;j++)step(j*.28);
assert(!lightBloom(store,probe,request,now+3000),'expired');
assert(!lightBloom(store,probe,{...request,site:2},now),'wrong site');
assert(!lightBloom({save(){throw Error('fixture');}},probe,request,now),'rollback');
assert.equal(nightLog(probe.profile),0);
assert.equal(probe.profile.stars,0);
assert(lightBloom(store,probe,request,now));
assert(!lightBloom(store,probe,request,now),'duplicate');

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'night-web-'));
await writeFile(join(webRoot,'index.html'),'Night dive');
const accountsDir=await mkdtemp(join(tmpdir(),'night-accounts-'));
const seeds=['qa_moon','qa_sun'].map(username=>({username,password:'disposable night check'}));
const options={webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const peers=[];
async function until(test){
 for(let i=0;i<150;i++){if(test())return;await wait(30);}
 throw Error('Missing moon jelly update');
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
  if(m.type==='progress'&&m.action==='moonBloom')state.progress=m;
  if(m.type==='progress'&&m.action==='moonStart')state.started=m.moonStarts;
 });
 await once(ws,'open');
 state.send({type:'login',...seed});
 await until(()=>state.progress);
 state.pose=(site,a,nightDive=true,seaScooter)=>state.send({type:'move',zone:'reef',...point(site,a),nightDive,yaw:0,grounded:false,moving:true,seaScooter});
 state.act=async(site,ok=true,previous=state.progress.nightLog)=>{
  const old=state.progress;
  state.send({type:'progress',action:'moonBloom',previous,site,stars:99999,nightLog:15,arc:7});
  await until(()=>state.progress!==old);
  assert.equal(state.progress.ok,ok,'site '+site);
  assert.equal(state.progress.nightLog,ok?old.nightLog|(1<<site):old.nightLog);
 };
 state.circle=async(site,night=true,mount)=>{
  for(let k=0;k<=28;k++){
   state.pose(site,k*.227*(site%2?-1:1),night,mount);
   await wait(57);
  }
 };
 return state;
}
async function close(){
 for(const ws of peers.splice(0))ws.terminate();
 await server.close();
}
try{
 let a=await login(seeds[0]),b=await login(seeds[1]);
 b.pose(0,0,false);
 a.pose(0,0);
 await a.act(0,false);
 await until(()=>a.world?.players.some(p=>p.alias===seeds[1].username));
 await Promise.all([a.circle(2),b.circle(0,false)]);
 await b.act(0,false);
 await a.act(2);
 await a.act(2,false);
 await Promise.all([a.circle(0),b.circle(1,true,'boost')]);
 await b.act(1,false);
 await a.act(0);
 assert.equal(a.progress.stars,10);
 await close();
 server=await startLocalServer(options);
 a=await login(seeds[0]);
 b=await login(seeds[1]);
 assert.equal(a.progress.nightLog,5);
 assert.equal(b.progress.nightLog,0);
 for(const i of [3,1]){await a.circle(i);await a.act(i);}
 assert.equal(a.progress.nightLog,15);
 assert.equal(a.progress.stars,30);
 b.send({type:'move',zone:'dive_shop',x:0,y:0,z:0,yaw:0,grounded:true,moving:false});
 await until(()=>b.world?.presence?.some(p=>p.nightPrizes===15));
 assert(!b.world.presence.some(p=>'nightLog' in p));
 await close();
 server=await startLocalServer(options);
 a=await login(seeds[0]);
 assert.equal(a.progress.stars,30);
 assert.equal(a.progress.nightLog,15);
 console.log('PASS night circles both ways, mixed dives, invalid moves, failed save, four rewards, visitor shelf and two restarts');
 await close();
 // Keep the same accounts through a clock change and server restart.
 let phase='Day';
 const connected={...options,worldClock:()=>({phase,serverMs:1000,startMs:0,endMs:2000,nextEndMs:3000})};
 server=await startLocalServer(connected);
 b=await login(seeds[1]);
 await b.circle(0,true);
 await b.act(0,false);
 assert.equal(b.progress.moonStarts,0,'client cannot request a night sky');
 assert.equal(b.progress.stars,0);
 phase='Night';
 b.pose(0,0,false);
 await wait(120);
 b.pose(0,.4,false);
 await until(()=>b.started===1);
 a=await login(seeds[0]);
 a.pose(0,0,false);
 await until(()=>b.world?.players.some(p=>p.alias===seeds[0].username));
 phase='Sunrise';
 await b.circle(1,true);
 await b.act(1,false);
 assert.equal(b.progress.moonStarts,1);
 assert(b.world.players.some(p=>p.alias===seeds[0].username));
 await close();
 phase='Day';
 server=await startLocalServer(connected);
 b=await login(seeds[1]);
 assert.equal(b.progress.moonStarts,1);
 await b.act(0,false); // Eligibility survives, a completed lap is still required.
 await b.circle(0,false);
 await b.act(0);
 assert.equal(b.progress.moonStarts,0);
 assert.equal(b.progress.stars,5);
 phase='Night';
 await b.circle(0,true);
 await b.act(0,false,0);
 assert.equal(b.progress.stars,5);
 await close();
 server=await startLocalServer(connected);
 b=await login(seeds[1]);
 assert.deepEqual([b.progress.nightLog,b.progress.moonStarts,b.progress.stars],[1,0,5]);
 console.log('PASS night-only starts, dawn friend, locked second site, restart and daytime finish, no duplicate Stars');
}finally{await close();}
