import assert from 'node:assert/strict';
import {mkdtemp,readFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createPreviewClasses} from './class_progress_preview.mjs';
import * as rules from './standalone-runtime/world-store.mjs';
import {parkReward} from './park_mowing_progress.mjs';

const dir=await mkdtemp(join(tmpdir(),'willowbrook-retired-classes-'));
try{
 const file=join(dir,'synthetic.json'), identity={username:'saved_raise',password:'disposable tuition fixture'};
 const store=rules.makeStore(file);
 store.setSettings({registrationEnabled:true});
 const p=store.auth({type:'register',...identity}).profile;
 const fresh=store.auth({type:'register',username:'new_player',password:identity.password}).profile;
 p.stars=75;
 p.classes.park={tier:2,paid:20};
 p.classes.delivery={tier:1,paid:0};
 p.classReceipts.push({requestId:'old-park-payment',name:'park',amount:20,tier:3});
 store.save();
 const bytes=await readFile(file);
 const before=structuredClone({classes:p.classes,stars:p.stars,classReceipts:p.classReceipts});
 store.save=()=>{throw Error('Retired class operations must never try to write');};
 const svc=createPreviewClasses(store,{...rules,workReward:(name,data)=>name==='park'?parkReward(data):rules.workReward(name,data)});
 const pay=(profile,requestId,extra={})=>svc.apply({profile,zone:'library',x:0,y:0,z:1.2,grounded:true,updated:1000},{type:'progress',action:'classes',operation:'pay',course:'park',amount:20,tier:2,paid:20,requestId,...extra});
 assert.match(pay(p,'new-park-payment').error,/retired/i);
 assert.match(pay(fresh,'new-player-payment',{tier:0,paid:0,amount:1}).error,/retired/i);
 assert.match(pay(p,'old-park-payment',{amount:21}).error,/already used/i);
 assert.match(pay(p,'bad!').error,/valid/i);
 assert.match(pay(p,'old-park-payment').text,/already saved/i);
 assert.match(pay(p,'old-park-payment').text,/already saved/i);
 assert.deepEqual({classes:p.classes,stars:p.stars,classReceipts:p.classReceipts},before);
 assert.deepEqual(await readFile(file),bytes);
 assert.equal(svc.snapshot(p).park.reward,13);
 assert.equal(svc.snapshot(p).delivery.reward,5);
 assert.equal(svc.snapshot(fresh).park.reward,8);
 assert.equal(fresh.stars,0);
 const again=rules.makeStore(file).auth({type:'login',...identity}).profile;
 assert.equal(again.stars,75);
 assert.deepEqual(again.classes.park,{tier:2,paid:20});
 assert.equal(parkReward(again.classes),13);
 console.log('PASS class retirement: no new payments, old receipts and partial totals preserved, earned pay survives reload.');
}finally{await rm(dir,{recursive:true,force:true});}

