import assert from 'node:assert/strict';
import fs from 'node:fs';
import {mkdir,mkdtemp,readFile,rename,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {makeStore,characters,questDefinitions,workReward} from './standalone-runtime/world-store.mjs';
import {businessDefinitions} from './standalone-runtime/public/business-interiors.js';
import {createFamilyDesk} from './family_desk_preview.mjs';
import {createPreviewNeighborQuests} from './neighbor_quest_preview.mjs';
import {createPreviewJobs} from './job_progress_preview.mjs';
import {employerFor} from './standalone-runtime/public/employers.js';
import * as jobTaskRules from './standalone-runtime/public/job-tasks.js';
import {starterQuests} from './standalone-runtime/public/starter-quests.js';
const {parcelStation,deliveryStop}=jobTaskRules;

// The store commits synchronously. Intercept only the requested destination.
function failRename(destination,action,failAt=1){
 const original=fs.renameSync;
 let attempts=0;
 fs.renameSync=(from,to)=>{
  if(to===destination&&++attempts===failAt)throw Error('Synthetic rename failure');
  return original(from,to);
 };
 try{
  const result=action();
  assert.equal(attempts,1,'Expected a single rename to '+destination);
  return result;
 }finally{fs.renameSync=original;}
}

const dir=await mkdtemp(join(tmpdir(),'willowbrook-progress-integrity-'));
try{
 const file=join(dir,'fixture.json');
 const identity={username:'synthetic_player',password:'disposable progress QA only'};
 const store=makeStore(file,{deliveryRandom:()=>0});
 store.setSettings({registrationEnabled:true});
 const {profile:p,session}=store.auth({type:'register',...identity});
 const point=({x,z,interiorBusiness})=>({x,z,interiorBusiness});
 const garden={x:20,z:49};
 async function expectFailed(action,where=file+'.tmp'){
  const before=structuredClone(p), disk=await readFile(file), backup=await readFile(file+'.bak');
  await mkdir(where);
  try{
   assert.match(action(),/nothing changed/i);
   assert.deepEqual(p,before);
   assert.deepEqual(await readFile(file),disk);
   assert.deepEqual(await readFile(file+'.bak'),backup);
   assert.equal(store.auth({type:'resume',session}).profile,p,'authenticated peers keep the same profile object');
  }finally{await rm(where,{recursive:true,force:true});}
 }
 await expectFailed(()=>store.tendGarden(p,garden,1000));
 await expectFailed(()=>store.tendGarden(p,garden,1000),file+'.bak.tmp');
 for(const suffix of ['.tmp','.bak.tmp']){
  const collision=file+suffix;
  await writeFile(collision,'other writer',{flag:'wx'});
  assert.match(store.tendGarden(p,garden,1000),/nothing changed/i);
  assert.equal(await readFile(collision,'utf8'),'other writer');
  await rm(collision);
 }
 assert.equal(store.setSettings({chatEnabled:false}),null,'unrelated save must not persist a phantom reward');
 let disk=JSON.parse(await readFile(file,'utf8'));
 assert.equal(disk.profiles[p.username].stars,0);
 assert.equal(disk.profiles[p.username].gardenLastTendedAt,null);
 assert.deepEqual(disk.profiles[p.username].starter.completed,{});

 // A daily archive fault happens after the primary commit and must not
 // refund, repeat, or misreport a successful action.
 const daily=join(dir,'backups'), held=join(dir,'previous-daily');
 await rename(daily,held);
 await writeFile(daily,'fixture: daily backup directory unavailable');
 assert.equal(store.tendGarden(p,garden,1000),null);
 assert.match(store.tendGarden(p,garden,1001),/resting/i);
 assert.equal(p.stars,2);
 assert.equal(p.starter.completed.garden,1000);
 await rm(daily);
 await rename(held,daily);

 const employer=point(employerFor('delivery'));
 await expectFailed(()=>store.work(p,'delivery','hire',employer,2000));
 assert.equal(p.hasJob,false);
 assert.equal(store.work(p,'delivery','hire',employer,2000),null);

 const atParcel=point(parcelStation);
 await expectFailed(()=>store.job(p,'start',atParcel,3000));
 assert.equal(store.job(p,'start',atParcel,3000),null);
 const assignmentId=p.job.id;
 const pickup=()=>store.job(p,'pickup',atParcel,4000,{assignmentId});
 await expectFailed(pickup);
 assert.equal(pickup(),null);
 const drop=()=>store.job(p,'deliver',point(deliveryStop(p.job.destination)),5000,{assignmentId});
 await expectFailed(drop);
 assert.equal(p.job.stage,'deliver');
 assert.equal(drop(),null);
 assert.equal(p.job.deliveries,1);
 assert.equal(p.stars,5);

 const park=starterQuests.park;
 assert.equal(store.starterTask(p,{action:'start',quest:'park'},point(park.steps[0]),6500),null);
 for(const [i,step] of park.steps.entries()){
  const key={assignmentId:p.starter.run.id,task:step.id,quest:'park'};
  const time=7000+4000*i;
  assert.equal(store.starterTask(p,{action:'begin',...key},point(step),time),null);
  const done=()=>store.starterTask(p,{action:'finish',...key},point(step),time+step.durationMs);
  if(i===1)await expectFailed(done);
  assert.equal(done(),null);
 }
 assert.equal(p.stars,6);
 assert.equal(p.starter.run,null);
 const loaded=makeStore(file).auth({type:'resume',session}).profile;
 assert.equal(loaded.stars,6);
 assert.equal(loaded.gardenLastTendedAt,1000);
 assert.equal(loaded.job.deliveries,1);
 assert.ok(loaded.starter.completed.park);
 assert.deepEqual(loaded.jobMembership,['delivery']);

 const jobs=createPreviewJobs({store,businessDefinitions,employerFor,jobTaskRules,starterRules:{starterQuests}});
 const peer={profile:p,zone:'town',...point(park.steps[0]),y:0,grounded:true,updated:80000};
 const start=()=>jobs.apply(peer,{type:'progress',action:'jobs',operation:'interact',job:'park'},peer.updated);
 const reload=()=>makeStore(file).state.profiles[p.username];
 const clean=()=>{
  assert.equal(fs.existsSync(file+'.tmp'),false);
  assert.equal(fs.existsSync(file+'.bak.tmp'),false);
 };
 const before=await readFile(file),backup=await readFile(file+'.bak');
 for(const destination of [file+'.bak',file]){
  assert.match(failRename(destination,start).error,/nothing changed/i);
  clean();
  assert.equal(p.starter.run,null);
  assert.equal(reload().starter.run,null);
  assert.deepEqual(await readFile(file),before);
  if(destination!==file)assert.deepEqual(await readFile(file+'.bak'),backup);
 }
 // A second primary rename used to fail after the assignment was saved.
 assert.ok(!failRename(file,start,2).error);
 assert.deepEqual(p.starter.run.pending,{task:park.steps[0].id,beganAt:peer.updated});
 assert.deepEqual(reload().starter.run,p.starter.run);
 assert.deepEqual(await readFile(file+'.bak'),before);

 const quests=createPreviewNeighborQuests({store,questDefinitions,businessDefinitions,workReward});
 Object.assign(peer,point(questDefinitions.gardener[0]));
 const quest=()=>quests.apply(peer,{type:'progress',action:'neighborQuest',operation:'start',route:'gardener',revision:0,requestId:'start_gardener'},peer.updated);
 const tend=()=>store.tendGarden(p,garden,400000);
 assert.match(failRename(file,tend),/nothing changed/i);
 clean();
 assert.equal(quest().error,undefined);
 assert.equal(reload().quest.name,'gardener');
 assert.equal(quest().replay,true);
 const desk=createFamilyDesk({accounts:store,accountFile:file,makeStore,characters});
 assert.match(failRename(file,tend),/nothing changed/i);
 clean();
 desk.bootstrapOwner('synthetic_owner','disposable owner password');
 assert.equal(makeStore(file).state.familyDesk.owner.username,'synthetic_owner');
 assert.equal(reload().stars,6);
 assert.equal(store.state.profiles[p.username],p);
 console.log('PASS single-commit starter, rename failure cleanup, immediate quest and Family Desk writes, and restart.');
 console.log('PASS progress persistence: failed primary and backup rotation writes leave no phantom rewards, cooldown, hire, task, or delivery; daily backup failure still commits; retry and restart kept exact results.');
}finally{await rm(dir,{recursive:true,force:true});}
