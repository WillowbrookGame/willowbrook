import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createBugs,crosses,clear,availableSites,chooseKind,feeding} from './bugs.mjs';

const {sites,banks,replacementDistance}=JSON.parse(readFileSync(new URL('bug_sites.json',import.meta.url)));
for(const group of sites)for(const [x,z] of group)for(const [u,v] of group)
  assert.ok(clear({x,z},{x:u,z:v}),'clear route '+x+' '+z);

assert.equal(sites.length,90);
assert.equal(new Set(banks).size,6);
assert.equal(replacementDistance,12);
const farFrom=(o,from)=>sites[o.site].every(([x,z])=>Math.hypot(x-from.x,z-from.z)>=replacementDistance);
let blocked=0;
for(const group of sites)for(const [x,z] of group){
  const remaining=availableSites(new Set(),[],[{x,z}]);
  assert.ok(remaining.every(site=>farFrom({site},{x,z})));
  blocked=Math.max(blocked,sites.length-remaining.length);
}
// Even disjoint exclusion circles for escape, catch and migration plus
// ten recent sites and five live insects must leave a valid arrival.
assert.ok(sites.length-3*blocked-15>0);
console.log('PASS 270 departure points, every replacement perch at least 12 m away');

let now=3000, failure=false,writes=0;
const store={state:{profiles:{}},save(){if(failure)throw Error('storage full');writes++;}};
const {species,ordinaryLimit}=JSON.parse(readFileSync(new URL('bug_catalog.json',import.meta.url)));
assert.equal(species.length,30);
assert.equal(species.filter(s=>s.rare).length,15);
assert.equal(new Set(species.map(s=>s.model)).size,30);
assert.equal(new Set(species.slice(3).map(s=>JSON.stringify(s.trail))).size,27);
for(const [i,s] of species.entries()){
  for(let j=0;j<=100;j++){
    const [f,h]=feeding(i,j/100);
    assert.ok(f>=0&&f<=1&&h>=0&&h<=1);
  }
  if(i>=3)assert.deepEqual(feeding(i,1),[1,0]);
}
for(let bank=0;bank<6;bank++){
  const pool=sites.map((s,i)=>i).filter(i=>banks[i]===bank);
  assert.equal(species.filter(s=>s.garden===bank).length,5);
  for(const [streak,roll,rare] of [[0,.05,false],[0,.049,true],[ordinaryLimit,.99,true]]){
    const s=species[chooseKind(pool,streak,roll)];
    assert.equal(s.habitat,bank);
    assert.equal(s.rare,rare);
  }
}
// Insertion order deliberately differs from rank. Private and disabled
// profiles never claim a place. Bugs still in a case do not count as residents.
{
  const profiles={};
  function add(id,total,catches){
    const counts=Array(30).fill(0);
    const items=Array.from({length:total},(_,i)=>{
      counts[i%30]++;
      return {id:'bug'+i,kind:i%30,home:true,seed:i+1};
    });
    counts[0]+=catches-total;
    if(catches>total)items.push({id:'packed',kind:0,home:false,seed:44});
    const profile={id,username:'gardener'+id,bugBook:{owned:true,rev:1,items,counts,receipts:[]}};
    profiles[profile.username]=profile;
    return profile;
  }
  const viewer=add(2,27,500);
  add(3,120,181);
  add(4,120,999).bugBook.visitors=false;
  add(5,120,998).disabled=true;
  const leader=add(6,120,320);
  add(7,0,910);
  add(9,118,4600);
  add(8,118,130);
  add(10,119,3600);
  const world=createBugs({state:{profiles},save(){}});
  const peer=profile=>({profile,zone:'museum',x:0,y:0,z:6,updated:now,grounded:true});
  const read=profile=>world.view(peer(profile),now);
  assert.deepEqual(read(viewer).doors.map(r=>r.owner),[6,3,10,8,9,7]);
  assert.deepEqual(read(viewer).doors.map(r=>r.rank),[1,2,3,4,4,0]);
  assert.equal(read(viewer).gardenRank,6);
  assert.equal(read(leader).gardenRank,1);
  assert.deepEqual(read(leader).doors.slice(0,4).map(r=>r.owner),[3,10,8,9]);
  assert.equal(read(viewer).doors[0].caught,320);
  assert.ok(!('caught' in read(viewer).doors[2]));
  const host=peer(leader);
  host.gallery=leader.id;
  world.handle(host,{action:'return',key:'takeBack',id:'bug1'},now);
  assert.deepEqual(read(viewer).doors.slice(0,3).map(r=>[r.owner,r.rank]),[[3,1],[6,2],[10,2]]);
  world.handle(host,{action:'place',key:'restore',id:'bug1'},now);
  assert.equal(read(viewer).doors[0].owner,6);
  world.handle(host,{action:'visitors',key:'private',open:false},now);
  assert.equal(read(viewer).doors[0].owner,3);
  assert.equal(read(leader).gardenRank,0);
  console.log('PASS visitor door rankings, full-room tiebreaks, shared ranks, privacy and immediate changes');
}
// The profile store can hold more gardens than the simultaneous connection
// limit. An offline owner on the last page must still be reachable.
{
  const profiles=Array.from({length:100},(_,i)=>({
    id:i+1,username:'gardener'+i,bugBook:{owned:true,items:[],counts:Array(30).fill(0),rev:1,receipts:[]}
  }));
  const museum=createBugs({state:{profiles},save(){}});
  const visitor={zone:'museum',grounded:true,x:0,y:0,z:6,updated:now,profile:profiles[0]};
  const list=museum.view(visitor,now).doors;
  assert.equal(list.length,99);
  assert.equal(list.at(-1).owner,100);
  museum.handle(visitor,{action:'enter',owner:list.at(-1).owner,key:'lastGarden'},now);
  assert.equal(museum.view(visitor,now).room,100);
  console.log('PASS all 99 other gardens, including the last offline owner');
}
const bugs=createBugs(store,true);
function camper(id) {
  const profile={id,username:'player'+id,woodsPaddles:7};
  store.state.profiles[profile.username]=profile;
  return {profile,zone:'woods',x:-23.95,y:0,z:13.6,yaw:0,grounded:true,updated:now};
}
const a=camper(1),b=camper(2);
let all=[a,b];
function tick(dt=180) {now+=dt;for(const p of all)p.updated=now;bugs.tick(all,now);}
const view=(p=a)=>bugs.view(p,now);
let serial=0;
const act=(p,action,fields={})=>bugs.handle(p,{action,key:'act'+(++serial),...fields},now);
function aim(p,o,back=false){
  for(const yaw of [0,Math.PI/2,Math.PI,-Math.PI/2]){
    Object.assign(p,{x:o.x+1.43*Math.sin(yaw),z:o.z+1.43*Math.cos(yaw),yaw:back?yaw+Math.PI:yaw,updated:now});
    if(clear(p,o))break;
  }
  assert.equal(crosses(p,o),!back);
}
tick();
assert.equal(view().wild.length,5);
act(a,'pickup');
assert.ok(view().owned&&!view(b).owned);
act(b,'pickup');
act(a,'stow');
assert.equal(view().out,false);
act(a,'sweep',{target:''});
assert.equal(view().reply.verdict,'cancel');
act(a,'draw');
tick(990);
let target=view().wild[0];
const beforeCatch=new Set(view().wild.map(o=>o.id));
aim(a,target);aim(b,target);
failure=true;
act(a,'sweep',{target:target.id});
tick(300);failure=false;
assert.equal(view().reply.verdict,'save');
assert.equal(view().wild[0].id,target.id);
assert.equal(view().wild[0].scares,0);
tick(900);
act(a,'sweep',{target:target.id});const key='act'+serial;
act(b,'sweep',{target:target.id});
tick(300);
assert.equal(view().reply.verdict,'caught');
assert.equal(view(b).reply.verdict,'late');
assert.equal(b.profile.bugBook.items.length,0);
assert.equal(view().wild.length,5);
assert.ok(view().wild.every(o=>o.id!==target.id&&o.site!==target.site));
assert.ok(farFrom(view().wild.find(o=>!beforeCatch.has(o.id)),target));
tick(1800);
act(a,'sneak',{on:true});
const pre=writes;
bugs.handle(a,{action:'sweep',target:target.id,key},now);
assert.equal(view().reply.verdict,'caught');
assert.equal(pre,writes);
target=view().wild[0];
const beforeEscape=new Set(view().wild.map(o=>o.id));
let lastEscape;
for(let i=0;i<3;i++){
  const o=view().wild.find(q=>q.id===target.id);
  assert.equal(o.scares,i);
  lastEscape=o;
  aim(a,o,true);aim(b,o,true);
  if(i===2){
    const latecomer=camper(3);
    aim(latecomer,o);
    all.push(latecomer);
    tick(180);
    assert.equal(view(latecomer).wild.find(q=>q.id===o.id).scares,2);
    assert.equal(view(latecomer).owned,false);
    all.pop();
    // The first miss spends the final leaf in the same contact window as
    // a second player's well-aimed sweep. Only one departure may win.
    aim(b,o);
    act(a,'sweep',{target:''});act(b,'sweep',{target:o.id});
  }else{
    act(a,'sweep',{target:''});act(b,'sweep',{target:''});
  }
  tick(300);
  if(i===2){
    assert.equal(view(b).reply.verdict,'late');
    assert.equal(b.profile.bugBook.items.length,0);
    assert.equal(view().wild.filter(q=>!beforeEscape.has(q.id)).length,1);
  }
  tick(900);tick(5300);
  if(i<2){
    const q=view(b).wild.find(k=>k.id===o.id);
    assert.equal(q.scares,i+1);assert.equal(q.seed,o.seed);
    tick(1800);
    assert.equal(view().wild.find(k=>k.id===o.id).scares,i+1);
  }
}
assert.ok(view().wild.every(o=>o.id!==target.id));
assert.ok(farFrom(view().wild.find(o=>!beforeEscape.has(o.id)),lastEscape));
assert.equal(a.profile.bugBook.items.length,1);
// Complete the same stack from a saved collection. Waiting on random
// migrations here could consume the last escape record under test.
assert.equal(a.profile.bugBook.items[0].kind,0);
for(let i=0;i<4;i++){
  assert.ok(view().wild.filter(o=>!beforeEscape.has(o.id)).every(o=>farFrom(o,lastEscape)));
  const old=a.profile.bugBook;
  old.items.push({...old.items[0],id:'saved'+i,seed:1221+i});
  old.counts[0]++;old.rev++;
}
for(const p of all){
  act(p,'enter',{owner:1});
  assert.equal(view(p).reply.verdict,'cancel');
  const pose={zone:'museum',x:0,z:9};
  bugs.approach(p,pose,now);Object.assign(p,pose);
  assert.equal(view(p).wild.length,0);
  act(p,'sweep',{target:''});
  assert.equal(view(p).reply.verdict,'cancel');
  act(p,'enter',{owner:1});
  assert.equal(view(p).reply.verdict,'cancel');
  p.z=6.1;
  act(p,'enter',{owner:1});
  assert.equal(view(p).room,1);
}
assert.ok(bugs.sameRoom(a,b));
const items=a.profile.bugBook.items.filter(o=>o.kind===0);
assert.equal(items.length,5);
for(const o of items)act(a,'place',{id:o.id});
assert.equal(view().reply.verdict,'limit');
assert.equal(view(b).residents.length,4);
assert.equal(view(b).visits[0].id,items[3].id);
assert.equal(view(b).visits[0].op,'place');
// A visitor must receive a full list until this room and revision are
// acknowledged. Other clients and active gestures remain independent.
const rosterRev=view(b).gardenRev;
act(b,'roster',{owner:2,rev:rosterRev});
assert.equal(view(b).residents.length,4);
act(b,'roster',{owner:1,rev:rosterRev-1});
assert.equal(view(b).residents.length,4);
act(b,'roster',{owner:1,rev:rosterRev});
assert.equal(view(b).residents,undefined);
assert.equal(view(b).visits[0].op,'place');
assert.equal(view().residents.length,4);
act(b,'state');
assert.equal(view(b).residents.length,4);
act(b,'roster',{owner:1,rev:rosterRev});
assert.equal(view(b).residents,undefined);
act(b,'hand',{id:items[3].id});
assert.equal(view(b).reply.verdict,'busy');
tick(5500);
const beforeHand=structuredClone(a.profile.bugBook);
act(b,'cheer');
assert.equal(view(b).reply.verdict,'cancel');
act(b,'hand',{id:items[4].id});
assert.equal(view(b).reply.verdict,'cancel');
act(b,'hand',{id:items[2].id});
const visit=view().visits[0];
assert.equal(visit.actor,2);
assert.deepEqual(visit,view(b).visits[0]);
act(a,'hand',{id:visit.id});
assert.equal(view().reply.verdict,'busy');
act(a,'bye',{visit:visit.key});
assert.equal(view().reply.verdict,'cancel');
act(a,'hand',{id:items[0].id});
assert.equal(view(b).visits.length,2);
act(b,'bye',{visit:visit.key});
tick(2300);
assert.equal(view(b).visits.length,1);
assert.equal(view(b).visits[0].actor,1);
tick(6300);
assert.deepEqual(view().visits,[]);
assert.deepEqual(a.profile.bugBook,beforeHand);
act(b,'hand',{id:visit.id});
act(b,'portrait',{id:items[3].id});
assert.equal(view(b).reply.verdict,'cancel');
act(a,'portrait',{id:items[3].id});
assert.equal(view().reply.verdict,'portrait');
assert.notEqual(view(b).gardenRev,rosterRev);
assert.equal(view(b).residents.length,4);
act(b,'roster',{owner:1,rev:view(b).gardenRev});
assert.equal(view(b).residents,undefined);
act(b,'exit');
assert.deepEqual(view().visits,[]);
assert.deepEqual(view(b).doors[0].portrait,{kind:0,seed:items[3].seed});
act(b,'enter',{owner:1});
assert.equal(view(b).residents.length,4);
console.log('PASS per-visit garden acknowledgements, resync and revised residents');
// A visitor can ring the room's bell. Repeated requests do not restart it.
act(b,'bell');
assert.equal(view(b).reply.verdict,'cancel');
Object.assign(b,{x:172,z:7});
act(b,'bell');
assert.equal(view().showMs,14400);
assert.equal(view(b).showMs,view().showMs);
act(b,'hand',{id:visit.id});
assert.equal(view(b).reply.verdict,'cancel');
act(b,'cheer');
assert.equal(view().visits[0].op,'cheer');
assert.deepEqual(view().visits,view(b).visits);
act(b,'cheer');
assert.equal(view(b).reply.verdict,'busy');
tick(780);
act(b,'bell');
assert.equal(view().showMs,13620);
tick(14000);
assert.equal(view().showMs,0);
assert.equal(view(b).residents.length,4);
act(b,'return',{id:items[0].id});
assert.equal(view(b).reply.verdict,'cancel');
act(b,'hand',{id:items[0].id});
failure=true;act(a,'place',{id:items[4].id,swap:items[0].id});failure=false;
assert.ok(view(b).residents.some(o=>o.id===items[0].id));
assert.equal(view(b).visits[0].op,'hand');
act(a,'place',{id:items[4].id,swap:items[0].id});
assert.ok(!view(b).residents.some(o=>o.id===items[0].id));
assert.equal(view(b).visits.length,1);
assert.equal(view(b).visits[0].id,items[4].id);
console.log('PASS shared palm visits, ownership, departure, applause and atomic swaps');
act(a,'release',{id:items[0].id,confirm:items[0].id});
assert.equal(a.profile.bugBook.counts[0],5);
assert.equal(a.profile.bugBook.items.filter(o=>o.kind===0).length,4);
act(a,'exit');
assert.ok(!bugs.sameRoom(a,b));
assert.equal(a.profile.woodsPaddles,7);
console.log('Bugs: routes, personal pickup, stow, failed save, race, retry, escapes, fifth, visitor, swap and release passed');

