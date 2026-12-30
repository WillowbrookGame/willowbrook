// node ocean_peer_checks.mjs STAGE — disposable accounts only
import assert from 'node:assert/strict';
import {mkdtempSync,writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {resolve} from 'node:path';
import {randomUUID} from 'node:crypto';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {islandTravel} from './connected_host.mjs';
import {startLocalServer} from '../../game/network/browser/server.mjs';
import {selectRuntime} from '../../game/network/browser/runtime_source.mjs';
import {makeStore} from '../../game/network/browser/standalone-runtime/world-store.mjs';

const {WebSocket}=(await selectRuntime()).webSockets();
const seedAccounts=['diver_ocean','new_friend'].map(username=>({username,password:randomUUID()}));
const accountsDir=mkdtempSync(resolve(tmpdir(),'ocean-accounts-'));
const webRoot=mkdtempSync(resolve(tmpdir(),'ocean-web-'));
writeFileSync(resolve(webRoot,'index.html'),'O7');
const options={accountsDir,webRoot,port:0,islandTravel:islandTravel(process.argv[2],{oceanEntry:true,openOcean:true})};
let server=await startLocalServer({...options,seedAccounts});
await server.close();
const store=makeStore(resolve(accountsDir,'preview-accounts-v1.json'));
Object.assign(store.state.profiles.diver_ocean,{diveIntroduction:true,platformGear:true,diveStyle:{look:'11001',dives:8}});
store.save();
const sockets=[];
async function until(fn,label){
 for(let i=0;i<120;i++){if(fn())return;await wait(25);}
 throw Error(label);
}
async function connect(seed){
 const host='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+host+'/play',{origin:'http://'+host});
 sockets.push(ws);
 const c={send:m=>ws.send(JSON.stringify(m))};
 c.move=zone=>c.send({type:'move',zone,x:0,z:2,y:0,yaw:0,moving:false,grounded:true,wornSuit:'22222'});
 ws.on('message',raw=>{
   const m=JSON.parse(raw);
   if(m.type==='welcome')Object.assign(c,{profile:m.progress,id:m.id});
   if(m.type==='world')c.world=m;
   if(m.type==='islandTravel'&&m.status==='wet')c.entry=m.entry;
   if(m.type==='progress')c.reply=m;
 });
 await once(ws,'open');
 c.send({type:'login',...seed});
 await until(()=>c.profile,'login');
 return c;
}
async function close(){
 for(const ws of sockets.splice(0))ws.terminate();
 await server.close();
}
server=await startLocalServer(options);
try{
 const a=await connect(seedAccounts[0]),b=await connect(seedAccounts[1]);
 assert(a.profile.wearingDiveGear&&!b.profile.wearingDiveGear);
 for(const zone of ['town','library','cafe','beach','dive_shop']){
   a.move(zone);
   b.move(zone);
   const other=()=>b.world?.players.find(row=>row.id===a.id);
   await until(()=>other()?.zone===zone&&other()?.wornSuit==='11001',zone);
   assert(!('diveStyle' in other()||'reefMeters' in other()));
   await until(()=>a.world?.zone===zone&&a.world.players.some(r=>r.id===b.id&&!r.wornSuit),'unworn');
 }
 console.log('PASS two peers in Town, Library, Cafe, beach and Dive Shop. Server suit only, no private log');
 a.move('reef');
 a.send({type:'progress',action:'reefPhotos',operation:'record',species:'clownfish',requestId:'falseDive'});
 await until(()=>a.reply?.action==='reefPhotos','dry photo');
 assert(!a.reply.ok&&a.world.zone==='dive_shop');
 await close();
 server=await startLocalServer(options);
 const old=await connect(seedAccounts[0]),fresh=await connect(seedAccounts[1]);
 assert(old.profile.wearingDiveGear&&!fresh.profile.wearingDiveGear);
 assert.equal(old.profile.diveStyle.dives,8);
 assert.equal(fresh.profile.diveStyle.dives,0);
 console.log('PASS rejected dry dive and photo, preserved worn gear and fresh profile on restart');
 // The ordinary player can watch an equipped friend leave the beach.
 const sand=(client,x,sharedReef=true)=>client.send({type:'move',zone:'beach',x,z:3.5,y:.1,
   yaw:0,moving:false,grounded:true,sharedReef});
 const open=client=>client.send({type:'islandTravel',op:'open',surf:true});
 const visitor=(viewer,peer)=>viewer.world?.shorePlayers?.find(row=>row.id===peer.id);
 sand(old,-11);
 sand(fresh,-10,false);
 await until(()=>old.world?.shorePlayers&&fresh.world?.zone==='beach','dry visitors');
 assert.equal(old.world.shorePlayers.length,0);
 assert(!fresh.world.shorePlayers);
 open(fresh);
 await until(()=>visitor(old,fresh)?.surfaceSwim,'surface swimmer');
 const row=visitor(old,fresh);
 assert(!('diveLook' in row||'diveStyle' in row||'ticket' in row||'pets' in row));
 assert(!fresh.world.shorePlayers);
 sand(old,51);
 await until(()=>old.world.shorePlayers?.length===0,'range limit');
 sand(old,-11);
 await until(()=>visitor(old,fresh),'near again');
 open(old);
 old.send({type:'islandTravel',op:'submerge'});
 await until(()=>old.entry,'diver ticket');
 old.send({type:'move',zone:'reef',x:old.entry.x,z:old.entry.z,y:0,yaw:0,moving:false,grounded:false});
 await until(()=>old.world.zone==='reef'&&visitor(old,fresh)?.surfaceSwim,'shared water');
 assert.equal(old.world.shorePlayers.length,1);
 sockets.shift().terminate();
 await until(()=>!fresh.world.presence.some(r=>r.alias===seedAccounts[0].username),'departure');
 const again=await connect(seedAccounts[0]);
 assert.equal(again.profile.diveStyle.dives,8);
 assert(again.profile.wearingDiveGear);
 console.log('PASS shared beach, opt-in, range, swimming and reconnect without credit');
}finally{await close();}
