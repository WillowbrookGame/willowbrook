// Run on the combined City Hall candidate. Optional arg: isolated browser export.
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';
import catalog from './fashion.json' with {type:'json'};

const runtime=await selectRuntime();
const {makeStore}=await runtime.load('world-store.mjs');
const {WebSocket}=runtime.webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-city-hall-socket-'));
const webRoot=process.argv[2]??null;
const users=['qa_mayor_visitor','qa_mayor_observer'].map(username=>({username,password:'synthetic fixture only'}));
const clients=[];
let server;
const start=async(seedAccounts=[])=>{server=await startLocalServer({port:0,accountsDir,webRoot,seedAccounts,enableHomeVisits:true});};
async function stop(){
 for(const client of clients.splice(0))client.terminate();
 await server?.close();
 server=null;
}
async function connect(login){
 const address='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+address+'/play',{origin:'http://'+address});
 clients.push(ws);
 const inbox=[];
 ws.on('message',m=>inbox.push(JSON.parse(m)));
 await once(ws,'open');
 async function get(match,first=0){
  const deadline=Date.now()+4000;
  for(;Date.now()<deadline;await wait(10)){
   const value=inbox.slice(first).find(match);
   if(value)return value;
  }
  throw Error('Timed out waiting for City Hall reply');
 }
 const send=m=>ws.send(JSON.stringify(m));
 const next=(packet,filter)=>{const at=inbox.length;send(packet);return get(filter,at);};
 const move=(zone,x=0,z=0)=>next({type:'move',zone,x,y:0,z,yaw:0,moving:false,grounded:true},m=>m.type==='world'&&m.zone===zone);
 const change=(operation,requestId,args={})=>next({type:'progress',action:'characterChange',operation,requestId,...args},
  m=>m.type==='progress'&&m.action==='characterChange'&&m.requestId===requestId);
 const welcome=await next(login,m=>m.type==='welcome');
 return {send,next,get,move,change,welcome};
}
const login=user=>({type:'login',...user});
try {
 await start(users);
 if(webRoot){
  const origin='http://127.0.0.1:'+server.address.port;
  const entry=await fetch(origin+'/');
  assert.equal(entry.status,200);
  assert.match(await entry.text(),/index.js/);
  const pack=await fetch(origin+'/index.pck');
  assert.equal(pack.status,200);
  assert.ok(Buffer.from(await pack.arrayBuffer()).includes('character_changer.gdc'));
 }
 await stop();
 const store=makeStore(join(accountsDir,'preview-accounts-v1.json'));
 const seed=store.state.profiles[users[0].username];
 seed.stars=50;seed.character='male-a';
 seed.wardrobe={style:'---3-',purchases:{'33':'fixture-bear'},revision:1};
 seed.hasJob=true;
 assert.equal(store.bank(seed,{action:'apply',home:0},{x:-54,z:-48,interiorBusiness:'bank'}),null);
 seed.stars=50;
 store.save();
 await start();
 const visitor=await connect(login(users[0])),observer=await connect(login(users[1]));
 const enter={type:'progress',action:'cityHall',operation:'enter'};
 const receipt=operation=>m=>m.type==='progress'&&m.action==='cityHall'&&m.operation===operation;
 const fake={type:'move',zone:'city_hall',x:0,y:0,z:-3,yaw:0,moving:false,grounded:true};
 await visitor.move('town');
 // The legacy runtime's internal style helper must not be a player endpoint.
 visitor.send({type:'style',character:'female-d',presentation:'feminine',pet:'cat'});
 const petReply=await visitor.next({type:'progress',action:'pets',operation:'equip',id:null,requestId:'appearance-in-pet',character:'female-d'},
  m=>m.type==='progress'&&m.action==='pets');
 assert.equal(petReply.ok,false);
 assert.equal(petReply.wardrobe.character,'male-a');
 assert.equal(petReply.stars,50);
 visitor.send(fake);
 assert.equal((await visitor.change('quote','missing-lease')).ok,false);
 assert.equal((await visitor.next(enter,receipt('enter'))).ok,false);
 await visitor.move('town',27.6,-42.4);
 const admission=await visitor.next(enter,receipt('enter'));
 assert.equal(admission.ok,true,admission.error??admission.text);
 await visitor.move('city_hall',0,5.5);
 assert.equal((await visitor.change('quote','across-room')).ok,false);
 await wait(50);
 await visitor.move('city_hall',0,-3);
 const quote=await visitor.change('quote','at-mayor');
 assert.deepEqual(quote.characterChoice,{character:'male-a',price:0,revision:0});
 const firstChoice=catalog.characters.at(6)??'female-a';
 const laterChoice=catalog.characters.find((_,i)=>i>6&&catalog.rigs?.[i]===catalog.rigs?.[6])??'female-d';
 const free={character:firstChoice,expectedCharacter:'male-a',revision:0,expectedPrice:0};
 const first=await visitor.change('confirm','first-switch',free);
 assert.equal(first.ok,true,first.error??first.text);
 assert.equal(first.stars,50);
 assert.equal((await visitor.change('confirm','first-switch',free)).stars,50);
 const paid={character:laterChoice,expectedCharacter:firstChoice,revision:1,expectedPrice:50};
 const second=await visitor.change('confirm','paid-switch',paid);
 assert.equal(second.ok,true,second.error??second.text);
 assert.equal(second.stars,0);
 assert.equal((await visitor.change('confirm','paid-switch',paid)).stars,0);
 assert.deepEqual(second.wardrobe,{character:laterChoice,style:'---3-',owned:['33'],revision:1});
 await observer.move('town');
 await visitor.move('town');
 const world=await observer.get(m=>m.players?.some(q=>q.id===seed.id&&q.character===laterChoice));
 const visiting=world.players.find(q=>q.id===seed.id);
 assert.equal(visiting.style,'---3-');
 for(const field of ['wardrobe','avatarChange','characterChoice','stars'])assert.ok(!Object.hasOwn(visiting,field));
 assert.equal((await visitor.change('quote','after-leave')).ok,false);
 await stop();
 await start();
 const returned=await connect({type:'resume',session:visitor.welcome.session});
 assert.equal(returned.welcome.id,visitor.welcome.id);
 assert.equal(returned.welcome.character,laterChoice);
 assert.equal(returned.welcome.progress.home.plot,0);
 assert.equal(returned.welcome.progress.stars,0);
 assert.deepEqual(returned.welcome.progress.wardrobe,second.wardrobe);
 console.log('PASS: exact City Hall entry/counter, no fake or distant admission, once-free + once-paid, town observer, persistent ID/home/outfit and private receipts.');
}finally {
 await stop();
 await rm(accountsDir,{recursive:true,force:true});
}
