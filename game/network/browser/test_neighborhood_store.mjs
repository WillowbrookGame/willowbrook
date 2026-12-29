import assert from 'node:assert/strict';
import {mkdtemp,readFile,writeFile,mkdir,rm} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {makeStore,neighborhoodLotAddress} from './standalone-runtime/world-store.mjs';

const dir=await mkdtemp(join(tmpdir(),'willowbrook-neighborhood-store-'));
const file=join(dir,'fixture.json');
const bank={interiorBusiness:'bank',x:-54,z:-48};
const open=()=>makeStore(file,{enableNeighborhoods:true});
const claim=(store,profile,position=bank)=>store.bank(profile,{action:'claimNeighborhood'},position);
try{
 let store=makeStore(file);
 store.setSettings({registrationEnabled:true});
 const names=Array.from({length:15},(_,i)=>'housing_test_'+i);
 let players=names.map(username=>store.auth({type:'register',username,password:'disposable fixture password'}).profile);
 for(const p of players)p.hasJob=true;
 assert.match(claim(store,players[6]),/not open/);
 for(let i=0;i<5;i++)assert.equal(store.bank(players[i],{action:'apply',home:i},bank),null);
 store.state.homes[0].locked=true;
 store.state.homes[0].furniture.push({id:'000000000000000000000001',kind:'scavengerTrophy',room:0,x:2,z:0,y:0,rotation:0,supportId:null,surfaceId:null,revision:0});
 store.save();
 store=open();
 players=names.map(n=>store.state.profiles[n]);
 assert.equal(store.state.homes.length,6);
 assert.equal(store.state.housingVersion,1);
 assert.match(claim(store,players[6]),/available Town/);
 assert.equal(store.bank(players[5],{action:'apply',home:5},bank),null);
 const legacy=structuredClone(store.state.homes);
 const legacyMortgages=players.slice(0,6).map(p=>structuredClone(p.mortgage));
 assert.match(claim(store,players[6],{...bank,x:99}),/teller/);

 // Reproduce a failed write before the atomic rename, without touching a live store.
 await mkdir(file+'.tmp');
 assert.match(claim(store,players[6]),/Nothing was changed/);
 assert.deepEqual(store.state.homes,legacy);
 assert.equal(store.state.housingVersion,1);
 assert.equal(players[6].mortgage,null);
 await rm(file+'.tmp',{recursive:true});

 assert.equal(claim(store,players[6]),null);
 assert.equal(store.state.homes.length,14);
 assert.deepEqual(store.state.homes[6].address,{zone:'neighborhood',block:0,lot:0});
 assert.match(claim(store,players[6]),/already have/);
 for(let i=7;i<=13;i++){
  assert.equal(claim(store,players[i]),null);
  assert.equal(store.state.homes.length,14);
  assert.equal(players[i].mortgage.homeId,i);
 }
 const beforeMaple=structuredClone(store.state.homes);
 await mkdir(file+'.tmp');
 assert.match(claim(store,players[14]),/Nothing was changed/);
 assert.deepEqual(store.state.homes,beforeMaple);
 assert.equal(players[14].mortgage,null);
 await rm(file+'.tmp',{recursive:true});
 assert.equal(claim(store,players[14]),null);
 assert.deepEqual(store.state.homes.slice(0,14),beforeMaple);
 assert.equal(store.state.homes.length,22);
 assert.deepEqual(store.state.homes[14].address,{zone:'neighborhood',block:1,lot:0});
 assert.deepEqual(store.state.homes.slice(0,6),legacy);
 assert.throws(()=>makeStore(file),/Unsupported town save/);
 store=open();
 assert.deepEqual(store.state.homes.slice(0,6),legacy);
 assert.deepEqual(names.slice(0,6).map(n=>store.state.profiles[n].mortgage),legacyMortgages);
 assert.equal(store.state.homes[6].owner,store.state.profiles[names[6]].id);
 assert.equal(store.state.profiles[names[6]].mortgage.homeId,6);
 assert.equal(new Set(store.state.homes.slice(6).map(h=>JSON.stringify(h.address))).size,16);
 assert.equal(neighborhoodLotAddress(5),null);
 const saved=await readFile(file);
 const bad=JSON.parse(saved);
 bad.homes[14].address=bad.homes[6].address;
 const badFile=join(dir,'bad.json');
 await writeFile(badFile,JSON.stringify(bad));
 assert.throws(()=>makeStore(badFile,{enableNeighborhoods:true}),/Invalid neighborhood address/);
 assert.deepEqual(await readFile(file),saved);
 console.log('PASS neighborhood claims, unchanged Town saves, second block, restart, and save rollback');
}finally{await rm(dir,{recursive:true,force:true});}
