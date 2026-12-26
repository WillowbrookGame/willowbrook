import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtemp} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createRequire} from 'node:module';
import {startLocalServer} from './server.mjs';
import {createRally} from './snowbell.mjs';

// Drive the actual lobby clock without waiting twelve minutes for a timeout.
function checkCupClock() {
  let packet;
  const host={zone:'snowbell'}, guest={zone:'snowbell'};
  const room=createRally({present:()=>true,describe:()=>({alias:'Racer', character:'male-a'}),
    send:(_,p)=>{packet=p;}});
  room.handle(host,{action:'join',cmd:1024+4+2});
  room.handle(guest,{action:'join',cmd:1024+32*81});
  assert.equal(packet.people[1].kit,0);
  room.handle(host,{action:'start'});
  room.leave(host);
  for(let i=0;i<=14400;i++) room.tick(i*50);
  assert.equal(packet.frame,14400);
  assert.deepEqual(packet.inputs,[-1,10]);
  room.handle(guest,{action:'join',cmd:1024+24+4});
  assert.equal(packet.action,'lobby');
  assert.equal(packet.cup,false);
  assert.equal(packet.level,1);
  assert.equal(packet.slot,0);
}
checkCupClock();

const {WebSocket}=createRequire(import.meta.url)('./standalone-runtime/vendor/ws');
const accountsDir=await mkdtemp(join(tmpdir(),'snowbell-disposable-'));
const seedAccounts=['ski_test','bell_test','later_test'].map(username=>({username,password:'Disposable snowbell test password'}));
const server=await startLocalServer({port:0,accountsDir,seedAccounts});
const origin='http://127.0.0.1:'+server.address.port;
async function pilot(index) {
  const sock=new WebSocket(origin.replace('http','ws')+'/play',{origin});
  const queue=[];
  sock.on('message',raw=>queue.push(JSON.parse(raw)));
  await once(sock,'open');
  const send=m=>sock.send(JSON.stringify(m));
  const read=async predicate=>{
    const until=Date.now()+4000;
    while(Date.now()<until) {
      const i=queue.findIndex(predicate);
      if(i>=0) return queue.splice(i,1)[0];
      await new Promise(done=>setTimeout(done,12));
    }
    throw Error('Missing '+predicate+' for seat '+index);
  };
  send({type:'login',...seedAccounts[index]});
  const welcome=await read(m=>m.type==='welcome');
  const command=(action,cmd=10)=>send({type:'rally',action,cmd,slot:0,alias:'ignored',character:'ignored'});
  const enter=()=>send({type:'move',zone:'snowbell',x:17,y:0,z:-3,yaw:0,moving:false,grounded:true});
  return {read,sock,command,enter,welcome,queue};
}
try {
  const [a,b,c]=await Promise.all([0,1,2].map(pilot));
  c.command('join');
  a.enter(); b.enter();
  await a.read(m=>m.type==='world'&&m.zone==='snowbell'&&m.players.length===1);
  a.command('join',3);
  await a.read(m=>m.action==='lobby'&&m.people.length===1);
  b.command('join',1);
  const lobby=await b.read(m=>m.action==='lobby'&&m.people.length===2);
  assert.equal(lobby.slot,1);
  assert.equal(lobby.track,3);
  assert.equal(lobby.people[1].alias,seedAccounts[1].username);
  assert.equal(lobby.people[1].character,b.welcome.character);
  b.command('start');
  await new Promise(done=>setTimeout(done,120));
  assert.ok(!a.queue.some(p=>p.action==='start'));
  a.command('start');
  const start=await a.read(m=>m.action==='start');
  const second=await b.read(m=>m.action==='start');
  assert.equal(start.seed,second.seed);
  assert.equal(start.track,3);
  assert.equal(second.track,3);
  assert.deepEqual(start.people,second.people);
  assert.equal(start.slot,0);
  assert.equal(second.slot,1);
  c.enter(); c.command('join');
  await c.read(m=>m.action==='busy');
  a.command('drive',20|64); b.command('drive',256);
  const snap=await a.read(m=>m.action==='step'&&m.inputs[0]===84);
  assert.deepEqual(snap,await b.read(m=>m.action==='step'&&m.frame===snap.frame));
  b.command('drive',99999999);
  const follow=await a.read(m=>m.action==='step'&&m.frame>snap.frame+2);
  assert.deepEqual(follow.inputs,[20,256]);
  b.sock.close();
  await a.read(m=>m.action==='step'&&m.inputs[1]===-1);
  a.command('leave');
  await new Promise(done=>setTimeout(done,120));
  c.command('join',55);
  assert.equal((await c.read(m=>m.action==='lobby'&&m.people.length===1)).track,0);
  c.command('leave');
  c.command('join',1024 + 32*80 + 16 + 4 + 2);
  const cup=await c.read(m=>m.action==='lobby' && m.cup);
  assert.equal(cup.track,2);
  assert.equal(cup.level,2);
  assert.equal(cup.people[0].kit,80);
  a.command('join',1024);
  await a.read(m=>m.action==='lobby' && m.cup && m.people.length===2);
  c.command('start');
  const family=await a.read(m=>m.action==='start' && m.cup);
  assert.equal(family.level,2);
  assert.equal(family.people[1].kit,0);
  console.log('PASS Snowbell account lobby, shared race frames, seat handoff and rematch');
} finally {
  await server.close();
}
