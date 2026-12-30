import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';
const source=process.argv[2],runtime=await selectRuntime(source);
const data=await mkdtemp(join(tmpdir(),'willowbrook-visits-test-'));
const users=['qa_home_owner','qa_home_guest','qa_home_other'].map(username=>({username,password:'synthetic Home Visits QA pass '+username}));
const {makeStore}=await runtime.load('world-store.mjs');
const {WebSocket}=runtime.webSockets();
const opts={source,port:0,accountsDir:data};
const wait=ms=>new Promise(r=>setTimeout(r,ms));
let server,sockets=[];
async function start(enableHomeVisits=false,seedAccounts=[]){server=await startLocalServer({...opts,enableHomeVisits,seedAccounts});}
async function stop(){for(const c of sockets)c.terminate();sockets=[];await server?.close();server=null;}
async function connect(user){
 const url='127.0.0.1:'+server.address.port;
 const ws=new WebSocket('ws://'+url+'/play',{origin:'http://'+url});sockets.push(ws);
 let inbox=[];ws.on('message',b=>inbox.push(JSON.parse(b)));await new Promise((r,j)=>{ws.once('open',r);ws.once('error',j)});
 const send=data=>{ws.send(JSON.stringify(data));};
 async function get(pred,start=0,ms=4000){const limit=Date.now()+ms;do{const r=inbox.slice(start).find(pred);if(r)return r;await wait(20);}while(Date.now()<limit);throw new Error('No matching result');}
 const act=async (action,fields={})=>{const n=inbox.length;send({type:'homeVisit',action,...fields});return get(m=>m.type==='homeVisit'&&m.action===action,n);};
 const move=async (zone,x=0,z=0,grounded=true)=>{await wait(45);const n=inbox.length;send({type:'move',zone,x,z,y:0,yaw:0,grounded});return get(m=>m.type==='world'&&m.zone===zone,n);};
 if(!user)return {send,get,act};
 send({type:'login',...user});const welcome=await get(m=>m.type==='welcome');
 return {send,get,act,move,ws,welcome,mark:()=>inbox.length};
}
async function enterOwner(p,plot,x,z){
 await p.move('town',x,z);
 const n=p.mark();p.send({type:'progress',action:'housing',operation:'enter',plot,requestId:'qa-home-owner'});
 const r=await p.get(m=>m.type==='progress'&&m.action==='housing'&&m.operation==='enter',n);
 assert.equal(r.requestId,'qa-home-owner');assert.equal(r.ok,true);
 await p.move('town',x,z); // A normal pose can arrive while the home scene is loading.
 return p.move('private');
}
async function visit(p,plot,x,z){
 await p.move('town',x,z);const r=await p.act('enter',{plot});assert.equal(r.ok,true);assert.equal(r.plot,plot);
 return p.move('private');
}
const view=(p,x,z)=>p.send({type:'homeVisit',action:'pose',x,y:0,z,yaw:0,moving:false,grounded:true});
try{
 await start(false,users);
 assert.ok(!(await connect(users[0])).welcome.homeVisits);
 await stop();
 const file=join(data,'preview-accounts-v1.json');
 let store=makeStore(file);let [a,b,c]=users.map(u=>store.state.profiles[u.username]);
 for(const p of [a,c])p.hasJob=true;
 assert.equal(store.bank(a,{action:'apply',home:0},{interiorBusiness:'bank',x:-54,z:-48}),null);
 assert.equal(store.bank(c,{action:'apply',home:1},{interiorBusiness:'bank',x:-54,z:-48}),null);
 store.state.homes[0].furniture.push({id:'000000000000000000000001',kind:'scavengerTrophy',room:0,x:2,z:0,rotation:0});
 a.stars=12;
 a.reefSurvey={done:6,shots:-1};
 a.diveStyle={dives:6,look:'10000'};
 a.gearLog=32768;
 a.stormLog=8;
 c.roomWorkshop={kit:true}; // A home furnished before aquariums shipped.
 a.ownedPets.push('dog');
 a.previewPets={owned:[{id:'pet-cat-public-fixture',species:'cat'},{id:'pet-cat-second-fixture',species:'cat'}],activeId:'pet-cat-public-fixture'};
 c.ownedPets.push('tiger');
 store.save();
 await start(true);
 const stranger=await connect();
 stranger.send({type:'homeVisit',action:'enter',plot:0});
 assert.match((await stranger.get(m=>m.type==='denied')).error,/Sign in/);
 const o=await connect(users[0]),g=await connect(users[1]),n=await connect(users[2]);
 assert.equal(o.welcome.homeVisits,true);
 assert.equal(n.welcome.progress.furniture.stock.find(f=>f.kind==='aquarium').quantity,1);
 await o.move('store',0,-1.55);
 const receiptAt=o.mark(), purchase={type:'progress',action:'furniture',operation:'paperBuy',paper:'brook',requestId:'owner-qa-purchase'};
 o.send(purchase);
 o.send({...purchase,requestId:'owner-qa-parallel'});
 const paid=await o.get(m=>m.requestId===purchase.requestId,receiptAt);
 const repeated=await o.get(m=>m.requestId==='owner-qa-parallel',receiptAt);
 for(const saved of [paid,repeated]){
  assert.equal(saved.ok,true,saved.error);
  assert.equal(saved.stars,8);
  assert.deepEqual(saved.furniture.workshop.owned,['linen','brook']);
  assert.deepEqual(saved.furniture.workshop.walls,['linen','linen','linen']);
 }
 await g.move('town',0,3);
 const deniedDoor=await g.act('enter',{plot:0,requestId:'qa-denied'});
 assert.equal(deniedDoor.requestId,'qa-denied');
 assert.equal(deniedDoor.ok,false);
 await g.move('town',-51,-19,false);
 assert.equal((await g.act('enter',{plot:0})).ok,false);
 await g.move('town',-51,-19);
 const firstDoor=await g.act('enter',{plot:0,requestId:'qa-cancel'});
 assert.equal(firstDoor.requestId,'qa-cancel');assert.equal(firstDoor.ok,true);
 await g.act('leave');
 const secondDoor=await g.act('enter',{plot:0,requestId:'qa-retry'});
 assert.equal(secondDoor.requestId,'qa-retry');assert.equal(secondDoor.ok,true);
 // A slow first indoor frame can outlast the outdoor position freshness check.
 await wait(2500);
 const guest=await g.move('private');
 assert.equal(guest.homeScene.owner,false);
 assert.equal(guest.homeScene.plot,0);
 assert.deepEqual(guest.homeScene.decor,[{id:'decor-0',kind:'scavengerTrophy',room:0,x:2,z:0,y:0,rotation:0}]);
 assert.deepEqual(guest.players,[]);
 assert.deepEqual(guest.homeScene.petSpecies,['cat','cat','dog']);
 assert.ok(!JSON.stringify(guest.homeScene).includes('pet-cat'));
 assert.equal((await g.act('lock',{locked:true})).ok,false);
 for(const m of [
  {action:'housing',operation:'repay',amount:1,loanId:'x',requestId:'qa-auth-a'},
  {action:'furniture',operation:'pack',id:'000000000000000000000001',requestId:'qa-auth-b',expectedRevision:0},
  {action:'furniture',operation:'unpack',requestId:'guest-kit'},
  {action:'furniture',operation:'paperBuy',paper:'petal',requestId:'guest-paper'},
  {action:'furniture',operation:'paperApply',room:0,paper:'linen',requestId:'guest-apply'},
  {action:'pets',operation:'equip',id:null,requestId:'qa-auth-c'},
  {action:'jobs',operation:'finish',requestId:'qa-auth-d'}
 ]){
  const before=g.mark();g.send({type:'progress',...m});
  await g.get(w=>w.type==='homeVisit'&&w.action==='readOnly',before);
 }
 await enterOwner(o,0,-51,-19);
 await enterOwner(n,1,-51,5);
 view(o,1.25,2);view(g,2.25,3);
 const ownerView=await o.get(m=>m.homeScene?.visitors.some(x=>x.alias===users[1].username));
 assert.equal(ownerView.homeScene.visitors[0].x,2.25);
 assert.ok(!ownerView.homeScene.decor);
 assert.ok(!Object.hasOwn(ownerView.homeScene,'petSpecies'));
 assert.ok(!Object.hasOwn(ownerView.homeScene.visitors[0],'stars'));
 const guestView=await g.get(m=>m.homeScene?.visitors.some(x=>x.alias===users[0].username));
 assert.equal(guestView.homeScene.visitors[0].z,2);
 const otherView=await n.get(m=>m.homeScene?.owner);
 assert.deepEqual(otherView.homeScene.visitors,[]);
 assert.equal(otherView.homeScene.plot,1);
 assert.ok(!Object.hasOwn(otherView.homeScene,'petSpecies'));
 assert.ok(otherView.presence.every(x=>!x.place.includes('Home')&&!Object.hasOwn(x,'plot')));
 // Browser-facing path: only committed room changes reach the guest.
 async function furnish(operation,fields={}){
  const before=o.mark();
  o.send({type:'progress',action:'furniture',operation:'pose',x:0,y:.05,z:3.5});
  o.send({type:'progress',action:'furniture',operation,requestId:'owner-qa-'+operation,...fields});
  const reply=await o.get(m=>m.type==='progress'&&m.action==='furniture'&&m.operation===operation,before);
  assert.equal(reply.ok,true,reply.error);
  return reply;
 }
 assert.equal((await furnish('unpack')).furniture.workshop.kit,true);
 await furnish('place',{kind:'wardrobe',room:0,x:-5,z:-4.45,rotation:0});
 await furnish('paperApply',{paper:'brook',room:0});
 const scene=(await g.get(m=>m.homeScene?.walls?.[0]==='brook')).homeScene;
 assert.equal(scene.decor.find(f=>f.kind==='wardrobe').z,-4.45);
 assert.ok(!Object.hasOwn(scene,'workshop')&&!Object.hasOwn(scene,'stars'));
 const placed=await furnish('place',{kind:'aquarium',room:0,x:0,z:1,rotation:0,requestId:'qa-place-aquarium'});
 const tank=placed.furniture.placed.find(f=>f.kind==='aquarium');
 assert.deepEqual(tank.aquarium.fish,[2,1,1,1,1]);
 const layout={fish:[2,0,0,1,1],light:3,decor:[3,27,1,11,-1]};
 const edit={id:tank.id,expectedRevision:0,layout};
 const visible=await furnish('aquarium',edit);
 assert.deepEqual(visible.furniture.placed.find(f=>f.kind==='aquarium').aquarium,layout);
 const publicTank=(await g.get(m=>m.homeScene?.decor?.some(d=>d.aquarium?.light===3))).homeScene.decor.find(d=>d.kind==='aquarium');
 assert.deepEqual(publicTank.aquarium,layout);
 assert.equal(publicTank.id,'decor-2');
 const guestMark=g.mark();
 g.send({type:'progress',action:'furniture',operation:'aquarium',requestId:'visitor-attempt',...edit});
 await g.get(m=>m.type==='homeVisit'&&m.action==='readOnly',guestMark);
 for(const [index,change] of [{fish:[3,0,1,1,1]},{light:4},{decor:[0,1,2,12,8]},{decor:[1,1,0,-1,-1]},{gearLog:15}].entries()){
  const mark=o.mark(),requestId='invalid-tank-'+index;
  o.send({type:'progress',action:'furniture',operation:'pose',x:0,y:.05,z:3.5});
  o.send({type:'progress',action:'furniture',operation:'aquarium',...edit,expectedRevision:1,layout:{...layout,...change},requestId});
  const denied=await o.get(m=>m.requestId===requestId,mark);
  assert.equal(denied.ok,false);
  assert.deepEqual(denied.furniture.placed.find(f=>f.kind==='aquarium').aquarium,layout);
 }
 const idempotent=await furnish('aquarium',edit);
 assert.equal(idempotent.furniture.placed.find(f=>f.kind==='aquarium').revision,1);
 const packedAt=g.mark();
 await furnish('pack',{id:tank.id,expectedRevision:1,requestId:'pack-my-tank'});
 await g.get(m=>m.homeScene?.decor&&!m.homeScene.decor.some(f=>f.kind==='aquarium'),packedAt);
 const unpacked=await furnish('place',{kind:'aquarium',room:0,x:0,z:1,rotation:2,requestId:'replace-my-tank'});
 assert.deepEqual(unpacked.furniture.placed.find(f=>f.kind==='aquarium').aquarium,layout);
 const ejectAt=g.mark();
 assert.equal((await o.act('lock',{locked:true})).locked,true);
 await g.get(m=>m.type==='homeVisit'&&m.action==='eject',ejectAt);
 await g.get(m=>m.type==='world'&&m.zone==='private'&&!m.homeScene,ejectAt);
 await stop();
 await start(true);
 let g2=await connect(users[1]);await g2.move('town',-51,-19);
 assert.equal((await g2.act('enter',{plot:0})).ok,false);
 const o2=await connect(users[0]);await enterOwner(o2,0,-51,-19);
 assert.equal(o2.welcome.progress.furniture.workshop.walls[0],'brook');
 assert.equal(o2.welcome.progress.stars,8);
 assert.deepEqual(o2.welcome.progress.furniture.placed.find(f=>f.kind==='aquarium').aquarium,layout);
 assert(!o2.welcome.progress.furniture.stock.some(f=>f.kind==='aquarium'));
 const unlocked=await o2.act('lock',{locked:false});assert.equal(unlocked.ok,true);assert.equal(unlocked.locked,false);
 o2.ws.close();await wait(150);
 assert.deepEqual((await visit(g2,0,-51,-19)).homeScene.petSpecies,['cat','cat','dog']);
 // A dropped guest must get a fresh grant, even when the same home is open.
 const disconnected=new Promise(resolve=>g2.ws.once('close',resolve));
 g2.ws.close();await disconnected;
 g2=await connect(users[1]);
 assert.equal((await g2.move('town',-51,-19)).homeScene,undefined);
 assert.equal((await g2.move('private')).homeScene,undefined);
 assert.deepEqual((await visit(g2,0,-51,-19)).homeScene.petSpecies,['cat','cat','dog']);
 assert.equal((await g2.act('leave')).ok,true);
 assert.equal((await g2.move('town',-51,-17)).homeScene,undefined);
 // Both are starter houses. Neither the first home's decor nor its pets should carry over.
 const next=(await visit(g2,1,-51,5)).homeScene;
 assert.equal(next.plot,1);
 assert.deepEqual(next.decor,[]);
 assert.deepEqual(next.petSpecies,['tiger']);
 assert.deepEqual(next.walls,['linen','linen','linen']);
 assert.equal((await g2.act('leave')).ok,true);
 await stop();
 store=makeStore(file);
 assert.equal(store.state.homes[0].locked,false);
 assert.deepEqual(store.state.homes[0].furniture.map(f=>f.kind),['scavengerTrophy','wardrobe','aquarium']);
 assert.equal(store.state.profiles[users[1].username].stars,0);
 store.state.profiles[users[0].username].disabled=true;store.save();
 await start(true);
 const g3=await connect(users[1]);await g3.move('town',-51,-19);
 assert.equal((await g3.act('enter',{plot:0})).ok,false);
 console.log('PASS Home Visits real disposable sockets: opt-in, admission, range/on-foot, lock persists across restart, ejection, offline owner distinction, fresh guest grant after reconnect, visitor actions blocked, aquarium collection, packing, persistence, exact décor & same-house pose only, leave, disabled homeowner deny.');
}finally{await stop();await rm(data,{recursive:true,force:true});}
