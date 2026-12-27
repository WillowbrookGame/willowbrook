import assert from 'node:assert/strict';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {createReefEvents,sinking,rules} from './reef_events.mjs';

const rolls=[.5,.999,.999,0,.999,0,.999,.999];
const sim=createReefEvents(()=>rolls.shift()??.999);
assert.equal(sim.visit(0,0).id,'storm');
assert.equal(sim.view().next,600);
assert.equal(sim.visit(0,180000).id,'idle');
assert.equal(sim.visit(0,600000).id,'kestrel');
assert.equal(sim.visit(0,1200000).id,'storm');
assert.equal(sim.view().lane,3);
const profile={username:'a',id:1,stars:10},p={profile,zone:'reef'};
const store={state:{profiles:{a:profile}},save(){}};
const dive=(ms,side,options={})=>{
 const now=1200000+ms;
 const [x,y,z]=sinking(3,0,ms/1000);
 Object.assign(p,{x,y,z,updated:now});
 return sim.pump(store,p,{cycle:2,index:0,side,revision:sim.view().loads[0][4],...options},0,now);
};
dive(11000,0);
dive(20000,1,{cycle:0});
dive(21000,0,{index:1});
p.seaScooter='ride';
dive(23000,0);
p.seaScooter='';
const load=()=>sim.view().loads[0];
assert.equal(load()[4],0);
dive(43000,0);
dive(43100,1);
dive(43400,1,{revision:0});
assert.equal(load()[4],1);
dive(44000,1);
dive(44500,1);
dive(45000,1);
assert.deepEqual(load(),[1,1,0,0,4],'imbalance vents one level');
for(let i=0;i<5;i++)dive(46000+500*i,i%2);
store.save=()=>{throw Error('disk full');};
assert(dive(49000,1).failed);
assert.equal(profile.stars,10);
assert.equal(load()[2],0);
store.save=()=>{};
assert.equal(dive(50000,1).stars,6);
assert.equal(profile.stormLog,8);
dive(51000,1);
assert.equal(profile.stars,16);

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'cargo-game-'));
await writeFile(join(webRoot,'index.html'),'Salvage');
const accountsDir=await mkdtemp(join(tmpdir(),'cargo-test-'));
const seeds=['diver_a','diver_b','spectator'].map(username=>({username,password:'disposable dive'}));
const options={webRoot,accountsDir,port:0,reefRandom:()=>.55};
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
  if(m.type==='progress'&&m.action==='liftBag')c.saved=m;
 });
 await once(ws,'open');
 c.send({type:'login',...seed});
 await until(()=>c.saved,'login');
 c.move=([x,y,z])=>c.send({type:'move',zone:'reef',x,y,z,yaw:0,moving:false,grounded:false});
 c.move([0,-3,14]);
 c.act=(side,revision)=>c.send({type:'liftBag',index:0,side,revision,cycle:0,stars:5000,prize:3});
 return c;
}
async function close(){
 for(const ws of sockets.splice(0))ws.terminate();
 await server.close();
}
try{
 const a=await joinGame(seeds[0]);
 await until(()=>a.world?.reefElapsedMs>rules.storm.first*1000+250,'splash');
 const b=await joinGame(seeds[1]),c=await joinGame(seeds[2]);
 await until(()=>b.world?.reefEvent&&c.world?.reefEvent,'late join');
 assert.deepEqual(b.world.reefEvent,a.world.reefEvent);
 const box=()=>a.world.reefEvent.loads[0];
 c.act(0,0);
 await wait(400);
 assert.equal(box()[4],0,'spectator too far');
 for(let n=0;n<8;n++){
  const who=n%2?b:a;
  who.move(sinking(a.world.reefEvent.lane,0,a.world.reefElapsedMs/1000));
  who.act(n%2,n);
  await until(()=>box()[4]===n+1,'stroke '+n);
  await wait(270);
 }
 await until(()=>a.saved.ok&&b.saved.ok,'both contributors rewarded');
 assert.equal(a.saved.stars,9);
 assert.equal(b.saved.stars,9);
 assert.equal(a.saved.stormLog,2);
 assert.equal(c.saved.stars,0);
 assert(box()[2]>0);
 a.act(1,8);
 await wait(220);
 await close();
 server=await startLocalServer(options);
 const saved=await joinGame(seeds[0]);
 assert.equal(saved.saved.stars,9);
 assert.equal(saved.saved.stormLog,2);
 console.log('PASS shared cargo, late join, validation, vent, bonus, co-op awards, rollback, persistence and random rotation');
}finally{await close();}
