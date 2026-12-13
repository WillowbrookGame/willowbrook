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
assert.match(shop.purchase(p,order('hang_glider',false,false),now).error,/license/);
assert.match(shop.purchase(p,order('jetpack',true,false),now).error,/license/);
assert.match(shop.purchase({...p,zone:'town'},order('hang_glider',true,false),now).error,/counter/);
assert.match(shop.purchase({...p,updated:now-3000},order('hang_glider',true,false),now).error,/counter/);
assert.match(shop.purchase(p,{...order('hang_glider',true,false),price:1},now).error,/offered/);
assert.equal(player.stars,210);
assert.ok(shop.purchase(p,order('hang_glider',true,false),now).text);
assert.equal(player.stars,150);
assert.ok(shop.purchase(p,order('hang_glider',true,false),now).text);
assert.equal(player.stars,150);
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
assert.match(shop.purchase({...p,profile:second},order('hang_glider',true,false),now).error,/60 stars/);
const previewDir=mkdtempSync(join(tmpdir(),'willowbrook-flight-wire-'));
const seed={username:'wire_pilot',password:'wire-fixture-only'};
const first=await startLocalServer({port:0,accountsDir:previewDir,seedAccounts:[seed]});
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
async function take(kind){
 const limit=Date.now()+3500;
 while(Date.now()<limit){
  const index=messages.findIndex(kind);
  if(index>=0)return messages.splice(index,1)[0];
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
 socket.send(JSON.stringify(order('hang_glider',true,false)));
 const receipt=await take(message=>message.type==='progress'&&message.action==='flightGear');
 assert.equal(receipt.ok,true,receipt.text);
 assert.equal(receipt.stars,240);
 assert.deepEqual(receipt.flightGear,['hang_glider']);
 assert.equal(receipt.wardrobe.character,'female-aria');
 assert.equal(receipt.wardrobe.style,'---3-');
 if(process.argv[2])writeFileSync(process.argv[2],JSON.stringify(receipt),{flag:'wx'});
}finally{
 socket.close();
 await relay.close();
}
console.log('PASS flight gear account wallet, eligibility, position, rollback, idempotence and persistence');
