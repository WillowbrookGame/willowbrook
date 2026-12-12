import assert from 'node:assert/strict';
import {once} from 'node:events';
import {readFileSync} from 'node:fs';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const {WebSocket} = (await selectRuntime()).webSockets();
const route = JSON.parse(readFileSync(new URL('./woods_route.json', import.meta.url)));
const server = await startLocalServer({port:0, origins:['http://localhost:8665'], log:()=>{}});
const origin = 'http://127.0.0.1:'+server.address.port;

async function connect(alias) {
  const ws = new WebSocket(origin.replace('http','ws')+'/play', {origin:'http://localhost:8665'});
  let world;
  ws.on('message', bytes => {
    const msg = JSON.parse(bytes);
    if (msg.type === 'world') world = msg;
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
    throw Error('Missing wheel snapshot for '+alias+': '+JSON.stringify(world?.wheel));
  }
  send({type:'join',alias,code:server.invite});
  await until(m => m.zone === 'private');
  at(route.pieces[0]);
  const id = (await until(m => m.wheel)).wheel.self;
  return {id,at,use,until,ws};
}

try {
  const a = await connect('Robin');
  const b = await connect('Finch');
  await a.until(m => m.players.some(p => p.id === b.id));
  a.use(1); // outside pickup range
  a.use(0);
  await a.until(m => m.wheel.slots[0] === a.id);
  b.use(0);
  a.at(route.pieces[1]);
  a.use(1); // hands full
  await wait(180);
  const shared = await b.until(m => m.wheel.slots[0] === a.id);
  assert.deepEqual(shared.wheel.slots,[a.id,0,0,0]);
  b.at(route.pieces[1]);
  b.use(1);
  await a.until(m => m.wheel.slots[1] === b.id);
  b.at([0,0,0],'town');
  await b.until(m => m.zone === 'town' && !m.wheel);
  await a.until(m => m.wheel.slots[1] === 0 && m.players.length === 0);
  b.at(route.pieces[1]);
  b.use(1);
  await a.until(m => m.wheel.slots[1] === b.id);
  for (const p of [a,b]) { p.at(route.mill); p.use(4); }
  await a.until(m => m.wheel.slots[0] === -1 && m.wheel.slots[1] === -1);
  a.at(route.pieces[2]);
  b.at(route.pieces[3]);
  a.use(2);
  b.use(3);
  await b.until(m => m.wheel.slots[2] === a.id && m.wheel.slots[3] === b.id);
  for (const p of [a,b]) { p.at(route.mill); p.use(4); }
  for (const p of [a,b]) await p.until(m => m.wheel.slots.every(v => v === -1));
  b.ws.close();
  await a.until(m => !m.players.length);
  a.at([0,0,0],'town');
  await a.until(m => m.zone === 'town');
  a.at(route.mill);
  await a.until(m => m.wheel?.slots.every(v => v === 0));
  console.log('PASS two-player wheel, reservations, exits, rejoin and reset');
} finally {
  await server.close();
}
