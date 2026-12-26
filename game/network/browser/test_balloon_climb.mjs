import assert from 'node:assert/strict';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {createClimbRace} from './balloon_climb.mjs';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';

const zone='balloon_climb';
const start={zone,grounded:true,x:0,y:0,z:0};
const p={...start,profile:{username:'ridge'}}, q={...start,profile:{username:'sky'}};
const race=createClimbRace();
race.request(p,'join',0);
race.request(q,'join',0);
race.advance([p,q],0);
assert.equal(race.view(p,1000).ms,2500);
race.advance([p],1500);
assert.equal(race.view(p,1500).ms,-1);
race.request(q,'join',1600);
race.advance([p,q],1600);
race.advance([p,q],5200);
assert.equal(race.view(q,5200).ms,0);
Object.assign(q,{y:36,z:-105});
race.advance([p,q],30100);
assert.equal(race.view(p,30100).winner,'');
Object.assign(q,{y:900,z:-3185});
race.advance([p,q],900000);
assert.equal(race.view(p,900000).winner,'sky');
race.advance([p,q],912300);
assert.equal(race.view(p,912300).count,0);

const {WebSocket}=(await selectRuntime()).webSockets();
const server=await startLocalServer({port:0});
const connections=[];
const host='127.0.0.1:'+server.address.port;
async function client(alias){
 const ws=new WebSocket('ws://'+host+'/play');
 connections.push(ws);
 let last;
 ws.on('message',bytes=>{
  const m=JSON.parse(bytes);
  if(m.type==='world')last=m;
 });
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 const pose=(values={})=>send({type:'move',yaw:0,moving:false,...start,...values});
 async function until(predicate){
  for(let i=0;i<250;i++){
   if(last && predicate(last))return last;
   await wait(20);
  }
  throw Error('No matching snapshot for '+alias+' in '+last?.zone);
 }
 send({type:'join',code:server.invite,alias});
 await until(m=>m.zone==='private');
 return {pose,until,send};
}
try{
 const a=await client('ridge'), b=await client('sky'), c=await client('town');
 a.pose();b.pose();c.pose({zone:'town'});
 await a.until(m=>m.players.length===1 && m.players[0].alias==='sky');
 await c.until(m=>m.zone==='town'&&!m.climbRace&&!m.players.length);
 a.send({type:'climbRace',action:'join'});
 b.send({type:'climbRace',action:'join'});
 await a.until(m=>m.climbRace?.joined&&m.climbRace.ms>0);
 await b.until(m=>m.climbRace?.ms===0);
 a.pose({y:897.4,x:1,z:-3174,grounded:false});
 await b.until(m=>m.players[0]?.y===897.4);
 await wait(120);
 a.pose({y:921,z:-3185});
 await wait(220);
 await b.until(m=>m.players[0]?.y===897.4);
 a.pose({y:900,z:-3185});
 await b.until(m=>m.players[0]?.y===900&&m.climbRace?.winner==='ridge');
 const drop={zone:'town',x:2,z:24,y:813,grounded:false,dive:'fall'};
 a.pose(drop);
 await c.until(m=>m.players[0]?.dive==='fall'&&m.players[0]?.y===813);
 for(const bad of [{dive:undefined},{dive:'chute'},{grounded:true},{z:60},{y:902},{glide:[0,0]}]){
  await wait(80);
  a.pose({...drop,...bad});
  await wait(125);
  await c.until(m=>m.players[0]?.dive==='fall'&&m.players[0]?.y===813&&m.players[0]?.z===24);
 }
 a.pose({...drop,dive:'chute',y:40});
 await c.until(m=>m.players[0]?.dive==='chute'&&m.players[0]?.y===40);
 await wait(100);
 a.pose({zone:'town'});
 await c.until(m=>m.players[0]?.grounded&&!m.players[0]?.dive);
 await c.until(m=>m.players[0]?.alias==='ridge'&&!m.climbRace);
 await b.until(m=>!m.players.length);
 console.log('PASS Balloon Climb race, cancellation, zone isolation, summit visibility, height limits and return');
}finally{
 for(const ws of connections)ws.terminate();
 await server.close();
}
