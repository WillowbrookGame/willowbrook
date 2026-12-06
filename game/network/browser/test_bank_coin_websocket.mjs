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
import {createBankCoinProgress} from './bank_coin_progress.mjs';
import {readFileSync} from 'node:fs';

const rules=JSON.parse(readFileSync(new URL('../../bank/coin_rounds.json',import.meta.url),'utf8'));
const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const {WebSocket}=createRequire(join(source,'package.json'))('./vendor/ws');
const seed={username:'bank_socket',password:'disposable bank socket password'};
const guest={username:'bank_guest',password:'disposable bank guest password'};
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-bank-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-bank-web-'));
await writeFile(join(webRoot,'index.html'),'<title>Disposable Bank fixture</title>');
const file=join(accountsDir,'preview-accounts-v1.json');
const options={source,port:0,accountsDir,webRoot};
let server=await startLocalServer({...options,seedAccounts:[seed,guest]});
await server.close();
const fixture=makeStore(file);
const player=fixture.state.profiles[seed.username];
player.jobMembership=['bank'];
player.work={name:'bank',startedAt:15,completed:{bank:5},taskRun:{id:'old',step:0,pending:null}};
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
  throw Error('Waiting for Bank reply timed out');
 }
 send(login);
 return {send,take,welcome:await take(m=>m.type==='welcome')};
}
const pose={type:'move',zone:'bank',x:-3,y:.05,z:4.4,yaw:0,moving:false,grounded:true};
const first='a'.repeat(24), second='b'.repeat(24);
const counts=[0,2,0,0,0,0];
async function finish(client,overrides={},at=pose){
 await delay(45);
 client.send(at);
 client.send({type:'progress',action:'bankCoins',operation:'finish',request:first,round:0,sort:rules.patterns[0],cash:counts,...overrides});
 return client.take(m=>m.type==='progress'&&m.action==='bankCoins');
}
try{
 const a=await connect({type:'login',...seed});
 const g=await connect({type:'login',...guest});
 assert.equal(a.welcome.progress.bankCoinWork,true);
 assert.equal(a.welcome.progress.stars,19);
 assert.equal(a.welcome.progress.jobs.current,null);
 assert.ok(a.welcome.progress.jobs.memberships.includes('bank'));
 assert.ok(!a.welcome.progress.jobs.available.some(m=>m.job==='bank'));
 assert.equal(makeStore(file).state.profiles[seed.username].work.completed.bank,5);
 a.send(pose);
 a.send({type:'progress',action:'jobs',operation:'interact',job:'bank'});
 assert.equal((await a.take(m=>m.type==='progress'&&m.action==='jobs')).ok,false);
 assert.equal((await finish(g)).ok,false);
 assert.equal((await finish(a,{}, {...pose,x:0,z:-3})).ok,false);
 assert.equal((await finish(a,{sort:[0,0,0,0,0,0]})).ok,false);
 const under=await finish(a,{cash:[0,1,0,0,0,0]});
 assert.equal(under.error,'That’s not enough. Try again.');assert.equal(under.stars,19);
 const over=await finish(a,{cash:[0,0,0,1,0,0]});
 assert.equal(over.error,'That’s too much. Try again.');assert.equal(over.stars,19);
 const paid=await finish(a);
 assert.equal(paid.earned,3);assert.equal(paid.stars,22);
 assert.equal((await finish(a)).stars,22);
 for(const ws of sockets)ws.terminate();
 await server.close();server=await startLocalServer(options);
 const resumed=await connect({type:'resume',session:a.welcome.session});
 assert.equal(resumed.welcome.progress.stars,22);
 assert.equal((await finish(resumed)).stars,22);
 assert.equal((await finish(resumed,{round:1,sort:rules.patterns[1],cash:[0,0,0,1,1,0]})).ok,false);
 const isolated=await connect({type:'resume',session:g.welcome.session});
 assert.equal((await finish(isolated)).ok,false);
 assert.equal(isolated.welcome.progress.stars,g.welcome.progress.stars);
 const disk=Object.assign(makeStore(file,{retireBank:true}),{accountFile:file});
 const p=disk.state.profiles[seed.username];
 assert.equal(p.bankCoinReceipts.length,1);
 p.classes.bank={tier:2,paid:0};
 const service=createBankCoinProgress(disk,workReward);
 const call=now=>service.apply({...pose,profile:p,updated:now},{operation:'finish',request:second,round:1,sort:rules.patterns[1],cash:[0,0,0,1,1,0]},now);
 const save=disk.save;
 disk.save=()=>{throw Error('fixture save failure');};
 assert.ok(call(1000).error);
 assert.equal(p.stars,22);
 disk.save=save;
 assert.equal(call(1200).earned,8);
 assert.equal(makeStore(file).state.profiles[seed.username].stars,30);
 if(process.env.WB_BANK_CAPTURE){
   await writeFile(join(process.env.WB_BANK_CAPTURE,'bank-paid.json'),JSON.stringify(paid));
 }
 console.log('PASS Bank counter WebSocket: exact change, sort, hiring, account isolation, legacy retirement, class bonus, and saved Stars across retry and restart.');
}finally{for(const ws of sockets)ws.terminate();await server.close();}
