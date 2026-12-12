import assert from 'node:assert/strict';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {mkdtemp} from 'node:fs/promises';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {createVetProgress} from './vet_progress.mjs';

const file=join(await mkdtemp(join(tmpdir(),'willowbrook-vet-')),'accounts.json');
const store=Object.assign(makeStore(file),{accountFile:file});
const auth={type:'register',username:'vet_qa',password:'disposable vet test password'};
const {profile}=store.auth(auth);
const second=store.auth({...auth,username:'vet_other'}).profile;
const vet=createVetProgress(store);
let now=500000;
const peer={profile,zone:'vet',x:3,y:.04,z:2.25,grounded:true,updated:now};
const first='a'.repeat(24), next='b'.repeat(24);
const start=(request,caseId='mud',extra={})=>({request,caseId,...extra});
function call(operation,detail={},dt=400){
 now+=dt;peer.updated=now;
 return vet.apply(peer,{type:'progress',action:'vetCare',operation,...detail},now);
}
peer.zone='town';assert.ok(call('start',start(first)).error);peer.zone='vet';
assert.ok(call('start',start(first,'mud',{stars:100})).error);
peer.x=4.62;peer.z=1.9; // Same wider side of the rug as the 3D regression.
assert.ok(call('start',start(first,'invented')).error);
const started=call('start',start(first));
assert.match(started.visit,/^[0-9a-f]{24}$/);
assert.equal(call('start',start(first)).visit,started.visit);
const visit=started.visit;
assert.ok(call('finish',{visit}).error);
assert.ok(call('stroke',{visit,step:2}).error);
assert.equal(call('stroke',{visit,step:1},0).step,1);
assert.ok(call('stroke',{visit,step:2},10).error);
for(let step=2;step<=6;step++){
 const r=call('stroke',{visit,step},step===6?3600000:400);
 assert.equal(r.step,step,r.error);
 assert.equal(call('stroke',{visit,step},0).step,step);
}
assert.equal(profile.stars,0);
const save=store.save;
store.save=()=>{throw Error('fixture: disk full');};
assert.equal(call('finish',{visit},950).retry,true);
assert.equal(profile.stars,0);
store.save=save;peer.zone='town';
assert.deepEqual(call('finish',{visit}),{visit,step:6,earned:2,complete:true});
assert.deepEqual(call('finish',{visit}),{visit,step:6,earned:2,complete:true});
assert.equal(profile.stars,2);
const reloaded=makeStore(file);
assert.equal(reloaded.state.profiles.vet_qa.stars,2);
assert.equal(reloaded.state.profiles.vet_other.stars,0);
const secondPeer={...peer,profile:second,zone:'vet'};
assert.ok(vet.apply(secondPeer,{operation:'finish',visit},now).error);
peer.zone='vet';
const later=call('start',start(next,'sap'),2000);
assert.notEqual(later.visit,visit);
for(let step=1;step<=2;step++)assert.equal(call('stroke',{visit:later.visit,step}).step,step);
store.save=()=>{save();throw Error('fixture: backup failed after commit');};
assert.equal(call('finish',{visit:later.visit},950).earned,2);
assert.equal(profile.stars,4);
assert.equal(makeStore(file).state.profiles.vet_qa.stars,4);
console.log('PASS vet wallet: no timer, all care steps, paced strokes, per-account durable payout, duplicate protection and save retry.');
