// Sixteen real game sockets. Isolated accounts, no browser or remote service.
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtemp,readFile,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';
import {clear,crosses} from './bugs.mjs';

const {WebSocket}=(await selectRuntime()).webSockets();
const dir=await mkdtemp(join(tmpdir(),'willowbrook-garden-load-'));
const file=join(dir,'preview-accounts-v1.json');
const config={port:0,accountsDir:dir};
const users=Array.from({length:16},(_,i)=>({username:'gardener'+i,password:'garden load fixture only'}));
const team=[];
let app,serial=0;
const every=fn=>Promise.all(team.map(fn));
const key=()=>'check'+(++serial);

async function start(){
  const initial=await startLocalServer({...config,seedAccounts:users});
  await initial.close();
  const data=JSON.parse(await readFile(file,'utf8'));
  for(const {username} of users){
    const p=data.profiles[username];
    const items=Array.from({length:121},(_,i)=>({id:username+'_'+String(i).padStart(10,'0'),
      seed:p.id*5729+i*373,kind:i%30,site:i%90,version:1,home:i<120}));
    p.bugBook={owned:true,out:true,items,counts:[5,...Array(29).fill(4)],rev:3,visitors:true,receipts:[]};
  }
  await writeFile(file,JSON.stringify(data));
  app=await startLocalServer(config);
}

async function connect(i){
  const origin='http://127.0.0.1:'+app.address.port;
  const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
  const send=m=>ws.send(JSON.stringify(m));
  const p={ws,id:0,roster:[],book:[],times:[],bytes:0,full:0};
  ws.on('message',raw=>{
    const m=JSON.parse(raw);
    if(m.type==='welcome')p.id=m.id;
    if(m.type!=='world')return;
    const b=m.bugs;
    if(b?.items)p.book=b.items;
    if(!b?.room||b.room!==p.b?.room)p.roster=[];
    if(b?.room&&b.residents){
      p.roster=b.residents;
      p.full++;
      if(b.gardenRev!=null)send({type:'bugs',action:'roster',key:key(),owner:b.room,rev:b.gardenRev});
    }
    p.b=b;
    p.world=m;
    p.bytes+=raw.length;
    p.times.push(performance.now());
  });
  await once(ws,'open');
  p.until=async condition=>{
    for(let n=0;n<350;n++){
      if(p.world&&condition(p))return;
      await wait(16);
    }
    throw Error('Timeout for player '+i+' in '+p.world?.zone+' room '+p.b?.room+' '+p.b?.reply?.verdict);
  };
  send({type:'login',...users[i]});
  await p.until(q=>q.id&&q.world.zone==='private');
  p.move=(x,z,zone='museum',yaw=0)=>send({type:'move',x,y:0,z,yaw,zone,moving:false,grounded:true});
  p.act=async (action,fields={},id=key())=>{
    send({type:'bugs',action,key:id,...fields});
    await p.until(q=>q.b?.reply?.key===id);
    return p.b.reply.verdict;
  };
  p.enter=async owner=>{
    // Don't send two different poses inside the server's 30 ms move window.
    await wait(75);
    p.move(0,6);
    assert.equal(await p.act('enter',{owner}),'enter');
    await p.until(q=>q.b?.room===owner&&q.roster.length===120);
    p.move(172,7.18);
  };
  p.exit=async ()=>{
    p.move(172,7.18);
    assert.equal(await p.act('exit'),'exit');
    assert.equal(p.roster.length,0);
  };
  return p;
}

async function sample(label,count){
  await every(p=>p.until(q=>q.world.players.length===count-1));
  await wait(170);
  for(const p of team){p.bytes=0;p.times=[];p.full=0;}
  const start=performance.now();
  const poses=setInterval(()=>team.forEach((p,i)=>p.move(172+i*.17,7.18)),100);
  try{await wait(1500);}finally{clearInterval(poses);}
  const duration=performance.now()-start;
  const frames=team.flatMap(p=>p.times.slice(1).map((t,i)=>t-p.times[i])).sort((a,b)=>a-b);
  const kb=team.reduce((n,p)=>n+p.bytes,0)/team.length/duration;
  const full=team.reduce((n,p)=>n+p.full,0);
  console.log(label,team.length,'connections',kb.toFixed(1),'kB/s per player, p95 world gap',
    frames[Math.floor(frames.length*.95)].toFixed(1),'ms, full lists',full);
  for(const p of team){
    assert(p.times.length>5);
    assert.equal(p.roster.length,120);
    assert(Number.isInteger(p.b.gardenRev));
    assert.equal(p.full,0);
  }
}

