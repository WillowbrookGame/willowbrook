import assert from 'node:assert/strict';
import {once} from 'node:events';
import {mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {selectRuntime} from './runtime_source.mjs';
import {startLocalServer} from './server.mjs';

const {WebSocket}=(await selectRuntime()).webSockets();
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-balloon-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-balloon-web-'));
const seed={username:'orbit_pilot',password:'disposable flight fixture'};
const options={port:0,accountsDir,webRoot};
const sockets=new Set();
let server;
async function connect(auth){
 const origin='http://127.0.0.1:'+server.address.port;
 const ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 sockets.add(ws);
 ws.once('close',()=>sockets.delete(ws));
 const inbox=[];
 ws.on('message',bytes=>{
  const m=JSON.parse(bytes);
  if(m.type!=='world')inbox.push(m);
 });
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 async function take(type){
  for(let i=0;i<150;i++){
   const j=inbox.findIndex(m=>m.type===type);
   if(j>=0)return inbox.splice(j,1)[0];
   await wait(20);
  }
  throw Error('No '+type+' reply');
 }
 const move=async pose=>{
  await wait(65);
  send({type:'move',zone:'balloon_climb',yaw:0,grounded:true,moving:false,...pose});
 };
 const claim=async(kind,index,p)=>{
  send({type:'balloonStars',kind,index,x:p.x,y:p.y,z:p.z,stars:999});
  return take('balloonStars');
 };
 send(auth);
 return {ws,move,claim,welcome:await take('welcome')};
}

try{
 await writeFile(join(webRoot,'index.html'),'<title>Flight fixture</title>');
 server=await startLocalServer({...options,seedAccounts:[seed]});
 const first=await connect({type:'login',...seed});
 const before=first.welcome.progress.stars;
 const pin={x:0,y:2,z:-9.2};
 await first.move({x:0,y:0,z:0});
 await first.move(pin);
 assert.deepEqual(await first.claim('pin',2,pin),{type:'balloonStars',ok:true,earned:1,stars:before+1});
 const pilot=await connect({type:'resume',session:first.welcome.session});
 assert.equal(pilot.welcome.progress.stars,before+1);
 await pilot.move(pin);
 assert.equal((await pilot.claim('pin',2,pin)).ok,false);

 // Finish from the last saved stretch. The scene handoff can include private frames.
 await pilot.move({x:0,y:828,z:-2833});
 await pilot.move({x:0,y:900,z:-3185});
 await pilot.move({zone:'private'});
 const fall={zone:'town',x:0,y:900,z:30,grounded:false,dive:'fall'};
 await pilot.move(fall);
 await wait(1850);
 const gate={...fall,y:836,z:28};
 await pilot.move(gate);
 assert.deepEqual(await pilot.claim('ring',0,gate),{type:'balloonStars',ok:true,earned:2,stars:before+3});
 assert.equal((await pilot.claim('ring',0,gate)).ok,false);
 await pilot.move({zone:'town',x:0,y:0,z:12});
 assert.equal((await pilot.claim('land',0,{x:0,y:0,z:12})).ok,false);
 pilot.ws.terminate();
 await server.close();
 server=await startLocalServer(options);
 const returned=await connect({type:'login',...seed});
 const disk=JSON.parse(await readFile(join(accountsDir,'preview-accounts-v1.json'),'utf8'));
 assert.equal(returned.welcome.progress.stars,before+3);
 assert.equal(disk.profiles[seed.username].stars,before+3);
 console.log('PASS Balloon Climb wallet through reconnect, scene change, duplicate claims and host restart');
}finally{
 for(const ws of sockets)ws.terminate();
 await server?.close();
 await rm(accountsDir,{recursive:true,force:true});
 await rm(webRoot,{recursive:true,force:true});
}
