import assert from 'node:assert/strict';
import {mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {changeWardrobe,wardrobeSnapshot,wearing} from './wardrobe.mjs';
import {makeStore,characters} from './standalone-runtime/world-store.mjs';
import catalog from './fashion.json' with {type:'json'};

const dir=mkdtempSync(join(tmpdir(),'willowbrook-outfits-'));
try{
 const file=join(dir,'fixture.json');
 const open=()=>Object.assign(makeStore(file),{accountFile:file});
 let store=open();
 store.setSettings({registrationEnabled:true});
 const {profile}=store.auth({type:'register',username:'tailor',password:'disposable'});
 profile.hasJob=true;
 assert.equal(store.bank(profile,{action:'apply',home:1},{x:-54,z:-48,interiorBusiness:'bank'}),null);
 profile.stars=10;
 for(const id of characters){
  profile.character=id;
  const before=structuredClone(profile);
  assert.equal(wardrobeSnapshot(profile).character,id);
  assert.deepEqual(wearing(profile),{});
  assert.deepEqual(profile,before);
 }
 const peer={profile,zone:'town',grounded:true,x:-6,z:-3,y:0,updated:100};
 const apply=(m,mods={})=>changeWardrobe(store,{...peer,...mods},{action:'wardrobe',type:'progress',requestId:'test-request',...m},101);
 const buy={operation:'buy',item:'33'};
 const home={zone:'private',petHome:{inRoom:true,plot:1}};
 const wear={operation:'wear',style:'00-31',character:'female-d',revision:1};
 for(const wrong of [{x:0,z:3},{grounded:false},{zone:'private'},{vehicleSeat:{}}])assert.ok(apply(buy,wrong).error);
 for(const wrong of [{price:0},{item:'__proto__'},{profile:1},{item:'42'}])assert.ok(apply({...buy,...wrong}).error);
 assert.ok(apply(wear,home).error);
 const save=store.save;
 store.save=()=>{throw Error('disk full')};
 assert.ok(apply(buy).error);
 assert.equal(profile.stars,10);
 assert.ok(!profile.wardrobe);
 store.save=()=>{save();throw Error('backup failed')};
 assert.ok(!apply(buy).error);
 store.save=save;
 assert.equal(profile.stars,4);
 assert.ok(!apply(buy).error);
 assert.ok(apply({...buy,item:'22'}).error);
 assert.ok(apply({...buy,item:'03',requestId:'too-expensive'}).error);
 assert.ok(apply(wear).error);
 assert.ok(apply(wear,{zone:'private',petHome:{inRoom:true,plot:0}}).error);
 assert.ok(apply({...wear,character:'invalid'},home).error);
 const oldId=profile.id,oldHomes=structuredClone(store.state.homes);
 for(const character of catalog.characters){
  const request={...wear,character,revision:profile.wardrobe.revision};
  assert.ok(!apply(request,home).error);
  assert.ok(!apply(request,home).error);
  assert.equal(profile.character,character);
  assert.equal(profile.id,oldId);
  assert.equal(profile.stars,4);
  assert.deepEqual(wearing(profile),{style:wear.style});
 }
 assert.deepEqual(store.state.homes,oldHomes);
 store=open();
 peer.profile=store.state.profiles.tailor;
 assert.ok(!apply({...buy,requestId:'different-id'}).error);
 assert.equal(peer.profile.stars,4);
 assert.equal(peer.profile.character,'female-b');
 assert.deepEqual(wardrobeSnapshot(peer.profile).owned,['33']);
 assert.deepEqual(wearing(peer.profile),{style:wear.style});
 peer.profile.wardrobe.style='unknown';
 assert.ok(apply(wear,home).error);
 assert.equal(peer.profile.wardrobe.style,'unknown');
 console.log('PASS legacy IDs, six switches, home and wallet preservation, retries, disk failures, restart and invalid data.');
}finally{rmSync(dir,{recursive:true,force:true});}
