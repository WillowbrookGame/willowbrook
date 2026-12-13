
import assert from 'node:assert/strict';
import {mkdtemp,readFile} from 'node:fs/promises';
import {join,resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {pathToFileURL} from 'node:url';
import {createPreviewJobs} from './job_progress_preview.mjs';
const source=resolve(process.argv[2]);
const load=name=>import(pathToFileURL(join(source,name)).href);
const [{businessDefinitions},{employerFor},jobTaskRules,starterRules,{makeStore,workReward}]=await Promise.all([
 load('public/business-interiors.js'),load('public/employers.js'),load('public/job-tasks.js'),load('public/starter-quests.js'),load('world-store.mjs')]);
const nativeTasks=JSON.parse(await readFile(new URL('../../progression/web_tasks.json',import.meta.url),'utf8'));
const parkStarter=starterRules.starterQuests.park.steps[1];
const parkWork=jobTaskRules.workTaskDefinitions.park.tasks.at(-1);
const spot=({x,z})=>({x,z});
assert.deepEqual(spot(parkStarter),spot(parkWork),'Browser starter and paid jobs must share one recycling bin');
assert.deepEqual(spot(parkStarter),spot(nativeTasks.starterQuests.park.steps[1]),'Browser and native starter drop-off must agree');
assert.deepEqual(spot(parkWork),spot(nativeTasks.workTaskDefinitions.park.tasks.at(-1)),'Browser and native paid drop-off must agree');
const dir=await mkdtemp(join(tmpdir(),'willowbrook-jobs-test-'));
const file=join(dir,'disposable-jobs.json');
const a={type:'register',username:'local_jobs_qa',password:'disposable jobs qa password'};
let store=makeStore(file);
const first=store.auth(a), second=store.auth({...a,username:'separate_qa'});
let jobs=createPreviewJobs({store,businessDefinitions,employerFor,jobTaskRules,starterRules});
let now=2_000_000;
const p={profile:first.profile,zone:'town',x:0,y:0,z:0,grounded:true,updated:now};
const action=(operation,job,extra={})=>jobs.apply(p,{type:'progress',action:'jobs',operation,...(job?{job}:{}),...extra},now);
function move(marker){
 Object.assign(p,{zone:marker.zone,x:marker.x,z:marker.z,updated:now,grounded:true});
 p.hallLease=marker.zone==='city_hall'?{owner:p.profile.id,entered:true}:null;
}
function jump(ms){
 now+=ms;
 p.updated=now;
}
function point(target){
 const zone=target.interiorBusiness??'town', b=businessDefinitions[zone];
 return {zone,x:target.x-(b?.x??0),z:target.z-(b?.z??0)};
}
const state=()=>jobs.snapshot(p.profile,now);
const expectOK=result=>assert.ok(!result?.error,result?.error);
const offer=(kind,job)=>state().available.find(q=>q.kind===kind&&q.job===job);
assert.match(action('hire','park').error,/employer/i);
move(offer('hire','park'));
assert.equal(state().eligible,true);
assert.deepEqual(state().completed,[]);
const directHire=store.auth({...a,username:'no_chores_qa'}).profile;
const hirePeer={...p,profile:directHire,hallLease:{owner:directHire.id,entered:true}};
expectOK(jobs.apply(hirePeer,{type:'progress',action:'jobs',operation:'hire',job:'park'},now));
assert.deepEqual(directHire.jobMembership,['park']);
assert.deepEqual(jobs.snapshot(directHire,now).completed,[]);
assert.equal(directHire.stars,0);
assert.equal(p.profile.stars,0);
assert.equal(store.tendGarden(p.profile,{x:20,z:49},now),null);
jobs.creditGarden(p.profile);
assert.deepEqual(state().completed,['garden']);
assert.equal(state().starterWaitMs.garden,300000);
assert.match(store.tendGarden(p.profile,{x:20,z:49},now+1),/resting|wait|recent|need time/i);
assert.equal(jobs.snapshot(p.profile,now+298000).starterWaitMs.garden,2000);
assert.equal(jobs.snapshot(p.profile,now+300000).starterWaitMs.garden,0);
assert.deepEqual(jobs.snapshot(second.profile,now).starterWaitMs,{park:0,garden:0});
// Contemporary Godot explicitly opts into the two timed garden beds. The
// legacy quick action shares the same reward clock and cannot pay again.
{
 const gardenPeer={...p,profile:store.auth({...a,username:"watering_qa"}).profile};
 let at=now; const garden=starterRules.starterQuests.garden;
 const go=(target)=>Object.assign(gardenPeer,{...point(target),updated:at});
 const start=()=>jobs.apply(gardenPeer,{type:'progress',action:'jobs',operation:'interact',job:'garden'},at);
 go(garden.steps[1]);assert.match(start().error,/activity here/i);
 go(garden.steps[0]);expectOK(start());
 assert.equal(jobs.snapshot(gardenPeer.profile,at).current.pending,true);
 assert.equal(jobs.tick(gardenPeer,at),null);
 at+=2000;go(garden.steps[0]);expectOK(jobs.tick(gardenPeer,at));
 assert.equal(gardenPeer.profile.stars,0);
 go(garden.steps[1]);expectOK(start());
 go({x:20,z:40});assert.match(jobs.tick(gardenPeer,at).text,/paused/);
 go(garden.steps[1]);expectOK(start());
 at+=2000;go(garden.steps[1]);expectOK(jobs.tick(gardenPeer,at));
 assert.equal(gardenPeer.profile.stars,2);
 assert.equal(jobs.snapshot(gardenPeer.profile,at).current,null);
 assert.match(store.tendGarden(gardenPeer.profile,{x:20,z:49},at+1),/resting|wait|recent|need time/i);
}
for(const name of ['park']){
 const q=starterRules.starterQuests[name];
 const start=offer('starter',name);assert.ok(start);
 assert.deepEqual([start.zone,start.x,start.z],Object.values(point(q.steps[0])));
 move(start);
 expectOK(action('interact',name));
 assert.ok(state().current.pending);
 assert.match(action('finish',name,{stars:999}).error,/valid job/i);
 assert.equal(jobs.tick(p,now),null);
 if(name==='park'){
  const other={...start,zone:'town',x:0,z:0};
  move(other);assert.match(jobs.tick(p,now).text,/paused/);
  jump(5000);move(start);expectOK(action('interact',name));
 }
 jump(q.steps[0].durationMs);expectOK(jobs.tick(p,now));
 const next=state().current;move(next);expectOK(action('interact',name));
 jump(q.steps[1].durationMs);expectOK(jobs.tick(p,now));
 assert.equal(state().starterWaitMs[name],60000);
 assert.equal(jobs.snapshot(p.profile,now+59456).starterWaitMs[name],544);
 assert.equal(jobs.snapshot(p.profile,now+60000).starterWaitMs[name],0);
 assert.equal(state().current,null);
}
assert.equal(p.profile.stars,3);
assert.equal(state().eligible,true);
assert.ok(!state().available.some(m=>m.job==='store'),'No stocking offers remain');
const shop={x:-16,z:22.2,interiorBusiness:'store'};
assert.equal(store.work(p.profile,'store','hire',shop,now),'Choose a town job');
assert.equal(store.work(p.profile,'store','start',shop,now),'Choose a town job');
assert.equal(store.activity(p.profile,'store',shop,now),'Choose a town activity');
assert.ok(!state().available.some(m=>m.job==='cafe'),'The Cafe starter and old shift are gone');
move({zone:'cafe',x:4.5,z:-3.7});
assert.ok(action('hire','cafe').error,'The old Cafe cannot hire even after completing starters');
assert.equal(store.work(p.profile,'cafe','start',{x:16,z:27.5,interiorBusiness:'cafe'},now),'Choose a town job');
assert.ok(!state().available.some(m=>m.job==='vet'),'The legacy vet is no longer advertised');
move({zone:'vet',x:0,z:1.2});
assert.ok(action('hire','vet').error,'The removed vet route no longer hires');
assert.equal(store.work(p.profile,'vet','start',{x:-21,z:-45,interiorBusiness:'vet'},now),'Choose a town job');
let deterministic=0;
for(const name of [...Object.keys(jobTaskRules.workTaskDefinitions),'delivery']){
 const hire=offer('hire',name);assert.ok(hire,name);
 move(hire);expectOK(action('hire',name));
 assert.ok(state().memberships.includes(name));
 const station=offer('start',name);assert.ok(station,name);
 move(station);expectOK(action('interact',name));
 const steps=jobTaskRules.workTaskDefinitions[name]?.tasks??[null,null];
 for(const task of steps){
  const current=state().current;
  assert.ok(current,name+' expected a current task');
  move(current);
  if(task)assert.deepEqual([current.zone,current.x,current.z],Object.values(point(task)));
  expectOK(action('interact',name));
  if(task){jump(task.durationMs);expectOK(jobs.tick(p,now));}
 }
 deterministic+=workReward(name,p.profile.classes);
 assert.equal(p.profile.stars,3+deterministic);
 assert.equal(state().current,null);
}
assert.equal(second.profile.stars,0);
second.profile.stars=9;
second.profile.jobMembership=['cafe','vet','store'];
second.profile.work={name:'store',startedAt:now,completed:{cafe:42,vet:24,store:36},taskRun:{id:'legacy-vet',step:0,pending:null}};
second.profile.classes.cafe={tier:1,paid:17};
second.profile.classes.vet={tier:2,paid:31};
second.profile.starter.completed.cafe=47;
second.profile.starter.completed.store=52;
second.profile.classes.store={tier:1,paid:12};
second.profile.starter.run={id:'legacy-stock',quest:'store',step:1,pending:null};
store.save();
const restoredStore=makeStore(file);
const restored=restoredStore.auth({type:'resume',session:second.session}).profile;
assert.equal(restored.work.name,null,'A saved retired shift does not block the next job');
assert.equal(restored.work.taskRun,null);
assert.equal(restored.work.completed.cafe,42);
assert.equal(restored.classes.cafe.paid,17);
assert.equal(restored.work.completed.vet,24);
assert.deepEqual(restored.classes.vet,{tier:2,paid:31});
assert.equal(restored.starter.completed.cafe,47);
assert.equal(restored.starter.run,null);
assert.deepEqual(restored.classes.store,{tier:1,paid:12});
assert.equal(restored.starter.completed.store,52);
assert.equal(restored.work.completed.store,36);
assert.equal(restoredStore.activity(restored,'cafe',{x:16,z:20.6,interiorBusiness:'cafe'},now),'Choose a town activity');
assert.equal(restored.stars,9);
const afterPaid=p.profile.stars;
move(offer('starter','park'));expectOK(action('interact','park'));
const priorTask=state().current;
store=makeStore(file);
jobs=createPreviewJobs({store,businessDefinitions,employerFor,jobTaskRules,starterRules});
p.profile=store.auth({type:'resume',session:first.session}).profile;
assert.equal(p.profile.stars,afterPaid);
assert.deepEqual(state().current,priorTask);
move(priorTask);
jump(2000);expectOK(jobs.tick(p,now));
assert.equal(state().current.pending,false);
expectOK(action('cancel'));
assert.equal(state().current,null);
assert.equal(p.profile.stars,afterPaid);
console.log('PASS job rules: 2 starters/eligibility, every live employer, every timed paid route and delivery, account isolation, and reload of a pending task.');

