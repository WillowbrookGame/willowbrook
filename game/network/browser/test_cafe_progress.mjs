import assert from 'node:assert/strict';
import {mkdtemp} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {createCafeProgress} from './cafe_progress.mjs';

const file=join(await mkdtemp(join(tmpdir(),'willowbrook-cafe-')),'accounts.json');
const store=Object.assign(makeStore(file),{accountFile:file});
const auth={type:'register',username:'cafe_qa',password:'disposable cafe test password'};
const {profile}=store.auth(auth);
const other={...store.auth({...auth,username:'other_qa'})};
let now=3000000;
const peer={profile,zone:'cafe',x:-5.45,y:.04,z:-4.57,grounded:true,updated:now};
const shift='a'.repeat(24);
let n=0;
let ticket;
const id=()=> (++n).toString(16).padStart(24,'0');
const saved=store.save;
const pick=(i)=>i-1; // No swaps: toast, toast, soup, soup, lemonade, lemonade, combo.
const cafe=createCafeProgress(store,{pick});
const call=(operation,more={})=>{
 peer.updated=now;
 return cafe.apply(peer,{type:'progress',action:'cafe',operation,shift,...more},now);
};
const ok=r=>assert.equal(r.error,undefined,r.error);
const bad=r=>assert.equal(typeof r.error,'string');
const advance=ms=>{now+=ms;};
const order=kind=>{
 ticket=id();const r=call('order',{ticket});ok(r);assert.equal(r.kind,kind);
 const duplicate=call('order',{ticket});assert.equal(duplicate.kind,kind);
};
const prep=(source,target)=>call('prep',{source,target});
const cook=()=>{
 for(const pair of [['butter','board'],['cheese','board'],['lid','board'],['sandwich','skillet']])ok(prep(...pair));
 bad(prep('spatula','skillet'));
 advance(3400);ok(prep('spatula','skillet'));
 bad(prep('sandwich','plate'));
 advance(2800);ok(prep('sandwich','plate'));
};
const serve=dish=>call('serve',{ticket,dish});

peer.zone='town';bad(call('start'));peer.zone='cafe';
bad(call('start',{stars:999}));
ok(call('start'));order(1);
bad(serve(1));bad(prep('cheese','board'));
cook();
assert.deepEqual(serve(1),{earned:2,complete:true});
assert.deepEqual(serve(1),{earned:2,complete:true});
assert.equal(profile.stars,2);
assert.equal(createCafeProgress(Object.assign(makeStore(file),{accountFile:file})).apply(
 {...peer,profile:makeStore(file).state.profiles.cafe_qa},
 {operation:'serve',shift,ticket,dish:1},now).earned,2);
const otherPeer={...peer,profile:other.profile};
bad(cafe.apply(otherPeer,{operation:'serve',shift,ticket,dish:1},now));
assert.equal(other.profile.stars,0);
advance(5000);order(1);
cook();advance(38000);bad(serve(1));assert.equal(profile.stars,2);
order(2);ok(prep('tomatoes','pot'));
bad(prep('ladle','soup_bowl'));advance(5500);ok(prep('ladle','soup_bowl'));
assert.deepEqual(serve(2),{earned:2,complete:true});
advance(5000);order(2);ok(prep('ladle','soup_bowl'));
assert.deepEqual(serve(2),{earned:2,complete:true});
advance(5000);order(4);
ok(call('pause'));advance(70000);ok(call('start'));ok(prep('pitcher','glass'));
assert.deepEqual(serve(4),{earned:2,complete:true});
advance(5000);order(4);ok(prep('pitcher','glass'));
store.save=()=>{throw Error('fixture: no write');};
assert.equal(serve(4).retry,true);assert.equal(profile.stars,8);
store.save=saved;advance(70000);peer.x=4.5;
assert.deepEqual(serve(4),{earned:2,complete:true},'A validated handoff can retry a failed disk write after walking away');
peer.x=-5.45;advance(5000);order(3);ok(prep('ladle','soup_bowl')); // The prepared toast from the missed order carries over.
assert.deepEqual(serve(1),{earned:0,complete:false});assert.equal(profile.stars,10);
assert.deepEqual(serve(1),{earned:0,complete:false});
store.save=()=>{saved();throw Error('fixture: committed but backup failed');};
assert.deepEqual(serve(2),{earned:3,complete:true});assert.equal(profile.stars,13);
assert.deepEqual(serve(2),{earned:3,complete:true});
const reloaded=makeStore(file);
assert.equal(reloaded.state.profiles.cafe_qa.stars,13);
assert.equal(reloaded.state.profiles.other_qa.stars,0);
ok(call('end'));bad(call('order',{ticket:id()}));
console.log('PASS Cafe account wallet: preparation, singles, both combo dishes, pause, expiry, no duplicate payment, save retries, and balances after restart.');
