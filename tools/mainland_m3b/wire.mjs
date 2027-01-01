// Real sockets and throwaway profiles. Never use an existing account store.
import assert from 'node:assert/strict';
import {mkdtemp,rm,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from '../../game/network/browser/runtime_source.mjs';
import {startLocalServer} from '../../game/network/browser/server.mjs';
import {mainland} from '../mainland_m3a/land.mjs';
import {survey} from '../mainland_m2/survey.mjs';

const dir=process.argv[2],land=mainland(dir),{at}=survey(dir);
const source=await selectRuntime(),{WebSocket}=source.webSockets();
const {makeStore}=await source.load('world-store.mjs');
const accountsDir=await mkdtemp(join(tmpdir(),'m3b-shore-'));
const file=join(accountsDir,'preview-accounts-v1.json');
const people=[0,1].map(i=>({username:'coast_qa_'+i,password:'isolated shore trial '+i}));
const sockets=[],packets=[];
let host;
async function login(i,session){
 const addr='127.0.0.1:'+host.address.port;
 const ws=new WebSocket('ws://'+addr+'/play',{origin:'http://'+addr});
 sockets.push(ws);
 const rows=[];
 ws.on('message',data=>rows.push(JSON.parse(data)));
 await new Promise((yes,no)=>{ws.once('open',yes);ws.once('error',no);});
 const send=m=>ws.send(JSON.stringify(m));
 async function get(predicate){
  for(let i=0;i<100;i++){
   const found=rows.findLast(predicate);
   if(found)return found;
   await wait(25);
  }
  throw Error('Missing '+predicate+' last player '+JSON.stringify(rows.at(-1)?.players));
 }
 send(session?{type:'resume',session}:{type:'login',...people[i]});
 const welcome=await get(m=>m.type==='welcome');
 return {ws,welcome,rows,get,move(z,d,x=-600-i){
  const wet=d!==undefined;
  send({type:'move',zone:'town',mainland:true,x,z,yaw:0,
    y:wet?-.62-d:at(x,z).y-.01,grounded:!wet,moving:true,
    ...(wet?{coastDepth:d,stroke:true}:{})});
 }};
}
try{
 const opts={mainland:land,port:0,accountsDir};
 host=await startLocalServer({...opts,seedAccounts:people});
 await host.close();host=null;
 const store=makeStore(file);
 Object.assign(store.state.profiles[people[0].username],{platformGear:true,diveIntroduction:true,diveStyle:{look:'10000',dives:8}});
 store.save();
 host=await startLocalServer(opts);
 let a=await login(0);
 const b=await login(1);
 assert(a.welcome.progress.wearingDiveGear&&!b.welcome.progress.wearingDiveGear);
 async function pair(z,d){
  await wait(110);
  a.move(z,d);b.move(z,d===undefined?undefined:0);
 }
 const seen=(client,predicate)=>client.get(m=>m.type==='world'&&m.players.length===1&&predicate(m.players[0]));
 for(let z=149;z<=154;z++)await pair(z);
 for(let z=155;z<=166;z++)await pair(z,0);
 packets.push(await seen(a,r=>r.z===166&&r.coastDepth===0&&!r.wornSuit));
 packets.push(await seen(b,r=>r.z===166&&r.wornSuit==='10000'&&r.coastDepth===0));
 console.log('PASS mutual surface swimming, saved suit and ordinary appearance');
 await wait(90);
 b.move(166,1.4);
 a.move(166,4.8);
 await wait(250);
 for(const client of [a,b])assert.equal((await seen(client,()=>true)).players[0].coastDepth,0);
 console.log('PASS rejected unequipped dive and below-floor pose');
 const lap=async()=>{
  for(let i=0;i<56;i++){
   await wait(119);
   const x=-600+(i%14<7?i%14:14-i%14)*.63;
   a.move(166,1.4,x);
   b.move(166,0,x-1);
  }
 };
 await lap();
 packets.push(await seen(b,r=>r.coastDepth===1.4));
 if(process.argv.includes('--resume')){
  a.ws.terminate();
  await b.get(m=>m.type==='world'&&m.players.length===0&&m.zone==='town'&&b.rows.at(-1)===m);
  a=await login(0,a.welcome.session);
  b.rows.length=0;
  a.move(166,1.4,-560);
  await wait(160);
  assert(!b.rows.some(m=>m.type==='world'&&m.players.length));
  a.move(166,1.4);
  await seen(b,r=>r.coastDepth===1.4);
  assert.equal(a.welcome.progress.diveStyle.dives,8);
  console.log('PASS rejected distant resume, continued the same underwater trip');
 }
 await pair(166,0);
 await wait(220);
 assert(!a.rows.some(m=>m.action==='diveStyle'));
 await lap();
 await pair(166,0);await wait(240);
 assert(!a.rows.some(m=>m.action==='diveStyle'));
 console.log('PASS surfaced between underwater legs without ending dive');
 for(let z=165;z>=155;z--)await pair(z,0);
 for(let z=154;z>=149;z--)await pair(z);
 const log=await a.get(m=>m.action==='diveStyle'&&m.operation==='return');
 assert(log.ok&&log.diveStyle.dives===9);
 packets.push(await seen(b,r=>r.z===149&&r.coastDepth==null));
 for(let z=150;z<=154;z++)await pair(z);
 for(let z=155;z<=162;z++)await pair(z,0);
 await pair(149);
 await wait(200);
 assert.equal((await seen(b,()=>true)).players[0].z,149);
 assert.equal(a.rows.filter(m=>m.action==='diveStyle').length,1);
 assert(!b.rows.some(m=>m.action==='diveStyle'));
 console.log('PASS one award on landing, no repeat surface reward, return to last bank');
 await writeFile(join(dir,'packets.json'),JSON.stringify(packets));
 for(const s of sockets)s.terminate();
 await host.close();host=null;
 host=await startLocalServer(opts);
 const back=(await login(0)).welcome.progress,friend=(await login(1)).welcome.progress;
 assert.equal(back.diveStyle.dives,9);
 assert.equal(back.diveStyle.look,'10000');
 assert(back.wearingDiveGear);
 assert.equal(friend.diveStyle.dives,0);
 console.log('PASS host restart, gear and look preserved, diver 8 to 9, surface swimmer 0');
}finally{
 for(const s of sockets)s.terminate();
 if(host)await host.close();
 await rm(accountsDir,{recursive:true,force:true});
}
