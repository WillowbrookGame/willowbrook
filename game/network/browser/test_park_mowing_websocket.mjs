import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {fileURLToPath} from 'node:url';
import {mkdir,mkdtemp,rm,writeFile} from 'node:fs/promises';
import {once} from 'node:events';
import {setTimeout as pause} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {createParkMowing,parkReward,rules} from './park_mowing_progress.mjs';

const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const {WebSocket}=createRequire(join(source,'package.json'))('./vendor/ws');
const temp=await mkdtemp(join(tmpdir(),'willowbrook-mowing-'));
const accountsDir=join(temp,'accounts'),webRoot=join(temp,'web');
const file=join(accountsDir,'preview-accounts-v1.json');
await mkdir(webRoot);
await writeFile(join(webRoot,'index.html'),'<title>Disposable mowing fixture</title>');
const options={source,webRoot,accountsDir,port:0};
const seed={username:'mower',password:'disposable park mower password'};
const guest={username:'spectator',password:'disposable park guest password'};
const nowReal=Date.now;
let now=nowReal(), server;
const sockets=new Set();
const bay=[...rules.bay];
const request='a'.repeat(24), other='b'.repeat(24);
const msg=(operation,requestId=request,extra={})=>({type:'progress',action:'parkMowing',operation,request:requestId,...extra});
const pose=([x,z],moving=false)=>({type:'move',zone:'town',x,y:.04,z,yaw:0,moving,grounded:true});
const anchor=([x,z])=>({zone:'town',x,y:.04,z,grounded:true,updated:now});
async function open(login){
 const root='http://127.0.0.1:'+server.address.port;
 const ws=new WebSocket(root.replace('http','ws')+'/play',{origin:root});
 sockets.add(ws);ws.once('close',()=>sockets.delete(ws));ws.on('error',()=>{});
 const inbox=[];ws.on('message',buf=>{const m=JSON.parse(buf);if(m.type!=='world')inbox.push(m);});
 await once(ws,'open');
 async function take(f){
  for(let i=0;i<750;i++){const at=inbox.findIndex(f);if(at>=0)return inbox.splice(at,1)[0];await pause(4);}
  throw Error('Waiting for mowing reply timed out: '+JSON.stringify(inbox));
 }
 const send=m=>ws.send(JSON.stringify(m));
 send(login);
 return {ws,send,take,welcome:await take(m=>m.type==='welcome')};
}
const reply=(c,op)=>c.take(m=>m.type==='progress'&&m.action==='parkMowing'&&m.operation===op);
async function doAt(c,op,at=bay,id=request,extra={}){
 now+=180;c.send(pose(at));c.send(msg(op,id,extra));return reply(c,op);
}

