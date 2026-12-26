import assert from 'node:assert/strict';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {readFileSync} from 'node:fs';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {selectRuntime} from './runtime_source.mjs';
import {tinyAction,tinyState} from './tiny.mjs';
import {startLocalServer} from './server.mjs';

const {WebSocket}=(await selectRuntime()).webSockets();
const trail=JSON.parse(readFileSync(new URL('../../tiny/trail.json',import.meta.url)));
const tmp=await mkdtemp(join(tmpdir(),'tiny-trials-'));
const webRoot=await mkdtemp(join(tmpdir(),'tiny-web-'));
await writeFile(join(webRoot,'index.html'),'Test');
const seeds=['fern','pollen','sky'].map(username=>({username,password:'tiny disposable playtest'}));
const options={port:0,accountsDir:tmp,webRoot,enableHideSeek:true};
const sockets=[];
let server=await startLocalServer({...options,seedAccounts:seeds});
async function connect(index){
 const host='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+host+'/play',{origin:'http://'+host});
 sockets.push(ws);
 let last,login;
 ws.on('message',b=>{
  const m=JSON.parse(b);
  if(m.type==='world')last=m;
  if(m.type==='welcome')login=m;
 });
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 const until=async(predicate)=>{
  for(let i=0;i<200;i++){
   if(last&&predicate(last))return last;
   await wait(14);
  }
  throw Error('Failed to receive '+predicate+' from '+last?.zone+' '+JSON.stringify(last?.tiny));
 };
 const at=async([area,x,y,z],ride=0,zone='tiny')=>{
  await wait(58);
  send({type:'move',area,x,y,z,yaw:0,grounded:true,moving:false,zone,ride});
  await until(v=>v.zone===zone&&(zone!=='tiny'||v.tiny?.area===area));
  await wait(110);
 };
 send({type:'login',...seeds[index]});
 await until(m=>m.zone==='private'&&login);
 const act=(action,item)=>send({type:'tiny',action,item});
 return {at,act,until,stars:login.progress.stars};
}
const fail={profile:{},zone:'tiny',x:3,y:3,z:-77,tinyArea:0};
tinyAction(fail,{action:'take',item:0},{save(){throw Error('test');}},2000);
assert.ok(fail.tinyError);
assert.equal(tinyState(fail.profile).bits,0);
try{
 const a=await connect(0),b=await connect(1),c=await connect(2);
 await a.at([0,1,0,8]);
 await b.at([0,1,0,7],1);
 await c.at([0,20,0,47],0,'town');
 await a.until(m=>m.tiny.giant?.name==='sky'&&m.players.length===1&&m.players[0].ride===1);
 await c.until(m=>m.zone==='town'&&!m.tiny&&!m.players.length);
 a.act('take',0);
 a.act('take',4096);
 await b.at(trail.bell);
 b.act('invite');
 const alone=await a.until(m=>m.tiny.invite==='pollen'&&!m.players.length);
 assert.equal(alone.tiny.bits,0);
 await a.at(trail.machine);
 a.act('repair');
 await wait(180);
 await a.until(m=>!m.tiny.bits&&m.tiny.area===5);
 for(let i=0;i<12;i++){
  await a.at(trail.items[i]);
  a.act('take',i);
  await a.until(m=>m.tiny.bits===(1<<(i+1))-1);
 }
 await a.at(trail.machine);
 a.act('repair');
 await a.until(m=>m.tiny.bits===8191);
 await a.at(trail.workbench);
 for(let i=1;i<=4;i++){
  a.act('work');
  await b.until(m=>m.tiny.plots.some(r=>r.name==='fern'&&r.home===i));
  await wait(485);
 }
 a.act('work');
 await b.until(m=>m.tiny.plots[0].paint===1&&m.tiny.home===0&&!m.tiny.bits);
 await a.at([0,0,0,3],0,'town');
 await a.until(m=>m.shrinkRay===true);
 for(const ws of sockets)ws.close();
 await server.close();
 server=await startLocalServer(options);
 const again=await connect(0);
 assert.equal(again.stars,a.stars);
 await again.at(trail.machine);
 await again.until(m=>m.tiny.bits===8191&&m.tiny.paint===1&&m.tiny.home===4);
 console.log('PASS tiny: 3 web accounts, separate rooms, giant, rides, bell, supplies, houses, repair, save rollback and server restart');
}finally{
 for(const ws of sockets)ws.close();
 await server.close();
 await rm(tmp,{recursive:true,force:true});
 await rm(webRoot,{recursive:true,force:true});
}
