import assert from 'node:assert/strict';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {createReefEvents,eventAt,timetable,inSound,needle,rules,subLog,vessel} from './reef_events.mjs';

assert(inSound(232,-104)&&!inSound(233,-104));
const rotate=timetable([...rules.schedule,{id:'other',duration:25}]);
assert.equal(rotate(142).id,'other');
assert.equal(rotate(166).phase,'active');
assert.equal(rotate(167).id,'kestrel');
assert.equal(rotate(167).cycle,1);
assert.equal(eventAt(15).phase,'approach');
assert.equal(eventAt(16).phase,'berth');
assert.equal(eventAt(106).phase,'voyage');
assert.equal(eventAt(142).cycle,1);
assert.deepEqual(vessel(0)([0,0,0]),vessel(142)([0,0,0]));
assert.equal(subLog({subLog:-5}),0);
const events=createReefEvents(()=>0),accounts={save(){}};
const diver={profile:{stars:0},zone:'reef'};
const pose=(time,point)=>{
 const [x,y,z]=vessel(time%142)(point);
 Object.assign(diver,{x,y,z,updated:time*1000});
 events.observe(diver,events.visit(0,time*1000));
};
function doJob(time,station,taps=[],store=accounts,cycle=0){
 return events.act(store,diver,{station,previous:subLog(diver.profile),taps,cycle},0,time*1000);
}
function tune(i,start){
 let t=start;
 return rules.beats[i].map(v=>{
  t+=.22;
  while(Math.abs(needle(t,i)-v)>.02)t+=.015;
  return t;
 });
}
const at=rules.stations;
pose(18,at[3]);
assert(!doJob(18,-1),'locked hatch');
const hits=tune(0,20),end=hits.at(-1);
pose(end,at[0]);
assert(!doJob(end,0,hits),'arrived after the first tap');
pose(19,at[1]);
for(let t=20;t<end;t+=.3)pose(t,at[0]);
pose(end,at[0]);
assert(!doJob(end,0,[end,end,end]),'button spam');
assert(!doJob(end,0,hits,accounts,1),'wrong visit');
assert(!doJob(end,0,hits,{save(){throw Error('fixture');}}),'failed save');
assert.equal(diver.profile.stars,0);
assert(doJob(end,0,hits));
assert(!doJob(end,0,hits),'duplicate repair');
const helper={zone:'reef',x:150,y:-10,z:-40,profile:{subLog:6}};
events.observe(helper,events.visit(0,45000));
assert.equal(events.view().crew,7);
pose(46,at[3]);
assert(doJob(46,-1),'all three stations covered together');
pose(80,[7,0,0]);
assert(!doJob(80,3),'cannot survey at dock');
pose(116,[7,0,0]);
assert(doJob(116,3));
assert(!doJob(116,3),'duplicate scan');
assert.equal(diver.profile.stars,25);
events.visit(0,143000);
assert.equal(events.view().crew,7);
assert.equal(events.visit(0,159000).phase,'return');
assert.equal(events.visit(0,162000).id,'idle');
assert.equal(events.visit(0,300000).id,'storm');
assert.equal(events.visit(0,600000).cycle,2);
assert.equal(events.view().crew,0);
events.visit(null,601000);
assert.equal(events.view(),null);

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'kestrel-game-'));
await writeFile(join(webRoot,'index.html'),'Research');
const accountsDir=await mkdtemp(join(tmpdir(),'kestrel-test-'));
const seeds=['service_a','service_b'].map(username=>({username,password:'disposable visit'}));
const options={reefRandom:()=>0,webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const clients=[];
async function until(f){
 for(let i=0;i<1200;i++){if(f())return;await wait(22);}
 throw Error('Missing crew update');
}
async function joinGame(seed){
 const base='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+base+'/play',{origin:'http://'+base});
 const c={send:m=>ws.send(JSON.stringify(m))};
 clients.push(ws);
 ws.on('message',raw=>{
  const m=JSON.parse(raw);
  if(m.type==='welcome')c.saved=m.progress;
  if(m.type==='world')c.world=m;
  if(m.type==='progress'&&m.action==='subVisit')c.saved=m;
 });
 await once(ws,'open');
 c.send({type:'login',...seed});
 await until(()=>c.saved);
 c.move=i=>{
  const [x,y,z]=vessel(24)(at[i]);
  c.send({type:'move',zone:'reef',x,y,z,yaw:0,moving:false,grounded:false});
 };
 c.act=async(station,taps=[],ok=true)=>{
  const old=c.saved;
  c.send({type:'progress',action:'subVisit',previous:old.subLog,station,cycle:0,taps,stars:9000,subLog:15});
  await until(()=>old!==c.saved);
  assert.equal(c.saved.ok,ok,'action '+station);
 };
 c.repair=async i=>{
  const hits=tune(i,c.world.reefElapsedMs/1000+.33);
  while(c.world.reefElapsedMs<hits.at(-1)*1000){
   c.move(i);
   await wait(90);
  }
  await c.act(i,hits);
 };
 return c;
}
async function close(){
 for(const ws of clients.splice(0))ws.terminate();
 await server.close();
}
try{
 const a=await joinGame(seeds[0]);
 a.move(0);
 await until(()=>a.world?.reefElapsedMs>1000);
 const b=await joinGame(seeds[1]);
 b.move(1);
 await until(()=>b.world?.reefElapsedMs>1000&&a.world?.players.length===1);
 assert.deepEqual(a.world.reefEvent,b.world.reefEvent);
 assert(Math.abs(a.world.reefElapsedMs-b.world.reefElapsedMs)<500);
 await a.act(0,[],false);
 await until(()=>a.world.reefElapsedMs>16300);
 await Promise.all([a.repair(0),b.repair(1)]);
 await until(()=>b.world?.reefEvent.crew===3);
 a.move(3);
 await a.act(-1,[],false);
 await b.repair(2);
 await until(()=>a.world?.reefEvent.crew===7);
 a.move(3);
 await a.act(-1);
 b.move(3);
 await b.act(-1);
 assert.equal(a.saved.stars,5);
 assert.equal(b.saved.stars,15);
 b.send({type:'move',zone:'dive_shop',x:0,y:0,z:0,yaw:0,moving:false,grounded:true});
 await until(()=>b.world?.presence?.some(row=>row.subPrizes===1));
 assert(!b.world.presence.some(row=>'subLog' in row));
 await close();
 server=await startLocalServer(options);
 const late=await joinGame(seeds[1]);
 assert.equal(late.saved.subLog,6);
 late.move(1);
 await until(()=>late.world?.reefEvent);
 assert.equal(late.world.reefEvent.crew,0);
 console.log('PASS Kestrel timing, late join, cooperative repairs, hatch, survey, prizes, visit reset and restart');
}finally{await close();}
