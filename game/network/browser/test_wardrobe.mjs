import assert from 'node:assert/strict';
import {mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {changeWardrobe,wardrobeSnapshot,wearing} from './wardrobe.mjs';
import {makeStore,characters} from './standalone-runtime/world-store.mjs';
import {interiorRoomAt} from './standalone-runtime/public/housing.js';
import catalog from './fashion.json' with {type:'json'};
import roster from '../../avatars/player_roster.json' with {type:'json'};

assert.deepEqual(catalog.names,Object.keys(roster));
assert.deepEqual(catalog.roster,Object.values(roster));
const dir=mkdtempSync(join(tmpdir(),'willowbrook-wearables-'));
try {
 const file=join(dir,'test.json');
 const open=()=>Object.assign(makeStore(file),{accountFile:file});
 let store=open();
 store.setSettings({registrationEnabled:true});
 let {profile}=store.auth({type:'register',username:'shopper',password:'disposable'});
 profile.hasJob=true;
 assert.equal(store.bank(profile,{action:'apply',home:1},{x:-54,z:-48,interiorBusiness:'bank'}),null);
 profile.stars=10;
 for(const character of characters){
  profile.character=character;
  const before=structuredClone(profile);
  assert.equal(wardrobeSnapshot(profile).character,character);
  assert.equal(wardrobeSnapshot(profile).style,'-----');
  assert.deepEqual(wearing(profile),{});
  assert.deepEqual(profile,before);
 }
 profile.character='male-a';
 const counter={zone:'store',grounded:true,x:0,z:-1.55,y:0,updated:100};
 const home=(x=0,z=1,plot=1,at=100)=>({zone:'private',petHome:{inRoom:true,plot,furniturePose:{x,z,y:0,at}}});
 const tx=(m,ctx=counter)=>changeWardrobe(store,{profile,...ctx},{action:'wardrobe',type:'progress',requestId:'buy-bear',...m},101,interiorRoomAt);
 const buy={operation:'buy',item:'33'};
 const wear={operation:'wear',style:'---3-',revision:1,requestId:'wear-bear'};
 for(const wrong of [{zone:'town'},{x:0,z:3},{grounded:false},{zone:'private'},{vehicleSeat:{}},{updated:-9999},{z:-6}])
  assert.ok(tx(buy,{...counter,...wrong}).error);
 for(const tamper of [{price:0},{item:'__proto__'},{item:'49'},{item:33},{stars:999},{item:'30'}])
  assert.ok(tx({...buy,...tamper}).error);
 assert.match(tx({...buy,item:'32'}).text,/Already/); // original Kai bag
 assert.equal(profile.stars,10);
 assert.ok(tx(wear,home()).error);
 const save=store.save;
 store.save=()=>{throw Error('disk full')};
 assert.ok(tx(buy).error);
 assert.equal(profile.stars,10);
 assert.equal(profile.wardrobe,undefined);
 store.save=()=>{save();throw Error('backup failed')};
 assert.ok(!tx(buy).error);
 store.save=save;
 assert.equal(profile.stars,4);
 assert.equal(profile.wardrobe.style,'-----'); // buying never auto-equips
 assert.deepEqual(wardrobeSnapshot(profile).owned,['33']);
 assert.ok(!tx(buy).error);
 assert.ok(tx({...buy,item:'22'}).error);
 assert.ok(tx({...buy,item:'03',requestId:'too-expensive'}).error);
 assert.ok(tx(wear).error); // in shop
 assert.ok(tx(wear,home()).error); // no placed wardrobe
 const h=store.state.homes[1];
 h.furniture.push({kind:'wardrobe',room:0,x:0,z:0,id:'100000000000000000000001',rotation:0});
 for(const wrong of [home(0,1,0),home(0,1,1,-9999),home(0,3),home(8,0),{...home(),zone:'store'}])
  assert.ok(tx(wear,wrong).error);
 for(const bad of [{style:'5----'},{style:'---39'},{character:'female-d'},{revision:0}])
  assert.ok(tx({...wear,...bad},home()).error);
 assert.ok(!tx(wear,home()).error);
 assert.ok(!tx(wear,home()).error);
 assert.deepEqual(wearing(profile),{style:'---3-'});
 assert.equal(profile.stars,4);
 assert.equal(profile.wardrobe.revision,2);
 assert.equal(profile.character,'male-a');
 h.furniture=[];
 assert.ok(tx({...wear,style:'-----',revision:2},home()).error); // packed
 store.save();
 store=open();
 profile=store.state.profiles.shopper;
 assert.deepEqual(wardrobeSnapshot(profile),{style:'---3-',character:'male-a',revision:2,owned:['33']});
 assert.ok(!tx({...buy,requestId:'new-retry'}).error);
 assert.equal(profile.stars,4);
 // The sixth slot must use the same Store-only purchase and placed-wardrobe apply.
 const honey={operation:'buy',item:'53',requestId:'honey-glasses'};
 const frames={operation:'wear',style:'---3-3',revision:3,requestId:'wear-glasses'};
 assert.ok(tx(honey,home()).error);
 assert.ok(!tx(honey).error);
 assert.ok(!tx(honey).error);
 assert.equal(profile.stars,1);
 assert.equal(profile.wardrobe.style,'---3-');
 assert.ok(tx(frames).error);
 store.state.homes[1].furniture.push({kind:'wardrobe',room:0,x:0,z:0,id:'100000000000000000000001',rotation:0});
 assert.ok(!tx(frames,home()).error);
 assert.equal(wearing(profile).style,'---3-3');
 store=open();
 profile=store.state.profiles.shopper;
 assert.deepEqual(wardrobeSnapshot(profile).owned,['33','53']);
 assert.equal(wardrobeSnapshot(profile).style,'---3-3');
 profile.wardrobe.style='unknown';
 assert.ok(tx(buy).error);
 assert.equal(profile.wardrobe.style,'unknown');
 console.log('PASS Store-only purchases, real nearby wardrobe gate, owner, Stars, receipt replay, restart, invalid looks, six-slot glasses and all supported IDs.');
} finally { rmSync(dir,{recursive:true,force:true}); }
