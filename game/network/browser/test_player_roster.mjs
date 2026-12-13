// Exercise the shipped server and account format using only disposable data.
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtemp,readFile,writeFile,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {createFamilyDesk} from './family_desk_preview.mjs';
import {openPreviewAccounts} from './preview_accounts.mjs';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const runtime=await selectRuntime();
const {WebSocket}=runtime.webSockets();
const {characters,makeStore}=await runtime.load('world-store.mjs');
const source=path=>readFile(new URL(path,import.meta.url),'utf8');
const roster=JSON.parse(await source('../../avatars/player_roster.json'));
const deskScript=await source('../../../browser-preview/family-desk.js');
assert.deepEqual(JSON.parse(deskScript.match(/const roster=(\{[^;]+\});/)[1]),roster);
const book=JSON.parse(await source('./fashion.json'));
assert.deepEqual(Object.keys(roster),book.names);
assert.deepEqual(Object.values(roster).map(ids=>ids[0]),book.characters);
assert.equal(book.names.length,24);
assert.equal(new Set(characters).size,38);
for(const [i,rig] of book.rigs.entries()){
  assert.equal(rig,i%6);
  assert.equal(book.palette[i][0],book.palette[rig][0]);
  assert.equal(new Set(book.hair[i]).size,5);
  for(const j of book.hair[i])assert.ok(book.cuts[j]);
  assert.equal(book.defaults[i].length,book.slots.length);
  for(const [slot,c] of [...book.defaults[i]].entries())assert.ok(book.items[slot][Number(c)]);
}
assert.deepEqual(Object.keys(roster).slice(0,6),['Finn','Kai','Leo','Mia','Zoe','June']);
assert.deepEqual(Object.values(roster).flat().sort(),[...characters].sort());
for(const [name,ids] of Object.entries(roster)){
  const girl=book.rigs[book.names.indexOf(name)]>=3;
  for(const id of ids)assert.equal(id.startsWith('female-'),girl,id);
  assert(ids[0].startsWith(girl?'female-':'male-'));
  const thumb=await readFile(new URL('../../../browser-preview/avatar-thumbs/'+ids[0]+'.webp',import.meta.url));
  assert.equal(thumb.toString('ascii',8,12),'WEBP');
}

const dir=await mkdtemp(join(tmpdir(),'willowbrook-family-desk-roster-'));
const marker=join(dir,'.willowbrook-family-desk-opt-in');
const file=join(dir,'preview-accounts-v1.json');
const read=async()=>JSON.parse(await readFile(file,'utf8'));
const password='Roster fixture only';
const clients=new Set();
let server;
async function connect(login){
  const origin='http://127.0.0.1:'+server.address.port;
  const ws=new WebSocket(origin.replace('http:', 'ws:')+'/play',{origin});
  clients.add(ws);
  ws.on('close',()=>clients.delete(ws));
  const inbox=[];
  ws.on('message',bytes=>inbox.push(JSON.parse(bytes)));
  const send=m=>ws.send(JSON.stringify(m));
  async function take(match){
    for(let i=0;i<400;i++){
      const index=inbox.findIndex(match);
      if(index>=0)return inbox.splice(index,1)[0];
      if(ws.readyState===WebSocket.CLOSED)break;
      await wait(10);
    }
    throw Error('Missing account or peer packet');
  }
  await once(ws,'open');
  send(login);
  const welcome=await take(m=>m.type==='welcome'||m.type==='denied');
  assert.equal(welcome.type,'welcome',welcome.error);
  send({type:'move',zone:'town',x:0,y:0,z:0,yaw:0,moving:false,grounded:true});
  return {ws,welcome,take};
}
const start=()=>startLocalServer({port:0,accountsDir:dir,parentDeskFile:marker});
async function stop(){
  for(const ws of clients)ws.terminate();
  await server?.close();
  server=null;
}
try{
  await writeFile(marker,'willowbrook-local-family-desk-v1\n');
  const accounts=await openPreviewAccounts({accountsDir:dir,source:runtime.root,makeStore,allowEmpty:true,parentDeskEnabled:true});
  const desk=createFamilyDesk({accounts,accountFile:file,makeStore,characters});
  desk.bootstrapOwner('roster_owner',password);
  const owner=desk.login('roster_owner',password).actor;
  const parents=[owner];
  for(let i=1;i<4;i++){
    const username='roster_parent'+i;
    const invite=desk.action('invite-parent',owner,{username});
    desk.action('redeem-parent',null,{code:invite.code,password});
    parents.push(desk.login(username,password).actor);
  }
  const ids=[...characters,...book.characters];
  for(const [i,avatar] of ids.entries()){
    const player=desk.action('create-player',parents[i%parents.length],{nickname:'player_'+i,password,avatar}).player;
    assert.equal(player.avatar,avatar);
  }
  const fixture=await read();
  fixture.profiles.player_0.stars=235;
  fixture.profiles.player_1.presentation='feminine'; // A valid character ID wins.
  await writeFile(file,JSON.stringify(fixture));
  accounts.releaseWriter();
  server=await start();
  const login=i=>connect({type:'login',username:'player_'+i,password});
  const observer=await login(0);
  const sessions=[observer.welcome.session];
  assert.equal(observer.welcome.character,ids[0]);
  for(let i=1;i<ids.length;i++){
    const guest=await login(i);
    assert.equal(guest.welcome.id,fixture.profiles['player_'+i].id);
    assert.equal(guest.welcome.character,ids[i]);
    sessions.push(guest.welcome.session);
    const snapshot=await observer.take(m=>m.type==='world'&&m.players.some(p=>p.id===guest.welcome.id));
    assert.equal(snapshot.players.find(p=>p.id===guest.welcome.id).character,ids[i]);
    guest.ws.terminate();
  }
  await stop();
  server=await start();
  for(const [i,session] of sessions.entries()){
    const guest=await connect({type:'resume',session});
    assert.equal(guest.welcome.character,ids[i]);
    assert.equal(guest.welcome.id,fixture.profiles['player_'+i].id);
    guest.ws.terminate();
  }
  await stop();
  const after=await read();
  for(const field of ['profiles','homes','familyDesk'])assert.deepEqual(after[field],fixture[field],field);
  // Confirm the existing store's fallback for older incomplete saves.
  delete after.profiles.player_1.character;
  after.profiles.player_0.character='unknown';
  await writeFile(file,JSON.stringify(after));
  const {profiles}=makeStore(file).state;
  assert.equal(profiles.player_0.character,'male-a');
  assert.equal(profiles.player_1.character,'female-a');
  console.log('PASS 20 legacy IDs, 18 new IDs and 24 player choices, sign-in, peer snapshots, restart, resume, profiles and parent links');
}finally{
  await stop();
  await rm(dir,{recursive:true,force:true});
}
