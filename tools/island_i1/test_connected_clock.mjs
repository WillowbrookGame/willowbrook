// Run with node. The injected timestamp moves only the D1 clock.
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtempSync,readFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from '../../game/network/browser/server.mjs';
import {selectRuntime} from '../../game/network/browser/runtime_source.mjs';
import {worldClock} from './connected_clock.mjs';

const local=worldClock(),fast=worldClock('fast');
const at=(h,m=0)=>new Date(2026,11,29,h,m).getTime();
for(const [h,phase] of [[0,'Night'],[6,'Sunrise'],[7,'Day'],[18,'Sunset'],[19,'Night']]){
  const sample=local(at(h));
  assert.equal(sample.phase,phase);
  assert.equal(local(sample.endMs).endMs,sample.nextEndMs);
  assert.equal(local(sample.startMs-1).endMs,sample.startMs);
}
for(const [minute,phase] of [[0,'Sunrise'],[3,'Day'],[21,'Sunset'],[24,'Night'],[36,'Sunrise']])
  assert.equal(fast(minute*60000).phase,phase);
// Cross both short and long nights in zones that observe daylight saving.
for(let day=1;day<=365;day++){
  const night=local(new Date(2026,0,day,23).getTime());
  assert.equal(night.endMs,new Date(2026,0,day+1,6).getTime());
}
console.log('PASS local calendar, midnight, 365 nights and 36-minute schedule');

const {WebSocket}=(await selectRuntime()).webSockets();
const accountsDir=mkdtempSync(join(tmpdir(),'clock-check-'));
const seedAccounts=['one','two'].map(name=>({username:'clock_'+name,password:crypto.randomUUID()}));
const profiles=()=>JSON.parse(readFileSync(join(accountsDir,'preview-accounts-v1.json'))).profiles;
let now=at(6,58);
function launch(schedule=worldClock()){
  return startLocalServer({port:0,accountsDir,seedAccounts,worldClock:schedule && (()=>schedule(now))});
}
let server=await launch();
const clients=new Set();
async function joinWorld(i,session){
  const origin='http://127.0.0.1:'+server.address.port;
  const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
  clients.add(ws);
  const packets=[];
  ws.on('message',data=>packets.push(JSON.parse(data)));
  await once(ws,'open');
  function send(message){ws.send(JSON.stringify(message));}
  async function request(message,type){
    const first=packets.length;
    send(message);
    for(let i=0;i<150;i++){
      await wait(20);
      const packet=packets.slice(first).find(p=>p.type===type);
      if(packet)return packet;
    }
    throw Error('Timeout awaiting '+type);
  }
  const hello=await request(session?{type:'resume',session}:{type:'login',...seedAccounts[i]},'welcome');
  const read=seq=>request({type:'worldClock',seq,serverMs:0,phase:'Night'},'worldClock');
  async function close(){
    const closed=once(ws,'close');
    ws.close();
    await closed;
    clients.delete(ws);
  }
  return {hello,read,send,packets,close};
}
try{
  const a=await joinWorld(0);
  assert.deepEqual(a.hello.worldClock,local(now));
  now+=60000;
  const b=await joinWorld(1);
  const before=profiles();
  a.send({type:'worldClock',seq:-1});
  const reply=await a.read(1);
  assert.equal(reply.seq,1);
  assert.deepEqual(reply.worldClock,b.hello.worldClock);
  a.send({type:'worldClock',seq:2});
  now+=60000;
  await wait(300);
  assert.equal(a.packets.filter(m=>m.type==='worldClock').length,1);
  const dawn=await Promise.all([a.read(3),b.read(1)]);
  for(const packet of dawn)assert.deepEqual(packet.worldClock,local(at(7)));
  assert.deepEqual(profiles(),before);
  console.log('PASS late join, rate limit, sunrise to day, unchanged profiles',JSON.stringify(dawn[0]));
  await Promise.all([a.close(),b.close()]);
  now+=600000;
  const c=await joinWorld(0,a.hello.session);
  assert.deepEqual(c.hello.worldClock,local(at(7,10)));
  await c.close();
  await server.close();
  server=await launch();
  const d=await joinWorld(1,b.hello.session);
  assert.deepEqual(d.hello.worldClock,c.hello.worldClock);
  console.log('PASS empty +10 minutes, resume, restart',JSON.stringify(d.hello.worldClock));
  await d.close();
  await server.close();
  server=await launch(worldClock('off'));
  const off=await joinWorld(0,a.hello.session);
  assert(!('worldClock' in off.hello));
  off.send({type:'worldClock',seq:1});
  await wait(300);
  assert(!off.packets.some(p=>p.type==='worldClock'));
  console.log('PASS independent off switch');
}finally{
  for(const ws of clients)ws.terminate();
  await server.close();
}