// Replay the same 90 ms world snapshots at the game's actual net speeds.
// Follow the clear line from the preview stand to the starter without aiming
// at a hard-coded heading. The net must be out to trigger a dodge.
assert.ok(crosses({x:0,z:0,yaw:0},{x:0,z:-1.81}));
assert.ok(!crosses({x:0,z:0,yaw:0},{x:0,z:-1.87}));
function approachTrial(mode){
  const woods=createBugs(null,'trail');
  const player=camper(30),friend=camper(31);
  let time=8000;
  const out=mode!=='packed';
  player.profile.bugBook={owned:true,out,items:[],counts:[0,0,0],rev:1,receipts:[]};
  const step=()=>{
    woods.tick([player,friend],time);
    return woods.view(player,time).wild[0];
  };
  const start=step();
  const yaw=Math.atan2(player.x-start.x,player.z-start.z);
  let d=Math.hypot(player.x-start.x,player.z-start.z),noticed=false;
  player.updated=time;
  assert.ok(clear(player,start));
  while(d>1.6){
    const sneak=mode!=='rush';
    d-=.09*(sneak?1.155:4.62);
    const pose={zone:'woods',moving:true,grounded:true,x:start.x+d*Math.sin(yaw),y:0,z:start.z+d*Math.cos(yaw),yaw};
    time+=90;
    woods.approach(player,pose,time);
    Object.assign(player,pose,{updated:time});
    const bug=step();
    if(mode==='brake'&&bug.alert&&!noticed){
      player.moving=false;
      time+=540;
      assert.equal(step().alert,false);
      assert.equal(step().scares,0);
    }
    noticed ||= bug.alert;
    if(bug.scares){
      assert.ok(['rush','tiptoe'].includes(mode));
      assert.ok(noticed&&!crosses(player,bug),'rush triggers the dodge before a sweep is in reach');
      assert.equal(woods.view(friend,time).wild[0].scares,1);
      if(mode==='rush'){
        // Follow immediately at a run, planting the net on the first reachable
        // sample. A new avoidance move must begin during the wind-up.
        player.moving=false;
        time+=540;
        let prey=step();
        for(let i=0;i<20;i++){
          const angle=Math.atan2(player.x-prey.x,player.z-prey.z);
          const gap=Math.hypot(player.x-prey.x,player.z-prey.z)-.4158;
          const run={...pose,x:prey.x+gap*Math.sin(angle),z:prey.z+gap*Math.cos(angle),yaw:angle};
          time+=90;
          woods.approach(player,run,time);
          Object.assign(player,run,{updated:time});
          prey=step();
          if(prey.scares===2)return;
          if(crosses(player,prey)){
            woods.handle(player,{action:'sweep',target:prey.id,key:'lunging'},time);
            time+=300;
            assert.equal(step().scares,2);
            assert.equal(woods.view(player,time).reply.verdict,'miss');
            return;
          }
        }
        assert.fail('Continuous pursuit should trigger the next dodge');
      }
      return;
    }
  }
  assert.ok(['brake','packed'].includes(mode));
  assert.equal(noticed,mode==='brake');
  if(!out)return;
  player.moving=false;
  woods.handle(player,{action:'sweep',key:'creep',target:start.id},time);
  time+=300;
  step();
  assert.equal(woods.view(player,time).reply.verdict,'caught');
}
for(const mode of ['rush','tiptoe','brake','packed'])approachTrial(mode);
console.log('PASS rush, immediate pursuit and direct tiptoe dodged, freeze and sneak caught, packed net ignored');

