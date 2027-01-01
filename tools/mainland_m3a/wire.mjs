// Two isolated clients on loopback. Save only public world packets for the Godot decoder.
import assert from 'node:assert/strict';
import {mkdtemp,rm,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from '../../game/network/browser/runtime_source.mjs';
import {startLocalServer} from '../../game/network/browser/server.mjs';
import {mainland} from './land.mjs';

const dir=process.argv[2], land=mainland(dir);
const {WebSocket}=(await selectRuntime()).webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'m3a-presence-'));
const seedAccounts=[1,2].map(i=>({username:'qa_terra_'+i,password:'disposable mainland fixture '+i}));
const sockets=[],packets=[];
let host;
async function login(i){
  const addr='127.0.0.1:'+host.address.port;
  const ws=new WebSocket('ws://'+addr+'/play',{origin:'http://'+addr});
  sockets.push(ws);
  const messages=[];
  ws.on('message',data=>messages.push(JSON.parse(data)));
  await new Promise((yes,no)=>{ws.once('open',yes);ws.once('error',no);});
  const send=m=>ws.send(JSON.stringify(m));
  async function get(predicate){
    for(let i=0;i<120;i++){
      const row=messages.find(predicate);
      if(row)return row;
      await wait(20);
    }
    throw Error('Missing reply '+predicate+' '+JSON.stringify(messages.at(-1)?.players));
  }
  send({type:'login',...seedAccounts[i]});
  await get(m=>m.type==='welcome');
  return {ws,get,clear(){messages.length=0;},move(zone,x,z,y=0,extra={}){
    send({type:'move',zone,x,y,z,yaw:0,moving:true,grounded:true,mainland:true,
      riverValley:true,cedarLane:true,mapleLane:true,fourStreets:true,growingLane:true,
      firstStreet:0,readyStreet:3,...extra});
  }};
}
try {
  host=await startLocalServer({mainland:land,port:0,accountsDir,seedAccounts,enableHomeVisits:true,enableNeighborhoods:true});
  const a=await login(0);
  let b=await login(1);
  async function pair(left,right,x,z){
    await wait(65);
    a.move(...left); b.move(...right);
    await wait(85);a.clear();b.clear();
    const [one,two]=await Promise.all([[a,left],[b,right]].map(([client,[zone]])=>
      client.get(m=>m.type==='world'&&m.zone===zone&&m.players.length===1)));
    const p=one.players[0];
    assert.ok(Math.hypot(p.x-x,p.z-z)<.01,JSON.stringify(p));
    assert.ok(p.mainland&&two.players[0].mainland);
    packets.push(one,two);
    console.log(left[0],right[0],p.x,p.y,p.z,'mutual');
    return one;
  }
  await pair(['town',237,-12],['woods',0,-50],224.7,-12);
  await pair(['town',-26.8,-185],['airfield',0,-33],-26.8,-165);
  await pair(['town',323,92],['skyhill',0,27,23.17],354,62);
  const birch=['town',-554,99], street=['neighborhood',0,26,0,{housingBlock:3,residential:true}];
  assert.equal((await pair(birch,street,-554,84)).landFocus,3);
  b.ws.terminate();await wait(180);b=await login(1);
  await pair(birch,street,-554,84);
  await wait(70);b.move('town',-2700,100);
  await wait(100);a.clear();
  const unchanged=await a.get(m=>m.type==='world');
  assert.equal(unchanged.players[0].x,-554);
  for(const other of [['private',0,0],['town',0,0]]){
    b.move(...other);await wait(120);a.clear();
    assert.equal((await a.get(m=>m.type==='world')).players.length,0);
  }
  const pose={mainland:true,zone:'town',x:-554,y:0,z:99,grounded:true};
  assert.ok(land.accepts(pose));
  for(const change of [{mainland:false},{zone:'bank'},{y:50},{x:-2700},{z:850},{rest:'sit'}])
    assert.ok(!land.accepts({...pose,...change}));
  await writeFile(join(dir,'packets.json'),JSON.stringify(packets));
  console.log('PASS reconnect, private and distant isolation, limits, '+packets.length+' packets');
} finally {
  for(const ws of sockets)ws.terminate();
  if(host)await host.close();
  await rm(accountsDir,{recursive:true,force:true});
}
