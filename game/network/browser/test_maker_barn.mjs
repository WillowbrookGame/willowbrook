import assert from 'node:assert/strict';
import {createMakerBarn} from './maker_barn.mjs';
import {startLocalServer} from './server.mjs';
import {once} from 'node:events';
import {setTimeout as delay} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';

const bench = createMakerBarn();
const pose = {zone:'town',x:-7.85,y:.09,z:-1,yaw:1.57,grounded:true};
const player = {...pose,updated:5000,profile:{id:1,username:'maple'}};
const place = {type:'makerBarn',action:'place',revision:0,slot:17,piece:1};
for (const extra of [{zone:'private'}, {x:0}, {y:2}, {grounded:false}, {vehicleSeat:{}}, {updated:1000}, {skate:{mode:'riding'}}]) {
  assert.ok(bench.handle({...player,...extra},place,5001));
}
for (const extra of [{revision:2},{slot:0},{slot:34},{slot:1.5},{piece:9},{piece:-1},{piece:'1'},{action:'bad'}]) {
  assert.ok(bench.handle(player,{...place,...extra},5001));
}
assert.equal(bench.view(player,5002).revision,0);
assert.equal(bench.view({...player,zone:'beach'},5002),null);
assert.equal(bench.view({...player,x:50},5002),null);

const author = createMakerBarn();
assert.equal(author.handle(player,place,5003),'');
const observer = {...player,profile:{id:2,username:'clover'}};
assert.equal(author.view(observer,5004,[{id:1,alias:'maple'}]).builder,'maple');
assert.equal(author.view(observer,5004,[]).builder,'','no name for hidden or departed builders');

const runtime = await selectRuntime();
const {WebSocket} = runtime.webSockets();
const server = await startLocalServer({port:0});
const sockets = [];
async function join(alias, expected = 0) {
  const ws = new WebSocket('ws://127.0.0.1:'+server.address.port+'/play');
  sockets.push(ws);
  let state = null, errors = 0;
  ws.on('message', data => {
    const msg = JSON.parse(data);
    if (msg.makerBarn) state = msg.makerBarn;
    if (msg.type === 'makerBarnError') errors++;
  });
  await once(ws,'open');
  const send = m => ws.send(JSON.stringify(m));
  send({type:'join',alias,code:server.invite});
  send({type:'move',...pose});
  async function read(revision) {
    for (let n=0;n<150;n++) {
      if (state?.revision === revision) return state;
      await delay(20);
    }
    throw Error('No snapshot at revision '+revision+' for '+alias);
  }
  await read(expected);
  return {ws,send,read,errors:()=>errors};
}
try {
  const [a,b] = await Promise.all([join('Maple'),join('Clover')]);
  a.send(place);
  b.send({...place,piece:3});
  const [first,second] = await Promise.all([a.read(1),b.read(1)]);
  assert.deepEqual(first,second);
  for (let n=0;n<100 && !a.errors() && !b.errors();n++) await delay(20);
  assert.equal(a.errors()+b.errors(),1);
  const other = first.builder === 'Maple' ? b : a;
  other.send({...place,revision:1,piece:2});
  assert.equal((await a.read(2)).cells[17],2);
  a.send({...place,revision:2,action:'go'});
  const [one,two] = await Promise.all([a.read(3),b.read(3)]);
  assert.ok(one.age >= 0 && two.age >= 0 && Math.abs(one.age-two.age)<200);
  assert.deepEqual(one.cells,two.cells);
  const late = await join('Birch',3);
  const during = await late.read(3);
  assert.ok(during.age >= one.age);
  assert.deepEqual(during.cells,one.cells);
  a.ws.close();
  b.send({...place,revision:3,action:'reset'});
  const reset = await b.read(4);
  assert.equal(reset.age,-1);
  assert.deepEqual(reset.cells,one.cells);
  assert.deepEqual((await late.read(4)).cells,reset.cells);
  b.send({...place,revision:4,action:'clear'});
  assert.ok((await b.read(5)).cells.every(piece=>piece===0));
  b.send({...place,revision:5,action:'starter'});
  assert.deepEqual((await b.read(6)).cells,bench.view(player,5002).cells);
  console.log('PASS Maker Barn rejects bad edits, resolves concurrent turns, shares launches and resets, and survives departure.');
} finally {
  for (const ws of sockets) ws.terminate();
  await server.close();
}
