import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {surveyRequest,surveySnapshot} from './reef_survey.mjs';
import {createPreviewReefPhotos,reefPhotoCatalog} from './reef_photos_preview.mjs';
const {makeStore}=await import(pathToFileURL(resolve(process.argv[2],'world-store.mjs')).href);
const dir=await mkdtemp(join(tmpdir(),'willowbrook-reef-photos-test-'));
try{
 const file=join(dir,'accounts.json');
 const get=()=>Object.assign(makeStore(file),{accountFile:file});
 let store=get();
 store.setSettings({registrationEnabled:true});
 const a=store.auth({type:'register',username:'reef_alice',password:'disposable_pass'});
 const b=store.auth({type:'register',username:'reef_bob',password:'disposable_pass'});
 assert.ok(a.profile&&b.profile);
 let photos=createPreviewReefPhotos(store);
 assert.equal(reefPhotoCatalog.length,9);
 assert.deepEqual(photos.snapshot(a.profile),[]);
 assert.deepEqual(photos.snapshot(b.profile),[]);

 // Invalid species rejected.
 assert.equal(photos.apply({profile:a.profile},{operation:'record',species:'not_a_fish',requestId:'req-00000001'}).ok,false);

 // Failed save rolls back cleanly.
 const realSave=store.save;
 store.save=()=>{throw Error('synthetic save failure');};
 assert.equal(photos.apply({profile:a.profile},{operation:'record',species:'clownfish',requestId:'req-00000002'}).ok,false);
 assert.deepEqual(photos.snapshot(a.profile),[]);
 store.save=realSave;

 // Confirmed photo saves once and does not double-count on repeat.
 const first=photos.apply({profile:a.profile},{operation:'record',species:'shark',requestId:'req-00000003'});
 assert.equal(first.ok,true);assert.equal(first.newDiscovery,true);assert.equal(first.count,1);assert.equal(first.total,9);
 const repeat=photos.apply({profile:a.profile},{operation:'record',species:'shark',requestId:'req-00000004'});
 assert.equal(repeat.ok,true);assert.equal(repeat.newDiscovery,false);assert.equal(repeat.count,1);

 // Full reload from disk: survives for alice and never appears on bob.
 store=get();
 photos=createPreviewReefPhotos(store);
 const aReloaded=store.auth({type:'resume',session:a.session}).profile;
 const bReloaded=store.auth({type:'resume',session:b.session}).profile;
 assert.deepEqual(photos.snapshot(aReloaded),['shark']);
 assert.deepEqual(photos.snapshot(bReloaded),[]);
 const whale=photos.apply({profile:aReloaded},{operation:'record',species:'humpback',requestId:'req-00000005'});
 assert.equal(whale.newDiscovery,true);
 assert.deepEqual(photos.snapshot(get().auth({type:'resume',session:a.session}).profile),['shark','humpback']);

 // The assignment, album entry and reward each need a durable receipt.
 const player={profile:bReloaded,zone:'dive_shop',x:0,y:0,z:0,updated:1000};
 const shoot=(subject,round=1)=>surveyRequest(store,photos,player,{subject,round},1000);
 const save=store.save;
 const fail=()=>{throw Error('disk full');};
 assert.equal(shoot('start').ok,true);
 Object.assign(player,{zone:'reef',x:-6,y:-3,z:13});
 store.save=fail;
 assert.equal(shoot('clownfish').ok,false);
 assert.deepEqual(photos.snapshot(bReloaded),[]);
 assert.deepEqual(surveySnapshot(bReloaded),{done:0,shots:0});
 store.save=save;
 assert.equal(shoot('clownfish').ok,true);
 assert.equal(shoot('clownfish').ok,true);
 assert.deepEqual(photos.snapshot(bReloaded),['clownfish']);
 Object.assign(player,{x:0,y:-8,z:-2});
 assert.equal(shoot('gate').ok,true);
 player.zone='dive_shop';
 store.save=fail;
 assert.equal(shoot('claim').ok,false);
 assert.equal(bReloaded.stars,0);
 assert.deepEqual(surveySnapshot(bReloaded),{done:0,shots:3});
 store.save=()=>{save();throw Error('backup failed after primary write');};
 assert.equal(shoot('claim').ok,true);
 assert.equal(shoot('claim').ok,true);
 assert.equal(bReloaded.stars,5);
 assert.deepEqual(surveySnapshot(get().state.profiles.reef_bob),{done:1,shots:-1});
 assert.deepEqual(surveySnapshot(aReloaded),{done:0,shots:-1});
 store.save=save;
 assert.equal(shoot('start',2).ok,true);
 assert.equal(shoot('clownfish',1).ok,false);
 assert.deepEqual(surveySnapshot(bReloaded),{done:1,shots:0});

 // Legacy profile with fishing discoveries but no reefPhotos loads cleanly as [].
 const legacy={username:'legacy',stars:0,previewFishing:{inventory:[],sales:[],catches:[],discovered:['shark']}};
 assert.deepEqual(photos.snapshot(legacy),[]);

 console.log('PASS reef photos server persistence: atomic save, rollback, full reload, account isolation, and Fishing separation.');
}finally{await rm(dir,{recursive:true,force:true});}
