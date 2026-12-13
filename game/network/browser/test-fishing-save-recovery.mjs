import assert from 'node:assert/strict';
import {mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {once} from 'node:events';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {selectRuntime} from './runtime_source.mjs';

const {WebSocket}=(await selectRuntime()).webSockets();
const dir=await mkdtemp(join(tmpdir(),'willowbrook-fishing-recovery-'));
const file=join(dir,'preview-accounts-v1.json');
const [healthy,affected]=['working_fixture','recovery_fixture'].map(username=>({username,password:'disposable recovery fixture only'}));
let server;
const sockets=[];
async function stop(){
 for(const s of sockets.splice(0))s.terminate();
 if(server){const old=server;server=null;await old.close();}
}
async function start(seedAccounts=[]){
 server=await startLocalServer({port:0,accountsDir:dir,seedAccounts});
}
async function connect(account){
 const url='http://127.0.0.1:'+server.address.port;
 const s=new WebSocket(url.replace('http','ws')+'/play',{origin:url});
 sockets.push(s);const seen=[];
 s.on('message',x=>seen.push(JSON.parse(x)));
 await once(s,'open',{signal:AbortSignal.timeout(5000)});
 const ask=async (m,test)=>{
  const n=seen.length;
  s.send(JSON.stringify(m));
  const deadline=Date.now()+5000;
  while(Date.now()<deadline){
   const value=seen.slice(n).find(test);
   if(value)return value;
   await wait(15);
  }
  throw Error('Expected '+m.type+' response');
 };
 const hello=await ask({type:'login',...account},m=>m.type==='welcome');
 const go=(zone,x,z)=>ask({type:'move',zone,x,y:0,z,yaw:0,grounded:true,moving:false},m=>m.type==='world'&&m.zone===zone);
 const equip=(requestId)=>ask({type:'progress',action:'fishing',operation:'equip',requestId},m=>m.type==='progress'&&m.action==='fishing'&&m.requestId===requestId);
 return {hello,go,equip};
}
try{
 await start([healthy,affected]);await stop();
 const disk=()=>readFile(file,'utf8').then(JSON.parse);
 const fixture=await disk();
 const fish={id:'100000000000000000000001',type:'goldfish'};
 const original={inventory:[fish],sales:[],catches:[],discovered:['goldfish','legacy-unknown-fish']};
 fixture.profiles[affected.username].previewFishing=original;
 fixture.profiles[affected.username].stars=29;
 await writeFile(file,JSON.stringify(fixture));
 await start();
 const first=await connect(healthy);
 assert.equal(first.hello.progress.fishing.saveUnavailable,undefined);
 await first.go('beach',2.8,2);
 assert.equal((await first.equip('healthy-before')).ok,true);
 const second=await connect(affected);
 assert.equal(second.hello.progress.stars,29);
 assert.equal(second.hello.progress.fishing.saveUnavailable,true);
 assert.deepEqual(second.hello.progress.fishing.inventory.map(({id,type})=>({id,type})),[fish]);
 assert.deepEqual(second.hello.progress.fishing.discovered,['goldfish']);
 await second.go('town',0,0);
 await second.go('beach',2.8,2);
 const denied=await second.equip('held-for-recovery');
 assert.equal(denied.ok,false);
 assert.match(denied.text,/needs recovery/i);
 assert.equal(denied.stars,29);
 assert.equal(denied.fishing.saveUnavailable,true);
 assert.equal((await first.equip('healthy-after')).ok,true);
 const saved=(await disk()).profiles[affected.username];
 assert.deepEqual(saved.previewFishing,original);
 assert.equal(saved.stars,29);
 await stop();await start();
 const after=await connect(affected);
 assert.equal(after.hello.progress.fishing.saveUnavailable,true);
 assert.deepEqual((await disk()).profiles[affected.username].previewFishing,original);
 await stop();
 // If an operator subsequently restores the record, fishing becomes usable
 // again without touching the rest of the account.
 const corrected=await disk();
 corrected.profiles[affected.username].previewFishing.discovered=['goldfish'];
 await writeFile(file,JSON.stringify(corrected));
 await start();
 const restored=await connect(affected);
 assert.equal(restored.hello.progress.fishing.saveUnavailable,undefined);
 assert.equal(restored.hello.progress.stars,29);
 await restored.go('beach',2.8,2);
 assert.equal((await restored.equip('restored-ready')).ok,true);
 console.log('PASS fishing recovery: both accounts can sign in and play, damaged fishing is read-only across restart, saved fish and Stars stay intact, restored fishing works.');
}finally{await stop();await rm(dir,{recursive:true,force:true});}
