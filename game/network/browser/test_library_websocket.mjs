import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {fileURLToPath} from 'node:url';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {once} from 'node:events';
import {setTimeout as delay} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {makeStore,workReward} from './standalone-runtime/world-store.mjs';
import {createLibraryProgress} from './library_progress.mjs';

const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const {WebSocket}=createRequire(join(source,'package.json'))('./vendor/ws');
const seed={username:'library_socket',password:'disposable library socket password'};
const guest={username:'library_guest',password:'disposable library guest password'};
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-library-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-library-web-'));
await writeFile(join(webRoot,'index.html'),'<title>Disposable library fixture</title>');
const file=join(accountsDir,'preview-accounts-v1.json');
const options={source,port:0,accountsDir,webRoot};
let server=await startLocalServer({...options,seedAccounts:[seed,guest]});
await server.close();
const fixture=makeStore(file);
const player=fixture.state.profiles[seed.username];
player.jobMembership=['library'];
player.work={name:'library',startedAt:15,completed:{library:5},taskRun:{id:'old',step:0,pending:null}};
player.stars=19;
fixture.save();
server=await startLocalServer(options);
const sockets=new Set();
async function connect(login){
 const origin='http://127.0.0.1:'+server.address.port;
 const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 sockets.add(ws);ws.once('close',()=>sockets.delete(ws));
 const inbox=[];ws.on('message',buf=>{const m=JSON.parse(buf);if(m.type!=='world')inbox.push(m);});
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 async function take(f){
  for(let i=0;i<150;i++){const j=inbox.findIndex(f);if(j>=0)return inbox.splice(j,1)[0];await delay(20);}
  throw Error('Waiting for Library reply timed out');
 }
 send(login);
 return {send,take,welcome:await take(m=>m.type==='welcome')};
}
async function restart(){
 for(const ws of sockets)ws.terminate();
 await server.close();
 server=await startLocalServer(options);
}
const pose={type:'move',zone:'library',x:-2.8,y:.05,z:4.15,yaw:0,moving:false,grounded:true};
const shelf=i=>({...pose,x:i===0?-3.8:3.8,z:-4.60});
const sequence=[0,1,0], first='a'.repeat(24), second='b'.repeat(24);
async function cmd(conn,operation,index,request=first,move){
 const isPick=operation==='pick';
 await delay(45);
 conn.send(move??(isPick?pose:shelf(sequence[index])));
 conn.send({type:'progress',action:'libraryShelf',request,operation,index,pattern:0,...(isPick?{}:{shelf:sequence[index]})});
 return conn.take(m=>m.type==='progress'&&m.action==='libraryShelf'&&m.operation===operation);
}
try{
 const a=await connect({type:'login',...seed});
 const g=await connect({type:'login',...guest});
 assert.equal(a.welcome.progress.libraryShelving,true);
 assert.equal(a.welcome.progress.stars,19);
 assert.equal(a.welcome.progress.jobs.current,null);
 assert.ok(a.welcome.progress.jobs.memberships.includes('library'));
 assert.ok(!a.welcome.progress.jobs.available.some(m=>m.job==='library'));
 assert.equal(makeStore(file).state.profiles[seed.username].work.completed.library,5);
 a.send(pose);
 a.send({type:'progress',action:'jobs',operation:'interact',job:'library'});
 assert.equal((await a.take(m=>m.type==='progress'&&m.action==='jobs')).ok,false);
 assert.equal((await cmd(g,'pick',0)).ok,false);
 assert.equal((await cmd(a,'pick',0,first,shelf(0))).ok,false);
 assert.equal((await cmd(a,'shelve',2)).ok,false);
 const picked=await cmd(a,'pick',0);
 assert.equal(picked.ok,true,picked.error);
 assert.equal((await cmd(a,'pick',0)).ok,true);
 assert.equal((await cmd(a,'shelve',0,first,shelf(1))).ok,false);
 await restart();
 const b=await connect({type:'resume',session:a.welcome.session});
 assert.equal(b.welcome.progress.stars,19);
 assert.equal((await cmd(b,'pick',0)).ok,true,'Confirmed first book survived restart');
 let paid;
 for(let i=0;i<3;i++){
  if(i){
   await delay(305);
   const p=await cmd(b,'pick',i);assert.equal(p.ok,true,p.error);
  }
  await delay(305);
  const result=await cmd(b,'shelve',i);
  assert.equal(result.ok,true,result.error);
  assert.equal(result.stars,i===2?22:19);
  assert.equal(result.earned,i===2?3:0);
  if(i===2)paid=result;
 }
 assert.equal((await cmd(b,'shelve',2)).stars,22);
 await restart();
 const c=await connect({type:'resume',session:a.welcome.session});
 assert.equal(c.welcome.progress.stars,22);
 assert.equal((await cmd(c,'shelve',2)).earned,3);
 const isolated=await connect({type:'resume',session:g.welcome.session});
 assert.equal((await cmd(isolated,'shelve',2)).ok,false);
 assert.equal(isolated.welcome.progress.stars,g.welcome.progress.stars);
 const disk=Object.assign(makeStore(file,{retireLibrary:true}),{accountFile:file});
 const p=disk.state.profiles[seed.username];
 assert.equal(p.libraryReceipts.length,1);
 assert.ok(p.work.completed.library>5);
 p.classes.library={tier:1,paid:0};
 const service=createLibraryProgress(disk,workReward);
 function call(operation,index,now){
  const pick=operation==='pick';
  const peer={...(pick?pose:shelf(sequence[index])),profile:p,updated:now};
  return service.apply(peer,{operation,index,pattern:0,request:second,...(pick?{}:{shelf:sequence[index]})},now);
 }
 for(let i=0;i<5;i++)assert.equal(call(i%2?'shelve':'pick',Math.floor(i/2),1000+i*400).earned,0);
 const save=disk.save;
 disk.save=()=>{throw Error('fixture save failure');};
 assert.ok(call('shelve',2,3000).error);
 assert.equal(p.stars,22);
 assert.equal(p.libraryCart.step,5);
 disk.save=save;
 assert.equal(call('shelve',2,3100).earned,5);
 assert.equal(makeStore(file).state.profiles[seed.username].stars,27);
 if(process.env.WB_LIBRARY_CAPTURE){
  await writeFile(join(process.env.WB_LIBRARY_CAPTURE,'library-picked.json'),JSON.stringify(picked));
  await writeFile(join(process.env.WB_LIBRARY_CAPTURE,'library-paid.json'),JSON.stringify(paid));
 }
 console.log('PASS Library WebSocket: hiring, cart/shelf order, no partial pay, class bonus, isolated accounts, safe save retry, and payouts after restart.');
}finally{for(const ws of sockets)ws.terminate();await server.close();}

