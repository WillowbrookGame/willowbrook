import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {once} from 'node:events';
import {mkdir,mkdtemp,readFile,readdir,rm,writeFile,copyFile,access,symlink,realpath} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {dirname,join,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {setTimeout as wait} from 'node:timers/promises';
import {standaloneRoot,selectRuntime,sourceArgument} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';
import {CITY_HALL,cityHallPoseAllowed} from './city_hall.mjs';
import {claimDeskWriter} from './family_desk_preview.mjs';
import {openPreviewAccounts} from './preview_accounts.mjs';
import {createPaintballRewards} from './paintball_rewards_preview.mjs';

const here=dirname(fileURLToPath(import.meta.url));
const manifest=JSON.parse(await readFile(join(here,'standalone-runtime-manifest.json'),'utf8'));
async function members(root,prefix=''){
 const files=[];
 for(const entry of await readdir(join(root,prefix),{withFileTypes:true})){
  const name=prefix+entry.name;
  if(entry.isDirectory())files.push(...await members(root,name+'/'));
  else{assert.ok(entry.isFile(),'No links or special files in standalone runtime');files.push(name);}
 }
 return files;
}
assert.deepEqual((await members(standaloneRoot)).sort(),Object.keys(manifest.files).sort());
for(const [file,{bytes,sha256}] of Object.entries(manifest.files)){
 const data=await readFile(join(standaloneRoot,file));
 assert.equal(data.length,bytes,file);
 assert.equal(createHash('sha256').update(data).digest('hex'),sha256,file);
}
const fsPermissions=dir=>['--permission','--allow-fs-read='+dir,'--allow-fs-write='+dir];
if(process.argv[2]!=='--relocated-fixture'){
 assert.deepEqual(await readFile(join(standaloneRoot,'public/job-catalog.json')),await readFile(join(here,'../../progression/web_tasks.json')),'Run sync-job-catalog.mjs after editing the shared job catalog');
 const temp=await realpath(await mkdtemp(join(tmpdir(),'willowbrook-standalone-test-')));
 try{
  const source=resolve(here,'../../..');
  const project=join(temp,'relocated-project'),relBrowser='game/network/browser';
  // Copy only audited current server modules + DB-independent catalogs. No checkout, installs, exports, or data.
  const code=['server.mjs','runtime_source.mjs','parent_desk_setup.mjs','test-standalone-runtime.mjs','standalone-runtime-manifest.json','hide_seek_geometry.json','city_hall_route.json','woods_route.json',
   'dive_styles.json','reef_events.json','reef_night.json','reef_deep.json','reef_nursery.json','reef_city.json','reef_prisms.json','reef_canyon.json','reef_race.json','reef_survey.json','reef_kingdom.json','reef_turtle.json','reef_cargo.json'];
  const imports=/^import\s.*?\sfrom '\.\/([^']+)'/gm;
  for(let i=0;i<code.length;i++){
   if(!code[i].endsWith('.mjs'))continue;
   const data=await readFile(join(here,code[i]),'utf8');
   for(const match of data.matchAll(imports))if(!code.includes(match[1]))code.push(match[1]);
  }
  const files=[
   ...code.map(file=>relBrowser+'/'+file),
   ...Object.keys(manifest.files).map(file=>relBrowser+'/standalone-runtime/'+file),
   'game/balloon_climb/star_decks.json','game/balloon_climb/star_rules.json',
   'game/scavenger/spots.json','game/vehicles/side_driveways.json','game/starlight/chart.json','game/bank/coin_rounds.json','game/park/mow_rules.json'
  ];
  for(const file of files){
   const target=join(project,file);
   await mkdir(dirname(target),{recursive:true});
   await copyFile(join(source,file),target);
  }
  const linked=await symlink(project,join(temp,'project-alias'),process.platform==='win32'?'junction':'dir').then(()=>true,error=>{if(error.code==='EPERM'||error.code==='EACCES')return false;throw error;});
  const runFromFixture={cwd:temp,env:{...process.env,HOME:temp,USERPROFILE:temp,NODE_PATH:'',NODE_OPTIONS:''}};
  const deskData=join(temp,'willowbrook-family-desk-closure'), marker=join(deskData,'.willowbrook-family-desk-opt-in');
  await mkdir(deskData);
  await writeFile(marker,'willowbrook-local-family-desk-v1\n');
  execFileSync(process.execPath,[join(project,relBrowser,'parent_desk_setup.mjs'),'--accounts-dir',deskData,'--parent-desk-file',marker,'--owner','closure_owner'],{...runFromFixture,input:'Disposable desk setup password\n',stdio:['pipe','pipe','pipe'],timeout:10000});
  const releaseWriter=claimDeskWriter(deskData);
  releaseWriter();
  execFileSync(process.execPath,[...fsPermissions(temp),join(project,relBrowser,'test-standalone-runtime.mjs'),'--relocated-fixture',temp,linked?'junction':'no-junction'],{
   ...runFromFixture,stdio:'inherit',timeout:45000
  });
 }finally{await rm(temp,{recursive:true,force:true});}
}else{
 const temp=process.argv[3], project=resolve(here,'../../..'), site=join(temp,'static'), data=join(temp,'isolated-test-accounts');
 assert.equal(process.permission.has('fs.read',dirname(temp)),false);
 assert.equal(process.permission.has('fs.write',dirname(temp)),false);
 const deskData=join(temp,'willowbrook-family-desk-closure');
 const uncreated=join(project,'unsafe-account-location'), alias=join(temp,'project-alias');
 const seeds=[{username:'closure_alpha',password:'disposable closure alpha'},{username:'closure_beta',password:'disposable closure beta'}];
 const runtime=await selectRuntime();
 const {WebSocket}=runtime.webSockets();
 const clients=[];
 let server;
 async function connect(seed,origin=base()){
  const ws=new WebSocket(base().replace('http:','ws:')+'/play',{origin});
  ws.on('error',()=>{});
  clients.push(ws);
  const messages=[];
  ws.on('message',raw=>{messages.push(JSON.parse(raw));if(messages.length>100)messages.shift();});
  await once(ws,'open');
  const send=message=>ws.send(JSON.stringify(message));
  const take=async check=>{
   const deadline=Date.now()+4000;
   while(Date.now()<deadline){
    const i=messages.findIndex(check);
    if(i>=0)return messages.splice(i,1)[0];
    await wait(8);
   }
   throw Error('Expected standalone WS message: '+check.toString());
  };
  send(seed.type==='join'?seed:{type:'login',...seed});
  return {send,take,welcome:await take(m=>m.type==='welcome')};
 }
 const base=()=> 'http://127.0.0.1:'+server.address.port;
 const move=(zone,x,z)=>({type:'move',zone,x,y:0,z,yaw:0,moving:false,grounded:true});
 const close=async()=>{for(const ws of clients.splice(0))ws.terminate();await server?.close();server=null;};

 assert.equal(sourceArgument(['--port','24863']),undefined);
 assert.throws(()=>sourceArgument(['--source','--port']),/explicit/);
 assert.throws(()=>sourceArgument(['--source','a','--source','b']),/explicit/);
 await assert.rejects(selectRuntime(join(temp,'missing-explicit-source')),e=>e.code==='ENOENT');
 await assert.rejects(startLocalServer({port:0,accountsDir:uncreated}),/outside/);
 await assert.rejects(access(uncreated),e=>e.code==='ENOENT');
 if(process.argv[4]==='junction'){
  await assert.rejects(startLocalServer({port:0,accountsDir:join(alias,'unsafe-account-location')}),/outside/);
  await assert.rejects(access(uncreated),e=>e.code==='ENOENT');
 }else console.log('SKIP junction fixture: host disallows creating temporary links.');
 await assert.rejects(startLocalServer({port:0,webRoot:standaloneRoot}),/separate static/);
 await mkdir(site);
 await writeFile(join(site,'index.html'),'<title>Standalone static sentinel</title>');
 const desk=JSON.parse(await readFile(join(deskData,'preview-accounts-v1.json'),'utf8'));
 assert.equal(desk.familyDesk.owner.username,'closure_owner');
 assert.equal(Object.keys(desk.profiles).length,0);
 try{
  server=await startLocalServer({port:0,webRoot:site});
  const guest=alias=>connect({type:'join',code:server.invite,alias});
  const one=await guest('Oak'),two=await guest('Elm');
  assert.equal(cityHallPoseAllowed({},move('city_hall',CITY_HALL.roomBounds[0]+1,0),Date.now(),false),false);
  assert.equal(cityHallPoseAllowed({},move('city_hall',...CITY_HALL.spawn),Date.now()),false);
  one.send(move('city_hall',...CITY_HALL.spawn));
  two.send(move('city_hall',...CITY_HALL.spawn));
  await one.take(m=>m.type==='world'&&m.zone==='city_hall'&&m.players[0]?.id===two.welcome.id);
  await two.take(m=>m.type==='world'&&m.zone==='city_hall'&&m.players[0]?.id===one.welcome.id);
  await close();
  console.log('PASS City Hall visibility on an invite-only server');
  server=await startLocalServer({port:0,accountsDir:data,webRoot:site,seedAccounts:seeds,enableWeather:true,enableHideSeek:true,enableHomeVisits:true});
  assert.equal(server.address.address,'127.0.0.1');
  assert.equal((await fetch(base()+'/health')).status,200);
  assert.match(await (await fetch(base()+'/')).text(), /standalone static sentinel/i);
  for(const file of ['world-store.mjs','standalone-runtime-manifest.json','standalone-runtime/vendor/ws/index.js','preview-accounts-v1.json'])assert.equal((await fetch(base()+'/'+file)).status,404);
  await assert.rejects(connect(seeds[0],'https://wrong-origin.invalid'),/403/);
  const a=await connect(seeds[0]),b=await connect(seeds[1]);
  assert.ok(a.welcome.id&&a.welcome.progress.classes&&a.welcome.progress.jobs&&a.welcome.progress.fishing);
  // Reef poses use the same route as the exported game, including vertical movement and isolation.
  const reefPose=(y,x)=>({...move('reef',x,12),y,grounded:false,moving:true});
  a.send(reefPose(-17.4,3)); b.send(reefPose(-16,1));
  const aReef=await a.take(m=>m.type==='world'&&m.zone==='reef'&&m.players.some(p=>p.id===b.welcome.id&&p.y===-16));
  const bReef=await b.take(m=>m.type==='world'&&m.zone==='reef'&&m.players.some(p=>p.id===a.welcome.id&&p.y===-17.4));
  assert.ok(aReef.players.some(p=>p.moving&&!p.grounded));
  assert.ok(bReef.presence.some(p=>p.alias===seeds[0].username&&p.place==='At the reef'));
  b.send(move('beach',0,12));
  await b.take(m=>m.type==='world'&&m.zone==='beach'&&!m.players.length);
  await a.take(m=>m.type==='world'&&m.zone==='reef'&&!m.players.length&&m.presence.some(p=>p.alias===seeds[1].username&&p.place==='At the beach'));
  b.send(move('town',0,12));
  await b.take(m=>m.type==='world'&&m.zone==='town'&&!m.players.length);
  b.send({...move('town',1,12),y:-15});
  b.send(reefPose(-16,5));
  await a.take(m=>m.type==='world'&&m.zone==='reef'&&m.players.some(p=>p.id===b.welcome.id&&p.x===5));
  console.log('PASS two browser protocol peers: deep Reef poses, roster, Beach/Town isolation, and re-entry');
  for(const zone of ['bank','vet','salon','store','cafe','library','arcade','city_hall','dive_shop']){
   if(zone==='city_hall'){
    for(const client of [a,b]){
     client.send(move('town',...CITY_HALL.door));
     client.send({type:'progress',action:'cityHall',operation:'enter'});
     assert.equal((await client.take(m=>m.type==='progress'&&m.action==='cityHall')).ok,true);
     client.send(move('private',0,0));
    }
   }
   const z=zone==='city_hall'?CITY_HALL.spawn[1]:3;
   a.send(move(zone,-1,z));
   b.send(move(zone,1,z));
   const sees=(client,other,x)=>client.take(m=>m.type==='world'&&m.zone===zone&&m.players.length===1&&
    m.players[0].id===other.welcome.id&&m.players[0].zone===zone&&m.players[0].x===x);
   await Promise.all([sees(a,b,1),sees(b,a,-1)]);
   b.send(move('private',0,0));
   await a.take(m=>m.type==='world'&&m.zone===zone&&!m.players.length&&
    m.presence.some(p=>p.alias===b.welcome.alias&&p.place==='In another activity'));
   console.log('PASS two-way player visibility and departure in '+zone);
  }
  a.send({...move('airfield',-153,-91),y:23,grounded:false,moving:true});
  b.send(move('airfield',-11,20));
  const flight=await b.take(m=>m.type==='world'&&m.zone==='airfield'&&m.players.some(p=>p.id===a.welcome.id&&p.y===23));
  assert.ok(flight.presence.some(p=>p.alias===seeds[0].username&&p.place==='At the airfield'));
  a.send(move('town',-42,-42));
  await b.take(m=>m.type==='world'&&m.zone==='airfield'&&!m.players.length);
  console.log('PASS airfield flight, roster and Town isolation');
  const skyFlight={...move('skyhill',23,-33),y:74.2,yaw:-.5,moving:true,grounded:false,glide:[.23,-.37]};
  const deck={...move('skyhill',-.5,16),y:23.64,rest:'sit'};
  a.send(deck);b.send(skyFlight);
  await a.take(m=>m.type==='world'&&m.zone==='skyhill'&&m.players.some(p=>p.id===b.welcome.id&&p.y===74.2&&p.glide?.[1]===-.37));
  await b.take(m=>m.type==='world'&&m.zone==='skyhill'&&m.players.some(p=>p.id===a.welcome.id&&p.rest==='sit')&&m.presence.some(p=>p.place==='At Skyhill Park'));
  b.send({...skyFlight,x:24,y:89});
  await a.take(m=>m.type==='world'&&m.zone==='skyhill'&&m.players.some(p=>p.id===b.welcome.id&&p.x===23));
  b.send({...skyFlight,x:280,z:-276});
  await a.take(m=>m.type==='world'&&m.zone==='skyhill'&&m.players.some(p=>p.id===b.welcome.id&&p.x===280&&p.z===-276&&p.glide));
  b.send({...skyFlight,x:301});
  b.send({...deck,x:280});
  await a.take(m=>m.type==='world'&&m.zone==='skyhill'&&m.players.some(p=>p.id===b.welcome.id&&p.x===280&&p.z===-276&&p.glide));
  b.send({...deck,x:-1,z:-130});
  await a.take(m=>m.type==='world'&&m.zone==='skyhill'&&m.players.some(p=>p.id===b.welcome.id&&p.x===-1&&p.rest===''&&!p.glide));
  b.send({...move('town',0,12),y:89});
  await b.take(m=>m.type==='world'&&m.zone==='skyhill');
  b.send({...move('town',0,12),y:87,grounded:false,glide:[.23,-.37]});
  await a.take(m=>m.type==='world'&&m.zone==='skyhill'&&!m.players.length&&m.presence.some(p=>p.alias===seeds[1].username&&p.place==='In town'));
  await b.take(m=>m.type==='world'&&m.zone==='town'&&!m.players.length);
  a.send(move('town',1,12));
  await a.take(m=>m.type==='world'&&m.zone==='town'&&m.players.some(p=>p.id===b.welcome.id&&p.y===87&&p.glide?.[1]===-.37));
  b.send({...move('town',2,12),y:88,grounded:false});
  await a.take(m=>m.type==='world'&&m.zone==='town'&&m.players.some(p=>p.id===b.welcome.id&&p.y===88&&!p.glide));
  a.send(deck);b.send(skyFlight);
  await a.take(m=>m.type==='world'&&m.zone==='skyhill'&&m.players.some(p=>p.id===b.welcome.id&&p.glide));
  console.log('PASS Skyhill browser pose relay: deck seats, lift altitude, zone isolation and re-entry');
  // Real browser-server exchange: the observer never becomes the passenger.
  const liftAt=(x,y,z)=>({...move('town',x,z),y});
  const packet=(floor,board)=>({type:'bankElevator',floor,board});
  const hasLift=check=>m=>m.type==='world'&&m.zone==='town'&&Array.isArray(m.bankElevator)&&check(m.bankElevator);
  b.send(liftAt(-48.85,.08,-47.08));a.send(liftAt(-46,0,-48));
  await a.take(hasLift(s=>s[3]===0));
  b.send(packet(0,false));
  assert.equal((await b.take(m=>m.type==='bankElevator')).ok,true);
  await a.take(hasLift(s=>s[3]===1&&s[5]===0&&!s[4]));
  await wait(80);
  b.send(liftAt(-49.95,.10,-48.13));b.send(packet(0,true));
  assert.equal((await b.take(m=>m.type==='bankElevator')).ok,true);
  await a.take(hasLift(s=>s[3]===2&&s[0]===0&&s[1]===1&&s[2]>0&&!s[4]&&s[5]===-1));
  await b.take(hasLift(s=>s[3]===2&&s[4]));
  await wait(1250);
  await a.take(hasLift(s=>s[3]===2&&s[2]===0&&s[5]===1));
  b.send(liftAt(-49.95,12.12,-48.13));b.send(packet(1,true));
  assert.equal((await b.take(m=>m.type==='bankElevator')).ok,true);
  await a.take(hasLift(s=>s[3]===3&&s[0]===1&&s[1]===0&&s[2]>0&&s[5]===-1));
  await wait(1250);
  await b.take(hasLift(s=>s[3]===3&&s[5]===0));
  b.send(liftAt(-51.70,12.11,-47.08));b.send(packet(1,false));
  assert.equal((await b.take(m=>m.type==='bankElevator')).ok,true);
  await a.take(hasLift(s=>s[3]===4&&s[1]===1&&s[2]>0&&!s[4]&&s[5]===-1));
  await wait(1250);
  await a.take(hasLift(s=>s[3]===4&&s[2]===0&&!s[4]&&s[5]===1));
  console.log('PASS Willow Bank: two real browser peers share both rides and empty call; doors only open after arrival');
  const ride={mode:'riding',at:[0,.014,0],rot:[0,1,0],deck:[0,0,2],trick:1,weight:.8,invert:0,speed:12,steer:.3,balance:0,push:false,air:true,switched:false,grind:false};
  const drop={mode:'dropped',at:[8,.5,-11],rot:[0,Math.fround(Math.PI),.2]};
  a.send({...move('skatepark',8,-12),skate:ride});b.send(move('skatepark',2,-9));
  const riding=await b.take(m=>m.type==='world'&&m.zone==='skatepark'&&m.players.some(p=>p.id===a.welcome.id&&p.skate?.trick===1));
  assert.deepEqual(riding.players.find(p=>p.id===a.welcome.id).skate,ride);
  assert.ok(riding.presence.some(p=>p.alias===seeds[0].username&&p.place==='At the skate park'));
  a.send({...move('skatepark',8,-12),skate:drop});
  const dropped=await b.take(m=>m.type==='world'&&m.players.some(p=>p.id===a.welcome.id&&p.skate?.mode==='dropped'));
  assert.deepEqual(dropped.players.find(p=>p.id===a.welcome.id).skate,drop);
  // Bob cannot act on Alice's cosmetic replica.
  b.send({type:'skatePickup',owner:a.welcome.id});
  await b.take(m=>m.type==='world'&&m.players.some(p=>p.id===a.welcome.id&&p.skate?.mode==='dropped'));
  a.send(move('skatepark',9,-12));
  await b.take(m=>m.type==='world'&&m.players.some(p=>p.id===a.welcome.id&&p.x===9&&!p.skate));
  a.send({...move('town',19,49),skate:ride});
  await b.take(m=>m.type==='world'&&m.zone==='skatepark'&&!m.players.length&&m.presence.some(p=>p.alias===seeds[0].username&&p.place==='In town'));
  b.send(move('town',4,12));
  await b.take(m=>m.type==='world'&&m.zone==='town'&&m.players.some(p=>p.id===a.welcome.id&&p.skate?.mode==='riding'));
  a.send({...move('town',20,48),skate:{...ride,at:[0,7,0]}});
  await b.take(m=>m.type==='world'&&m.players.some(p=>p.id===a.welcome.id&&p.z===48&&!p.skate));
  a.send({...move('beach',8,-12),skate:drop});b.send(move('beach',2,-9));
  await b.take(m=>m.type==='world'&&m.zone==='beach'&&m.players.some(p=>p.id===a.welcome.id&&!p.skate));
  console.log('PASS two browser protocol peers: skate park and Town, riding/tricks, drop, owner cleanup, and zone isolation');
  a.send(move('town',20,49));
  a.send({type:'progress',action:'tendGarden'});
  assert.equal((await a.take(m=>m.type==='progress'&&m.ok)).stars,2);
  a.send(move('arcade',0,2.3));b.send(move('arcade',0,2.3));
  await a.take(m=>m.type==='world'&&m.zone==='arcade');
  await b.take(m=>m.type==='world'&&m.zone==='arcade');
  a.send({type:'airHockey',action:'join'});b.send({type:'airHockey',action:'join'});
  await a.take(m=>m.type==='airHockeyFrame'&&m.frame?.encoding==='text');
  await b.take(m=>m.type==='airHockeyFrame'&&m.frame?.encoding==='text');
  a.send({type:'airHockey',action:'leave'});
  await a.take(m=>m.type==='airHockeyFrame'&&m.frame===null);
  a.send(move('arcade',-6,-3.65));
  a.send({type:'hoops88',action:'start',requestId:'fixture-round-one'});
  assert.ok((await a.take(m=>m.type==='hoops88'&&m.action==='start')).run?.id);
  await close();
  // Interrupt backup rotation with both staging files present. The staged
  // wallet was never committed and must not supersede the readable primary.
  const file=join(data,'preview-accounts-v1.json'),committed=await readFile(file);
  const draft=JSON.parse(committed);
  draft.profiles.closure_alpha.stars=999;
  await writeFile(file+'.tmp',JSON.stringify(draft));
  await writeFile(file+'.bak.tmp',committed.subarray(0,50));
  const restart=()=>startLocalServer({port:0,accountsDir:data,webRoot:site});
  await writeFile(file+'.bak.tmp.other','unrelated');
  await assert.rejects(restart(),/unrelated files/);
  await rm(file+'.bak.tmp.other');
  await writeFile(file,'{');
  await assert.rejects(restart(),SyntaxError);
  await rm(file);
  await assert.rejects(restart(),/Missing primary account save/);
  assert.deepEqual(await readFile(file+'.bak.tmp'),committed.subarray(0,50));
  assert.deepEqual(JSON.parse(await readFile(file+'.tmp')),draft);
  await writeFile(file,committed);
  server=await restart();
  for(const suffix of ['.tmp','.bak.tmp'])await assert.rejects(access(file+suffix),e=>e.code==='ENOENT');
  assert.deepEqual(await readFile(file+'.bak'),committed);
  console.log('PASS restart after interrupted backup, with invalid or missing primary and unrelated files guarded');
  const a2=await connect(seeds[0]);
  assert.equal(a2.welcome.progress.stars,2);
  const state=JSON.parse(await readFile(join(data,'preview-accounts-v1.json'),'utf8'));
  assert.equal(String(state.profiles.closure_alpha.id),String(a.welcome.id));
  assert.equal(state.profiles.closure_alpha.stars,2);
  assert.equal(state.profiles.closure_beta.stars,0);
  console.log('PASS filesystem-isolated relocated standalone closure, manifest, denied source/export overlap, Desk provisioning, HTTP, origin guard, two real hockey peers, HOOPS authority, persistent profile id and progress.');
  // A second server must never load a stale wallet that it could write back
  // on an unrelated login. Close any unexpected contender before failing.
  const compete=()=>restart().then(other=>other.close());
  const priorBackup=await readFile(file+'.bak');
  await assert.rejects(compete(),/already locked/i);
  assert.deepEqual(await readFile(file+'.bak'),priorBackup);
  await close();
  const {makeStore}=await runtime.load('world-store.mjs');
  const accounts=await openPreviewAccounts({accountsDir:data,source:runtime.root,site,makeStore});
  const matchId='standalone_match_1';
  try{
   await assert.rejects(compete(),/already locked/i);
   assert.equal(createPaintballRewards(accounts).awardOnline(accounts.state.profiles.closure_beta,1,matchId),10);
  }finally{accounts.releaseWriter();}
  // A startup error after listen must release both the port and the writer.
  let failedPort;
  await assert.rejects(startLocalServer({port:0,accountsDir:data,webRoot:site,log:({url})=>{
   failedPort=Number(new URL(url).port);
   throw Error('fixture logging failure');
  }}),/fixture logging failure/);
  server=await startLocalServer({port:failedPort,accountsDir:data,webRoot:site});
  await connect(seeds[0]);
  const saved=JSON.parse(await readFile(file)).profiles.closure_beta;
  assert.equal(saved.stars,10);
  assert.deepEqual(saved.paintballReceipts,[{id:matchId,stars:10}]);
  console.log('PASS standalone writers exclude competitors and preserve Stars and receipts across handoff and unrelated login');
 }finally{await close();}
}
