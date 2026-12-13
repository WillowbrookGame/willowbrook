import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {join,resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {once} from 'node:events';
import {pathToFileURL} from 'node:url';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';
import {CITY_HALL} from './city_hall.mjs';

const source=resolve(process.argv[2]??'game/network/browser/standalone-runtime');
const {WebSocket}=(await selectRuntime(source)).webSockets();
const {makeStore}=await import(pathToFileURL(join(source,'world-store.mjs')).href);
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-cityhall-'));
const file=join(accountsDir,'preview-accounts-v1.json');
const credentials=['hall_new_hire','hall_existing'].map(username=>({username,password:'isolated city hall fixture'}));
const pause=ms=>new Promise(r=>setTimeout(r,ms));
let server;
const sockets=[];
async function session(credentials){
 const endpoint='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+endpoint+'/play',{origin:'http://'+endpoint});
 sockets.push(ws);
 const rows=[];
 ws.on('message',m=>rows.push(JSON.parse(m)));
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 const take=async(pred,from=0)=>{
  for(let j=0;j<260;j++){const row=rows.slice(from).find(pred);if(row)return row;await pause(10);}
  throw Error('Expected City Hall message did not arrive');
 };
 const action=(action,operation,values={})=>{
  const n=rows.length;
  send({type:'progress',action,operation,...values});
  return take(r=>r.type==='progress'&&r.action===action&&r.operation===operation,n);
 };
 const move=async(zone,x,z,grounded=true)=>{
  await pause(45);
  send({type:'move',zone,x,y:0,z,yaw:0,grounded,moving:false});
  await pause(45);
 };
 send({type:'login',...credentials});
 return {action,move,welcome:await take(r=>r.type==='welcome')};
}
try{
 server=await startLocalServer({source,port:0,accountsDir,seedAccounts:credentials});
 await server.close();
 const store=makeStore(file);
 const [fresh,employed]=credentials.map(u=>store.state.profiles[u.username]);
 fresh.stars=60;
 employed.jobMembership=['park'];employed.hasJob=true;employed.classes.park={tier:2,paid:0};employed.stars=11;
 store.save();
 server=await startLocalServer({source,port:0,accountsDir});
 const a=await session(credentials[0]),b=await session(credentials[1]);
 assert.ok(b.welcome.progress.jobs.memberships.includes('park'));
 assert.equal(b.welcome.progress.classes.park.tier,2);
 assert.equal(a.welcome.progress.jobs.eligible,true);
 const hire=()=>a.action('jobs','hire',{job:'park'});
 const hunt=()=>a.action('scavenger','start',{requestId:'start-city-hall-fixture',runId:null});
 const pay=()=>a.action('classes','pay',{course:'park',amount:50,tier:0,paid:0,requestId:'class-city-hall-fixture'});
 await a.move('town',24,-26);
 assert.equal((await a.action('cityHall','enter')).ok,false);
 assert.equal((await hire()).ok,false);
 assert.equal((await hunt()).ok,false);
 await a.move('city_hall',...CITY_HALL.counter);
 assert.equal((await hire()).ok,false);
 const out=[CITY_HALL.door[0],CITY_HALL.door[1]+1.8];
 await a.move('town',...out,false);
 assert.equal((await a.action('cityHall','enter')).ok,false,'on-foot grounded approach required');
 await a.move('town',...out);
 assert.equal((await a.action('cityHall','enter')).ok,true);
 await a.move('private',0,0); // Actual browser sends this while the next scene binds.
 await a.move('city_hall',...CITY_HALL.counter);
 assert.equal((await hire()).ok,false,'first City Hall pose must be the lobby spawn');
 await a.move('city_hall',...CITY_HALL.spawn);
 assert.equal((await hire()).ok,false);
 assert.equal((await hunt()).ok,false);
 await a.move('city_hall',0,-4.7);
 assert.equal((await hire()).ok,false,'counter rear is unauthorized');
 await a.move('city_hall',...CITY_HALL.counter);
 const hired=await hire();assert.equal(hired.ok,true,hired.text);
 assert.ok(hired.jobs.memberships.includes('park'));
 assert.deepEqual(hired.jobs.completed,[]);
 assert.equal(hired.stars,60,'Hiring neither requires errands nor spends Stars');
 const tuition=await pay();assert.equal(tuition.ok,false,tuition.text);assert.equal(tuition.stars,60);
 assert.match(tuition.error,/retired/i);
 assert.equal((await pay()).stars,60);
 const started=await hunt();assert.equal(started.ok,true,started.text);
 assert.equal(started.scavenger.placements.length,8);
 assert.equal((await a.action('parkMowing','start',{request:'aabbccddeeff112233445566'})).ok,false);
 assert.equal((await a.action('cityHall','leave')).ok,true);
 await a.move('town',16,-17.55);
 assert.equal((await a.action('parkMowing','start',{request:'bbccddeeff11223344556677'})).ok,true);
 await a.move('city_hall',...CITY_HALL.spawn);
 await a.move('city_hall',...CITY_HALL.counter);
 assert.equal((await hire()).ok,false,'exit cleared peer admission');
 // A private pose once inside is a real departure, not a loading placeholder.
 await a.move('town',...out);
 assert.equal((await a.action('cityHall','enter')).ok,true);
 await a.move('city_hall',...CITY_HALL.spawn);
 await a.move('city_hall',...CITY_HALL.counter);
 await a.move('private',0,0);
 await a.move('city_hall',...CITY_HALL.spawn);
 await a.move('city_hall',...CITY_HALL.counter);
 assert.equal((await hire()).ok,false,'leaving an entered hall invalidates its lease');
 const saved=makeStore(file).state.profiles[fresh.username];
 assert.deepEqual(saved.jobMembership,['park']);
 assert.equal(saved.classes.park.tier,0);
 assert.equal(saved.stars,60);
 assert.ok(saved.previewScavenger.runId);
 console.log('PASS City Hall real sockets: won’t admit remotely or in-air; requires lobby arrival and counter; hire, class, hunt, exit revocation; park bay works and existing tiers are unchanged.');
}finally{
 for(const s of sockets)s.terminate();
 await server?.close();
 await rm(accountsDir,{recursive:true,force:true});
}
