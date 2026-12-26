import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';
import {runner,move,advance} from './mail_dash.mjs';

const {WebSocket}=(await selectRuntime()).webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-dash-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-dash-web-'));
const seed={username:'dash_pilot',password:'disposable mail fixture'};
const options={port:0,accountsDir,webRoot};
let server,ws;
const send=m=>ws.send(JSON.stringify(m));
const box=[];
async function take(type){
 for(let i=0;i<200;i++){
  const j=box.findIndex(m=>m.type===type);
  if(j>=0)return box.splice(j,1)[0];
  await wait(15);
 }
 throw Error('No '+type+' reply');
}
async function login(){
 const origin='http://127.0.0.1:'+server.address.port;
 ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 ws.on('message',data=>{
  const m=JSON.parse(data);
  if(m.type!=='world')box.push(m);
 });
 await once(ws,'open');
 send({type:'login',...seed});
 return (await take('welcome')).progress.stars;
}
try{
 await writeFile(join(webRoot,'index.html'),'<title>Dash fixture</title>');
 server=await startLocalServer({...options,seedAccounts:[seed]});
 const before=await login();
 send({type:'mailDash',action:'begin',mode:'solo'});
 const {id,course}=await take('mailDash');
 const start=Date.now();
 const r=runner(course);
 let from=0,keys=[],packet;
 const press=c=>{keys.push([r.tick,c]);move(r,c);};
 while(r.row<14){
  if(r.sub===5||r.sub===18){
   if(r.lane!==r.upcoming.lane)press(r.lane<r.upcoming.lane?'r':'l');
  }
  if(r.period-r.sub===21){
   const obstacle=r.upcoming.blocks[r.lane];
   if(obstacle==='hop')press('u');
   if(obstacle==='duck')press('d');
  }
  advance(r);
  assert.ok(!r.crashed);
  if(r.tick-from>=90||r.row===14){
   packet={type:'mailDash',action:'step',id,from,to:r.tick,keys,end:r.row===14,stars:9999};
   await wait(Math.max(0,start+r.tick*1000/60-Date.now()));
   send(packet);
   from=r.tick;keys=[];
  }
 }
 const earned=await take('mailDash');
 assert.equal(earned.earned,3);
 assert.equal(earned.stars,before+3);
 send(packet);
 assert.equal((await take('mailDash')).ok,false);
 ws.terminate();
 await server.close();
 server=await startLocalServer(options);
 assert.equal(await login(),before+3);
 send({type:'mailDash',action:'card'});
 const card=await take('mailDash');
 assert.equal(card.daily,1);
 assert.equal(card.total,1);
 assert.equal(card.letters,r.letters);
 const disk=JSON.parse(await readFile(join(accountsDir,'preview-accounts-v1.json'),'utf8'));
 assert.equal(disk.profiles[seed.username].stars,before+3);
 console.log('PASS Dash authenticated host, wallet, duplicate receipt and restart');
}finally{
 ws?.terminate();
 await server?.close();
 await rm(accountsDir,{recursive:true,force:true});
 await rm(webRoot,{recursive:true,force:true});
}
