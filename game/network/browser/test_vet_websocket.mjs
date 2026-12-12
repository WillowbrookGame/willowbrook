import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {fileURLToPath} from 'node:url';
import {mkdtemp,writeFile} from 'node:fs/promises';
import {once} from 'node:events';
import {setTimeout as delay} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';

const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const {WebSocket}=createRequire(join(source,'package.json'))('./vendor/ws');
const seed={username:'vet_socket',password:'disposable vet socket password'};
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-vet-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-vet-web-'));
await writeFile(join(webRoot,'index.html'),'<title>Disposable clinic fixture</title>');
const options={source,port:0,accountsDir,webRoot};
let server=await startLocalServer({...options,seedAccounts:[seed]});
let ws;
async function connect(login){
 const origin='http://127.0.0.1:'+server.address.port;
 ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 const inbox=[];
 ws.on('message',buf=>{const m=JSON.parse(buf);if(m.type!=='world')inbox.push(m);});
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 async function take(f){
  for(let i=0;i<150;i++){const j=inbox.findIndex(f);if(j>=0)return inbox.splice(j,1)[0];await delay(20);}
  throw Error('Waiting for vet reply timed out');
 }
 send(login);
 return {send,take,welcome:await take(m=>m.type==='welcome')};
}
try{
 const a=await connect({type:'login',...seed});
 const cmd=(operation,detail)=>{
  a.send({type:'move',zone:'vet',x:3,y:.04,z:2.25,yaw:0,moving:false,grounded:true});
  a.send({type:'progress',action:'vetCare',operation,...detail});
  return a.take(m=>m.type==='progress'&&m.action==='vetCare'&&m.operation===operation);
 };
 let stars=0,firstPackets;
 for(const [caseId,count] of Object.entries({paw:1,mud:6,tangles:3,leaves:3,sap:2})){
  const opened=await cmd('start',{request:String(stars+1).padStart(24,'0'),caseId});
  assert.equal(opened.ok,true,opened.error);
  const visit=opened.visit;
  assert.equal((await cmd('finish',{visit})).ok,false);
  for(let step=1;step<=count;step++){
   await delay(255);
   const r=await cmd('stroke',{visit,step});
   assert.equal(r.ok,true,r.error);
   assert.equal(r.step,step);
   assert.equal(r.stars,stars);
  }
  await delay(500);
  const reward=await cmd('finish',{visit});
  stars+=2;
  assert.equal(reward.earned,2);
  assert.equal(reward.stars,stars);
  assert.equal((await cmd('finish',{visit})).stars,stars);
  firstPackets??={opened,reward};
  await delay(1000);
 }
 ws.close();await once(ws,'close');await server.close();
 server=await startLocalServer(options);
 const b=await connect({type:'resume',session:a.welcome.session});
 assert.equal(b.welcome.progress.stars,10);
 if(process.env.WB_VET_CAPTURE){
  await writeFile(join(process.env.WB_VET_CAPTURE,'visit.json'),JSON.stringify(firstPackets.opened));
  await writeFile(join(process.env.WB_VET_CAPTURE,'reward.json'),JSON.stringify(firstPackets.reward));
 }
 console.log('PASS vet WebSocket: all five signed-in cases, exactly +2 per handoff, duplicate protection, and persistence after restart.');
}finally{ws?.terminate();await server.close();}
