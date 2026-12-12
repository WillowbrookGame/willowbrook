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
import {createSalonProgress} from './salon_progress.mjs';

const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const {WebSocket}=createRequire(join(source,'package.json'))('./vendor/ws');
const seed={username:'salon_socket',password:'disposable salon socket password'};
const guest={username:'salon_guest',password:'disposable salon guest password'};
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-salon-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-salon-web-'));
await writeFile(join(webRoot,'index.html'),'<title>Disposable salon fixture</title>');
const file=join(accountsDir,'preview-accounts-v1.json');
const options={source,port:0,accountsDir,webRoot};
let server=await startLocalServer({...options,seedAccounts:[seed,guest]});
await server.close();
const fixture=makeStore(file);
const player=fixture.state.profiles[seed.username];
player.jobMembership=['salon'];
player.work={name:'salon',startedAt:15,completed:{salon:5},taskRun:{id:'old',step:0,pending:null}};
player.stars=19;
fixture.save();
server=await startLocalServer(options);
const sockets=new Set();
async function connect(login){
 const origin='http://127.0.0.1:'+server.address.port;
 const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 sockets.add(ws);
 ws.once('close',()=>sockets.delete(ws));
 const inbox=[];
 ws.on('message',buf=>{const m=JSON.parse(buf);if(m.type!=='world')inbox.push(m);});
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 async function take(f){
  for(let i=0;i<150;i++){const j=inbox.findIndex(f);if(j>=0)return inbox.splice(j,1)[0];await delay(20);}
  throw Error('Waiting for salon reply timed out');
 }
 send(login);
 return {ws,send,take,welcome:await take(m=>m.type==='welcome')};
}
const at={type:'move',zone:'salon',x:5.10,y:.05,z:-1.89,yaw:0,moving:false,grounded:true};
const first='a'.repeat(24),second='b'.repeat(24),third='c'.repeat(24);
const shape=(step,tool,target)=>({step,tool,target});
async function cmd(conn,operation,request,detail={},move=at){
 await delay(45);
 conn.send(move);
 conn.send({type:'progress',action:'salon',request,operation,...detail});
 return conn.take(m=>m.type==='progress'&&m.action==='salon'&&m.operation===operation);
}
try{
 const a=await connect({type:'login',...seed});
 const g=await connect({type:'login',...guest});
 assert.equal(a.welcome.progress.salonStyling,true);
 assert.equal(a.welcome.progress.stars,19);
 assert.equal(a.welcome.progress.jobs.current,null);
 assert.ok(a.welcome.progress.jobs.memberships.includes('salon'));
 assert.ok(!a.welcome.progress.jobs.available.some(m=>m.job==='salon'));
 a.send(at);
 a.send({type:'progress',action:'jobs',operation:'interact',job:'salon'});
 assert.equal((await a.take(m=>m.type==='progress'&&m.action==='jobs')).ok,false);
 const ribbon={kind:'ribbon',color:1};
 assert.equal((await cmd(g,'start',first,ribbon)).ok,false);
 assert.equal((await cmd(a,'start',first,ribbon,{...at,x:0})).ok,false);
 const opened=await cmd(a,'start',first,ribbon);
 assert.equal(opened.ok,true,opened.error);
 assert.equal((await cmd(a,'finish',first)).ok,false);
 assert.equal((await cmd(a,'step',first,shape(2,'brush',1))).ok,false);
 for(let i=1;i<=3;i++){
  await delay(125);
  const r=await cmd(a,'step',first,shape(i,'brush',i-1));
  assert.equal(r.step,i,r.error);
  assert.equal(r.stars,19);
 }
 assert.equal((await cmd(a,'step',first,shape(3,'brush',2))).step,3);
 assert.equal((await cmd(a,'step',first,shape(4,'ribbon',0))).ok,false);
 assert.equal((await cmd(a,'step',first,shape(4,'ribbon',1))).step,4);
 const paid=await cmd(a,'finish',first);
 assert.equal(paid.earned,1);assert.equal(paid.stars,20);
 assert.equal((await cmd(a,'finish',first)).stars,20);
 assert.equal((await cmd(g,'finish',first)).ok,false);
 const trim={kind:'trim',color:1};
 assert.equal((await cmd(a,'start',second,trim)).ok,true);
 for(const [i,target] of [1,0,2,2,0,1].entries()){
  await delay(125);
  const r=await cmd(a,'step',second,shape(i+1,i<3?'brush':'scissors',target));
  assert.equal(r.step,i+1,r.error);
 }
 assert.equal((await cmd(a,'finish',second)).stars,21);
 for(const ws of sockets)ws.terminate();
 await server.close();
 server=await startLocalServer(options);
 const b=await connect({type:'resume',session:a.welcome.session});
 assert.equal(b.welcome.progress.stars,21);
 assert.equal((await cmd(b,'finish',first)).stars,21);
 assert.equal((await cmd(b,'start',second,trim)).complete,true);
 const disk=Object.assign(makeStore(file,{retireSalon:true}),{accountFile:file});
 const p=disk.state.profiles[seed.username];
 assert.equal(p.work.completed.salon,5);
 assert.equal(p.salonReceipts.length,2);
 const service=createSalonProgress(disk),peer={...at,profile:p};
 const invoke=(operation,detail,now)=>{peer.updated=now;return service.apply(peer,{operation,request:third,...detail},now);};
 assert.equal(invoke('start',ribbon,1000).step,0);
 assert.equal(invoke('step',shape(1,'brush',0),1120).step,1);
 assert.ok(invoke('step',shape(2,'brush',0),1240).error);
 for(let step=2;step<=4;step++)assert.equal(invoke('step',shape(step,step<4?'brush':'ribbon',step<4?step-1:1),1120+step*120).step,step);
 const save=disk.save;
 disk.save=()=>{throw Error('fixture save failure');};
 assert.equal(invoke('finish',{},1800).retry,true);
 assert.equal(p.stars,21);
 disk.save=save;
 assert.equal(invoke('finish',{},2000).earned,1);
 assert.equal(makeStore(file).state.profiles[seed.username].stars,22);
 if(process.env.WB_SALON_CAPTURE){
  await writeFile(join(process.env.WB_SALON_CAPTURE,'salon-start.json'),JSON.stringify(opened));
  await writeFile(join(process.env.WB_SALON_CAPTURE,'salon-paid.json'),JSON.stringify(paid));
 }
 console.log('PASS Salon WebSocket: both styles earn one Star, isolated accounts, correct chair/tools, retirement, safe retry and restart.');
}finally{for(const ws of sockets)ws.terminate();await server.close();}