// Observe a full feeding trip without approaching or changing the roster.
{
  const trip=createBugs(null,true),watcher=camper(44),friend=camper(45);
  function snapshot(ms) {
    trip.tick([watcher,friend],ms);
    const rows=trip.view(watcher,ms).wild;
    assert.deepEqual(trip.view(friend,ms).wild,rows);
    return rows[0];
  }
  const start=snapshot(1000);
  snapshot(8100);
  const halfway=snapshot(9800);
  const end=snapshot(11600);
  assert.equal(end.id,start.id);
  assert.equal(end.scares,0);
  assert.ok(Math.hypot(halfway.x-start.x,halfway.z-start.z)>.6);
  assert.ok(sites[end.site].slice(1).some(([x,z])=>Math.hypot(end.x-x,end.z-z)<.01));
  console.log('PASS two observers see one complete feeding route without a scare');
}

// Repeated physical snapshots. Freezing before the deadline costs no leaf.
// Use the near end of the view cone so the randomized heading never matters.
const forest=createBugs(null,true);
const guest=camper(7);
guest.profile.bugBook={owned:true,out:true,items:[],counts:[0,0,0],rev:1,receipts:[]};
let t=4000;
forest.tick([guest],t);
const startState=forest.view(guest,t);
const initial=startState.wild[0];
assert.equal(startState.counts.length,30);
const walk=d=>{
  const pose={zone:'woods',grounded:true,moving:true,x:initial.x,y:0,z:initial.z+d};
  t+=180;
  forest.approach(guest,pose,t);
  Object.assign(guest,pose,{updated:t});
  forest.tick([guest],t);
  return forest.view(guest,t).wild[0];
};
walk(1.38);walk(.81);
assert.equal(walk(.4).alert,true);
guest.moving=false;
forest.tick([guest],t+=540);
assert.equal(forest.view(guest,t).wild[0].alert,false);
forest.tick([guest],t+=1800);
assert.equal(forest.view(guest,t).wild[0].scares,0);
const team=Array.from({length:6},(_,i)=>camper(11+i));
forest.tick(team,t+=180);
assert.equal(forest.view(team[0],t).wild.length,6);
const visited=new Set(),distribution=new Set();
for(let i=0;i<320;i++){
  t+=140000;
  // Walk the forest instead of protecting the same intro bug forever.
  [guest.x,guest.z]=sites[(i*7)%sites.length][i%3];
  forest.tick(i<30?team:[guest],t);
  const rows=forest.view(guest,t).wild;
  assert.ok(rows.length>=4&&rows.length<=6);
  for(const row of rows){
    if(row.id===initial.id)continue;
    assert.equal(species[row.kind].habitat,banks[row.site]);
    visited.add(row.site);distribution.add(row.kind);
  }
  assert.equal(new Set(rows.map(o=>o.id)).size,rows.length);
  assert.equal(new Set(rows.map(o=>o.site)).size,rows.length);
}
assert.ok(distribution.size>=20&&visited.size>72);
console.log('Explored',visited.size,'sites with',distribution.size,'habitat-matched species');
console.log('PASS stopping during warning, six players, undisturbed migration and unique perches');

