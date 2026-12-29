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
const {paths,...chart}=JSON.parse(readFileSync(join(stage,'routes.json'),'utf8'));
assert.ok(paths.outbound.length && paths.return.length);
assert.deepEqual(JSON.parse(readFileSync(join(stage,'connected_routes.json'),'utf8')),chart);
console.log('PASS client chart matches full host geometry without replay paths');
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
  const move=(zone,x,z)=>request({type:'move',zone,x,y:zone==='reef' ? -.75 : .6,z,yaw:0,moving:false,grounded:true},v=>v.type==='world'&&v.zone===zone);
  async function close(){
    const ended=once(s,'close');s.close();await ended;sessions.delete(s);await sleep(60);
  }
  const quest=(operation,revision)=>request({type:'progress',action:'neighborQuest',route:'librarian',
    operation,revision,requestId:'book_step_'+revision},v=>v.type==='progress'&&v.action==='neighborQuest');
  const wear=look=>request({type:'islandTravel',op:'wear',look},v=>v.type==='progress'&&v.action==='diveStyle');
  return {welcome,travel,move,close,quest,wear,send:m=>s.send(JSON.stringify(m))};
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
  let b=await connect(1);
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
    assert(!deck.aboard && deck.riders.find(r=>r.id===deck.player).foot.z===7.5);
    const fresh=(await a.travel('board',{},v=>v.helm)).state;
    await a.travel('tow',{boat:fresh.craft},v=>v.port==='reef'&&!v.aboard);
    await a.travel('home',{},v=>v.port==='home');
    await a.close();
    await server.close();
    assert.equal(store().islandPort,'pier');
    console.log('PASS restart on Reef Platform, fresh charter, tow to deck and rescue to pier');
    server=await launch();
    a=await connect(0);
    const intro=()=>a.travel('introduction',{},(_,status)=>status==='introduction');
    assert(!(await intro()).ok);
    await a.move('dive_shop',3,2);
    assert(!(await intro()).ok);
    await a.move('dive_shop',-2.35,-.6);
    assert((await intro()).ok && (await intro()).ok);
    await a.close();
    await server.close();
    const pair=JSON.parse(readFileSync(accountFile));
    assert(pair.profiles.test_pilot.diveIntroduction);
    pair.profiles.test_pilot.islandPort=pair.profiles.test_rider.islandPort='reef';
    pair.profiles.test_rider.diveStyle={dives:5,look:'10001'};
    writeFileSync(accountFile,JSON.stringify(pair));
    console.log('PASS one introduction by the Dive Master, denied elsewhere, saved across restart');
    server=await launch();
    a=await connect(0);
    b=await connect(1);
    const me=v=>v.riders.find(r=>r.id===v.player);
    const resume=c=>c.travel('resume',{},v=>v.port==='reef');
    assert((await resume(a)).state.deck.introduced);
    assert(!(await resume(b)).state.deck.introduced);
    assert(!(await a.wear('00000')).ok);
    async function walk(c,x,z){
      const {foot}=me((await c.travel('idle')).state);
      const n=Math.ceil(Math.hypot(x-foot.x,z-foot.z)/2);
      for(let i=1;i<=n;i++){
        await sleep(240);
        const u=foot.x+(x-foot.x)*i/n,t=foot.z+(z-foot.z)*i/n;
        await c.travel('walk',{x:u,z:t,yaw:0},v=>Math.hypot(me(v).foot.x-u,me(v).foot.z-t)<.001);
      }
    }
    await Promise.all([a,b].map(async c=>{await walk(c,0,19);await walk(c,3.35,22);}));
    assert(!(await b.wear('00000')).ok);
    assert(!(await a.wear('10000')).ok);
    assert((await a.wear('00000')).ok);
    assert(!(await a.wear('22222')).ok);
    assert.deepEqual(store().diveStyle,{dives:0,look:'00000'});
    assert(store().platformGear);
    await a.close();
    await b.close();
    await server.close();
    server=await launch();
    a=await connect(0);
    b=await connect(1);
    await resume(b);
    assert.equal(me((await resume(a)).state).suit,'00000');
    assert.deepEqual(a.welcome.progress.diveStyle,{dives:0,look:'00000'});
    assert.deepEqual(b.welcome.progress.diveStyle,{dives:5,look:'10001'});
    console.log('PASS first outfit with no dives, remote and locked choices denied, veteran needs intro, gear and dive count on restart and reconnect');
    await Promise.all([a,b].map(c=>walk(c,0,19)));
    await Promise.all([a,b].map(c=>walk(c,-3,21)));
    await a.travel('sit',{seat:0},v=>me(v).rest?.kind==='sit');
    const shared=(await b.travel('sit',{seat:0})).state;
    assert(!me(shared).rest && shared.riders.some(r=>r.rest?.seat===0 && r.suit==='00000'));
    await b.travel('sit',{seat:1},v=>me(v).rest?.seat===1);
    await a.travel('stand',{},v=>!me(v).rest);
    await walk(a,0,27);
    await a.travel('swim',{},v=>me(v).rest?.kind==='swim');
    await sleep(260);
    await a.travel('paddle',{x:0,z:31,yaw:0},v=>me(v).rest?.z===31);
    const held=me((await a.travel('paddle',{x:0,z:29.5,yaw:0})).state);
    assert.equal(held.rest.z,31);
    await a.travel('stand',{},v=>!me(v).rest);
    await walk(a,0,7.5);
    const helm=(await a.travel('board',{},v=>v.helm)).state;
    assert(!me(helm).suit && !store().platformGear);
    assert.equal(me((await b.travel('idle')).state).rest.seat,1);
    await b.travel('stand',{},v=>!me(v).rest);
    await walk(b,0,27);
    await b.travel('swim',{},v=>me(v).rest?.kind==='swim'&&!me(v).suit);
    assert(!(await b.wear('00000')).ok);
    await b.travel('home',{},v=>v.port==='home');
    await a.travel('tow',{boat:helm.craft},v=>v.port==='reef'&&!v.aboard);
    await a.travel('home',{},v=>v.port==='home');
    await a.close();
    await b.close();
    await server.close();
    assert.deepEqual(store().diveStyle,{dives:0,look:'00000'});
    assert.deepEqual(JSON.parse(readFileSync(accountFile)).profiles.test_rider.diveStyle,{dives:5,look:'10001'});
    // Use fresh connections, not a second account session for the same diver.
    const saved=JSON.parse(readFileSync(accountFile));
    for(const user of seedAccounts){
      const p=saved.profiles[user.username];
      p.islandPort='reef';
      p.diveIntroduction=true;
      p.platformGear=true;
    }
    writeFileSync(accountFile,JSON.stringify(saved));
    server=await launch();
    a=await connect(0);
    b=await connect(1);
    const ack=(c,op,status)=>c.travel(op,{},(_,event)=>event===status);
    await Promise.all([resume(a),resume(b)]);
    await ack(a,'descend','blocked');
    await Promise.all([a,b].map(c=>walk(c,0,27)));
    await Promise.all([a,b].map(c=>ack(c,'descend','wet')));
    await Promise.all([a,b].map(c=>c.move('reef',-7,22)));
    // Walk a synthetic 64 m track within the existing speed rules.
    for(let i=1;i<=32;i++)await a.move('reef',-7+2*Math.min(i,32-i),22);
    await Promise.all([a,b].map(c=>ack(c,'surface','dry')));
    await ack(a,'surface','dry'); // A lost acknowledgement must not log twice.
    assert.equal(store().diveStyle.dives,1);
    assert.equal(JSON.parse(readFileSync(accountFile)).profiles.test_rider.diveStyle.dives,5);
    const returned=(await a.travel('idle',{},v=>v.riders.length===2)).state;
    assert.notEqual(returned.riders[0].foot.x,returned.riders[1].foot.x);
    // Switch the same player from the window to a deck rider and back.
    await walk(b,.9,21);
    await ack(a,'descend','wet');
    await a.move('reef',-7,22);
    const onlyObserver=v=>v.riders.length===1 && v.riders[0].id===v.player;
    assert(!(await b.travel('idle',{},onlyObserver)).state.swimmer);
    const watch=enabled=>b.travel('watchSwimmer',{enabled},v=>onlyObserver(v) && !!v.swimmer===enabled);
    const below=(await watch(true)).state.swimmer;
    assert.equal(below.id,returned.player);
    assert.equal(below.depth,.75);
    assert(!('character' in below) && !('diveLook' in below));
    const kit=(await b.travel('watchSwimmer',{enabled:true,animated:true},
      v=>onlyObserver(v) && v.swimmer?.character)).state.swimmer;
    assert.equal(kit.character,returned.riders.find(r=>r.id===below.id).character);
    assert.equal(kit.diveLook,store().diveStyle.look);
    console.log('PASS surface appearance agrees with the deck character and server dive log');
    await watch(false);
    await a.move('reef',-7,22);
    await watch(true);
    await ack(a,'surface','dry');
    const back=(await b.travel('idle',{},v=>v.riders.length===2)).state;
    assert(!back.swimmer && back.riders.some(r=>r.id===below.id));
    await b.travel('watchSwimmer',{enabled:false});
    console.log('PASS observation window opt-in, off, re-enable and atomic climb to deck');

    await ack(a,'descend','wet');
    await a.move('reef',12,5);
    await ack(a,'surface','tooFar');
    await ack(a,'recoverDiver','tooFar');
    await a.move('reef',12,5);
    a.send({type:'islandTravel',op:'guide'});
    await sleep(3230);
    await a.move('reef',12,5);
    await ack(a,'recoverDiver','dry');
    await ack(a,'descend','wet');
    await a.move('reef',12,5);
    assert(!(await b.travel('idle')).state.riders.some(r=>r.id===returned.player));
    await a.close();
    a=await connect(0);
    assert.equal((await resume(a)).state.port,'reef');
    assert.equal(store().diveStyle.dives,1);
    await a.close();
    await b.close();
    await server.close();
    console.log('PASS paired divers, independent credit, repeated receipt, ladder proximity and disconnect recovery');
    console.log('PASS shared seating, bounded swim with and without gear, no dive credit, independent departure and rescue, veteran look preserved');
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
