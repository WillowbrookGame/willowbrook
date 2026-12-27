
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const coral=JSON.parse(readFileSync(new URL('./reef_kingdom.json',import.meta.url),'utf8'));
import {createRequire} from 'node:module';
import {join,resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {mkdir,mkdtemp,rename,rmdir,unlink,writeFile} from 'node:fs/promises';
import {once} from 'node:events';
import {startLocalServer} from './server.mjs';

const source=resolve(process.argv[2]);
const require=createRequire(join(source,'package.json'));
const {WebSocket}=require(source.endsWith('standalone-runtime')?'./vendor/ws':'ws');
const scratch=await mkdtemp(join(tmpdir(),'willowbrook-disposable-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-disposable-web-'));
const seeds=[{username:'qa_alder',password:'disposable fixture alpha'},{username:'qa_birch',password:'disposable fixture bravo'}];
const options={source,webRoot,accountsDir:scratch,port:0};
const logs=[];
await writeFile(join(webRoot,'index.html'),'<title>Disposable preview</title>');
let server=await startLocalServer({...options,seedAccounts:seeds,log:r=>logs.push(r)});
const sockets=[];
const base=()=> 'http://127.0.0.1:'+server.address.port;
async function connect(origin=base()){
 const ws=new WebSocket(base().replace('http','ws')+'/play',origin?{origin}:{});
 sockets.push(ws);
 const messages=[];
 ws.on('message',body=>messages.push(JSON.parse(body)));
 await once(ws,'open');
 return {
  ws,
  send:m=>ws.send(JSON.stringify(m)),
  take:async filter=>{
   const expires=Date.now()+4000;
   while(Date.now()<expires){
    const i=messages.findIndex(filter);
    if(i!==-1)return messages.splice(i,1)[0];
    await new Promise(r=>setTimeout(r,15));
   }
   throw Error('Expected response did not arrive');
  },
 };
}
const pose=(zone,x=0,z=0)=>({type:'move',zone,x,y:0,z,yaw:0,moving:false,grounded:true});
const tend={type:'progress',action:'tendGarden'};
async function login(seed){
 const socket=await connect();
 socket.send({type:'login',...seed});
 return [socket,await socket.take(m=>m.type==='welcome')];
}
try{
 assert.equal(server.address.address,'127.0.0.1');
 assert.equal((await fetch(base()+'/preview-accounts-v1.json')).status,404);
 await assert.rejects(connect('https://unrelated.invalid'),/403/);
 await assert.rejects(connect(null),/403/);
 const denied=await connect();denied.send(tend);
 assert.equal((await denied.take(m=>m.type==='denied')).error,'Sign in to play online.');
 const wrong=await connect();wrong.send({type:'login',username:seeds[0].username,password:'not the correct password'});
 assert.match((await wrong.take(m=>m.type==='denied')).error,/incorrect/);
 const [a,aw]=await login(seeds[0]),[b,bw]=await login(seeds[1]);
 assert.notEqual(aw.id,bw.id);
 assert.notEqual(aw.session,bw.session);
 const progressKeys=['activitySaves','airMail','bankCoinWork','bankEligible','canyonLog','cityLog','classes','coralPrizes','coralRescues','deepLog','diveStyle','fishing','flightGear','flightLicenses','furniture','gardenLastTendedAt','gearLog',
  'home','homePlots','jobs','libraryShelving','mortgage','neighborQuests','nightLog','nurseryLog','nurseryPotting','parkMowingWork',
  'pets','prismLog','reefPhotos','reefRace','reefSurvey','salonStyling','scavenger','scavengerLeaderboard','serverTime','skateQuest','starlightRhythm',
  'stars','stormLog','subLog','turtleStep','vehicleOffer','wardrobe','yard'];
 for(const welcome of [aw,bw]){
  assert.deepEqual(Object.keys(welcome.progress).sort(),progressKeys);
  assert.deepEqual(welcome.progress.wardrobe,{character:welcome.character,style:'-----',owned:[],revision:0});
 }
 assert.equal(aw.alias,seeds[0].username);
 assert.equal(aw.progress.stars,0);
 assert.equal(bw.progress.stars,0);
 a.send(pose('town',0,4));b.send(pose('town',3,4));
 const world=await a.take(m=>m.type==='world'&&m.players.some(q=>q.id===bw.id));
 for(const row of [...world.players,...world.presence]){
  for(const privateKey of ['session','stars','wardrobe','owned','purchases'])assert.ok(!Object.hasOwn(row,privateKey));
  assert.ok(!Object.hasOwn(row,'style')); // Original outfit does not need a public override.
 }
 b.send(pose('beach',3,4));
 await a.take(m=>m.type==='world'&&!m.players.some(q=>q.id===bw.id)&&m.presence.some(q=>q.place==='At the beach'));
 a.send(tend);
 assert.equal((await a.take(m=>m.type==='progress')).ok,false);
 // Client-supplied reward, identity, and position are never accepted as mutation fields.
 a.send({...tend,stars:999,x:20,z:49,accountId:bw.id});
 assert.equal((await a.take(m=>m.type==='progress')).stars,0);
 a.send(pose('town',20,49));
 a.send(tend);
 const saved=await a.take(m=>m.type==='progress'&&m.ok);
 assert.equal(saved.stars,2);
 a.send(tend);
 let repeated=await a.take(m=>m.type==='progress');
 assert.equal(repeated.ok,false);
 assert.equal(repeated.stars,2);
 assert.match(repeated.error,/resting/i);
 const fly=async route=>{
  a.send({type:'progress',action:'airMail',route});
  return a.take(m=>m.type==='progress'&&m.action==='airMail');
 };
 assert.equal((await fly(0)).ok,false,'Must be at the airfield');
 a.send(pose('airfield',-11,24));
 assert.equal((await fly(2)).ok,false,'Cannot skip two courses');
 assert.equal((await fly(0)).airMail,1);
 assert.equal((await fly(0)).airMail,1,'Duplicate flight does not grant another pass');
 assert.equal((await fly(1)).airMail,2);
 if(source.endsWith('standalone-runtime')){
  // Simulate a write failure before commit, then a backup failure after it.
  const tmp=join(scratch,'preview-accounts-v1.json.tmp');
  await mkdir(tmp);
  try{
   const failed=await fly(2);
   assert.equal(failed.ok,false);
   assert.equal(failed.airMail,2,'A failed save can be retried');
  }finally{await rmdir(tmp);}
  const backups=join(scratch,'backups');
  await rename(backups,backups+'.hold');
  await writeFile(backups,'unavailable');
  try{
   const earned=await fly(2);
   assert.equal(earned.ok,true);
   assert.equal(earned.airMail,3,'A backup failure must not erase a committed license');
  }finally{
   await unlink(backups);
   await rename(backups+'.hold',backups);
  }
 }
 assert.equal((await fly(2)).airMail,3);
 assert.equal((await fly(3)).ok,false,'Free flight is not a course');
 const help=async step=>{
  a.send({type:'progress',action:'turtleRescue',step});
  return a.take(m=>m.type==='progress'&&m.action==='turtleRescue');
 };
 assert.equal(aw.progress.turtleStep,0);
 assert.equal((await help(0)).ok,false,'Not diving');
 a.send(pose('reef',-20,15));
 assert.equal((await help(0)).ok,false,'Too far from Pebble');
 const stops=[[0,1,4.3,-3.25,10.7],[1,2,13.6,-5,10.5],[2,3,8.8,-4.1,14.5],[3,4,4.85,-3.38,10.13],
  [4,6,14,-3.4,41.5],[6,7,36,-3.5,42.5],[7,5,44,-3.95,61.5]];
 for(const [step,next,x,y,z] of stops){
  if(step===1){
   await new Promise(r=>setTimeout(r,45));
   a.send({...pose('reef',x,z),y:-2.4});
   assert.equal((await help(step)).ok,false,'The float still needs to sink');
  }
  if(step===4)assert.equal((await help(7)).ok,false,'Cannot skip both channels');
  await new Promise(r=>setTimeout(r,45));
  a.send({...pose('reef',x,z),y});
  if(step===0){
   assert.equal((await help(1)).ok,false,'Cannot skip the rescue');
   if(source.endsWith('standalone-runtime')){
    const tmp=join(scratch,'preview-accounts-v1.json.tmp');
    await mkdir(tmp);
    try{assert.equal((await help(0)).turtleStep,0,'Failed save keeps the checkpoint');}
    finally{await rmdir(tmp);}
   }
  }
  assert.equal((await help(step)).turtleStep,next);
  assert.equal((await help(step)).turtleStep,next,'Retries are idempotent');
 }
 assert.equal((await help(5)).ok,false);
 const finish=async (site,pickup=false,round=1)=>{
  a.send({type:'progress',action:'coralRescue',site,round,pickup,stars:10000});
  return a.take(m=>m.type==='progress'&&m.action==='coralRescue');
 };
 const visit=async ([x,y,z])=>{
  await new Promise(r=>setTimeout(r,50));
  a.send({...pose('reef',x,z),y});
 };
 const spots=aw.progress.coralPrizes.spots;
 assert.equal(aw.progress.coralRescues,0);
 assert.equal((await finish(4)).ok,false);
 await visit(coral.home);
 assert.equal((await finish(0)).ok,false,'The school must pass the course');
 await visit(coral.crabs[1]);
 assert.equal((await finish(2)).ok,false,'No payout without the shell');
 assert.equal((await finish(2,true)).ok,false,'No pickup at a distance');
 let receipt;
 for(const [site,flags,total] of [[2,4,4],[0,5,9],[3,13,11],[1,15,17]]){
  if(site===0){
   for(const point of [coral.school,...coral.gates,coral.home])await visit(point);
  }else{
   await visit(coral.shells[spots[site-1]]);
   assert.equal((await finish(site,true)).ok,true);
   await visit(coral.crabs[site-1]);
  }
  receipt=await finish(site);
  assert.equal(receipt.coralRescues,flags);
  assert.equal(receipt.stars,total);
  assert.equal((await finish(site)).stars,total,'Duplicate delivery never pays twice');
 }
 const next=receipt.coralPrizes.spots;
 assert.ok(next.every((n,i)=>n!==spots[i]));
 assert.equal((await finish(1,false,2)).ok,false);
 await visit(coral.shells[next[0]]);
 assert.equal((await finish(1,true,2)).ok,true);
 await visit(coral.crabs[0]);
 assert.equal((await finish(1,false,2)).stars,18);
 assert.equal((await finish(1,false,3)).ok,false);
 await visit(coral.shells[next[1]]);
 assert.equal((await finish(2,true,2)).coralPrizes.bag,2);
 b.send(pose('dive_shop'));
 const shop=await b.take(m=>m.type==='world'&&m.zone==='dive_shop');
 const other=shop.presence.find(row=>row.alias===seeds[0].username);
 assert.deepEqual(other.reefWins,[1,2,1,1]);
 assert.deepEqual(Object.keys(other).sort(),['alias','canyonPrizes','cityPrizes','deepPrizes','gearPrizes','nightPrizes','nurseryPrizes','place','prismPrizes','raceCups','reefWins','stormPrizes','subPrizes']);
 assert.equal(shop.presence.filter(r=>r.reefWins).length,1,'Own case stays out of visitor list');
 b.send(pose('town'));
 assert.ok((await b.take(m=>m.type==='world'&&m.zone==='town')).presence.every(r=>!r.reefWins));
 // Old account-scoped data is imported once. A second device cannot replace
 // the player's current choices with the device's older copy.
 let serial=0;
 const activity=async (section,value,operation='update',climbStart=undefined)=>{
  const requestId='activity_'+(++serial);
  a.send({type:'progress',action:'activitySave',operation,section,value,requestId,climbStart});
  return a.take(m=>m.type==='progress'&&m.action==='activitySave'&&m.requestId===requestId);
 };
 assert.deepEqual(aw.progress.activitySaves,{});
 assert.equal((await activity('climb',9,'import')).ok,true);
 assert.equal((await activity('climb',17)).activitySaves.climb,17);
 assert.equal((await activity('climb',5)).activitySaves.climb,17);
 assert.equal((await activity('climb',17,'update',15)).ok,true);
 assert.equal((await activity('climb',17,'update',7)).ok,true);
 assert.equal((await activity('climb',17,'update',19)).ok,false);
 assert.equal((await activity('climb',51)).ok,false);
 assert.equal((await activity('stars',200)).ok,false);
 const bag={collected:['field_notebook','garden_seeds'],selected:'field_notebook'};
 assert.equal((await activity('backpack',{...bag,collected:['jetpack']})).ok,false);
 assert.equal((await activity('backpack',{...bag,selected:'jetpack'})).activitySaves.backpack.selected,'');
 assert.equal((await activity('backpack',bag)).ok,true);
 assert.deepEqual((await activity('backpack',{collected:[],selected:''},'import')).activitySaves.backpack,bag);
 const garage={kit:2,badges:1,level:1,gas:true,fx_off:false,music_off:true,records:[36.5,0,0,0],cups:1,medals:[1,0,0]};
 assert.equal((await activity('snowbell',{...garage,medals:[1,1,0]})).ok,false);
 assert.equal((await activity('snowbell',{...garage,badges:0})).ok,false);
 assert.equal((await activity('snowbell',garage)).ok,true);
 assert.equal((await activity('snowbell',{...garage,records:[41,0,0,0]})).activitySaves.snowbell.records[0],36.5);
 const raft=await activity('raft',80);
 assert.equal(raft.stars,18);
 assert.equal(raft.activitySaves.raft,0,'Outfit uses server rescue counts');
 const expected={climb:17,backpack:bag,snowbell:garage,raft:0};
 assert.deepEqual(raft.activitySaves,expected);
 a.send({type:'progress',action:'reefPhotos',operation:'record',species:'humpback',requestId:'reef_photo_1234'});
 assert.equal((await a.take(m=>m.action==='reefPhotos')).ok,true);
 const survey=async subject=>{
  a.send({type:'progress',action:'reefSurvey',requestId:'survey_'+subject,subject,round:1});
  return a.take(m=>m.action==='reefSurvey');
 };
 const counter=async ()=>{
  await new Promise(r=>setTimeout(r,55));
  a.send(pose('dive_shop',-2,2));
 };
 assert.deepEqual(aw.progress.reefSurvey,{done:0,shots:-1});
 await counter();
 assert.deepEqual((await survey('start')).reefSurvey,{done:0,shots:0});
 assert.equal((await survey('claim')).ok,false);
 assert.equal((await survey('clownfish')).ok,false);
 await visit([30,-14,-40]);
 assert.equal((await survey('gate')).ok,false);
 await visit([0,-8,0]);
 assert.deepEqual((await survey('gate')).reefSurvey,{done:0,shots:2});
 await visit([-6,-3,13]);
 assert.equal((await survey('sunfish')).ok,false);
 assert.deepEqual((await survey('clownfish')).reefPhotos,['humpback','clownfish']);
 assert.equal((await survey('claim')).ok,false);
 await counter();
 const reward=await survey('claim');
 assert.deepEqual(reward.reefSurvey,{done:1,shots:-1});
 assert.equal(reward.stars,23);
 assert.equal((await survey('claim')).stars,23,'One award even if the receipt was lost');
 const disconnect=once(b.ws,'close');b.ws.close();await disconnect;
 await a.take(m=>m.type==='world'&&m.presence.length===1);
 const reload=await connect();reload.send({type:'resume',session:aw.session});
 const replay=await reload.take(m=>m.type==='welcome');
 assert.equal(replay.id,aw.id);
 assert.equal(replay.progress.stars,23);
 assert.equal(replay.progress.gardenLastTendedAt,saved.gardenLastTendedAt);
 await a.take(m=>m.type==='denied');
 await server.close();
 server=await startLocalServer(options);
 const resumed=await connect();resumed.send({type:'resume',session:aw.session});
 const loaded=await resumed.take(m=>m.type==='welcome');
 assert.equal(loaded.id,aw.id);
 assert.equal(loaded.progress.stars,23);
 assert.deepEqual(loaded.progress.reefSurvey,{done:1,shots:-1});
 assert.deepEqual(loaded.progress.activitySaves,expected,'Server restart retains activity progress');
 assert.equal(loaded.climbStart,7,'Server restart remembers the replay stage separately');
 assert.deepEqual(loaded.progress.coralPrizes.wins,[1,2,1,1]);
 assert.equal(loaded.progress.coralPrizes.bag,2);
 assert.equal(loaded.progress.coralRescues,15,'All four rescues persist');
 assert.equal(loaded.progress.turtleStep,5,'Pebble remembers the diver after a restart');
 assert.equal(loaded.progress.airMail,3,'Pilot license survives a restart');
 assert.deepEqual(loaded.progress.wardrobe,aw.progress.wardrobe);
 resumed.send(pose('town',20,49));resumed.send(tend);
 repeated=await resumed.take(m=>m.type==='progress');
 assert.equal(repeated.ok,false);
 assert.equal(repeated.stars,23);
 const signout=once(resumed.ws,'close');resumed.send({type:'logout'});await signout;
 const retired=await connect();retired.send({type:'resume',session:aw.session});
 assert.match((await retired.take(m=>m.type==='denied')).error,/sign in again/i);
 const [,fresh]=await login(seeds[0]);
 assert.equal(fresh.progress.stars,23);
 assert.deepEqual(fresh.progress.activitySaves,expected);
 assert.equal(fresh.climbStart,7,'A fresh sign-in returns to the same stage');
 assert.deepEqual(fresh.progress.reefPhotos,['humpback','clownfish']);
 assert.equal(fresh.progress.turtleStep,5);
 assert.deepEqual(fresh.progress.coralPrizes.wins,[1,2,1,1]);
 assert.equal(fresh.progress.coralPrizes.bag,2);
 const [jobsPlayer,unchanged]=await login(seeds[1]);
 assert.equal(unchanged.progress.stars,0);
 assert.deepEqual(unchanged.progress.activitySaves,{});
 assert.equal(unchanged.climbStart,undefined,'Another account starts at the launch deck');
 assert.deepEqual(unchanged.progress.reefPhotos,[]);
 assert.deepEqual(unchanged.progress.reefSurvey,{done:0,shots:-1});
 assert.equal(unchanged.progress.coralRescues,0,'Each diver has a separate garden');
 assert.equal(unchanged.progress.turtleStep,0,'Other divers have their own rescue');
 assert.equal(unchanged.progress.airMail,0,'Each pilot earns their own license');
 assert.equal(unchanged.progress.gardenLastTendedAt,null);
 assert.ok(!unchanged.progress.jobs.available.some(m=>m.job==='cafe'));
 assert.ok(!unchanged.progress.jobs.available.some(m=>m.job==='store'));
 const park=unchanged.progress.jobs.available.find(m=>m.kind==='starter'&&m.job==='park');
 assert.equal(park.zone,'town');
 const stay=at=>setInterval(()=>jobsPlayer.send(pose(at.zone,at.x,at.z)),150);
 const jobInteract=()=>jobsPlayer.send({type:'progress',action:'jobs',operation:'interact',job:'park'});
 const complete=async at=>{
  await new Promise(resolve=>setTimeout(resolve,55));
  jobsPlayer.send(pose(at.zone,at.x,at.z));
  jobInteract();
  const timer=stay(at);
  try{
   const started=await jobsPlayer.take(m=>m.type==='progress'&&m.action==='jobs'&&m.operation==='interact');
   assert.equal(started.ok,true,started.text);
   return await jobsPlayer.take(m=>m.type==='progress'&&m.action==='jobs'&&m.operation==='finish');
  }finally{clearInterval(timer);}
 };
 const step=await complete(park);
 assert.equal(step.stars,0);
 const done=await complete(step.jobs.current);
 assert.equal(done.stars,1);
 assert.equal(done.jobs.current,null);
 assert.deepEqual(done.jobs.completed,['park']);

 assert.ok(logs.every(r=>!('invite'in r)&&!('session'in r)&&!('username'in r)&&!('password'in r)));
 await assert.rejects(startLocalServer({...options,port:24862}),/separate port/);
 await assert.rejects(startLocalServer({...options,accountsDir:source}),/outside/);
 console.log('PASS: isolated disposable accounts, origin gate, anonymous denial, secret-free presence, shared/private map visibility, isolated server-calculated garden reward, duplicate rejection, reload/restart progress, and logout revocation.');
}finally{
 for(const ws of sockets)ws.terminate();
 await server.close();
}

