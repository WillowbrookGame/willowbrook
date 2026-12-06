import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {fileURLToPath} from 'node:url';
import {mkdtemp,writeFile,readFile} from 'node:fs/promises';
import {once} from 'node:events';
import {setTimeout as delay} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {createStarlightProgress} from './starlight_progress.mjs';
const chart=JSON.parse(await readFile(new URL('../../starlight/chart.json',import.meta.url),'utf8'));
const source=fileURLToPath(new URL('./standalone-runtime',import.meta.url));
const {WebSocket}=createRequire(join(source,'package.json'))('./vendor/ws');
const seed={username:'stage_socket',password:'disposable stage socket password'};
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-stage-accounts-'));
const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-stage-web-'));
await writeFile(join(webRoot,'index.html'),'<title>Disposable Starlight fixture</title>');
const options={source,port:0,accountsDir,webRoot};
const file=join(accountsDir,'preview-accounts-v1.json');
let server=await startLocalServer({...options,seedAccounts:[seed]});
await server.close();
const setup=makeStore(file);
const profile=setup.state.profiles.stage_socket;
profile.jobMembership=['singing'];
profile.work={name:'singing',startedAt:15,completed:{singing:42},taskRun:{id:'old',step:0,pending:null}};
profile.classes.singing={tier:1,paid:3};
profile.stars=19;
setup.save();
server=await startLocalServer(options);
let socket;
async function connect(login){
 const origin='http://127.0.0.1:'+server.address.port;
 socket=new WebSocket(origin.replace('http','ws')+'/play',{origin});
 const inbox=[];
 socket.on('message',raw=>{const m=JSON.parse(raw);if(m.type!=='world')inbox.push(m);});
 await once(socket,'open');
 const send=m=>socket.send(JSON.stringify(m));
 const take=async f=>{
  for(let i=0;i<180;i++){
   const j=inbox.findIndex(f);
   if(j>=0)return inbox.splice(j,1)[0];
   await delay(15);
  }
  throw Error('Timed out waiting for Starlight reply');
 };
 send(login);
 return {send,take,welcome:await take(m=>m.type==='welcome')};
}
const at={type:'move',zone:'town',x:54,y:.423,z:-48.14,yaw:0,moving:false,grounded:true};
const request='e'.repeat(24);
try{
 const a=await connect({type:'login',...seed});
 assert.equal(a.welcome.progress.starlightRhythm,true);
 assert.equal(a.welcome.progress.stars,19);
 assert.equal(a.welcome.progress.jobs.current,null,'Old active shift retires');
 assert.ok(a.welcome.progress.jobs.memberships.includes('singing'));
 assert.ok(!a.welcome.progress.jobs.available.some(m=>m.job==='singing'),'No old route remains advertised');
 a.send(at);
 a.send({type:'progress',action:'jobs',operation:'interact',job:'singing'});
 assert.equal((await a.take(m=>m.type==='progress'&&m.action==='jobs')).ok,false);
 const send=(a,operation,detail)=>{a.send(at);a.send({type:'progress',action:'starlight',operation,...detail});};
 const got=(a,op)=>a.take(m=>m.type==='progress'&&m.action==='starlight'&&m.operation===op);
 send(a,'start',{request});
 const opened=await got(a,'start');
 assert.equal(opened.ok,true,opened.error);
 const run=opened.run;
 send(a,'finish',{run});
 assert.equal((await got(a,'finish')).ok,false,'No early payout');
 for(let index=0;index<8;index++){
  const beat=chart.beats[index];
  await delay(Math.max(0,opened.startAt+Math.round(beat.at*1000)-Date.now()));
  send(a,'note',{run,index,lane:beat.lane});
  if(index===0)send(a,'note',{run,index,lane:beat.lane});
 }
 await delay(Math.max(10,opened.startAt+Math.round(chart.end*1000)+110-Date.now()));
 send(a,'finish',{run});
 const paid=await got(a,'finish');
 assert.equal(paid.ok,true,paid.error);
 assert.deepEqual([paid.hits,paid.earned,paid.stars],[8,2,21]);
 send(a,'finish',{run});
 assert.equal((await got(a,'finish')).stars,21);
 socket.close();await once(socket,'close');await server.close();
 server=await startLocalServer(options);
 const b=await connect({type:'resume',session:a.welcome.session});
 assert.equal(b.welcome.progress.stars,21);
 send(b,'finish',{run});
 assert.equal((await got(b,'finish')).stars,21);
 const disk=Object.assign(makeStore(file,{retireStarlight:true}),{accountFile:file});
 const saved=disk.state.profiles.stage_socket;
 assert.equal(saved.work.completed.singing,42);
 assert.deepEqual(saved.classes.singing,{tier:1,paid:3});
 assert.ok(disk.work(saved,'singing','start',{x:54,z:-46,interiorBusiness:null},40000));
 const stage=createStarlightProgress(disk,chart);
 const peer={...at,profile:saved,updated:1000};
 const invoke=(op,payload,now)=>{
  peer.updated=now;
  return stage.apply(peer,{operation:op,...payload},now);
 };
 peer.x=0;
 assert.ok(invoke('start',{request},1000).error);
 peer.x=54;
 function fakeRound(id,base,count){
  const session=invoke('start',{request:id},base);
  for(let i=0;i<count;i++){
   const note=chart.beats[i];
   invoke('note',{run:session.run,index:i,lane:note.lane},session.startAt+note.at*1000);
  }
  return session;
 }
 const low=fakeRound('f'.repeat(24),2000,7);
 const miss=invoke('finish',{run:low.run},low.startAt+chart.end*1000+100);
 assert.deepEqual([miss.hits,miss.earned,saved.stars],[7,0,21]);
 const exact=fakeRound('d'.repeat(24),15000,8);
 const save=disk.save;
 disk.save=()=>{throw Error('fixture disk save rejected');};
 const when=exact.startAt+chart.end*1000+100;
 assert.equal(invoke('finish',{run:exact.run},when).retry,true);
 assert.equal(saved.stars,21);
 disk.save=save;
 assert.equal(invoke('finish',{run:exact.run},when+200).earned,2);
 assert.equal(makeStore(file).state.profiles.stage_socket.stars,23);
 if(process.env.WB_STARLIGHT_CAPTURE){
  await writeFile(join(process.env.WB_STARLIGHT_CAPTURE,'stage-start.json'),JSON.stringify(opened));
  await writeFile(join(process.env.WB_STARLIGHT_CAPTURE,'stage-paid.json'),JSON.stringify(paid));
 }
 console.log('PASS Starlight wallet: old route retired, 7 unpaid and 8 pays two once, save retry, account restart and retained history.');
}finally{socket?.terminate();await server.close();}
