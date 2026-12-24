// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {generateKeyPairSync,randomBytes} from 'node:crypto';
import {execFile,execFileSync,spawn} from 'node:child_process';
import {mediaCheck} from './voice-check.mjs';
import {mkdtemp,readFile,writeFile,rm,mkdir,cp,readdir,appendFile,copyFile} from 'node:fs/promises';
import {once} from 'node:events';
import {join,relative,dirname} from 'node:path';
import {promisify} from 'node:util';
import {tmpdir} from 'node:os';
import {selectRuntime} from '../../game/network/browser/runtime_source.mjs';
import {publish} from './publish.mjs';
import {migrate} from './migrate.mjs';
import {testEdge} from './test-edge.mjs';
import {earnAndPaint} from './test-progress.mjs';
import {install,manage,recoverOwner,recoveryReady} from './manager.mjs';
import {digest,archiveName,manifestName} from './releases.mjs';

const root=await mkdtemp(join(tmpdir(),'willowbrook-managed-')),home=join(root,'home'),source=join(root,'feed');
const {privateKey,publicKey}=generateKeyPairSync('ed25519');
const key=publicKey.export({type:'spki',format:'pem'});
const pass=randomBytes(16).toString('hex');
const pkg=join(root,'willowbrook'),web=join(pkg,'web-export'),policy=join(root,'voice.json');
const env={WILLOWBROOK_VOICE_POLICY:policy,WILLOWBROOK_VOICE_SECRET:pass,WILLOWBROOK_VOICE_URL:'ws://localhost:7880',WILLOWBROOK_VOICE_KEY:'test_key'};
const {WebSocket}=(await selectRuntime()).webSockets();
const godot=process.env.TEST_GODOT_ZIP;
if(godot)env.WILLOWBROOK_MANAGED_PAINTBALL='1';
let app,ws,edge,relay,painted=false;
async function assertWorker(folder,version){
 if(!godot)return;
 const {current}=JSON.parse(await readFile(join(folder,'active.json')));
 assert.equal(current.version,version);
 const expected=join(folder,'releases',current.sha256,'paintball-runtime','project');
 const args=(await readFile('/proc/'+app.workerPid+'/cmdline','utf8')).split('\0');
 assert.equal(args[args.indexOf('--path')+1],expected);
 assert.equal((await readFile(join(expected,'BUILD-REVISION'),'utf8')).trim(),version.repeat(40));
 console.log('PASS supervised worker matches active generation',version,current.sha256.slice(0,10));
}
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
 let archive=join(root,'game.tar.gz');
 await promisify(execFile)('tar',['-czf',archive,'-C',root,'willowbrook']);
 if(godot&&!broken){
  const packaged=join(root,'full-'+version+'.tar.gz');
  const pack=spawn('bash',[join(import.meta.dirname,'with-worker.sh'),archive,godot,packaged],{stdio:'inherit'});
  assert.equal((await once(pack,'exit'))[0],0);
  archive=packaged;
 }
 const out=join(root,'release-'+version);
 await publish({archive,version,notes:'New lawns',out,key:privateKey.export({type:'pkcs8',format:'pem'})});
 await cp(out,source,{recursive:true});
}
const url=()=>edge?.origin||'http://127.0.0.1:'+app.address.port;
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
let calls=0,failAt=0;
const options={home,source,port:0,env,media:async probe=>{
 const {credentials}=probe;
 assert.equal(credentials.length,2);
 assert.notEqual(credentials[0].token,credentials[1].token);
 if(++calls===failAt)throw Error('Relay failed');
 if(relay&&credentials[0].url===env.WILLOWBROOK_VOICE_URL){
  await mediaCheck(probe);
  console.log('PASS two-way LiveKit audio packets on loopback');
 }
}};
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
 ws.send(JSON.stringify({type:'login',username:'walker',password:pass,housePaint:true}));
 const game=await welcome;
 assert.equal(game.voiceEnabled,true);
 if(painted)assert.equal(game.progress.home.paint,'sage');
 return game.progress.stars;
}
try{
 await mkdir(web,{recursive:true});
 const repo=join(import.meta.dirname,'../..');
 const files=execFileSync('git',['ls-files','-z','game'],{cwd:repo,encoding:'utf8',maxBuffer:8*1024*1024}).split('\0').filter(Boolean);
 if(godot){
  files.push('project.godot','browser-preview/willowbrook-favicon.svg','browser-preview/write-engine-notices.gd',
   'deploy/prepare-paintball-worker-project.sh','deploy/godot-paintball-stdio');
  await writeFile(join(web,'GODOT-NOTICES.txt'),'test fixture');
 }
 for(const file of files.filter(f=>godot||/\.(json|mjs|js|cjs)$/.test(f))){
  await mkdir(dirname(join(pkg,file)),{recursive:true});
  await copyFile(join(repo,file),join(pkg,file));
 }
 for(const name of ['family-desk.js','family-desk.css','parent.html'])await copyFile(join(repo,'browser-preview',name),join(web,name));
 for(const name of ['index.html','index.js','index.wasm','index.pck','family-voice.js'])await writeFile(join(web,name),'fixture');
 await mkdir(join(pkg,'browser-preview'),{recursive:true});
 // Tiny fixture for CI. Production packages must pass the real pinned SDK gate.
 await writeFile(join(pkg,'browser-preview/check-family-voice-release.mjs'),'export async function verifyVoiceExport(){} export async function verifyPublicVoice(){}');
 if(process.env.TEST_LIVEKIT){
  env.WILLOWBROOK_VOICE_URL='ws://127.0.0.1:7880';
  const config=join(root,'private.yaml');
  await writeFile(config,'port: 7880\nbind_addresses: [127.0.0.1]\nrtc:\n  node_ip: 127.0.0.1\n  use_external_ip: false\n  tcp_port: 7881\n  udp_port: 7882\n  enable_loopback_candidate: true\n  ips:\n    includes: [127.0.0.1/32]\nkeys:\n  test_key: '+pass+'\n',{mode:0o600});
  relay=spawn(process.env.TEST_LIVEKIT,['--config',config],{stdio:'ignore',windowsHide:true});
  await once(relay,'spawn');
  await copyFile(join(repo,'browser-preview/family-voice.js'),join(web,'family-voice.js'));
  await copyFile(join(repo,'browser-preview/check-family-voice-release.mjs'),join(pkg,'browser-preview/check-family-voice-release.mjs'));
  execFileSync(process.execPath,[join(repo,'browser-preview/stage-voice-sdk.mjs'),process.env.TEST_SDK,web,...(process.env.TEST_SDK_EXPORT?['--from-verified-export']:[])]);
 }
 await writeFile(policy,JSON.stringify({version:1,enabled:true,rooms:{},deskRoom:'family'}));
 const original=await digest(policy);
 await release('1');
 const vps=join(root,'vps');
 const init=()=>execFileSync(process.execPath,[join(source,'start.mjs'),'--init-owner'],{
  input:pass+'\n',env:{...process.env,WILLOWBROOK_HOME:vps},stdio:'pipe',timeout:90000
 });
 init();
 assert.throws(init);
 if(godot)execFileSync(process.execPath,[join(source,'start.mjs'),'--check-vps']);
 app=await manage({home:vps,port:0,verifyOnStart:true,env:godot?{WILLOWBROOK_MANAGED_PAINTBALL:'1'}:{}});
 await assertWorker(vps,'1');
 await login();
 assert.equal(await (await fetch(url()+'/ready')).text(),'Willowbrook ready');
 await app.close();app=null;
 console.log('PASS private VPS owner setup, no overwrite and verified readiness');
 if(process.platform==='linux'||process.env.TEST_LINUX_NODE){
  const installer=join(root,'test.run');
  const bash=process.platform==='win32'?'C:/Program Files/Git/bin/bash.exe':'bash';
  execFileSync(process.execPath,[join(import.meta.dirname,'bundle.mjs'),source,join(repo,'LICENSE'),installer,process.env.TEST_LINUX_NODE||process.execPath]);
  execFileSync(bash,['test.run','--verify'],{cwd:root});
  execFileSync(bash,['-n','vps.sh'],{cwd:source});
  execFileSync(bash,['-n','relay.sh'],{cwd:source});
  if(process.platform==='linux'&&process.getuid()!==0){
   execFileSync(bash,['test.run','--extract'],{cwd:root,env:{...process.env,HOME:root}});
   assert.equal(await digest(join(root,'.local/share/willowbrook-server/vps.sh')),await digest(join(source,'vps.sh')));
  }
  console.log('PASS Linux installer archive and VPS script syntax');
 }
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
 await app.close();app=null;
 // Give the disposable player a starter mortgage before entering the game.
 const {makeStore}=await (await selectRuntime()).load('world-store.mjs');
 const store=makeStore(join(home,JSON.parse(await readFile(join(home,'active.json'))).data,'preview-accounts-v1.json'));
 const profile=store.state.profiles.walker;
 profile.hasJob=true;
 assert.equal(store.bank(profile,{action:'apply',home:0},{interiorBusiness:'bank',x:-54,z:-48}),null);
 app=await manage(options);owner=await login();
 await release('2');
 const manifest=JSON.parse(await readFile(join(source,manifestName)));
 manifest.payload=manifest.payload.replace('New lawns','Changed notes');
 await writeFile(join(source,manifestName),JSON.stringify(manifest));
 await command('check');assert(!app.status().available);
 await copyFile(join(root,'release-2',manifestName),join(source,manifestName));
 await command('check');assert.equal(app.status().available,'2');
 await play();
 const balance=await earnAndPaint(ws);
 painted=true;
 assert.equal((await request('server-update',{operation:'install'},owner)).status,409);
 ws.close();await once(ws,'close');
 await appendFile(join(source,archiveName),'x');
 await command('install');assert.equal(app.status().version,'1');
 await copyFile(join(root,'release-2',archiveName),join(source,archiveName));
 failAt=calls+2;
 await command('install');
 assert.equal(app.status().version,'1');
 assert.match(app.status().message,/voice media.*restored and verified/);
 assert.equal(calls,failAt+1);
 await assertWorker(home,'1');
 assert.equal(await play(),balance);
 ws.close();await once(ws,'close');
 owner=await login();
 await command('install');assert.equal(app.status().version,'2');
 await assertWorker(home,'2');
 owner=await login();
 const roster=async()=> (await request('state',undefined,owner)).data.players;
 assert.equal((await roster())[0].voiceEnabled,true);
 assert.equal(await play(),balance);
 ws.close();await once(ws,'close');
 assert.equal((await request('create-player',{nickname:'later',avatar:'male-a',password:pass},owner)).status,200);
 await command('restore');assert.equal(app.status().version,'1');
 await assertWorker(home,'1');
 assert.equal(await play(),balance);
 ws.close();await once(ws,'close');
 owner=await login();
 assert.equal((await roster()).length,2);
 await release('3',true);
 await command('check');await command('install');
 assert.equal(app.status().version,'1');
 await app.close();app=await manage(options);
 await assertWorker(home,'1');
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
 console.log('PASS Cafe earnings and home paint survived failed update, signed update, restore and restart');
 ws.close();await once(ws,'close');
 const from=join(home,JSON.parse(await readFile(join(home,'active.json'))).data);
 const wallet=join(from,'preview-accounts-v1.json'),before=await digest(wallet);
 const port=app.address.port,settings=join(root,'migration.env'),secret=join(root,'relay.secret');
 await writeFile(secret,pass);
 await writeFile(settings,[
  'WILLOWBROOK_PORT='+port,'WILLOWBROOK_HTTPS_ORIGIN=',"WILLOWBROOK_VOICE_POLICY='"+policy+"'",
  "WILLOWBROOK_VOICE_SECRET_FILE='"+secret+"'",'WILLOWBROOK_VOICE_URL='+env.WILLOWBROOK_VOICE_URL,'WILLOWBROOK_VOICE_KEY=test_key'
 ].join('\n'));
 const copy={home:join(root,'copy'),from,settings,source:join(root,'release-2'),key,media:options.media};
 await assert.rejects(migrate({...copy,home:join(root,'busy')}));
 await app.close();app=null;
 failAt=calls+1;
 await assert.rejects(migrate({...copy,home:join(root,'failed')}),{check:'voice media'});
 await assert.rejects(readFile(join(root,'failed','active.json')),{code:'ENOENT'});
 await (await migrate(copy)).close();
 assert.equal(await digest(wallet),before);
 app=await manage({...options,home:copy.home,port});
 assert.equal((await request('login',{username:'family_owner',password:replacement})).status,200);
 assert.equal(await play(),balance);
 ws.close();await once(ws,'close');await app.close();app=null;
 console.log('PASS migration locks, rejected bad voice, original intact, owner, wallet and player voice');
 // A voice outage on cold boot only degrades a same-host opt-in.
 failAt=calls+1;
 await assert.rejects(manage({...options,verifyOnStart:true}),{check:'voice media'});
 failAt=calls+1;
 app=await manage({...options,verifyOnStart:true,env:{...env,WILLOWBROOK_VPS_RELAY:'1'}});
 assert.match(app.status().message,/Local voice failed/);
 assert.equal((await fetch(url()+'/ready')).status,200);
 assert.equal((await fetch(url()+'/voice-ready')).status,503);
 await login('parent');
 await app.close();app=null;
 console.log('PASS local relay startup failure leaves game available, external configuration fails closed');
 edge=await testEdge(root,port);
 app=await manage({...options,env:{...env,WILLOWBROOK_VOICE_URL:'wss://voice.example.test'},port,origin:edge.origin,source:copy.source,verifyOnStart:true});
 const account=await request('login',{username:'family_owner',password:replacement});
 owner={cookie:account.cookie,'x-willowbrook-csrf':account.data.csrf};
 await command('check');
 edge.drop=edge.count+1;
 await command('install');
 assert.match(app.status().message,/player sign-in.*unchanged/);
 edge.drop=edge.count+3;
 await command('install');
 assert.match(app.status().message,/player sign-in.*restored and verified/);
 assert.equal(app.status().version,'1');
 assert.equal(await play(),balance);
 console.log('PASS HTTPS, WSS outage before and during switch, verified recovery and player login');
 console.log('PASS owner-only updates, idle gate, download rejection, voice permission, restore with current saves, failed boot, restart');
}finally{
 ws?.terminate();edge?.dispose();relay?.kill();await app?.close();await rm(root,{recursive:true,force:true,maxRetries:5});
}