try{
  await start();
  for(const n of [1,8,16]){
    while(team.length<n)team.push(await connect(team.length));
    await every(p=>p.b?.room?null:p.enter(team[0].id));
    await sample('shared',n);
  }
  const host=team[0],guest=team[1];
  const original=host.roster[0],extra=host.book[120];
  assert.deepEqual(guest.roster,host.roster);
  assert(!guest.book.some(i=>i.id===extra.id));
  await every(async(p,i)=>{
    p.move(172,7.18);
    assert.equal(await p.act('hand',{id:p.roster[i].id}),'hand');
  });
  await every(p=>p.until(q=>q.b.visits.length===16));
  host.move(172,7.18);
  const swapKey=key(),swap={id:extra.id,swap:original.id};
  assert.equal(await host.act('place',swap,swapKey),'place');
  await every(p=>p.until(q=>q.roster.some(i=>i.id===extra.id)&&!q.roster.some(i=>i.id===original.id)));
  assert.equal(await host.act('place',swap,swapKey),'place');
  assert.equal(host.b.rev,4);
  await every(p=>p.exit());
  await every((p,i)=>p.enter(team[i%4].id));
  await sample('four gardens',4);
  for(let i=0;i<team.length;i++){
    const p=team[i];
    assert(p.roster.every(o=>o.id.startsWith(users[i%4].username+'_')));
    assert(p.world.players.every(q=>team.findIndex(u=>u.id===q.id)%4===i%4));
  }
  for(let turn=0;turn<3;turn++){
    await every(p=>p.exit());
    await every((p,i)=>p.enter(team[(turn+i)%team.length].id));
    await every(p=>p.until(q=>q.world.players.length===0));
  }
  await every(p=>p.exit());
  await every(p=>p.enter(host.id));
  await every(p=>p.until(q=>q.world.players.length===15));
  host.move(172,7.18);
  assert.equal(await host.act('visitors',{open:false}),'visitors');
  await every(p=>p.until(q=>q===host?!q.world.players.length:!q.b.room&&!q.b.doors.some(d=>d.owner===host.id)));
  assert.equal(await host.act('visitors',{open:true}),'visitors');
  await host.exit();
  console.log('PASS visits, swap, retries, 16 separate gardens, privacy and repeat entry');

  await every(p=>p.move(-24,14,'woods'));
  await every(p=>p.until(q=>q.b?.wild.length===6));
  const target=host.b.wild[0];
  await wait(70);
  const aim=[0,Math.PI/2,Math.PI,-Math.PI/2].map(yaw=>({
    x:target.x+1.43*Math.sin(yaw),z:target.z+1.43*Math.cos(yaw),yaw
  })).find(v=>clear(v,target)&&crosses(v,target));
  assert(aim);
  // Same contact window. Hold the pose while the server arbitrates the race.
  for(const p of team)p.move(aim.x,aim.z,'woods',aim.yaw);
  await wait(145);
  const results=await every(p=>p.act('sweep',{target:target.id}));
  assert.equal(results.filter(v=>v==='caught').length,1);
  assert.equal(results.filter(v=>v==='late').length,15);
  assert.equal(team.flatMap(p=>p.book).filter(i=>i.id===target.id).length,1);
  assert(team.every(p=>p.b.wild.length===6&&!p.b.wild.some(o=>o.id===target.id)));
  await app.close();
  app=await startLocalServer(config);
  const again=await connect(0);
  await again.enter(again.id);
  assert.equal(again.roster.filter(i=>i.id===extra.id&&i.seed===extra.seed).length,1);
  assert.equal(again.book.find(i=>i.id===original.id).home,false);
  assert.equal(await again.act('place',swap,swapKey),'place');
  assert.equal(again.b.rev,host.b.rev);
  console.log('PASS 16 simultaneous sweeps, one owner, restart and exact swap replay');
}finally{
  await app?.close();
  await rm(dir,{recursive:true,force:true});
}
