import assert from 'node:assert/strict';
import {mkdtempSync,writeFileSync} from 'node:fs';
import {once} from 'node:events';
import WebSocket from './standalone-runtime/vendor/ws/index.js';
import {startLocalServer} from './server.mjs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {createPreviewFlightGear} from './flight_gear_preview.mjs';

const file=join(mkdtempSync(join(tmpdir(),'willowbrook-flight-qa-')),'players.json');
const store=Object.assign(makeStore(file),{accountFile:file});
store.setSettings({registrationEnabled:true});
const player=store.auth({type:'register',username:'flight_qa',password:'fixture-only-password'}).profile;
assert.ok(player);
player.stars=210;
store.save();
const now=Date.now();
const p={profile:player,zone:'store',x:0,y:0,z:-1.55,grounded:true,updated:now};
const shop=createPreviewFlightGear(store);
const order=(item,gliderLicensed,jetpackLicensed)=>({type:'progress',action:'flightGear',item,gliderLicensed,jetpackLicensed});
const graduate=(course,passed)=>({type:'progress',action:'flightLicense',course,progress:{passed,licensed:true}});
assert.match(shop.purchase(p,order('hang_glider',false,false),now).error,/license/);
assert.match(shop.purchase(p,order('hang_glider',true,false),now).error,/license/);
assert.deepEqual(shop.sync(p,graduate('skyhill',3)),{});
assert.match(shop.purchase(p,order('jetpack',true,false),now).error,/license/);
assert.match(shop.purchase({...p,zone:'town'},order('hang_glider',true,false),now).error,/counter/);
assert.match(shop.purchase({...p,updated:now-3000},order('hang_glider',true,false),now).error,/counter/);
assert.match(shop.purchase(p,{...order('hang_glider',true,false),price:1},now).error,/offered/);
assert.equal(player.stars,210);
assert.ok(shop.purchase(p,order('hang_glider',true,false),now).text);
assert.equal(player.stars,150);
assert.ok(shop.purchase(p,order('hang_glider',true,false),now).text);
assert.equal(player.stars,150);
assert.match(shop.purchase(p,order('jetpack',true,true),now).error,/license/);
assert.deepEqual(shop.sync(p,graduate('jetpack',6)),{});
const save=store.save;
store.save=()=>{throw Error('simulated disk failure');};
assert.match(shop.purchase(p,order('jetpack',true,true),now).error,/No stars/);
assert.equal(player.stars,150);
assert.deepEqual(shop.snapshot(player),['hang_glider']);
store.save=save;
assert.ok(shop.purchase(p,order('jetpack',true,true),now).text);
const reopened=makeStore(file).state.profiles.flight_qa;
assert.equal(reopened.stars,30);
assert.deepEqual(shop.snapshot(reopened),['hang_glider','jetpack']);
const second=store.auth({type:'register',username:'second_pilot',password:'another-fixture-only-password'}).profile;
assert.deepEqual(shop.snapshot(second),[]);
assert.deepEqual(shop.sync({...p,profile:second},graduate('skyhill',3)),{});
assert.match(shop.purchase({...p,profile:second},order('hang_glider',true,false),now).error,/60 stars/);
const previewDir=mkdtempSync(join(tmpdir(),'willowbrook-flight-wire-'));
const seed={username:'wire_pilot',password:'wire-fixture-only'};
const spectator={username:'wire_guest',password:'observer-fixture-only'};
const first=await startLocalServer({port:0,accountsDir:previewDir,seedAccounts:[seed,spectator]});
await first.close();
const previewWallet=makeStore(join(previewDir,'preview-accounts-v1.json'));
previewWallet.state.profiles.wire_pilot.stars=300;
previewWallet.state.profiles.wire_pilot.character='female-aria';
previewWallet.state.profiles.wire_pilot.wardrobe={style:'---3-',purchases:{'33':'shop-bear'},revision:1};
previewWallet.save();
const relay=await startLocalServer({port:0,accountsDir:previewDir});
const origin='http://127.0.0.1:'+relay.address.port;
const socket=new WebSocket(origin.replace('http','ws')+'/play',{origin});
const messages=[];
socket.on('message',buf=>messages.push(JSON.parse(buf)));
async function take(kind,inbox=messages){
 const limit=Date.now()+3500;
 while(Date.now()<limit){
  const index=inbox.findIndex(kind);
  if(index>=0)return inbox.splice(index,1)[0];
  await new Promise(resolve=>setTimeout(resolve,10));
 }
 throw Error('Expected packet not received');
}
try{
 await once(socket,'open');
 socket.send(JSON.stringify({type:'login',...seed}));
 const welcome=await take(message=>message.type==='welcome');
 assert.deepEqual(welcome.progress.flightGear,[]);
 socket.send(JSON.stringify({type:'move',zone:'store',x:0,z:-1.55,y:0,yaw:0,moving:false,grounded:true}));
 socket.send(JSON.stringify(graduate('skyhill',3)));
 socket.send(JSON.stringify(order('hang_glider',false,false)));
 const receipt=await take(message=>message.type==='progress'&&message.action==='flightGear');
 assert.equal(receipt.ok,true,receipt.text);
 assert.equal(receipt.stars,240);
 assert.deepEqual(receipt.flightGear,['hang_glider']);
 assert.equal(receipt.wardrobe.character,'female-aria');
 assert.equal(receipt.wardrobe.style,'---3-');
 if(process.argv[2])writeFileSync(process.argv[2],JSON.stringify(receipt),{flag:'wx'});
 socket.send(JSON.stringify(graduate('jetpack',6)));
 socket.send(JSON.stringify(order('jetpack',false,false)));
 assert.equal((await take(m=>m.type==='progress'&&m.action==='flightGear')).ok,true);
 const guest=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 const seen=[];
 guest.on('message',buf=>seen.push(JSON.parse(buf)));
 try{
  await once(guest,'open');
  guest.send(JSON.stringify({type:'login',...spectator}));
  await take(m=>m.type==='welcome',seen);
  const move={type:'move',zone:'town',x:0,y:0,z:1,yaw:0,moving:false,grounded:true};
  guest.send(JSON.stringify({...move,jetpack:'worn'}));
  async function observe(x,extra){
   // Leave room for the relay's 30 ms same-zone movement limit.
   await new Promise(resolve=>setTimeout(resolve,45));
   socket.send(JSON.stringify({...move,x,...extra}));
   const world=await take(m=>m.type==='world'&&m.players.some(p=>p.x===x),seen);
   return world.players.find(p=>p.x===x);
  }
  assert.equal((await observe(1,{jetpack:'worn'})).jetpack,'worn');
  const other=await take(m=>m.type==='world'&&m.zone==='town'&&m.players.length);
  assert.ok(!('jetpack' in other.players[0]),'non-owner cannot claim a pack');
  const air={y:22,grounded:false,moving:true};
  assert.equal((await observe(2,{...air,jetpack:'boost'})).jetpack,'boost');
  assert.equal((await observe(3,{...air,jetpack:'coast'})).jetpack,'coast');
  const glider=await observe(4,{...air,jetpack:'boost',glide:[.12,-.3]});
  assert.deepEqual(glider.glide,[.12,-.3]);
  assert.ok(!('jetpack' in glider));
  const landed=await observe(5,{});
  assert.ok(!('glide' in landed)&&!('jetpack' in landed));
  assert.ok(!('jetpack' in await observe(6,{jetpack:'boost'})));
  assert.ok(!('jetpack' in await observe(7,{...air,jetpack:'invalid'})));
 }finally{guest.close();}
}finally{
 socket.close();
 await relay.close();
}
console.log('PASS flight gear purchases, persistence, two-player jetpack and glider visibility, and landing');
