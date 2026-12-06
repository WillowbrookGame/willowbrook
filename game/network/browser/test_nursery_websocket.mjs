import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {fileURLToPath} from 'node:url';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {once} from 'node:events';
import {setTimeout as delay} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {createNurseryProgress} from './nursery_progress.mjs';
import {nurseryPotting} from './standalone-runtime/public/job-tasks.js';

const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const {WebSocket}=createRequire(join(source,'package.json'))('./vendor/ws');
const seed={username:'nursery_socket',password:'disposable nursery socket password'};
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-nursery-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-nursery-web-'));
await writeFile(join(webRoot,'index.html'),'<title>Disposable nursery fixture</title>');
const file=join(accountsDir,'preview-accounts-v1.json');
const options={source,port:0,accountsDir,webRoot};
let server=await startLocalServer({...options,seedAccounts:[seed]});
await server.close();
const fixture=makeStore(file);
const p=fixture.state.profiles[seed.username];
p.jobMembership=['nursery'];
p.work={name:'nursery',startedAt:15,completed:{nursery:5},taskRun:{id:'old',step:0,pending:null}};
p.classes.nursery={tier:1,paid:3};
p.stars=19;
fixture.save();
server=await startLocalServer(options);
let ws;
async function connect(login){
 const origin='http://127.0.0.1:'+server.address.port;
 const socket=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 ws=socket;
 const inbox=[];
 socket.on('message',buf=>{const m=JSON.parse(buf);if(m.type!=='world')inbox.push(m);});
 await once(socket,'open');
 const send=m=>socket.send(JSON.stringify(m));
 async function take(f){
  for(let i=0;i<150;i++){const j=inbox.findIndex(f);if(j>=0)return inbox.splice(j,1)[0];await delay(20);}
  throw Error('Waiting for nursery reply timed out');
 }
 send(login);
 return {send,take,welcome:await take(m=>m.type==='welcome')};
}
const at={type:'move',zone:'town',x:-23,y:.05,z:49.65,yaw:0,moving:false,grounded:true};
const first='a'.repeat(24), second='b'.repeat(24);
try{
 const a=await connect({type:'login',...seed});
 assert.equal(a.welcome.progress.nurseryPotting,true);
 assert.equal(a.welcome.progress.stars,19);
 assert.equal(a.welcome.progress.jobs.current,null);
 assert.ok(a.welcome.progress.jobs.memberships.includes('nursery'));
 assert.ok(!a.welcome.progress.jobs.available.some(m=>m.job==='nursery'));
 a.send(at);
 a.send({type:'progress',action:'jobs',operation:'interact',job:'nursery'});
 assert.equal((await a.take(m=>m.type==='progress'&&m.action==='jobs')).ok,false);
 const cmd=async(conn,operation,detail,move=at)=>{
  // Give the shared 30ms pose throttle time to accept the fixture's next position.
  await delay(45);
  conn.send(move);
  conn.send({type:'progress',action:'nursery',operation,...detail});
  return conn.take(m=>m.type==='progress'&&m.action==='nursery'&&m.operation===operation);
 };
 const remote=await cmd(a,'start',{request:first},{...at,x:0});
 assert.equal(remote.ok,false);
 const opened=await cmd(a,'start',{request:first});
 assert.equal(opened.ok,true,opened.error);
 assert.equal((await cmd(a,'start',{request:first})).order,opened.order);
 const details={order:opened.order};
 assert.equal((await cmd(a,'serve',details)).ok,false);
 assert.equal((await cmd(a,'step',{...details,step:2})).ok,false);
 for(let i=1;i<=4;i++){
  await delay(125);
  const r=await cmd(a,'step',{...details,step:i});
  assert.equal(r.step,i,r.error);
  assert.equal(r.stars,19);
 }
 const earned=await cmd(a,'serve',details);
 assert.equal(earned.stars,20);assert.equal(earned.earned,1);
 assert.equal((await cmd(a,'serve',details)).stars,20);
 const open2=await cmd(a,'start',{request:second});
 assert.equal(open2.ok,true,open2.error);
 assert.notEqual(open2.order,opened.order);
 a.send({type:'progress',action:'nursery',operation:'end',request:second});
 await delay(50);
 ws.close();await once(ws,'close');await server.close();
 server=await startLocalServer(options);
 const b=await connect({type:'resume',session:a.welcome.session});
 assert.equal(b.welcome.progress.stars,20);
 const replay=await cmd(b,'serve',details);
 assert.equal(replay.stars,20);assert.equal(replay.earned,1);
 const saved=makeStore(file).state.profiles[seed.username];
 assert.equal(saved.work.completed.nursery,5);
 assert.deepEqual(saved.classes.nursery,{tier:1,paid:3});
 assert.equal(saved.nurseryReceipts.length,1);
 if(process.env.WB_NURSERY_CAPTURE){
  await writeFile(join(process.env.WB_NURSERY_CAPTURE,'nursery-start.json'),JSON.stringify(opened));
  await writeFile(join(process.env.WB_NURSERY_CAPTURE,'nursery-paid.json'),JSON.stringify(earned));
 }
 const disk=Object.assign(makeStore(file,{retireNursery:true}),{accountFile:file});
 const local=disk.state.profiles[seed.username];
 const service=createNurseryProgress(disk,nurseryPotting);
 const peer={...at,profile:local};
 const call=(operation,detail,now=1000)=>service.apply({...peer,updated:now},{operation,...detail},now);
 const has=local.jobMembership;
 local.jobMembership=[];
 assert.ok(call('start',{request:first}).error);
 local.jobMembership=has;
 const owner={...peer,updated:1000};
 const invoke=(operation,payload,time)=>{
  owner.updated=time;
  return service.apply(owner,{operation,...payload},time);
 };
 const order=invoke('start',{request:first},1000).order;
 for(let step=1;step<=4;step++) assert.equal(invoke('step',{order,step},1000+step*120).step,step);
 const save=disk.save;
 disk.save=()=>{throw Error('fixture write failure');};
 assert.equal(invoke('serve',{order},2000).retry,true);
 assert.equal(local.stars,20);
 disk.save=save;
 assert.equal(invoke('serve',{order},2200).earned,1);
 assert.equal(makeStore(file).state.profiles[seed.username].stars,21);
 console.log('PASS nursery WebSocket: hired accounts, correct location/step order, one-Star handoff, save retry, restart and preserved legacy history.');
}finally{ws?.terminate();await server.close();}
