import assert from 'node:assert/strict';
import {mkdtempSync,rmSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {River,createRapids} from './rapids.mjs';

// Identical inputs in test_rapids.gd. Include a disconnect mid-route,
// coordinated paddling, airborne turns, all three forks and power-ups.
function replay(mode,count,cave){
  const r=new River(mode,643497,count,cave);
  let checksum=0;
  for(let t=0;t<8000&&!r.done;t++){
    const cmd=(t%32<9?1:t%32<22?2:0)|(t%13===0?4:0)|(t%17===0?8:0)|(t%27<6?16:0)|(t%43===0?32:0);
    r.step([cmd,t>915?-1:cmd&60,t%23===0?4:0,0].slice(0,count));
    for(const b of r.boats)checksum=(checksum*31+b.s+7*b.x+11*b.air+13*b.mask+17*b.hits+19*b.jet+23*b.gift+29*b.spins)%2147483647;
  }
  assert.ok(r.done);
  return [r.tick,checksum,...r.contributions];
}
const observations=[replay(0,4,true),replay(1,1,false),replay(2,2,true),replay(0,1,false)];
assert.deepEqual(observations,[[2173,1442729993,173,68,95,0],[1516,1903140835,120,0,0,0],[2077,-2018911030,165,70,0,0],[2172,657936821,173,0,0,0]]);

// At low speed the throw cooldown expires before the raft reaches a float.
// Retapping must not credit a second rescue, boost or contribution.
{
  const r=new River(0,321,2,false),b=r.boats[0];
  r.tick=15;
  Object.assign(b,{next:2,s:3650,v:72});
  r.step([8,0]);
  for(let i=0;i<9;i++)r.step([0,0]);
  r.step([0,8]);
  assert.equal(b.next,2);
  assert.equal(b.saved,1);
  assert.equal(b.jet,7);
  assert.deepEqual(r.contributions,[1,0,0,0]);
  // The other seat can still initiate a spin while the first keeps paddling.
  r.step([4,0]);
  b.air=b.flight=19;
  r.step([4,4]);
  assert.equal(b.spin,18);
}
{
  const r=new River(2,111,2,false);
  r.tick=100;
  r.boats[0].finish=99;
  for(let t=0;t<30;t++)r.step([t%9===0?4:0,0]);
  assert.equal(r.contributions[0],0,'No extra credit after the finish line');
}
const dir=mkdtempSync(join(tmpdir(),'willowbrook-wildwater-'));
try{
  const file=join(dir,'test.json');
  const store=makeStore(file);
  const player=i=>{
    const username='paddler_'+i;
    store.createApprovedAccount(username,'disposable river fixture');
    const profile=store.state.profiles[username];
    profile.woodsPaddles=i===1?0:15;
    return {ws:{},zone:'rapids',profile};
  };
  const [a,b,c,d,e]=Array.from({length:5},(_,i)=>player(i));
  const sim=createRapids({store,present:p=>p.active!==false,describe:p=>({alias:p.profile.username,character:'male-a'}),
    send:(ws,p)=>{ws.last=p;}});
  const send=(p,action,cmd=0)=>sim.handle(p,{action,cmd,stars:999999,mask:4095,earned:10,frame:99999});
  a.zone='town';send(a,'solo');assert.equal(a.ws.last,undefined);
  Object.assign(a,{zone:'woods',x:50,z:11.9});
  send(a,'solo');assert.equal(a.ws.last,undefined,'Standalone Woods cannot board');
  Object.assign(a,{riverValley:true,z:15});
  send(a,'card');assert.equal(a.ws.last.action,'card');
  for(const key of ['join','solo','mission']){
    send(a,key);assert.equal(a.ws.last.action,'card','The sign is too far from the raft');
  }
  a.z=11.9;
  send(a,'mission',162);assert.equal(a.ws.last.mission,2);
  send(a,'leave');
  send(a,'join');assert.equal(a.ws.last.action,'lobby');
  send(b,'join');assert.equal(a.ws.last.people.length,2);
  send(a,'leave');send(b,'leave');
  a.ws={};
  a.zone='rapids';send(a,'solo',243);assert.equal(a.ws.last,undefined);
  send(a,'card');assert.equal(a.ws.last.mask,0);
  send(a,'care',0);assert.equal(a.ws.last.ok,false,'Only rescued animals can be fed');
  send(a,'care',48);assert.equal(a.ws.last.crests,0,'No client crest awards');
  send(a,'mission',12*81);assert.equal(a.ws.last.action,'card');
  for(let id=0;id<12;id++){
    send(a,'mission',id*81);
    const packet=a.ws.last;
    assert.equal(packet.action,'start');
    assert.equal(packet.mode,0);
    assert.equal(packet.shared,false);
    assert.equal(packet.mission,id);
    assert.equal((packet.seed%12+id%3*5)%12,id);
    // Follow the actual hints in Willow Bend, including the optional
    // rescue at the waterfall. Leave before finishing to forfeit the crest.
    const run=new River(0,packet.seed,1,packet.cave),boat=run.boats[0];
    const marker=2+4*(id%3);
    while(boat.next<=marker&&run.tick<800){
      let cmd=run.cpu(boat);
      if(marker===6&&boat.next===4)cmd=(cmd&~3)|1;
      if(marker===6&&boat.next===6&&Math.abs(boat.x)<260&&15000-boat.s<790)cmd|=8;
      send(a,'drive',cmd);
      sim.tick();
      run.step(a.ws.last.inputs);
    }
    assert.ok(boat.firstReach&(1<<id),'Rescue mission '+id+' is playable');
    send(a,'leave');
  }
  send(a,'card');assert.equal(a.ws.last.crests,0);assert.equal(a.ws.last.mask,0);
  send(a,'join',240);
  assert.equal(a.ws.last.people[0].kit,0,'Outfit requires rescued friends');
  send(b,'join',2);send(c,'join');send(d,'join');send(e,'join');
  assert.equal(e.ws.last.action,'busy');
  send(b,'start');assert.equal(a.ws.last.action,'lobby');
  send(a,'leave');assert.equal(b.ws.last.slot,0);
  send(b,'start');assert.equal(b.ws.last.cave,false);
  send(b,'pause',1);send(b,'drive',4);send(b,'drive',0);
  c.active=false;sim.tick();assert.deepEqual(d.ws.last.inputs,[4,-1,0]);
  send(b,'leave');send(d,'leave');
  const before=a.profile.stars;
  send(a,'solo');send(a,'result');send(a,'pause',1);sim.tick();
  assert.equal(a.ws.last.action,'start');send(a,'leave');
  assert.equal(a.profile.stars,before);
  function trip(shared=false,mission=-1){
    if(mission>=0)send(a,'mission',mission*81);
    else send(a,shared?'join':'solo');
    if(shared){send(b,'join');send(a,'start');}
    const packet=a.ws.last;
    assert.equal(packet.action,'start');
    const r=new River(0,packet.seed,shared?2:1,packet.cave);
    for(let t=0;!r.done&&t<5000;t++){
      const boat=r.boats[0];
      const cmd=r.cpu(boat);
      send(a,'drive',cmd);
      sim.tick();
      r.step(shared?[cmd,0]:[cmd]);
      if(!r.done)assert.equal(a.ws.last.frame,t+1);
    }
    assert.ok(r.done&&r.boats[0].saved>=3);
    assert.equal(a.ws.last.action,'result');
    return a.ws.last;
  }
  const first=trip(true);
  assert.equal(b.ws.last.earned,0);
  assert.equal(b.ws.last.mask,0);
  assert.equal(first.earned,5);
  assert.equal(first.stars,before+5);
  assert.ok(first.mask>0);
  const reload=makeStore(file).state.profiles[a.profile.username];
  assert.equal(reload.wildwater.mask,first.mask);
  assert.equal(reload.stars,first.stars);
  a.profile.wildwater.mask=0;
  const again=trip();
  assert.equal(again.earned,0);

  // All 12 species can be collected only once, even after a repeat run.
  a.profile.wildwater.mask=4095;
  assert.equal(trip().earned,5);
  assert.equal(trip().earned,0);
  a.profile.wildwater.day--;
  store.accountFile=file;
  const save=store.save;
  store.save=()=>{throw new Error('synthetic write failure');};
  const original=JSON.stringify(a.profile.wildwater);
  const failed=trip();
  assert.equal(failed.ok,false);assert.equal(failed.earned,0);
  assert.equal(JSON.stringify(a.profile.wildwater),original);
  store.save=()=>{save();throw new Error('error after rename');};
  assert.equal(trip().earned,3);
  store.save=save;
  assert.equal(trip().earned,0);
  const total=a.profile.stars;
  // The first animal is always straight ahead in the tutorial reach.
  const request=trip(false,9);
  assert.equal(request.crests,1<<9);
  assert.equal(request.earned,0);
  for(const action of [0,1,2,3]){
    send(a,'care',action*12+9);
    assert.equal(a.ws.last.ok,true);
  }
  const garden=makeStore(file).state.profiles[a.profile.username].wildwater;
  assert.equal(garden.rider,10);
  for(const key of ['fed','brushed','played','crests'])assert.equal(garden[key],1<<9);
  send(a,'care',9);
  assert.equal(a.profile.stars,total);
  send(a,'solo',54*3);
  assert.equal(a.ws.last.people[0].friend,9);
  send(a,'care',4);
  assert.equal(a.profile.wildwater.fed,1<<9,'No care edits during a trip');
  send(a,'leave');
  store.save=()=>{throw new Error('no space')};
  send(a,'care',4);
  assert.equal(a.ws.last.ok,false);
  assert.equal(a.profile.wildwater.fed,1<<9,'Rollback care on a failed write');
  store.save=save;
  console.log('PASS Wildwater simulation, crews, daily and milestone Stars, write rollback, reload.');
}finally{rmSync(dir,{recursive:true,force:true});}
