import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {once} from 'node:events';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import WebSocket from './standalone-runtime/vendor/ws/index.js';
import {startLocalServer} from './server.mjs';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {createPreviewFlightGear} from './flight_gear_preview.mjs';

const dir=await mkdtemp(join(tmpdir(),'willowbrook-license-'));
const accountFile=join(dir,'preview-accounts-v1.json');
const alice={username:'fixture_pilot',password:'fixture-only-password'};
const bob={username:'fixture_other',password:'fixture-other-password'};
const owner={username:'fixture_owner',password:'fixture-owner-password'};
const packOwner={username:'fixture_pack',password:'fixture-pack-password'};
const blank={passed:0,licensed:false};
const learned={passed:3,licensed:true};
const packet=(course,passed,licensed)=>({type:'progress',action:'flightLicense',course,progress:{passed,licensed}});
let server;
const sockets=new Set();
async function signIn(seed){
 const origin='http://127.0.0.1:'+server.address.port;
 const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 sockets.add(ws);
 const inbox=[];
 ws.on('message',data=>inbox.push(JSON.parse(data)));
 const take=async predicate=>{
  const until=Date.now()+5000;
  while(Date.now()<until){
   const i=inbox.findIndex(predicate);
   if(i!==-1)return inbox.splice(i,1)[0];
   await new Promise(r=>setTimeout(r,10));
  }
  throw Error('No matching server message');
 };
 await once(ws,'open');
 ws.send(JSON.stringify({type:'login',...seed}));
 const welcome=await take(m=>m.type==='welcome');
 const receipt=()=>take(m=>m.type==='progress'&&m.action==='flightLicense');
 const sync=data=>{
  ws.send(JSON.stringify(data));
  return receipt();
 };
 return {ws,welcome,sync,receipt};
}
async function stop(){
 for(const ws of sockets)ws.terminate();
 sockets.clear();
 if(server){await server.close();server=null;}
}
try{
 server=await startLocalServer({port:0,accountsDir:dir,seedAccounts:[alice,bob,owner,packOwner]});
 await stop();
 const store=Object.assign(makeStore(accountFile),{accountFile});
 const pilot=store.state.profiles[alice.username];
 const legacyOwner=store.state.profiles[owner.username];
 pilot.stars=210;
 legacyOwner.stars=33;
 legacyOwner.flightGear=['hang_glider'];
 store.state.profiles[packOwner.username].flightGear=['jetpack'];
 store.save();
 const flight=createPreviewFlightGear(store);
 const save=store.save;
 store.save=()=>{throw Error('simulated disk failure');};
 assert.match(flight.sync({profile:pilot},packet('skyhill',2,false)).error,/could not be saved/);
 assert.deepEqual(flight.licenses(pilot).skyhill,blank);
 store.save=save;
 server=await startLocalServer({port:0,accountsDir:dir});
 const first=await signIn(alice);
 assert.deepEqual(first.welcome.progress.flightLicenses,{skyhill:blank,jetpack:blank});
 assert.equal((await first.sync(packet('jetpack',6,true))).ok,false);
 assert.equal((await first.sync(packet('skyhill',2,true))).ok,false);
 assert.equal((await first.sync({...packet('skyhill',3,true),profileId:99})).ok,false);
 assert.deepEqual((await first.sync(packet('skyhill',2,false))).flightLicenses.skyhill,{passed:2,licensed:false});
 // The last pass and graduation can be submitted on the same frame.
 first.ws.send(JSON.stringify(packet('skyhill',3,false)));
 first.ws.send(JSON.stringify(packet('skyhill',3,true)));
 assert.deepEqual((await first.receipt()).flightLicenses.skyhill,{passed:3,licensed:false});
 const award=await first.receipt();
 assert.equal(award.ok,true);
 assert.deepEqual(award.flightLicenses.skyhill,learned);
 assert.deepEqual(award.flightGear,[]);
 assert.equal(award.stars,210);
 assert.deepEqual((await first.sync(packet('skyhill',1,false))).flightLicenses.skyhill,learned);
 assert.deepEqual((await first.sync(packet('jetpack',2,false))).flightLicenses.jetpack,{passed:2,licensed:false});
 await stop();
 server=await startLocalServer({port:0,accountsDir:dir});
 const otherDevice=await signIn(alice);
 assert.deepEqual(otherDevice.welcome.progress.flightLicenses,{skyhill:learned,jetpack:{passed:2,licensed:false}});
 assert.equal(otherDevice.welcome.progress.stars,210);
 const anotherPlayer=await signIn(bob);
 assert.deepEqual(anotherPlayer.welcome.progress.flightLicenses,{skyhill:blank,jetpack:blank});
 const recovered=await signIn(owner);
 assert.deepEqual(recovered.welcome.progress.flightLicenses,{skyhill:learned,jetpack:blank});
 assert.deepEqual(recovered.welcome.progress.flightGear,['hang_glider']);
 assert.equal(recovered.welcome.progress.stars,33);
 const packOnly=await signIn(packOwner);
 assert.deepEqual(packOnly.welcome.progress.flightLicenses,{skyhill:learned,jetpack:{passed:6,licensed:true}});
 assert.deepEqual(packOnly.welcome.progress.flightGear,['jetpack']);
 console.log('PASS account flight licenses, migration, owned-gear recovery, reconnect, restart, isolation, and save failure');
}finally{
 await stop();
 await rm(dir,{recursive:true,force:true});
}