// Use an actual disposable household and two WebSockets to verify stored
// specimen identity, private inventory and room isolation after restart.
import {once} from 'node:events';
import {mkdtemp,mkdir,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const {WebSocket}=(await selectRuntime()).webSockets();
const tmp=await mkdtemp(join(tmpdir(),'willowbrook-bug-test-'));
const config={port:0,webRoot:join(tmp,'site'),accountsDir:join(tmp,'accounts')};
const accounts=['twig','reed'].map(username=>({username,password:'test fixture only'}));
let server;
async function login(account){
  const origin='http://127.0.0.1:'+server.address.port;
  const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
  let latest,personal,who;
  ws.on('message',bytes=>{
    const msg=JSON.parse(bytes);
    if(msg.type==='welcome')who=msg.id;
    if(msg.type==='world')latest=msg;
    if(msg.bugs?.items)personal=msg.bugs.items;
  });
  await once(ws,'open');
  const send=o=>ws.send(JSON.stringify(o));
  async function until(fn){
    for(let i=0;i<200;i++){
      if(latest&&fn(latest))return latest;
      await wait(18);
    }
    throw Error('Missing world update: '+account.username+' '+latest?.bugs?.reply?.verdict);
  }
  send({type:'login',...account});
  await until(o=>o.zone==='private');
  function walk(x,z,zone='woods'){send({type:'move',zone,x,y:0,z,yaw:0,moving:false,grounded:true});}
  walk(-24.34,14.38);
  await until(o=>o.bugs?.wild.length);
  async function request(action,params={}){
    const key='browser_'+(++serial);
    send({type:'bugs',action,key,...params});
    return (await until(o=>o.bugs?.reply?.key===key)).bugs;
  }
  return {who,walk,request,until,items:()=>personal};
}
try{
  await mkdir(config.webRoot);
  await writeFile(join(config.webRoot,'index.html'),'Bug test');
  server=await startLocalServer({...config,seedAccounts:accounts});
  const first=await login(accounts[0]),friend=await login(accounts[1]);
  const taking=await first.request('pickup');
  assert.ok(taking.out);
  await wait(810);
  const subject=taking.wild[0];
  first.walk(subject.x,subject.z+1.4);
  await wait(80);
  const saved=await first.request('sweep',{target:taking.wild[0].id});
  assert.equal(saved.reply.verdict,'caught');
  const caught=saved.reply.item;
  assert.equal(first.items()[0].id,caught.id);
  assert.equal(friend.items().length,0);
  assert.equal((await first.request('stow')).out,false);
  await server.close();
  server=await startLocalServer(config);
  const back=await login(accounts[0]),other=await login(accounts[1]);
  assert.deepEqual(back.items()[0],caught);
  const state=await back.until(o=>o.bugs.owned);
  assert.equal(state.bugs.out,false);
  back.walk(0,-11.2,'museum');
  await back.until(o=>o.zone==='museum'&&o.bugs.self===back.who);
  assert.equal((await back.request('enter',{owner:back.who})).room,back.who);
  await other.until(o=>!o.players.length);
  await wait(95);
  assert.equal((await back.request('place',{id:caught.id})).residents.length,1);
  other.walk(-8.6,-11.2,'museum');
  await other.until(o=>o.zone==='museum'&&o.bugs.doors.some(d=>d.owner===back.who&&d.total===1));
  const visiting=await other.request('enter',{owner:back.who});
  assert.equal(visiting.residents[0].seed,caught.seed);
  other.walk(172,7.35,'museum');
  await wait(155);
  assert.equal((await other.request('bell')).reply.verdict,'bell');
  await back.until(o=>o.bugs?.showMs>11000);
  console.log('PASS visitor bell reaches room owner');
  assert.equal((await other.request('return',{id:caught.id})).reply.verdict,'cancel');
  assert.equal(other.items().length,0);
  assert.equal((await other.request('visitors',{open:false})).reply.verdict,'cancel');
  back.walk(172,7,'museum');
  assert.equal((await back.request('visitors',{open:false})).visitors,false);
  await other.until(o=>!o.bugs.room&&!o.players.length&&!o.bugs.doors.length);
  other.walk(0,6,'museum');
  assert.equal((await other.request('enter',{owner:back.who})).reply.verdict,'cancel');
  assert.equal((await back.request('visitors',{open:true})).visitors,true);
  await other.until(o=>o.bugs.doors.length===1);
  assert.equal((await other.request('enter',{owner:back.who})).room,back.who);
  await back.until(o=>o.players.length===1);
  assert.equal((await other.request('exit')).room,0);
  other.walk(61.7,-7.2,'town');
  await other.until(o=>o.zone==='town'&&!o.bugs);
  other.walk(-24,14);
  await other.until(o=>o.zone==='woods'&&o.bugs.wild.length&&!o.bugs.room);
  console.log('PASS guest book, private garden, reopen, Town and Woods');
  console.log('PASS two WebSockets, restart, saved stow, exact specimen, room visibility and private case');
}finally{
  await server?.close();
  await rm(tmp,{recursive:true,force:true});
}
