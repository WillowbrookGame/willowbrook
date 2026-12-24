// Optional argument: an isolated account web export, never a real saves directory.
import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const runtime=await selectRuntime();
const {makeStore}=await runtime.load('world-store.mjs');
const {WebSocket}=runtime.webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-counter-'));
const webRoot=process.argv[2]??null;
const users=['shopper','observer'].map(username=>({username,password:'synthetic fixture only'}));
const sockets=[];
let server;
async function start(seedAccounts=[]){
 server=await startLocalServer({port:0,accountsDir,seedAccounts,webRoot,enableHomeVisits:true});
}
async function stop(){
 for(const ws of sockets.splice(0))ws.terminate();
 await server?.close();server=null;
}
async function connect(user){
 const host='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+host+'/play',{origin:'http://'+host});
 sockets.push(ws);
 const inbox=[];
 ws.on('message',data=>inbox.push(JSON.parse(data)));
 await once(ws,'open');
 async function get(predicate,from=0){
  for(let i=0;i<300;i++){
   const reply=inbox.slice(from).find(predicate);
   if(reply)return reply;
   await wait(10);
  }
  throw Error('No matching test reply');
 }
 const send=m=>ws.send(JSON.stringify(m));
 const request=(m,test)=>{const n=inbox.length;send(m);return get(test,n);};
 const move=(zone,x=0,z=0)=>request({type:'move',zone,x,z,y:0,yaw:0,grounded:true},m=>m.type==='world'&&m.zone===zone);
 const action=(action,fields)=>request({type:'progress',action,...fields},m=>m.type==='progress'&&m.action===action);
 const welcome=await request({type:'login',...user},m=>m.type==='welcome');
 return {move,send,get,action,welcome};
}
try{
 await start(users);
 if(webRoot){
  const origin='http://127.0.0.1:'+server.address.port;
  const page=await fetch(origin+'/');
  assert.equal(page.status,200);
  assert.match(await page.text(),/index.js/);
  const pack=await fetch(origin+'/index.pck');
  assert.equal(pack.status,200);
  const bytes=Buffer.from(await pack.arrayBuffer());
  for(const item of ['pieces.glb.import','fashion.json','skyhill/glider_view.gdc','skyhill/skyhill.gdc','jetpack/academy.gdc','wearables/wardrobe.gdc','wearables/mirror.gdc'])
   assert.ok(bytes.includes(item),'Missing in browser pack: '+item);
 }
 await stop();
 const store=makeStore(join(accountsDir,'preview-accounts-v1.json'));
 const p=store.state.profiles.shopper;
 p.hasJob=true;p.character='male-hugo';
 assert.equal(store.bank(p,{action:'apply',home:0},{interiorBusiness:'bank',x:-54,z:-48}),null);
 p.stars=10;
 store.state.homes[0].furniture.push({id:'000000000000000000000001',kind:'wardrobe',room:0,x:2,z:2,rotation:0});
 store.save();
 await start();
 const shopper=await connect(users[0]);
 const observer=await connect(users[1]);
 assert.equal(shopper.welcome.progress.wardrobe.style,'-----');
 await observer.move('town');
 await shopper.move('town');
 const buy={operation:'buy',requestId:'shop-bear',item:'33'};
 const wear={operation:'wear',requestId:'wear-bear',style:'---3-',revision:1};
 const apply=m=>shopper.action('wardrobe',m);
 assert.equal((await apply(buy)).ok,false);
 await shopper.move('store',0,-1.55);
 const paid=await apply(buy);
 assert.equal(paid.ok,true,paid.text);
 assert.equal(paid.wardrobe.style,'-----');
 assert.deepEqual(paid.wardrobe.owned,['33']);
 assert.equal((await apply(buy)).stars,4);
 assert.equal((await apply(wear)).ok,false);
 await shopper.move('town',-51,-19);
 assert.equal((await shopper.action('housing',{operation:'enter',plot:0})).ok,true);
 await shopper.move('private');
 shopper.send({type:'progress',action:'furniture',operation:'pose',x:1,z:2.5,y:0});
 const changed=await apply(wear);
 assert.equal(changed.ok,true,changed.text);
 assert.equal(changed.wardrobe.style,wear.style);
 await shopper.move('town');
 const view=await observer.get(m=>m.players?.some(row=>row.style===wear.style));
 assert.equal(view.players[0].character,'male-hugo');
 assert.ok(!Object.hasOwn(view.players[0],'wardrobe'));
 await observer.move('skyhill');
 shopper.send({type:'move',zone:'skyhill',x:23,y:35,z:-33,yaw:0,moving:true,grounded:false,glide:[.2,-.4],character:'male-a',style:'000000'});
 const flying=await observer.get(m=>m.zone==='skyhill'&&m.players?.some(row=>row.glide));
 assert.equal(flying.players[0].character,'male-hugo');
 assert.equal(flying.players[0].style,wear.style);
 assert.ok(!Object.hasOwn(flying.players[0],'wardrobe'));
 await stop();
 await start();
 const resumed=await connect(users[0]);
 assert.deepEqual(resumed.welcome.progress.wardrobe,changed.wardrobe);
 assert.equal(resumed.welcome.progress.stars,4);
 console.log('PASS: local account socket, counter purchase, real home lease and pose, peer look, persisted wardrobe and Stars.'+(webRoot?' Browser entry and pack confirmed.':''));
}finally{
 await stop();
 await rm(accountsDir,{recursive:true,force:true});
}
