import assert from 'node:assert/strict';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {diveStyle,observeDive,styleRequest} from './dive_styles.mjs';
import {tankLayout} from './home_aquarium.mjs';

const p={profile:{username:'diver',id:1}};
const store={save(){}};
const log={type:'progress',action:'diveStyle',operation:'return'};
const equip=look=>({...log,operation:'equip',look});
function pose(zone,x,now){
 const m={zone,x,y:-3,z:10};
 observeDive(p,m,now);
 Object.assign(p,m,{updated:now});
}
assert.deepEqual(diveStyle(p.profile),{dives:0,look:'00000'});
pose('reef',0,0);
pose('reef',0,1000);
pose('reef',120,1100);
pose('reef',125,8500);
assert.equal(p.diveTrip.meters,0);
assert.equal(styleRequest(store,p,log,8500).ok,false);
const layout=tankLayout(p.profile);
assert.equal(tankLayout(p.profile,{...layout,light:3}),null);
for(let i=1;i<=13;i++){
 pose('reef',0,0);
 for(let n=1;n<=6;n++)pose('reef',n*10,n*1000);
 assert.equal(styleRequest(store,p,{...log,dives:12},6000).ok,false);
 if(i===1){
  assert.equal(styleRequest({save(){throw Error('full');}},p,log,6000).ok,false);
  assert.equal(p.profile.diveStyle,undefined);
 }
 assert(styleRequest(store,p,log,6000).ok);
 assert(styleRequest(store,p,log,6000).ok);
 assert.equal(p.profile.diveStyle.dives,i);
 assert.equal(styleRequest(store,p,equip('00000'),6000).ok,false);
 pose('dive_shop',0,7000);
 assert.equal(styleRequest(store,p,equip('22222'),7000).ok,i>=11);
 for(const look of ['1111','111111','abcde','30000',11111,null])
  assert.equal(styleRequest(store,p,equip(look),7000).ok,false);
 for(const light of [3,4])assert.equal(Boolean(tankLayout(p.profile,{...layout,light})),i>=(light-2)*6);
}

const {WebSocket}=(await selectRuntime()).webSockets();
const webRoot=await mkdtemp(join(tmpdir(),'dive-locker-'));
await writeFile(join(webRoot,'index.html'),'Dive locker');
const accountsDir=await mkdtemp(join(tmpdir(),'dive-log-'));
const seeds=['diver_a','diver_b'].map(username=>({username,password:'disposable diver'}));
const options={webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:seeds});
const sockets=[];
async function until(check,name){
 for(let i=0;i<200;i++){if(check())return;await wait(25);}
 throw Error(name);
}
async function joinGame(seed){
 const base='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+base+'/play',{origin:'http://'+base});
 const c={send:m=>ws.send(JSON.stringify(m))};
 sockets.push(ws);
 ws.on('message',raw=>{
  const m=JSON.parse(raw);
  if(m.type==='welcome'){c.saved=m.progress;c.id=m.id;}
  if(m.type==='world')c.world=m;
  if(m.type==='progress'&&m.action==='diveStyle')c.reply=m;
 });
 await once(ws,'open');
 c.send({type:'login',...seed});
 await until(()=>c.saved,'login');
 c.move=(x,zone='reef')=>c.send({type:'move',zone,x,y:zone==='reef'?-3:0,z:2,yaw:0,moving:true,grounded:false,diveLook:'22222'});
 c.request=async m=>{
  c.reply=null;
  c.send(m);
  await until(()=>c.reply,'no response');
  return c.reply.ok;
 };
 return c;
}
async function close(){
 for(const ws of sockets.splice(0))ws.terminate();
 await server.close();
}
try{
 const a=await joinGame(seeds[0]),b=await joinGame(seeds[1]);
 a.move(0);
 b.move(0);
 await until(()=>a.world?.zone==='reef','first pose');
 assert.equal(await a.request(log),false);
 for(let i=1;i<=16;i++){
  await wait(225);
  a.move(i*4);
 }
 await until(()=>a.world.reefMeters===60,'distance');
 assert.equal(b.world.reefMeters,0);
 assert.equal(await a.request(log),true);
 assert.equal(await a.request(log),true);
 assert.equal(a.reply.diveStyle.dives,1);
 a.move(0,'dive_shop');
 await until(()=>a.world.zone==='dive_shop','shop');
 assert.equal(await a.request(equip('20000')),false);
 assert.equal(await a.request(equip('10000')),true);
 a.move(0);
 const other=()=>b.world.players.find(row=>row.id===a.id);
 await until(()=>other()?.diveLook==='10000','equipped appearance');
 assert(!('diveStyle' in other()||'reefMeters' in other()));
 await close();
 server=await startLocalServer(options);
 assert.deepEqual((await joinGame(seeds[0])).saved.diveStyle,{dives:1,look:'10000'});
 assert.deepEqual((await joinGame(seeds[1])).saved.diveStyle,{dives:0,look:'00000'});
 console.log('PASS dive distance, duplicate returns, rollback, lights, server restart and peer looks');
}finally{await close();}
