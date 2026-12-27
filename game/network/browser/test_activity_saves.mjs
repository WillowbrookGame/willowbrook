import assert from 'node:assert/strict';
import {mkdtempSync,rmSync,writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {activitySnapshot,saveActivity} from './activity_saves.mjs';

const dir=mkdtempSync(join(tmpdir(),'willowbrook-save-test-'));
const player={username:'diver',stars:8,flightGear:['jetpack'],wildwater:{mask:255}};
const packet=(section,value)=>({type:'progress',action:'activitySave',requestId:'fixture_001',section,value,operation:'update'});
const store={accountFile:join(dir,'test.json'),save(){throw Error('write failed');}};
try{
 const raft=packet('raft',80);
 assert.deepEqual(saveActivity(store,player,raft),{ok:false,retry:true});
 assert.equal(player.activitySaves,undefined);
 let writes=0;
 store.save=()=>{
  writes++;
  writeFileSync(store.accountFile,JSON.stringify({profiles:{diver:player}}));
  throw Error('backup failed after commit');
 };
 assert.equal(saveActivity(store,player,raft).ok,true);
 assert.equal(saveActivity(store,player,raft).ok,true);
 assert.equal(writes,1,'A lost acknowledgement is safe to retry');
 assert.deepEqual(activitySnapshot(player),{raft:80});
 const gear=packet('backpack',{collected:['garden_seeds'],selected:'jetpack'});
 assert.equal(saveActivity(store,player,gear).ok,true);
 assert.equal(activitySnapshot(player).backpack.selected,'jetpack');
 const climb=(value,climbStart)=>({...packet('climb',value),climbStart});
 for(const n of [0,1,2,3,7,11,15,19,23,27,31,35,39,43,47]){
  assert.equal(saveActivity(store,player,climb(n,n)).ok,true);
  assert.equal(player.climbStart,n);
  assert.equal(activitySnapshot(player).climb,n);
 }
 const replay=climb(47,7);
 assert.equal(saveActivity(store,player,replay).ok,true);
 assert.equal(player.climbStart,7);
 assert.equal(activitySnapshot(player).climb,47,'A lower stage keeps later flags unlocked');
 const writesBefore=writes;
 assert.equal(saveActivity(store,player,replay).ok,true);
 assert.equal(writes,writesBefore,'Repeated stage saves do not rewrite the account');
 const invalid=[
  climb(2,3),climb(47,4),climb(47,-1),climb(47,1.5),climb(50,50),climb(47,'3'),
  {...gear,climbStart:0},{...replay,operation:'import'},
  {...gear,stars:5},packet('backpack',{...gear.value,collected:['garden_seeds','garden_seeds']}),
  packet('flightLicenses',{}),packet('__proto__',{}),packet('climb',-1),packet('raft',81),
  packet('climb',1.2),packet('backpack',{...gear.value,items:{jetpack:1}}),
 ];
 for(const msg of invalid)assert.deepEqual(saveActivity(store,player,msg),{ok:false,retry:false});
 assert.equal(player.stars,8);
 assert.deepEqual(player.flightGear,['jetpack']);
 const saved=player.activitySaves;
 store.save=()=>{throw Error('full');};
 assert.equal(saveActivity(store,player,climb(47,11)).retry,true);
 assert.equal(player.climbStart,7,'A failed stage-only write restores the old entrance');
 assert.equal(saveActivity(store,player,climb(49,47)).retry,true);
 assert.equal(player.activitySaves,saved,'Restore the previously committed state');
 player.activitySaves={future:42};
 assert.equal(activitySnapshot(player),null);
 assert.equal(saveActivity(store,player,raft).ok,false);
 assert.deepEqual(player.activitySaves,{future:42});
 console.log('PASS activity save validation, recovery, idempotence, isolation from purchases and future records');
}finally{rmSync(dir,{recursive:true,force:true});}
