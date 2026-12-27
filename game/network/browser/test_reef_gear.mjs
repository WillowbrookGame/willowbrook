import assert from 'node:assert/strict';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {createReefEvents,gearState,otterPoint,rules,drawGear,gearLog} from './reef_events.mjs';

// Each first-draw ticket has the intended weight. Later picks remove whole items.
const tickets=rules.gear.weights.reduce((a,b)=>a+b);
const frequencies=rules.gear.weights.map(()=>0);
for(let n=0;n<tickets;n++){
 const trio=drawGear(()=>(n+.5)/tickets);
 assert.equal(new Set(trio).size,3);
 assert(trio.every(id=>rules.gear.weights[id]>0));
 frequencies[trio[0]]++;
}
assert.deepEqual(frequencies,rules.gear.weights);
assert.deepEqual(drawGear(()=>0),[0,1,2]);
assert.deepEqual(drawGear(()=>.99999),[15,14,13]);
for(const mask of [0,1,2,3,4,5,6,15,32768,65535])assert.equal(gearLog({gearLog:mask}),mask);
for(const mask of [-1,1.2,7,8,9,65536,32771])assert.equal(gearLog({gearLog:mask}),0);
const sim=createReefEvents(()=>.81);
const profile={username:'a',id:1,stars:0},p={zone:'reef',profile};
const store={state:{profiles:{a:profile}},save(){}};
assert.equal(sim.visit(0,0).id,'gear');
const g=sim.view().gear;
function play(time,move,options={},position){
 const s=gearState(g,time);
 const [x,y,z]=position??s.point;
 Object.assign(p,{x,y,z,updated:time*1000});
 return sim.playGear(store,p,{move:move??Number(s.call[s.step]),turn:s.turn,step:s.step,found:g.found,cycle:0,...options},0,p.updated);
}
play(1);
play(2.1,2);
play(2.4,null,{cycle:1});
play(2.8,null,{},[0,-3,14]);
p.seaScooter='ride';
play(3);
delete p.seaScooter;
assert.equal(g.step,0);
play(3.3,1-Number(gearState(g,3.3).call[0]));
play(4);
assert.equal(g.step,0,'miss locks only that player until next call');
play(12);
play(12.1);
play(12.4,null,{step:0});
assert.equal(g.step,1,'throttle and stale input');
play(13);
assert(g.drop>0);
play(13.6,2);
play(16,2,{},otterPoint(g.seed,16));
play(25.1,2);
assert.equal(g.found,0,'too soon, too far or too late');
assert.equal(gearState(g,25.1).waiting,true);
for(let i=0;i<3;i++){
 const start=31+9*i;
 for(let j=0;j<2+i;j++)play(start+j*.4);
 assert(g.drop>=start*1000);
 if(!i){
  store.save=()=>{throw Error('disk');};
  assert(play(start+3,2).failed);
  assert.equal(profile.stars,0);
  assert.equal(g.found,0);
  store.save=()=>{};
 }
 assert.equal(play(start+3.5,2).stars,rules.gear.stars[i]);
 assert.equal(g.found,i+1);
 if(i<2)play(start+3.9,2);
}
assert.equal(profile.stars,26);
assert.equal(profile.gearLog,g.items.reduce((mask,id)=>mask|(1<<id),8));
assert(!sim.playGear(store,p,{cycle:0,move:2,found:3},0,57000));
assert.equal(sim.visit(0,210000).id,'idle');
assert.equal(profile.stars,26);
sim.visit(null,211000);
assert.equal(sim.visit(212000,212000).id,'gear');
assert.equal(sim.view().gear.found,0);
let previous='gear';
for(let i=1;i<=16;i++){
 const slot=sim.view();
 assert(slot.next-slot.start>=300&&slot.next-slot.start<=600);
 const next=sim.visit(212000,212000+slot.next*1000);
 assert.notEqual(next.id,previous);
 assert.equal(next.cycle,i);
 previous=next.id;
}
for(const [r,expected] of [[0,'kestrel'],[.4,'storm'],[.9,'gear']])
 assert.equal(createReefEvents(()=>r).visit(0,0).id,expected);

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'gear-game-'));
await writeFile(join(webRoot,'index.html'),'Pockets');
const accountsDir=await mkdtemp(join(tmpdir(),'gear-test-'));
const seeds=['diver_a','diver_b','spectator'].map(username=>({username,password:'disposable dive'}));
const options={webRoot,accountsDir,port:0,reefRandom:()=>.99999};
let server=await startLocalServer({...options,seedAccounts:seeds});
const sockets=[];
async function until(check,name){
 for(let i=0;i<800;i++){if(check())return;await wait(25);}
 throw Error(name);
}
async function joinGame(seed){
 const base='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+base+'/play',{origin:'http://'+base});
 const c={send:m=>ws.send(JSON.stringify(m))};
 sockets.push(ws);
 ws.on('message',raw=>{
  const m=JSON.parse(raw);
  if(m.type==='welcome')c.saved=m.progress;
  if(m.type==='world')c.world=m;
  if(m.type==='progress'&&m.action==='gearPlay')c.saved=m;
 });
 await once(ws,'open');
 c.send({type:'login',...seed});
 await until(()=>c.saved,'login');
 c.move=([x,y,z])=>c.send({type:'move',zone:'reef',x,y,z,yaw:0,moving:false,grounded:false});
 c.move([0,-3,14]);
 c.act=(s,move)=>c.send({type:'gearPlay',cycle:0,found:0,turn:s.turn,step:s.step,move,gearLog:15,stars:7000});
 return c;
}
async function close(){
 for(const ws of sockets.splice(0))ws.terminate();
 await server.close();
}
try{
 const a=await joinGame(seeds[0]);
 await until(()=>a.world?.reefElapsedMs>2600,'first call');
 const state=()=>gearState(a.world.reefEvent.gear,a.world.reefElapsedMs/1000);
 const tap=who=>{
  const s=state();
  who.move(s.point);
  who.act(s,Number(s.call[s.step]));
 };
 tap(a);
 await until(()=>state().step===1,'first tap');
 const b=await joinGame(seeds[1]),c=await joinGame(seeds[2]);
 await until(()=>b.world?.reefEvent&&c.world?.reefEvent,'late join');
 assert.deepEqual(b.world.reefEvent,a.world.reefEvent);
 tap(b);
 await until(()=>state().flying&&state().age>3400/1000,'drop');
 c.act(state(),2);
 await wait(280);
 assert.equal(c.saved.stars,0);
 b.move(state().point);
 b.act(state(),2);
 await until(()=>a.saved.ok&&b.saved.ok,'assists');
 assert.equal(a.saved.stars,6);
 assert.equal(b.saved.stars,6);
 assert.equal(a.saved.gearLog,1<<15);
 assert.equal(b.saved.gearLog,a.saved.gearLog);
 assert.equal(a.saved.prize,15);
 assert.equal(c.saved.stars,0);
 await close();
 server=await startLocalServer(options);
 const saved=await joinGame(seeds[0]);
 assert.equal(saved.saved.stars,6);
 assert.equal(saved.saved.gearLog,a.saved.gearLog);
 const helper=await joinGame(seeds[1]);
 assert.equal(helper.saved.gearLog,b.saved.gearLog);
 assert.equal(helper.saved.stars,6);
 console.log('PASS otter calls, gear chase, timeouts, rollback, three-event rotation, shared catch and persistence');
}finally{await close();}
