import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdir,mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';
import {createWheel,hasCompletedPaddleHunt} from './woods.mjs';

const {WebSocket} = (await selectRuntime()).webSockets();
const route = JSON.parse(await readFile(new URL('./woods_route.json', import.meta.url),'utf8'));

// Failed writes must leave the last paddle on the player's back, ready to retry.
function testSaveFailure() {
  let fail = true;
  const wheel = createWheel({save(){if (fail) throw Error('Synthetic storage error');}});
  const p = {profile:{id:2,woodsPaddles:7},zone:'woods',grounded:true,updated:1000};
  const move = ([x,y,z]) => Object.assign(p,{x,y,z});
  move(route.pieces[3]);
  wheel.interact(p,3,3000);
  assert.equal(wheel.hasPaddle(p),false);
  wheel.interact(p,3,1100);
  move(route.mill);
  wheel.interact(p,4,1200);
  assert.equal(wheel.view(p).saveFailed,true);
  assert.deepEqual(wheel.view(p).slots,[-1,-1,-1,2]);
  assert.equal(hasCompletedPaddleHunt(p.profile),false);
  fail = false;
  wheel.interact(p,4,1300);
  assert.equal(hasCompletedPaddleHunt(p.profile),true);
  assert.equal(wheel.hasPaddle(p),false);
  assert.equal(wheel.view(p).saveFailed,undefined);
  assert.equal(hasCompletedPaddleHunt({woodsPaddles:'15'}),false);
}

async function connect(server, account) {
  const origin = 'http://127.0.0.1:'+server.address.port;
  const ws = new WebSocket(origin.replace('http','ws')+'/play', {origin});
  let world, id;
  ws.on('message', bytes => {
    const msg = JSON.parse(bytes);
    if (msg.type === 'world') world = msg;
    if (msg.type === 'welcome') id = msg.id;
  });
  await once(ws,'open');
  const send = msg => ws.send(JSON.stringify(msg));
  const at = ([x,y,z], zone='woods') => send({type:'move',zone,x,y,z,yaw:0,grounded:true,moving:false});
  const use = index => send({type:'woods',index});
  async function until(predicate) {
    for (let i=0;i<150;i++) {
      if (world && predicate(world)) return world;
      await wait(20);
    }
    throw Error('Missing wheel snapshot for '+account.username+': '+JSON.stringify(world?.wheel));
  }
  const slots = expected => until(m => m.wheel && m.wheel.slots.every((v,i)=>v===expected[i]));
  send({type:'login',...account});
  await until(m => m.zone === 'private');
  at(route.pieces[0]);
  await until(m => m.wheel?.self === id && id>0);
  return {id,at,use,until,slots,ws};
}

testSaveFailure();
// The two layouts share progress bits but each marker has its own reach check.
for (const riverValley of [false,true]) {
  const wheel = createWheel();
  const p = {profile:{id:8},zone:'woods',riverValley,grounded:true,updated:700};
  const move = ([x,y,z]) => Object.assign(p,{x,y,z});
  const [right,wrong] = riverValley ? [route.valley,route] : [route,route.valley];
  for (const i of [1,2,3,0]) {
    if (i !== 0) {
      move(wrong.pieces[i]);
      wheel.interact(p,i,720);
      assert.equal(wheel.hasPaddle(p),false);
    }
    move(right.pieces[i]);
    wheel.interact(p,i,730);
    assert.equal(wheel.hasPaddle(p),true);
    move(route.mill);
    wheel.interact(p,4,740);
  }
  assert.equal(p.profile.woodsPaddles,15);
}
const tmp = await mkdtemp(join(tmpdir(),'willowbrook-woods-'));
const webRoot = join(tmp,'web'), accountsDir = join(tmp,'accounts');
const accounts = ['robin','finch'].map(username=>({username,password:'disposable woods fixture'}));
const options = {port:0, webRoot, accountsDir};
let server;
try {
  await mkdir(webRoot);
  await writeFile(join(webRoot,'index.html'),'<title>Woods fixture</title>');
  server = await startLocalServer({...options,seedAccounts:accounts});
  const a = await connect(server,accounts[0]);
  const b = await connect(server,accounts[1]);
  await a.until(m => m.players.some(p => p.id === b.id));
  a.use(1); // out of range
  a.use(4); // empty-handed
  a.use(0);
  b.use(0); // exactly the same paddle
  await a.slots([a.id,0,0,0]);
  await b.slots([b.id,0,0,0]);
  const view = await b.until(m => m.players.some(p => p.id === a.id && p.woodsPaddle));
  assert.equal(view.players[0].wheel,undefined);
  assert.equal(view.players[0].woodsComplete,undefined);
  a.at(route.pieces[1]);
  a.use(1); // hands full
  b.at([0,0,0],'town');
  await b.until(m => m.zone === 'town' && !m.wheel);
  await a.until(m => !m.players.length);
  await a.slots([a.id,0,0,0]);
  b.at(route.pieces[0]);
  await b.slots([0,0,0,0]); // carried, never fitted
  b.use(0);
  await b.slots([b.id,0,0,0]);
  await wait(45);
  for (const player of [a,b]) { player.at(route.mill); player.use(4); }
  for (const player of [a,b]) await player.slots([-1,0,0,0]);

  const expected = [-1,0,0,0];
  for (const i of [3,2,1]) {
    await wait(45); // stay outside the movement packet throttle
    a.at(route.pieces[i]);
    a.use(i);
    expected[i] = a.id;
    const carrying = await a.slots(expected);
    assert.equal(carrying.woodsComplete,undefined);
    await wait(45);
    a.at(route.mill);
    a.use(4);
    expected[i] = -1;
    const fitted = await a.slots(expected);
    assert.equal(fitted.woodsComplete===true,i===1);
  }
  a.at([0,0,0],'town');
  assert.equal((await a.until(m => m.zone==='town')).woodsComplete,true);
  const alone = await b.until(m => !m.players.length);
  assert.deepEqual(alone.wheel.slots,[-1,0,0,0]);
  assert.equal(alone.woodsComplete,undefined);
  b.at(route.pieces[2]);
  b.use(2);
  await b.slots([-1,0,b.id,0]);
  await server.close();
  server = await startLocalServer(options);
  const back = await connect(server,accounts[0]);
  const other = await connect(server,accounts[1]);
  assert.equal((await back.slots([-1,-1,-1,-1])).woodsComplete,true);
  assert.equal((await other.slots([-1,0,0,0])).woodsComplete,undefined);
  other.use(0); // repeated pickup of a fitted paddle
  await wait(160);
  other.at(route.pieces[2]);
  other.use(2);
  await other.slots([-1,0,other.id,0]);
  console.log('PASS personal waterwheels, shared pickup locations, save retries, independent unlocks and server restart');
} finally {
  await server?.close();
  await rm(tmp,{recursive:true,force:true});
}
