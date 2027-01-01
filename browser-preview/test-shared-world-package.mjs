// Run against an actual release Web directory, with no QA autoload or host injection.
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtemp, mkdir, writeFile, readFile, rm} from 'node:fs/promises';
import {join, resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {startLocalServer} from '../game/network/browser/server.mjs';
import {selectRuntime} from '../game/network/browser/runtime_source.mjs';
import {mainlandId} from '../tools/mainland_m2/release.mjs';
import {chartId} from '../tools/island_i1/release_chart.mjs';

if(process.argv.length!==3)throw Error('Pass the Web export directory.');
const webRoot=resolve(process.argv[2]);
const html=await readFile(join(webRoot,'index.html'),'utf8');
assert(html.includes('<meta name="willowbrook-chart" content="'+chartId()+'">'));
assert(html.includes('<meta name="willowbrook-mainland" content="'+mainlandId()+'">'));
const {WebSocket}=(await selectRuntime()).webSockets();
const root=await mkdtemp(join(tmpdir(),'willowbrook-package-'));
const accountsDir=join(root,'profiles'),alternate=join(root,'other-web');
const seedAccounts=['crew_one','crew_two'].map(username=>({username,password:crypto.randomUUID()}));
const opts={port:0,accountsDir,webRoot,seedAccounts};
let server;
const peers=new Set();
async function login(index) {
  const addr='127.0.0.1:'+server.address.port;
  const socket=new WebSocket('ws://'+addr+'/play',{origin:'http://'+addr});
  peers.add(socket);
  await once(socket,'open',{signal:AbortSignal.timeout(5000)});
  function request(data,match) {
    return new Promise((accept,reject)=>{
      function done(error,msg){
        socket.off('message',receive);
        clearTimeout(timer);
        if(error)reject(error);else accept(msg);
      }
      function receive(raw){
        const msg=JSON.parse(raw);
        if(match(msg))done(null,msg);
      }
      const timer=setTimeout(()=>done(Error('Timeout on '+(data.op??data.type))),5000);
      socket.on('message',receive);
      socket.send(JSON.stringify(data));
    });
  }
  const welcome=await request({type:'login',...seedAccounts[index]},m=>m.type==='welcome');
  const travel=(op,fields={},ok=()=>true)=>request({type:'islandTravel',op,...fields},
    m=>m.type==='islandTravel' && ok(m.state,m.status));
  const pier=()=>request({type:'move',zone:'beach',x:37.5,y:.6,z:-8.5,yaw:0,moving:false,grounded:true},
    m=>m.type==='world'&&m.zone==='beach');
  const park=(x,other)=>request({type:'move',zone:'town',mainland:true,x,y:0,z:-195,yaw:0,moving:false,grounded:true},
    m=>m.type==='world'&&m.zone==='town'&&m.players.some(p=>p.mainland&&p.x===other&&p.z===-195));
  return {welcome,travel,pier,park};
}
async function stop(){
  for(const p of peers)p.terminate();
  peers.clear();
  await server?.close();
  server=null;
}
try{
  await mkdir(alternate);
  const other=join(alternate,'index.html');
  await writeFile(other,html.replace(chartId(),'0'.repeat(64)));
  await assert.rejects(startLocalServer({...opts,webRoot:alternate}),/chart mismatch/);
  await writeFile(other,html.replace(mainlandId(),'0'.repeat(64)));
  await assert.rejects(startLocalServer({...opts,webRoot:alternate}),/Mainland map mismatch/);
  await writeFile(other,'<html>previous export</html>');
  server=await startLocalServer({...opts,webRoot:alternate});
  const old=(await login(0)).welcome;
  assert.equal(old.islandTravel,undefined);
  assert.equal(old.worldClock,undefined);
  await stop();
  console.log('PASS mismatched chart rejected and older shell stays on original route');
  server=await startLocalServer({...opts,enableHomeVisits:true,enableNeighborhoods:true});
  const a=await login(0),b=await login(1);
  assert.equal(a.welcome.id,old.id);
  for(const {welcome} of [a,b]){
    assert(welcome.islandTravel && welcome.progress.openOcean && welcome.progress.oceanEntry);
    assert(welcome.homeVisits && welcome.neighborhoodsEnabled);
    assert(Number.isFinite(welcome.worldClock.serverMs));
  }
  assert(Math.abs(a.welcome.worldClock.serverMs-b.welcome.worldClock.serverMs)<10000);
  await Promise.all([a.park(-554,-553), b.park(-553,-554)]);
  console.log('PASS both players see each other at the connected Skate Park');
  assert.equal((await a.travel('open')).status,'denied');
  for(const peer of [a,b]){await peer.pier();await peer.travel('open');}
  const boat=(await a.travel('board',{},state=>state.helm)).state.craft;
  await a.travel('invite',{boat},state=>state.open);
  await b.travel('ride',{boat},state=>state.aboard&&!state.helm);
  console.log('PASS account identity, common clock, pier gate, captain and passenger');
  await stop();
  server=await startLocalServer({...opts,seedAccounts:[]});
  const {welcome}=await login(0);
  assert.equal(welcome.id,old.id);
  assert(welcome.islandTravel && welcome.progress.openOcean && welcome.worldClock);
  assert(!welcome.homeVisits && !welcome.neighborhoodsEnabled);
  console.log('PASS profile survived host restart, home and neighborhood opt-ins respected');
}finally{
  await stop();
  await rm(root,{recursive:true,force:true});
}
