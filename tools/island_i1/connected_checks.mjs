// Run against a disposable stage. No browser, device, or real profiles.
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtempSync,readFileSync,writeFileSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as sleep} from 'node:timers/promises';
import {startLocalServer} from '../../game/network/browser/server.mjs';
import {selectRuntime} from '../../game/network/browser/runtime_source.mjs';
import {islandTravel} from './connected_host.mjs';

const stage=resolve(process.argv[2]);
const accountsDir=mkdtempSync(join(tmpdir(),'island-checks-'));
const seedAccounts=['pilot','rider'].map(username=>({username:'test_'+username,password:crypto.randomUUID()}));
const {WebSocket}=(await selectRuntime()).webSockets();
const launch=(enabled=true)=>startLocalServer({port:0,accountsDir,seedAccounts,
  islandTravel:enabled?islandTravel(stage):null});
let server=await launch();
const sessions=new Set();
const store=()=>JSON.parse(readFileSync(join(accountsDir,'preview-accounts-v1.json'),'utf8')).profiles.test_pilot;

async function connect(i){
  const addr='127.0.0.1:'+server.address.port;
  const s=new WebSocket('ws://'+addr+'/play',{origin:'http://'+addr});
  sessions.add(s);
  await once(s,'open');
  const received=[];
  s.on('message',data=>received.push(JSON.parse(data)));
  async function request(message,match){
    const from=received.length;
    s.send(JSON.stringify(message));
    for(let n=0;n<140;n++){
      await sleep(20);
      const found=received.slice(from).find(match);
      if(found)return found;
    }
    throw Error('Timed out on '+(message.op??message.zone??message.type));
  }
  const welcome=await request({type:'login',...seedAccounts[i]},v=>v.type==='welcome');
  const travel=async(op,payload={},match=()=>true)=>request({type:'islandTravel',op,...payload},
    v=>v.type==='islandTravel' && match(v.state,v.status));
  const move=(zone,x,z)=>request({type:'move',zone,x,y:.6,z,yaw:0,moving:false,grounded:true},v=>v.type==='world'&&v.zone===zone);
  async function close(){
    const ended=once(s,'close');s.close();await ended;sessions.delete(s);await sleep(60);
  }
  const quest=(operation,revision)=>request({type:'progress',action:'neighborQuest',route:'librarian',
    operation,revision,requestId:'book_step_'+revision},v=>v.type==='progress'&&v.action==='neighborQuest');
  return {welcome,travel,move,close,quest};
}
try{
  let a=await connect(0);
  await a.move('library',0,0);
  const rev=a.welcome.progress.neighborQuests.revision;
  assert((await a.quest('start',rev)).ok);
  assert((await a.quest('step',rev+1)).ok);
  const snapshot=store();
  assert.equal(snapshot.quest.step,1);
  assert.equal(a.welcome.islandTravel,true);
  assert.equal((await a.travel('open')).status,'denied');
  await a.move('airfield',4,30);
  const initial=(await a.travel('open')).state;
  assert.equal(initial.air.license,false);
  assert.equal(initial.pets.owned.length,0);
  await a.travel('strip',{port:'home'});
  await a.travel('fly',{license:true,airMail:3});
  await a.travel('transfer');
  const state=(await a.travel('garage',{value:{gas:true}})).state;
  assert(!state.air.pilot && state.field);
  assert.deepEqual(store().activitySaves,snapshot.activitySaves);
  await a.travel('guideRide',{},v=>v.air.guided && v.air.pilot);
  console.log('PASS check departure location, server license, empty pet, no transfer or garage override, guided flight');
  await a.close();
  a=await connect(0);
  const b=await connect(1);
  await a.move('beach',37.5,-8.5);
  await b.move('beach',37.5,-8.5);
  await a.travel('open');
  await b.travel('open');
  const boat=(await a.travel('board',{},v=>v.helm)).state.craft;
  await a.travel('invite',{boat},v=>v.open);
  await b.travel('ride',{boat},v=>v.aboard && !v.helm);
  await a.close();
  a=await connect(0);
  assert(a.welcome.islandResume);
  await a.travel('resume',{},v=>v.craft===boat && v.helm && v.passenger);
  await a.close();
  await b.travel('take',{boat},v=>v.helm);
  await b.close();
  console.log('PASS shared charter, same seat on reconnect, passenger takes helm after captain leaves');
  await server.close();
  // Simulate the last atomic checkpoint preceding a host restart.
  const accountFile=join(accountsDir,'preview-accounts-v1.json');
  const before=JSON.parse(readFileSync(accountFile));
  before.profiles.test_pilot.islandPort='snow';
  writeFileSync(accountFile,JSON.stringify(before));
  server=await launch();
  a=await connect(0);
  assert(a.welcome.islandResume);
  await a.travel('resume',{},v=>v.ashore && !v.craft && !v.air.pilot);
  await a.travel('home',{},v=>v.port==='home');
  assert.equal((await a.travel('exit',{},(_,status)=>status==='exit')).terminal,'beach');
  assert.deepEqual(store().quest,snapshot.quest);
  assert.equal(store().stars,snapshot.stars);
  await a.move('cafe',0,0);
  assert((await a.quest('step',rev+2)).ok);
  await a.move('library',0,0);
  const paid=await a.quest('step',rev+3);
  assert(paid.ok && paid.earned>0);
  await a.close();
  a=await connect(0);
  assert((await a.quest('step',rev+3)).replay);
  assert.equal(store().stars,snapshot.stars+paid.earned);
  const completed=store();
  console.log('PASS Library quest preserved through travel and restart, single payout on replay',paid.earned);
  await a.close();
  assert.equal(store().islandPort,'pier');
  await server.close();
  console.log('PASS restart at Snowbell dock without vehicle, rescue to pier, server checkpoint');
  if(JSON.parse(readFileSync(join(stage,'voyage_ports.json'))).islands.some(d=>d.shape==='platform')){
    const copy=JSON.parse(readFileSync(accountFile));
    copy.profiles.test_pilot.islandPort='reef';
    writeFileSync(accountFile,JSON.stringify(copy));
    server=await launch();
    a=await connect(0);
    assert(a.welcome.islandResume);
    const deck=(await a.travel('resume',{},v=>v.port==='reef')).state;
    assert(!deck.aboard && deck.riders.find(r=>r.id===deck.player).foot.z===6.5);
    const fresh=(await a.travel('board',{},v=>v.helm)).state;
    await a.travel('tow',{boat:fresh.craft},v=>v.port==='reef'&&!v.aboard);
    await a.travel('home',{},v=>v.port==='home');
    await a.close();
    await server.close();
    assert.equal(store().islandPort,'pier');
    console.log('PASS restart on Reef Platform, fresh charter, tow to deck and rescue to pier');
  }
  server=await launch(false);
  a=await connect(0);
  assert.equal(a.welcome.islandTravel,undefined);
  await a.move('airfield',4,30);
  await a.move('beach',37.5,-8.5);
  for(const k of ['airMail','previewPets','activitySaves','quest','stars'])assert.deepEqual(store()[k],completed[k]);
  console.log('PASS original server login, Airfield and beach zones with feature off, unchanged progress');
}finally{
  for(const s of sessions)s.close();
  await server.close();
}
