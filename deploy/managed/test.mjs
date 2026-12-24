// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {generateKeyPairSync,randomBytes} from 'node:crypto';
import {execFile,execFileSync} from 'node:child_process';
import {mkdtemp,readFile,writeFile,rm,mkdir,cp,readdir,appendFile,copyFile} from 'node:fs/promises';
import {once} from 'node:events';
import {join,relative,dirname} from 'node:path';
import {promisify} from 'node:util';
import {tmpdir} from 'node:os';
import {selectRuntime} from '../../game/network/browser/runtime_source.mjs';
import {publish} from './publish.mjs';
import {install,manage,recoverOwner,recoveryReady} from './manager.mjs';
import {digest,archiveName,manifestName} from './releases.mjs';

const root=await mkdtemp(join(tmpdir(),'willowbrook-managed-')),home=join(root,'home'),source=join(root,'feed');
const {privateKey,publicKey}=generateKeyPairSync('ed25519');
const key=publicKey.export({type:'spki',format:'pem'});
const pass=randomBytes(16).toString('hex');
const pkg=join(root,'willowbrook'),web=join(pkg,'web-export'),policy=join(root,'voice.json');
const env={WILLOWBROOK_VOICE_POLICY:policy,WILLOWBROOK_VOICE_SECRET:pass,WILLOWBROOK_VOICE_URL:'ws://localhost:7880',WILLOWBROOK_VOICE_KEY:'test_key'};
const {WebSocket}=(await selectRuntime()).webSockets();
let app,ws;
async function release(version,broken=false){
 await writeFile(join(pkg,'BUILD-REVISION'),version.repeat(40));
 if(broken)await appendFile(join(pkg,'game/network/browser/server.mjs'),'\nthrow Error("broken candidate");\n');
 const rows=[];
 for(const f of await readdir(pkg,{recursive:true,withFileTypes:true})){
  if(!f.isFile()||f.name==='SHA256SUMS')continue;
  const file=join(f.parentPath,f.name);
  rows.push(await digest(file)+'  '+relative(pkg,file).replaceAll('\\','/'));
 }
 await writeFile(join(pkg,'SHA256SUMS'),rows.join('\n')+'\n');
 const archive=join(root,'game.tar.gz');
 execFileSync('tar',['-czf',archive,'-C',root,'willowbrook']);
 const out=join(root,'release-'+version);
 await publish({archive,version,notes:'New lawns',out,key:privateKey.export({type:'pkcs8',format:'pem'})});
 await cp(out,source,{recursive:true});
}
const url=()=> 'http://127.0.0.1:'+app.address.port;
async function request(route,data,auth={}){
 const r=await fetch(url()+'/api/family-desk/'+route,{method:data?'POST':'GET',
  headers:{origin:url(),'content-type':'application/json','x-willowbrook-desk':'1',...auth},body:JSON.stringify(data)});
 return {status:r.status,data:await r.json(),cookie:r.headers.get('set-cookie')?.split(';')[0]};
}
async function login(username='family_owner'){
 const r=await request('login',{username,password:pass});
 assert.equal(r.status,200);
 return {cookie:r.cookie,'x-willowbrook-csrf':r.data.csrf};
}
const options={home,source,port:0,env};
async function play(){
 ws=new WebSocket(url().replace('http','ws')+'/play',{origin:url()});
 await once(ws,'open');
 const welcome=new Promise((resolve,reject)=>{
  const timer=setTimeout(()=>reject(Error('Game sign-in timed out')),5000);
  ws.on('message',raw=>{
   const packet=JSON.parse(raw);
   if(packet.type==='welcome'){clearTimeout(timer);resolve(packet);}
  });
 });
 ws.send(JSON.stringify({type:'login',username:'walker',password:pass}));
 const game=await welcome;
 assert.equal(game.voiceEnabled,true);
 return game.progress.stars;
}
try{
 await mkdir(web,{recursive:true});
 const repo=join(import.meta.dirname,'../..');
 const files=execFileSync('git',['ls-files','game'],{cwd:repo,encoding:'utf8'}).trim().split('\n');
 for(const file of files.filter(f=>/\.(json|mjs|js|cjs)$/.test(f))){
  await mkdir(dirname(join(pkg,file)),{recursive:true});
  await copyFile(join(repo,file),join(pkg,file));
 }
 for(const name of ['family-desk.js','family-desk.css','parent.html'])await copyFile(join(repo,'browser-preview',name),join(web,name));
 for(const name of ['index.html','index.wasm','index.pck','family-voice.js'])await writeFile(join(web,name),'fixture');
 await mkdir(join(pkg,'browser-preview'));
 // Tiny fixture for CI. Production packages must pass the real pinned SDK gate.
 await writeFile(join(pkg,'browser-preview/check-family-voice-release.mjs'),'export async function verifyVoiceExport(){}');
 await writeFile(policy,JSON.stringify({version:1,enabled:true,rooms:{},deskRoom:'family'}));
 const original=await digest(policy);
 await release('1');
 await install({home,key,source,username:'family_owner',password:pass});
 await assert.rejects(install({home,key,source,username:'family_owner',password:pass}));
 app=await manage(options);
 await assert.rejects(manage(options),{code:'HOUSEHOLD_BUSY'});
 const duplicate=await promisify(execFile)(process.execPath,[join(source,'start.mjs')],{
  env:{...process.env,WILLOWBROOK_HOME:home,WILLOWBROOK_NO_BROWSER:'1',WILLOWBROOK_PORT:String(app.address.port),WILLOWBROOK_HTTPS_ORIGIN:''},
  timeout:10000
 });
 assert(duplicate.stdout.includes('already running')&&duplicate.stdout.includes(url()+'/parent.html'));
 let owner=await login();
 const command=async operation=>{
  const r=await request('server-update',{operation},owner);
  assert.equal(r.status,202,JSON.stringify(r));
  await app.idle();
 };
 const player=await request('create-player',{nickname:'walker',avatar:'male-a',password:pass},owner);
 assert.equal(player.status,200,JSON.stringify(player));
 const id=player.data.player.id;
 assert.equal((await request('player-permissions',{id,voiceEnabled:true},owner)).status,200);
 const invite=await request('invite-parent',{username:'parent'},owner);
 await request('redeem-parent',{code:invite.data.code,password:pass});
 assert.equal((await request('server-update',{operation:'install'},await login('parent'))).status,403);
 assert.equal((await request('server-update',{operation:'install'},{cookie:owner.cookie})).status,403);
 assert.equal((await request('server-update',{operation:'check',url:'no'},owner)).status,400);
 await release('2');
 const manifest=JSON.parse(await readFile(join(source,manifestName)));
 manifest.payload=manifest.payload.replace('New lawns','Changed notes');
 await writeFile(join(source,manifestName),JSON.stringify(manifest));
 await command('check');assert(!app.status().available);
 await copyFile(join(root,'release-2',manifestName),join(source,manifestName));
 await command('check');assert.equal(app.status().available,'2');
 const balance=await play();
 assert.equal((await request('server-update',{operation:'install'},owner)).status,409);
 ws.close();await once(ws,'close');
 await appendFile(join(source,archiveName),'x');
 await command('install');assert.equal(app.status().version,'1');
 await copyFile(join(root,'release-2',archiveName),join(source,archiveName));
 await command('install');assert.equal(app.status().version,'2');
 owner=await login();
 const roster=async()=> (await request('state',undefined,owner)).data.players;
 assert.equal((await roster())[0].voiceEnabled,true);
 assert.equal(await play(),balance);
 ws.close();await once(ws,'close');
 assert.equal((await request('create-player',{nickname:'later',avatar:'male-a',password:pass},owner)).status,200);
 await command('restore');assert.equal(app.status().version,'1');
 owner=await login();
 assert.equal((await roster()).length,2);
 await release('3',true);
 await command('check');await command('install');
 assert.equal(app.status().version,'1');
 await app.close();app=await manage(options);
 owner=await login();
 assert.equal((await roster()).length,2);
 assert.equal((await roster()).find(p=>p.id===id).voiceEnabled,true);
 assert.equal(await digest(policy),original);
 assert.equal(await play(),balance);
 assert.equal(recoveryReady(home),false);
 await assert.rejects(recoverOwner(home,pass),{code:'HOUSEHOLD_BUSY'});
 ws.close();await once(ws,'close');
 await app.close();app=null;
 assert.equal(recoveryReady(home),true);
 await assert.rejects(recoverOwner(home,'short'));
 const replacement=randomBytes(16).toString('hex');
 await recoverOwner(home,replacement);
 app=await manage(options);
 assert.equal((await request('login',{username:'family_owner',password:pass})).status,401);
 const reset=await request('login',{username:'family_owner',password:replacement});
 assert.equal(reset.status,200);
 assert.equal(reset.data.players.length,2);
 assert.equal(reset.data.players.find(p=>p.id===id).voiceEnabled,true);
 await login('parent');
 assert.equal(await play(),balance);
 console.log('PASS offline owner recovery, unchanged parent and player sign-in, wallet and voice');
 console.log('PASS owner-only updates, idle gate, download rejection, voice permission, restore with current saves, failed boot, restart');
}finally{
 ws?.terminate();await app?.close();await rm(root,{recursive:true,force:true});
}
