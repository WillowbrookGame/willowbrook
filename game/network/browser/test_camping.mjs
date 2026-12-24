import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdir,mkdtemp,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {createCamping,drawTrail,drawCalls} from './camping.mjs';
import sites from './camp_sites.json' with {type:'json'};
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';

let seed=4321;
const random=n=>Math.floor((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296*n);
const recent=[],seen=new Set();
for(let n=0;n<10000;n++){
  const ids=drawTrail(recent,random);
  assert.equal(new Set(ids.map(i=>sites.spots[i].area)).size,3);
  for(const i of ids){
    const p=sites.spots[i];
    assert.ok(p.hint&&!recent.flat().includes(i));
    for(const j of ids)if(j!==i)assert.ok(Math.hypot(p.x-sites.spots[j].x,p.z-sites.spots[j].z)>=9);
    seen.add(i);
  }
  recent.unshift(ids);recent.length=Math.min(recent.length,3);
}
assert.equal(seen.size,sites.spots.length);
console.log('PASS 10,000 unique-area, spaced routes with three-round exclusions');

const arrangements=new Set();
for(let i=0;i<1000;i++){
  const calls=drawCalls(random);
  for(const [j,call] of calls.entries()){
    assert.equal(call.length,3+j);
    assert.equal(call[0],j);
    assert.ok(call.every((n,k)=>[0,1,2].includes(n)&&n!==call[k-1]));
  }
  const pictures=calls.map(call=>call.at(-1));
  assert.equal(new Set(pictures).size,3);
  arrangements.add(pictures.join(''));
}
assert.equal(arrangements.size,6);
console.log('PASS 1,000 chorus draws, distinct neighbors, all three pictures and all six arrangements');

const camp=createCamping(random);
const child={profile:{id:8},zone:'private',updated:0};
let now=2000;
const move=(p,x,z)=>{
  const pose={zone:'woods',x,z,y:0,moving:false,grounded:true};
  camp.move(p,pose,now);
  Object.assign(p,pose,{updated:now});
};
move(child,-19,16);
camp.tick([child],now);
camp.handle(child,{action:'sit'},now);
for(let i=0;i<80;i++){now+=250;move(child,-19,16);camp.tick([child],now);}
assert.equal(camp.view(child,now).fox[3],'sleep');
const runner={profile:{id:7},zone:'private'};
const [x,z]=camp.view(child,now).fox;
move(runner,x+6,z);now+=250;move(runner,x+1,z);
camp.tick([child,runner],now);
assert.equal(camp.view(runner,now).fox[3],'alert');
assert.deepEqual(camp.view(child,now).fox,camp.view(runner,now).fox);
now+=2000;
camp.handle(child,{action:'start',round:0},now);
assert.equal(camp.view(child,now).round,0);
console.log('PASS shared fox, quiet approach, rest, startle and stale poses');

move(child,-19,18);
camp.handle(child,{action:'color',index:4},now);
assert.equal(child.camp.color,-1);
child.profile.woodsPaddles=15;
now+=100;
camp.handle(child,{action:'color',index:4},now);
assert.equal(child.camp.color,4);
now+=100;
camp.handle(child,{action:'song'},now);
assert.equal(camp.view(child,now).cue[1],'song');
now+=100;
camp.handle(child,{action:'start',round:0},now);
now+=130000;
camp.leave(child,now);
camp.tick([],now+110000);
now+=110000;
move(child,-19,18);
assert.equal(camp.view(child,now).open,true);
assert.equal(camp.view(child,now).round,1);
camp.leave(child,now);
now+=121000;
camp.tick([],now);
move(child,-19,18);
assert.equal(camp.view(child,now).current,0);
assert.equal(camp.view(child,now).round,0);
console.log('PASS Ranger gold, song range and grace after a long search');

// Every draw covers three families. Friends can play at different speeds.
{
  const wild=createCamping(random);
  const one={profile:{id:101},zone:'private'},two={profile:{id:102},zone:'private'};
  let t=1000;
  function at(p,spot={x:-19,z:16}){
    const pose={zone:'woods',x:spot.x,z:spot.z,y:0,grounded:true,moving:false};
    wild.move(p,pose,t);
    Object.assign(p,pose,{updated:t});
  }
  const view=p=>wild.view(p,t).seek;
  function act(p,action,round,index=-1){
    t+=110;
    at(p,p);
    wild.handle(p,{action:'seek_'+action,round,index},t);
    return view(p);
  }
  function find(p,i){
    const {round,paths,spots,mask}=view(p);
    const answer=i*3+paths[i].at(-1);
    at(p,sites.spots[spots[i]]);
    assert.equal(act(p,'find',round,answer).mask,mask);
    act(p,'look',round,i);
    assert.equal(act(p,'find',round,answer).mask,mask);
    t+=4000;
    assert.equal(act(p,'find',round,i*3+(answer+1)%3).mask,mask);
    assert.equal(act(p,'find',round-1,answer).mask,mask);
    assert.equal(act(p,'find',round,answer).mask,mask|(1<<i));
    assert.equal(act(p,'find',round,answer).mask,mask|(1<<i));
  }
  at(one);at(two);
  const first=act(one,'start',0);
  assert.equal(act(one,'start',first.round).round,first.round);
  assert.equal(act(two,'join',0).round,0);
  assert.deepEqual(act(two,'join',first.round),first);
  const far=first.spots.findIndex(i=>Math.hypot(sites.spots[i].x+19,sites.spots[i].z-16)>5);
  act(one,'look',first.round,far);
  assert.equal(one.camp.look,null);
  find(one,0);
  find(two,1);
  assert.equal(view(one).mask,1);
  assert.equal(view(two).mask,2);
  assert.equal(view(two).team,3);
  wild.leave(two,t);
  t+=5000;wild.tick([one],t);at(two);
  assert.equal(view(two).mask,2);
  act(two,'leave',first.round);
  assert.equal(view(two).round,0);
  assert.equal(act(two,'join',first.round).mask,2);
  find(one,1);find(one,2);
  assert.equal(view(two).mask,2);
  const last=new Set(),routes=new Set(),paths=new Set();
  for(let deal=0;deal<1000;deal++){
    const s=deal===0?first:act(one,'start',view(one).current);
    assert.equal(s.round,deal+1);
    if(deal===1){
      assert.equal(view(two).round,first.round);
      find(two,0);find(two,2);
      assert.equal(view(two).mask,7);
      assert.equal(act(two,'join',s.round).mask,0);
    }
    assert.equal(new Set(s.animals.map(n=>n>>2)).size,3);
    for(const id of s.animals){
      assert.ok(!last.has(id));last.add(id);
    }
    if(deal%4===3){
      assert.equal(last.size,12);
      assert.equal(view(one).album|s.animals.reduce((n,id)=>n|(1<<id),0),4095);
      last.clear();
    }
    for(const path of s.paths){
      assert.ok(path.length>=2&&path.length<=4&&path.every((n,i)=>n>=0&&n<3&&n!==path[i-1]));
      paths.add(path.join(''));
    }
    routes.add(s.animals.join(','));
    if(deal)for(let i=0;i<3;i++)find(one,i);
  }
  assert.equal(paths.size,42);
  assert.ok(routes.size>300);
  assert.equal(view(one).album,4095);
  wild.leave(one,t);wild.leave(two,t);
  wild.tick([],t+120001);t+=120002;at(two);
  assert.equal(view(two).current,0);
  assert.equal(view(two).album,0);
  console.log('PASS 1,000 Wildlight deals, 42 chases, all species, proximity, retries, reconnects and late finishes');
}

// Exercise a full default server without needing 16 browser processes.
const full=createCamping(random);
const campers=Array.from({length:16},(_,i)=>({profile:{id:i+1},zone:'private'}));
const settle=(p,t)=>{
  const pose={zone:'woods',x:-19,y:0,z:16,moving:false,grounded:true};
  full.move(p,pose,t);
  Object.assign(p,pose,{updated:t});
};
for(const p of campers)settle(p,1000);
full.tick(campers,1000);
for(const p of campers)full.handle(p,{action:'sleep'},1000);
const occupied=full.view(campers[0],1000).rows.map(row=>row[2]);
assert.equal(new Set(occupied).size,16);
for(const slot of occupied)assert.ok(slot>=0&&slot<sites.beds.length);
for(let i=0;i<campers.length;i++){
  const a=sites.beds[occupied[i]];
  for(let j=0;j<i;j++){
    const b=sites.beds[occupied[j]];
    assert.ok(Math.abs(a[0]-b[0])>=1.07||Math.abs(a[1]-b[1])>=2.44);
  }
}
for(let t=1090;t<21000;t+=90){
  for(const p of campers)settle(p,t);
  full.tick(campers,t);
}
const group=full.view(campers[0],21000);
assert.equal(group.fox[3],'sleep');
for(const p of campers)assert.deepEqual(full.view(p,21000),group);
console.log('PASS 16 simultaneous campers, independent beds, shared Maple, camp snapshot bytes:',Buffer.byteLength(JSON.stringify(group)));

const {WebSocket}=(await selectRuntime()).webSockets();
const dir=await mkdtemp(join(tmpdir(),'chorus-test-'));
const webRoot=join(dir,'web'),accountsDir=join(dir,'data');
const seedAccounts=['juniper','birch','willow'].map(username=>({username,password:'disposable-camp'}));
let server;
async function connect(auth){
  const origin='http://127.0.0.1:'+server.address.port;
  const socket=new WebSocket(origin.replace('http','ws')+'/play',auth.type==='join'?{}:{origin});
  let snapshot,hello;
  socket.on('message',bytes=>{
    const m=JSON.parse(bytes);
    if(m.type==='welcome')hello=m;
    if(m.type==='world')snapshot=m;
  });
  await once(socket,'open');
  const send=m=>socket.send(JSON.stringify(m));
  const until=async predicate=>{
    for(let i=0;i<160;i++){
      if(snapshot&&predicate(snapshot.camp,snapshot))return snapshot.camp;
      await wait(15);
    }
    throw Error('Missing camping update '+JSON.stringify(snapshot?.camp));
  };
  const at=async(x=-19,z=16)=>{
    await wait(45);
    send({type:'move',zone:'woods',x,y:0,z,yaw:0,moving:false,grounded:true});
    await wait(110);
  };
  send(auth);
  await until((c,m)=>m.zone==='private');
  await at();
  await until(c=>!!c);
  const act=(action,round=0,index=-1,notes)=>send({type:'camp',action,round,index,notes});
  return {at,act,hello,until,close:async()=>{socket.close();await once(socket,'close');}};
}
try{
  await mkdir(webRoot);
  await writeFile(join(webRoot,'index.html'),'<title>camp</title>');
  server=await startLocalServer({webRoot,accountsDir,seedAccounts,port:0});
  const a=await connect({type:'login',...seedAccounts[0]});
  const b=await connect({type:'login',...seedAccounts[1]});
  a.act('start');
  const first=await a.until(c=>c?.round===1);
  b.act('join');
  const bTrail=await b.until(c=>c?.round===1);
  assert.deepEqual(bTrail.spots,first.spots);
  assert.deepEqual(bTrail.calls,first.calls);
  assert.deepEqual(first.calls.map(c=>c.length),[3,4,5]);
  await wait(120);
  b.act('answer',1,0,first.calls[0]);
  await wait(130);
  b.act('start',1);
  await wait(125);
  assert.equal((await b.until(c=>c?.round===1)).mask,0);
  for(const i of [1,0,2]){
    const p=sites.spots[first.spots[i]];
    await a.at(p.x,p.z);
    if(i===1){
      for(const invalid of [undefined,[2,2,2,2],first.calls[i].slice(0,-1),[...first.calls[i],0]]){
        a.act('answer',1,i,invalid);
        await wait(120);
        assert.equal((await a.until(c=>c.round===1)).mask,0);
      }
    }
    a.act('answer',1,i,first.calls[i]);
    await a.until(c=>c.mask&(1<<i));
    if(i===1){
      const late=await connect({type:'login',...seedAccounts[2]});
      late.act('join');
      const joined=await late.until(c=>c.round===1);
      assert.deepEqual(joined.order,[1]);
      assert.deepEqual(joined.ownOrder,[]);
      assert.deepEqual(joined.calls,first.calls);
      await late.close();
    }
  }
  const encore=await b.until(c=>c.order.length===3);
  assert.equal(encore.mask,0);
  assert.deepEqual(encore.order,[1,0,2]);
  assert.deepEqual(encore.ownOrder,[]);
  assert.deepEqual((await a.until(c=>c.mask===7)).ownOrder,[1,0,2]);
  await a.at();
  a.act('start',1);
  const second=await a.until(c=>c.round===2);
  assert.ok(second.spots.every(i=>!first.spots.includes(i)));
  const target=sites.spots[first.spots[1]];
  await b.at(target.x,target.z);
  b.act('answer',1,1,first.calls[1]);
  await b.until(c=>c.mask===2&&c.round===1);
  await b.close();
  const back=await connect({type:'resume',session:b.hello.session});
  const restored=await back.until(c=>c.mask===2);
  assert.deepEqual(restored.spots,first.spots);
  assert.deepEqual(restored.calls,first.calls);
  assert.deepEqual(restored.order,[1,0,2]);
  assert.deepEqual(restored.ownOrder,[1]);
  // Retrying an acknowledged echo must not add a second verse. A child
  // finishing later can play an encore in a different order from the team.
  for(const i of [1,2,0]){
    const p=sites.spots[first.spots[i]];
    await back.at(p.x,p.z);
    back.act('answer',1,i,first.calls[i]);
    await back.until(c=>c.mask&(1<<i));
  }
  const personal=await back.until(c=>c.mask===7);
  assert.deepEqual(personal.order,[1,0,2]);
  assert.deepEqual(personal.ownOrder,[1,2,0]);
  // Refresh both poses after the longer encore, as the live clients do.
  await Promise.all([back.at(),a.at()]);
  back.act('join');
  assert.deepEqual((await back.until(c=>c.round===2)).ownOrder,[]);
  await wait(110);
  back.act('sit');a.act('sit');
  const seats=await back.until(c=>c.rows.filter(r=>r[1]==='sit').length===2);
  assert.notEqual(seats.rows[0][2],seats.rows[1][2]);
  await wait(120);
  a.act('roast');
  await back.until(c=>c.rows.some(r=>r[5]===1));
  await wait(120);
  a.act('share');
  await back.until(c=>c.cue?.[1]==='share'&&c.cue[2]===back.hello.id);
  await wait(120);
  a.act('sleep');back.act('sleep');
  const beds=await back.until(c=>c.rows.filter(row=>row[1]==='sleep').length===2);
  assert.deepEqual(beds.rows.map(row=>row[2]).sort(),[0,1]);
  await a.close();
  await back.until(c=>c.rows.length===1&&c.round===2);
  await back.close();
  await server.close();
  server=await startLocalServer({port:0});
  const guest={type:'join',alias:'Fern',code:server.invite};
  const g=await connect(guest);
  g.act('start');
  const trail=await g.until(c=>c.round>0);
  await g.close();
  const rejoined=await connect({...guest,campKey:g.hello.campKey});
  assert.deepEqual((await rejoined.until(c=>c.round===1)).spots,trail.spots);
  await rejoined.close();
  console.log('PASS live co-op, late join, encore, rematch, account and guest reconnect, shared rest and treats');
}finally{
  await server?.close();
  await rm(dir,{recursive:true,force:true});
}
