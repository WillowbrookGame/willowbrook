import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as delay} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {createSkateProgress,EMPTY_SKATE} from './skate_progress.mjs';
import {selectRuntime} from './runtime_source.mjs';
const {WebSocket}=(await selectRuntime()).webSockets();

const dir=await mkdtemp(join(tmpdir(),'willowbrook-skate-account-test-'));
const file=join(dir,'preview-accounts-v1.json');
const password='disposable-skate-password';
const clients=new Set();
let server;
const base={...EMPTY_SKATE,started:true,parts:7,board:'maple_starter',claimed:true,lesson:true};
const reset={epoch:1,progress:EMPTY_SKATE};
async function stop(){
 for(const ws of clients)ws.close();
 clients.clear();
 if(server){await server.close();server=null;}
}
async function connect(name){
 const host='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+host+'/play',{origin:'http://'+host});
 clients.add(ws);
 const rows=[];
 ws.addEventListener('message',event=>rows.push(JSON.parse(event.data)));
 await Promise.race([
  new Promise((ok,no)=>{ws.addEventListener('open',ok,{once:true});ws.addEventListener('error',no,{once:true});}),
  delay(4000).then(()=>{throw Error('WebSocket did not open');}),
 ]);
 const send=m=>ws.send(JSON.stringify(m));
 const take=async fn=>{
  for(let i=0;i<240;i++){
   const found=rows.findIndex(fn);
   if(found>=0)return rows.splice(found,1)[0];
   await delay(15);
  }
  throw Error('Missing skate packet');
 };
 send({type:'login',username:name,password});
 const welcome=await take(m=>m.type==='welcome');
 const next=()=>take(m=>m.type==='progress'&&m.action==='skateQuest');
 const sync=async (skate,epoch=0)=>{send({type:'progress',action:'skateQuest',operation:'sync',skate,epoch});return next();};
 return {welcome,sync,next,rows};
}
try{
 server=await startLocalServer({accountsDir:dir,seedAccounts:['alice','bob'].map(username=>({username,password})),port:0});
 let a=await connect('alice'), b=await connect('bob');
 assert.deepEqual(a.welcome.progress.skateQuest,{epoch:0,progress:EMPTY_SKATE});
 assert.equal((await a.sync({...EMPTY_SKATE,permit:true})).ok,false,'reject out-of-order flags');
 assert.equal((await a.sync({...EMPTY_SKATE,parts:8})).ok,false,'reject unknown part bits');
 assert.equal((await a.sync({...base,tricks:1})).ok,true);
 const second=await connect('alice'); // Signing in elsewhere replaces the old session.
 assert.equal(second.welcome.progress.skateQuest.progress.tricks,1,'another device on this account sees the save');
 assert.equal((await second.sync({...base,tricks:64})).skateQuest.progress.tricks,65,'merge distinct trick sets');
 assert.equal((await second.sync({...base,tricks:511,certificate:true,permit:true})).skateQuest.progress.permit,true);
 assert.equal((await second.sync({...base,tricks:64})).skateQuest.progress.permit,true,'stale write cannot undo a permit');
 assert.equal(b.rows.filter(row=>row.action==='skateQuest').length,0,'other accounts receive no progress broadcast');
 await stop();
 server=await startLocalServer({accountsDir:dir,port:0});
 a=await connect('alice');b=await connect('bob');
 assert.equal(a.welcome.progress.skateQuest.progress.tricks,511,'account progress survives restart and a fresh login');
 assert.deepEqual(b.welcome.progress.skateQuest,{epoch:0,progress:EMPTY_SKATE});
 await stop();
 const doc=JSON.parse(await readFile(file,'utf8'));
 doc.profiles.alice.skateQuest=reset; // Simulate an operator reset in this disposable store.
 await writeFile(file,JSON.stringify(doc));
 server=await startLocalServer({accountsDir:dir,port:0});
 a=await connect('alice');
 assert.deepEqual(a.welcome.progress.skateQuest,reset);
 const rejected=await a.sync({...base,tricks:511,certificate:true,permit:true});
 assert.equal(rejected.ok,false);
 assert.deepEqual(rejected.skateQuest,reset,'pre-reset client state cannot resurrect progress');
 assert.equal((await a.sync({...EMPTY_SKATE,started:true},1)).skateQuest.progress.started,true,'a new hunt can be started');
 const saved=JSON.parse(await readFile(file,'utf8'));
 assert.equal(saved.profiles.alice.stars,doc.profiles.alice.stars,'reset does not touch Stars');
 assert.deepEqual(saved.homes,doc.homes,'reset does not touch homes');
 assert.equal(saved.profiles.bob.skateQuest,undefined,'reset and migration are scoped to the selected account');
 const profile={username:'offline',stars:17};
 const failing=createSkateProgress({save(){throw Error('fixture write failure');}});
 assert.equal(failing.apply(profile,{operation:'sync',epoch:0,skate:base}).ok,false);
 assert.deepEqual(profile,{username:'offline',stars:17},'failed write restores prior in-memory state');
 console.log('PASS account-backed skate save: validation, cross-device merge, isolation, restart, and stale reset protection.');
}finally{await stop();await rm(dir,{recursive:true,force:true});}
