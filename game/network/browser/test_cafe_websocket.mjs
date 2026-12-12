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
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-cafe-socket-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-cafe-web-'));
await writeFile(join(webRoot,'index.html'),'<title>Disposable Cafe test</title>');
const seed={username:'cafe_socket',password:'disposable cafe socket password'};
const options={source,webRoot,accountsDir,port:0};
let server=await startLocalServer({...options,seedAccounts:[seed]});
let ws;
async function connect(login){
 const origin='http://127.0.0.1:'+server.address.port;
 ws=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 const inbox=[];
 ws.on('message',frame=>{const m=JSON.parse(frame);if(m.type!=='world')inbox.push(m);});
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 async function wait(filter){
  for(let i=0;i<200;i++){const j=inbox.findIndex(filter);if(j>=0)return inbox.splice(j,1)[0];await delay(20);}
  throw Error('No Cafe reply');
 }
 send(login);
 return {send,wait,welcome:await wait(m=>m.type==='welcome')};
}
try{
 const a=await connect({type:'login',...seed});
 const shift='a'.repeat(24),ticket='b'.repeat(24);
 const send=(operation,detail={})=>{
  a.send({type:'move',zone:'cafe',x:-5.45,y:.04,z:-4.57,yaw:0,moving:false,grounded:true});
  a.send({type:'progress',action:'cafe',operation,shift,...detail});
 };
 const reply=op=>a.wait(m=>m.type==='progress'&&m.action==='cafe'&&m.operation===op);
 send('start');assert.equal((await reply('start')).ok,true);
 send('order',{ticket});
 const order=await reply('order');
 assert.equal(order.ok,true);assert.ok([1,2,3,4].includes(order.kind));assert.equal(order.stars,0);
 const prep=(source,target)=>send('prep',{source,target});
 if(order.kind&2)prep('tomatoes','pot');
 if(order.kind&1){
  for(const [source,target] of [['butter','board'],['cheese','board'],['lid','board'],['sandwich','skillet']])prep(source,target);
  await delay(3500);prep('spatula','skillet');await delay(2900);prep('sandwich','plate');
 }else if(order.kind===2)await delay(5600);
 if(order.kind&2)prep('ladle','soup_bowl');
 if(order.kind===4)prep('pitcher','glass');
 const dishes=[1,2,4].filter(x=>order.kind&x);
 let paid;
 for(const dish of dishes){send('serve',{ticket,dish});paid=await reply('serve');assert.equal(paid.ok,true,paid.error);}
 const expected=order.kind===3?3:2;
 assert.equal(paid.earned,expected);assert.equal(paid.stars,expected);
 if(process.env.WB_CAFE_CAPTURE){await writeFile(join(process.env.WB_CAFE_CAPTURE,"order.json"),JSON.stringify(order));await writeFile(join(process.env.WB_CAFE_CAPTURE,"reward.json"),JSON.stringify(paid));}
 send('serve',{ticket,dish:dishes.at(-1)});
 assert.equal((await reply('serve')).stars,expected);
 ws.close();await once(ws,'close');await server.close();
 server=await startLocalServer(options);
 const b=await connect({type:'resume',session:a.welcome.session});
 assert.equal(b.welcome.progress.stars,expected);
 console.log('PASS Cafe WebSocket: signed-in 3D order packets award account Stars once and survive a server restart.');
}finally{ws?.terminate();await server.close();}
