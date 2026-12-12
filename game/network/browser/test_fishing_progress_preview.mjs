import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {createPreviewFishing} from './fishing_progress_preview.mjs';
import {catalog} from './fishing_catalog_preview.mjs';
const {makeStore}=await import(pathToFileURL(resolve(process.argv[2],'world-store.mjs')).href);
const dir=await mkdtemp(join(tmpdir(),'willowbrook-fishing-preview-test-'));
try{
 const file=join(dir,'accounts.json');
 const get=()=>Object.assign(makeStore(file),{accountFile:file});
 let store=get();
 store.setSettings({registrationEnabled:true});
 const a=store.auth({type:'register',username:'fish_first',password:'disposable_pass'}),b=store.auth({type:'register',username:'fish_second',password:'disposable_pass'});
 assert.ok(a.profile&&b.profile);
 let time=10000, serial=0;
 const make=()=>createPreviewFishing(store,{clock:()=>time,random:()=>0,id:()=>String(++serial).padStart(24,'0')});
 let game=make();
 const peer=profile=>({profile,zone:'beach',x:2.8,y:.02,z:2,grounded:true,updated:time});
 let p=peer(a.profile),q=peer(b.profile);
 const action=(p,operation,extra={},requestId='req-'+String(++serial).padStart(8,'0'))=>game.apply(p,{type:'progress',action:'fishing',operation,requestId,...extra},time);
 assert.equal(catalog.length,35);assert.equal(catalog.reduce((a,b)=>a+b.weight,0),1000000);
 assert.equal(action(p,'equip').ok,true);assert.equal(action(q,'equip').ok,true);
 p.x=q.x=-52; 
 assert.equal(action(p,'cast',{x:-52,z:-3,fishId:'client-picked'}).ok,false);
 const initial=game.population(time);
 assert.equal(initial.length,2);
 assert.equal(action(p,'cast',{x:-52,z:-3}).ok,true);
 const cast=game.visual(p).cast;
 assert.equal(cast.fishId,initial[0].id);assert.equal(game.population(time)[0].reserved,true);
 assert.equal(action(q,'cast',{x:-52,z:-3}).ok,true);
 assert.equal(game.visual(q).cast.fishId,null);
 assert.equal(action(q,'cancel').ok,true);
 assert.equal(action(p,'reel',{castId:cast.id}).ok,false);assert.equal(game.visual(p).cast.id,cast.id);
 time=cast.biteAt+20;p.updated=time;q.updated=time;
 assert.equal(action(p,'reel',{castId:cast.id},'reel-hook').ok,true);
 const r=game.visual(p).cast.reel;
 assert.equal(r.progress,.18);
 time+=250;p.updated=q.updated=time;
 assert.equal(action(p,'reel',{castId:cast.id},'reel-hook').ok,true);
 assert.equal(r.lastPulse,0); // replayed hook, not a nudge
 let forecast={...r}, steps=0,nudges=0;
 const target=s=>.50+.11*Math.sin(s*.106)+.06*Math.sin(s*.046+2.2);
 // Predict the same meter a player sees from the server's last checkpoint.
 while(forecast.progress<1&&steps++<350){
  forecast.step++;
  forecast.marker=Math.max(0,forecast.marker-.015);
  const good=Math.abs(forecast.marker-target(forecast.step))<=.19;
  forecast.progress=Math.max(0,Math.min(1,forecast.progress+(good?.0075:forecast.step>16?-.004:0)));
  time=r.start+forecast.step*50;p.updated=q.updated=time;
  if(forecast.progress<1&&forecast.marker<target(forecast.step)-.105&&forecast.step-r.lastPulse>=4){
   const oldMarker=forecast.marker;
   const pulseId='reel-nudge-'+nudges;
   assert.equal(action(p,'reel',{castId:cast.id},pulseId).ok,true);
   const checkpoint=JSON.stringify(r);
   assert.equal(action(p,'reel',{castId:cast.id},pulseId).ok,true);
   assert.equal(JSON.stringify(r),checkpoint);
   assert.ok(r.marker>oldMarker);
   assert.equal(r.progress,forecast.progress);
   forecast={...r};
   nudges++;
  }
 }
 assert.ok(nudges>=4&&forecast.progress>=1);
 assert.equal(game.snapshot(p).inventory.length,0);
 let save=store.save;
 store.save=()=>{throw Error('synthetic pre-rename failure');};
 assert.equal(action(p,'reel',{castId:cast.id},'catch-request').ok,false);
 assert.equal(game.snapshot(p).inventory.length,0);assert.deepEqual(game.snapshot(p).discovered,[]);assert.equal(game.visual(p).cast.id,cast.id);
 store.save=()=>{save();throw Error('synthetic post-rename backup fault');};
 const caught=action(p,'reel',{castId:cast.id},'catch-request');
 assert.equal(caught.ok,true);assert.equal(caught.newDiscovery,true);assert.equal(game.snapshot(p).inventory.length,1);assert.deepEqual(game.snapshot(p).discovered,[caught.caught.type]);
 assert.equal(action(p,'reel',{castId:cast.id},'catch-request').caught.id,caught.caught.id);
 assert.equal(action(q,'reel',{castId:cast.id},'catch-request').ok,false);
 store.save=save;
 store=get();game=make();save=store.save;
 p=peer(store.auth({type:'resume',session:a.session}).profile);
 q=peer(store.auth({type:'resume',session:b.session}).profile);
 assert.equal(game.snapshot(p).inventory[0].id,caught.caught.id);assert.equal(game.snapshot(q).inventory.length,0);
 assert.equal(game.visual(p).cast,null);
 assert.equal(action(p,'quote').ok,false);p.x=-19;p.z=27.1;
 const offer=action(p,'quote').quote;
 assert.equal(offer.items.length,1);assert.equal(offer.total,caught.caught.value);
 assert.equal(action(p,'sell',{quoteId:offer.quoteId,total:900}).ok,false);
 assert.equal(action(q,'sell',{quoteId:offer.quoteId}).ok,false);
 store.save=()=>{throw Error('synthetic sale pre-rename failure');};
 assert.equal(action(p,'sell',{quoteId:offer.quoteId}).ok,false);
 assert.equal(game.snapshot(p).inventory.length,1);assert.equal(p.profile.stars,0);
 store.save=save;
 const paid=action(p,'sell',{quoteId:offer.quoteId});
 assert.equal(paid.sold.total,caught.caught.value);assert.equal(game.snapshot(p).inventory.length,0);
 assert.equal(action(p,'sell',{quoteId:offer.quoteId}).ok,true);assert.equal(p.profile.stars,offer.total);
 store=get();game=make();save=store.save;
 p=peer(store.auth({type:'resume',session:a.session}).profile);
 assert.equal(p.profile.stars,offer.total);assert.equal(game.snapshot(p).inventory.length,0);assert.deepEqual(game.snapshot(p).discovered,[caught.caught.type]);
 // Legacy profile without discovered field loads cleanly and does NOT infer from bag or catches.
 const legacyProfile={username:'legacy',stars:0,previewFishing:{inventory:[{id:'000000000000000000000099',type:'clownfish'}],sales:[],catches:[{id:'000000000000000000000099',type:'clownfish',castId:'000000000000000000000098',requestId:'req-legacy01'}]}};
 assert.deepEqual(game.snapshot(peer(legacyProfile)).discovered,[]);
 assert.equal(action(p,'sell',{quoteId:offer.quoteId}).sold.total,offer.total);assert.equal(p.profile.stars,offer.total);
 assert.equal(action(p,'equip').ok,true);
 p.x=18.5;p.z=3;
 assert.equal(action(p,'cast',{x:23.8,z:-10}).ok,false); // through boat
 p.x=-25;p.z=9;
 assert.equal(action(p,'cast',{x:-25,z:-4}).ok,false); // too inland/building
 p.x=-52;p.z=2;assert.equal(action(p,'cast',{x:-52,z:-3}).ok,true);
 game.moved(p,{zone:'private',x:0,z:0});
 assert.deepEqual(game.visual(p),{equipped:false,cast:null});
 for(const end of ['cancel','idle','mash']){
  game=make();p=peer(p.profile);
  assert.equal(action(p,'equip').ok,true);
  p.x=-52;
  assert.equal(action(p,'cast',{x:-52,z:-3}).ok,true);
  const c=game.visual(p).cast;
  time=c.biteAt+5;p.updated=time;
  assert.equal(action(p,'reel',{castId:c.id}).ok,true);
  if(end==='cancel')assert.equal(action(p,'cancel',{castId:c.id}).ok,true);
  if(end==='mash')for(let i=0;i<220;i++){
   time+=100;p.updated=time;
   assert.equal(action(p,'reel',{castId:c.id}).ok,true);
   assert.equal(game.snapshot(p).inventory.length,0);
  }
  if(end!=='cancel'){time+=22001;p.updated=time;game.update(p,time);}
  assert.equal(game.visual(p).cast,null);
  assert.equal(game.snapshot(p).inventory.length,0);
  assert.equal(action(p,'cast',{x:-52,z:-3}).ok,true);
 }
 console.log('PASS real disposable profiles: two clients share an exclusive preexisting fish; sustained meter, idle/mash timeout and retry, no catch replay, quote/sale isolation, failed save rollback, committed backup fault, receipt replay after restart, no double stars, and zone/boat guards.');
}finally{await rm(dir,{recursive:true,force:true});}