// A continuous grid path with ordinary mower spacing, same lanes as the real
// Town geometry test. No submitted coverage counts or totals.
function traversal(visit){
 let prev=bay;
 const seek=(next,paint)=>{
  const [x,z]=next, [a,b]=prev, n=Math.max(1,Math.ceil(Math.hypot(x-a,z-b)/.42));
  for(let i=1;i<=n;i++)visit([a+(x-a)*i/n,b+(z-b)*i/n],paint);
  prev=next;
 };
 for(const z of [-29.25,-28.75,-28.25,-27.75,-27.25,-26.75,-26.25,-25.83,-22.13,-21.65,-21.15,-20.65,-20.15,-19.65,-19.15,-18.65]){
  for(const [a,b] of [[6.25,14],[17.68,25.43]]){
   seek([a,z],true);
   seek([b,z],true);
  }
 }
 seek(bay,true);
}
try{
 server=await startLocalServer({...options,seedAccounts:[seed,guest]});await server.close();server=null;
 const fixture=makeStore(file);
 const p=fixture.state.profiles[seed.username];
 p.jobMembership=['park'];p.classes.park={tier:2,paid:0};p.stars=30;
 p.work={name:'park',startedAt:15,completed:{park:5},taskRun:{id:'old',step:0,pending:null}};
 fixture.save();
 Date.now=()=>now;
 server=await startLocalServer(options);
 const a=await open({type:'login',...seed}),g=await open({type:'login',...guest});
 assert.equal(a.welcome.progress.parkMowingWork,true);
 assert.equal(a.welcome.progress.stars,30);
 assert.equal(a.welcome.progress.classes.park.reward,13);
 assert.equal(a.welcome.progress.jobs.current,null);
 assert.ok(a.welcome.progress.jobs.memberships.includes('park'));
 assert.ok(!a.welcome.progress.jobs.available.some(m=>m.job==='park'&&m.kind==='work'));
 assert.equal(makeStore(file).state.profiles[seed.username].work.completed.park,5);
 a.send(pose([16,-24]));
 a.send({type:'progress',action:'jobs',operation:'interact',job:'park'});
 assert.equal((await a.take(m=>m.type==='progress'&&m.action==='jobs')).ok,false);
 assert.equal((await doAt(g,'start')).ok,false);
 assert.equal((await doAt(a,'start',[8,-27])).ok,false);
 assert.equal((await doAt(a,'start',bay,other)).earned,0);
 assert.equal((await doAt(a,'finish',bay,other)).ok,false);
 assert.equal((await doAt(a,'finish',[1,-16],other)).ok,false);
 a.send(msg('end',other));
 assert.equal((await doAt(a,'finish',bay,other)).stars,30);
 assert.equal((await doAt(a,'start')).earned,0);
 const steps=[];traversal((at)=>steps.push(at));
 for(let i=0;i<steps.length;i++){
  const at=steps[i];
  now+=105;a.send(pose(at,true));a.send(msg('cut',request,{points:[at]}));
  // Let the router run each logical packet pair at consecutive times.
  await pause(2);
 }
 assert.equal((await doAt(a,'finish',[10,-28])).ok,false);
 const paid=await doAt(a,'finish',[1,-16]);
 if(process.env.WILLOWBROOK_TEST_PARK_PACKET)await writeFile(process.env.WILLOWBROOK_TEST_PARK_PACKET,JSON.stringify(paid));
 assert.deepEqual([paid.ok,paid.earned,paid.stars],[true,13,43],JSON.stringify(paid));
 assert.equal((await doAt(a,'finish')).stars,43);
 const token=a.welcome.session;
 for(const ws of sockets)ws.terminate();
 await server.close();server=await startLocalServer(options);
 const resumed=await open({type:'resume',session:token});
 assert.equal(resumed.welcome.progress.stars,43);
 assert.equal((await doAt(resumed,'finish')).stars,43);
 const isolated=await open({type:'resume',session:g.welcome.session});
 assert.equal((await doAt(isolated,'finish')).ok,false);
 assert.equal(isolated.welcome.progress.stars,g.welcome.progress.stars);
 const saved=makeStore(file,{retirePark:true}).state.profiles[seed.username];
 assert.deepEqual(saved.parkMowingReceipts,[{request,earned:13}]);
 assert.deepEqual([0,1,2,3].map(tier=>parkReward({park:{tier}})),[8,10,13,15]);

 const mock={...saved,stars:43,work:{name:null,completed:{park:5}},classes:{park:{tier:3}}};
 let fail=true;const local=createParkMowing({save(){if(fail)throw Error('fixture disk failure');}});
 const peer={profile:mock,...anchor(bay)};
 assert.equal(local.apply(peer,msg('start',other),now).earned,0);
 traversal((at)=>{now+=105;Object.assign(peer,anchor(at));assert.deepEqual(local.apply(peer,msg('cut',other,{points:[at]}),now),{silent:true});});
 assert.equal(local.apply(peer,msg('finish',other),now).retry,true);
 assert.equal(mock.stars,43);assert.equal(mock.work.completed.park,5);assert.equal(mock.parkMowingReceipts.length,1);
 fail=false;assert.equal(local.apply(peer,msg('finish',other),now).earned,15);assert.equal(mock.stars,58);
 assert.equal(local.apply(peer,msg('finish',other),now).earned,15);assert.equal(mock.stars,58);
 console.log('PASS Park WebSocket wallet: full coverage required, walk-away and bay payouts, class rates, one durable credit after restart, account isolation, rollback and retry.');
}finally{
 Date.now=nowReal;
 for(const ws of sockets)ws.terminate();
 await server?.close();await rm(temp,{recursive:true,force:true});
}
