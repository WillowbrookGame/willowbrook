import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {changeAvatarAtMayor} from './avatar_change.mjs';
import {wardrobeSnapshot,wearing} from './wardrobe.mjs';
import catalog from './fashion.json' with {type:'json'};

const directory=await mkdtemp(join(tmpdir(),'willowbrook-city-hall-change-'));
try {
 const file=join(directory,'account.json');
 const open=()=>Object.assign(makeStore(file),{accountFile:file});
 let store=open();
 store.setSettings({registrationEnabled:true});
 let {profile}=store.auth({type:'register',username:'hall_fixture',password:'disposable password'});
 profile.character='robot'; // Existing account already plays as Kai.
 profile.stars=99;
 profile.hasJob=true;
 assert.equal(store.bank(profile,{action:'apply',home:1},{x:-54,z:-48,interiorBusiness:'bank'}),null);
 profile.stars=99;
 profile.wardrobe={revision:2,purchases:{'33':'receipt-bear'},style:'---3-'};
 store.save();
 const before=structuredClone(profile),homes=structuredClone(store.state.homes);
 const peer={profile,zone:'city_hall',hall:true};
 const near=(p,time)=>p.zone==='city_hall'&&p.hall===true&&time===100;
 const action=(m,context={},time=100)=>changeAvatarAtMayor(store,{...peer,profile,...context},
  {type:'progress',action:'characterChange',requestId:'first-change',...m},time,near);
 const ask={operation:'quote'};
 const choose=(character,more={})=>({operation:'confirm',character,expectedCharacter:'robot',revision:0,expectedPrice:0,...more});
 assert.deepEqual(action(ask).choice,{character:'robot',price:0,revision:0});
 for(const context of [{zone:'town'},{zone:'private'},{hall:false},{profile:null},{profile:{...profile}}]){
  assert.match(action(choose('female-a'),context).error,/Mayor/);
 }
 assert.match(action(choose('female-a'),{},1900).error,/Mayor/);
 assert.deepEqual(action(ask),action(ask)); // Preview requests don't reserve the free change.
 assert.match(action(choose('male-a')).text,/already/);
 assert.deepEqual(profile,before); // Same canonical kid must not overwrite legacy ID.
 for(const extras of [{character:'unknown-kid'},{stars:10000},{accountId:210},{price:0},{revision:1},{expectedPrice:50},{expectedCharacter:'male-a'}])
  assert.ok(action(choose('female-a',extras)).error);

 const save=store.save;
 store.save=()=>{throw Error('disk unavailable');};
 assert.match(action(choose('female-a')).error,/No Stars spent/);
 assert.deepEqual(profile,before);
 store.save=()=>{save();throw Error('post-rename backup failed');};
 const free=action(choose('female-a'));
 assert.deepEqual(free.choice,{character:'female-a',price:50,revision:1});
 assert.equal(profile.stars,before.stars);
 store.save=save;
 assert.match(action(choose('female-a')).text,/already saved/);
 assert.match(action(choose('female-d')).error,/different choice/);
 const noWallet=(character,extra={})=>choose(character,{expectedCharacter:'female-a',revision:1,expectedPrice:50,requestId:'paid-change',...extra});
 assert.match(action(noWallet('female-d',{expectedPrice:0})).error,/price/);
 profile.stars=49;
 assert.match(action(noWallet('female-d')).error,/Earn/);
 assert.equal(profile.avatarChange.revision,1);
 profile.stars=50;
 // Pick a distinct added kid on Zoe's own rig when it is installed.
 const sharedRigKid=catalog.characters.find((_,i)=>i>=6&&catalog.rigs?.[i]===4)??'female-d';
 const paid=action(noWallet(sharedRigKid));
 assert.deepEqual(paid.choice,{character:sharedRigKid,price:50,revision:2});
 assert.equal(profile.stars,0);
 assert.match(action(noWallet(sharedRigKid)).text,/already saved/);
 assert.match(action(noWallet('male-e',{requestId:'concurrent-second'})).error,/already changed/);
 assert.ok(action(choose('female-a')).error);
 assert.deepEqual(store.state.homes,homes);
 assert.deepEqual({...profile,character:before.character,stars:before.stars,avatarChange:undefined},
  {...before,avatarChange:undefined});
 assert.deepEqual(wardrobeSnapshot(profile),{character:sharedRigKid,style:'---3-',revision:2,owned:['33']});
 assert.deepEqual(wearing(profile),{style:'---3-'});
 store=open();profile=store.state.profiles.hall_fixture;
 assert.match(action(noWallet(sharedRigKid)).text,/already saved/);
 assert.equal(profile.id,before.id);
 assert.equal(profile.character,sharedRigKid);
 assert.equal(profile.stars,0);
 assert.deepEqual(profile.wardrobe,before.wardrobe);
 console.log('PASS: First switch free; legacy alias/no-op, authenticated Mayor-only save, verified price, single debit, lost reply/restart, wardrobe and save rollback.');
}finally {await rm(directory,{recursive:true,force:true});}
