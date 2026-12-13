// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {once} from 'node:events';
import {randomBytes} from 'node:crypto';
import {mkdtemp,writeFile,readFile,copyFile,unlink,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {setTimeout as wait} from 'node:timers/promises';
import {startLocalServer} from './server.mjs';
import {openPreviewAccounts} from './preview_accounts.mjs';
import {createFamilyDesk} from './family_desk_preview.mjs';
import {selectRuntime} from './runtime_source.mjs';

const runtime=await selectRuntime(),{WebSocket}=runtime.webSockets();
const {makeStore,characters}=await runtime.load('world-store.mjs');
const dir=await mkdtemp(join(tmpdir(),'willowbrook-family-desk-voice-test-'));
const staticDir=await mkdtemp(join(tmpdir(),'willowbrook-voice-desk-ui-'));
const policy=join(staticDir,'..',randomBytes(12).toString('hex')+'.json');
const marker=join(dir,'.willowbrook-family-desk-opt-in'),file=join(dir,'preview-accounts-v1.json');
const pass=()=>randomBytes(16).toString('hex');
const ownerPass=pass(),parentPass=pass(),aPass=pass(),bPass=pass(),cPass=pass();
const key='desk_test_key',secret=pass()+pass(),sessions=[];
const relay=createServer((req,res)=>{req.resume();res.end('{}');});
relay.listen(0,'127.0.0.1');await once(relay,'listening');
const voiceConfig={file:policy,url:'ws://127.0.0.1:'+relay.address().port,key,secret};
let app,browser;
const rule=(settings={})=>writeFile(policy,JSON.stringify({version:1,enabled:true,rooms:{family_pilot:['pilot_one']},...settings}));
const start=()=>startLocalServer({port:0,accountsDir:dir,parentDeskFile:marker,voiceConfig,webRoot:staticDir});
const base=()=> 'http://127.0.0.1:'+app.address.port;
const req=async(route,body,auth={},more={})=>{
 const r=await fetch(base()+'/api/family-desk/'+route,{
  method:body===undefined?'GET':'POST',
  headers:{'x-willowbrook-desk':'1',...(body===undefined?{}:{'content-type':'application/json',origin:base()}),
   ...(auth.cookie?{cookie:auth.cookie,'x-willowbrook-csrf':auth.csrf}:{}),...more},
  body:body===undefined?undefined:JSON.stringify(body)
 });
 return {code:r.status,json:await r.json(),cookie:r.headers.get('set-cookie')?.split(';')[0]};
};
async function desk(username,password){
 const r=await req('login',{username,password});
 assert.equal(r.code,200);
 return {cookie:r.cookie,csrf:r.json.csrf};
}
async function play(username,password){
 const ws=new WebSocket(base().replace('http','ws')+'/play',{origin:base()});sessions.push(ws);
 const rows=[];
 ws.on('message',payload=>rows.push(JSON.parse(payload)));
 await once(ws,'open');
 const send=m=>ws.send(JSON.stringify(m));
 const get=async predicate=>{
  for(let i=0;i<350;i++){
   const n=rows.findIndex(predicate);
   if(n>=0)return rows.splice(n,1)[0];
   await wait(20);
  }
  throw Error('Expected voice or game packet did not arrive for '+username);
 };
 const action=action=>send({type:'voice',action}), packet=(action,extra=()=>true)=>get(x=>x.type==='voice'&&x.action===action&&extra(x));
 send({type:'login',username,password});
 const welcome=await get(m=>m.type==='welcome');
 return {ws,action,packet,welcome,get};
}
const room=t=>JSON.parse(Buffer.from(t.token.split('.')[1],'base64url')).video.room;
const perms=(player,voiceEnabled,actor,more)=>req('player-permissions',{id:player.id,voiceEnabled},actor,more);
try{
 for(const name of ['parent.html','family-desk.js','family-desk.css'])await copyFile(fileURLToPath(new URL('../../../browser-preview/'+name,import.meta.url)),join(staticDir,name));
 await writeFile(marker,'willowbrook-local-family-desk-v1\n');
 await rule();
 const accounts=await openPreviewAccounts({accountsDir:dir,source:runtime.root,site:null,makeStore,allowEmpty:true,parentDeskEnabled:true});
 const setup=createFamilyDesk({accounts,accountFile:file,makeStore,characters});
 setup.bootstrapOwner('desk_owner',ownerPass);
 const o=setup.login('desk_owner',ownerPass).actor;
 const parentInvite=setup.action('invite-parent',o,{username:'desk_parent'});
 setup.action('redeem-parent',null,{code:parentInvite.code,password:parentPass});
 const p=setup.login('desk_parent',parentPass).actor;
 const create=(actor,nickname,password)=>setup.action('create-player',actor,{nickname,password,avatar:'male-a'}).player;
 const a=create(o,'pilot_one',aPass),b=create(o,'pilot_two',bPass),c=create(p,'other_player',cPass);
 accounts.releaseWriter();
 app=await start();
 let owner=await desk('desk_owner',ownerPass),parent=await desk('desk_parent',parentPass);
 assert.equal((await perms(b,true,owner)).code,409,'Operator must opt into Parent Desk voice');
 assert.equal((await req('state',undefined,owner)).json.players.find(x=>x.id===a.id).voiceEnabled,undefined);
 const aGame=await play('pilot_one',aPass),bGame=await play('pilot_two',bPass),cGame=await play('other_player',cPass);
 assert.equal(aGame.welcome.voiceEnabled,true,'Prior operator list still works unchanged');
 assert.notEqual(bGame.welcome.voiceEnabled,true);
 await rule({deskRoom:'family_pilot'});
 await wait(1200);
 const roster=(await req('state',undefined,owner)).json.players;
 assert.equal(roster.find(x=>x.id===a.id).voiceEnabled,true,'Existing voice opt-in stays on');
 assert.equal(roster.find(x=>x.id===b.id).voiceEnabled,false,'New players default off');
 assert.equal((await perms(b,true,{})).code,401);
 assert.equal((await perms(b,true,parent)).code,404,'Parent must own this player');
 assert.equal((await perms(c,true,owner)).code,404,'Owner desk cannot edit another household’s player');
 assert.equal((await perms(b,true,owner,{'x-willowbrook-csrf':'wrong'})).code,403);
 assert.equal((await perms(b,'true',owner)).code,400);
 await writeFile(file+'.tmp','synthetic failed save',{flag:'wx'});
 try{
  assert.equal((await perms(b,true,owner)).code,503);
  assert.equal((await req('state',undefined,owner)).json.players.find(x=>x.id===b.id).voiceEnabled,false);
 }finally{await unlink(file+'.tmp');}
 const [pwPath,exe]=process.argv.slice(2);
 let ui,bToggle;
 if(pwPath&&exe){
  const {chromium}=await import(pathToFileURL(pwPath).href);
  browser=await chromium.launch({headless:true,executablePath:exe});
  ui=await browser.newPage({viewport:{width:820,height:600}});
  await ui.goto(base()+'/parent.html');
  await ui.locator('#login input[name=username]').fill('desk_owner');
  await ui.locator('#login input[name=password]').fill(ownerPass);
  await ui.getByRole('button',{name:'Open Parent Desk'}).click();
  bToggle=ui.getByRole('switch',{name:'Voice Chat for pilot_two'});
  await bToggle.waitFor();
  assert.equal(await bToggle.getAttribute('aria-checked'),'false');
  await bToggle.click();
  await ui.getByRole('switch',{name:'Voice Chat for pilot_two',checked:true}).waitFor();
  owner={}; // Signing into the UI replaces the old owner session.
 }else assert.equal((await perms(b,true,owner)).code,200);
 assert.equal((await perms(c,true,parent)).code,200);
 const requests=[aGame,bGame,cGame].map(async p=>{p.action('join');return room(await p.packet('credential'));});
 const [aRoom,bRoom,cRoom]=await Promise.all(requests);
 assert.equal(aRoom,bRoom,'The original pilot and opted-in players share the intended room');
 assert.notEqual(aRoom,cRoom,'Different households do not automatically share voice');
 if(ui){
  await bToggle.click();
  await ui.getByRole('switch',{name:'Voice Chat for pilot_two',checked:false}).waitFor();
 }else assert.equal((await perms(b,false,owner)).code,200);
 await bGame.packet('stop');
 await bGame.packet('availability',m=>m.available===false);
 await aGame.packet('stop');
 assert.equal(bGame.ws.readyState,WebSocket.OPEN,'Voice off leaves gameplay connected');
 await bGame.get(m=>m.type==='world');
 bGame.action('join');await bGame.packet('stop');
 await wait(2100);aGame.action('join');
 assert.notEqual(room(await aGame.packet('credential')),bRoom,'Remaining players get a new room on removal');
 let saved=JSON.parse(await readFile(file,'utf8'));
 assert.equal(saved.familyDesk.children[b.id].voiceEnabled,false);
 assert.equal(saved.familyDesk.children[b.id].chatEnabled,false,'Voice does not alter text chat');
 await app.close();app=null;
 app=await start();
 owner=await desk('desk_owner',ownerPass);
 assert.equal((await req('state',undefined,owner)).json.players.find(x=>x.id===b.id).voiceEnabled,false);
 assert.equal((await perms(a,false,owner)).code,200,'Explicit off overrides the old operator list');
 const shut=(await req('state',undefined,owner)).json.players.find(x=>x.id===a.id);
 assert.equal(shut.voiceEnabled,false);
 await rule({enabled:false,deskRoom:'family_pilot'});
 await wait(1200);
 assert.equal((await perms(b,true,owner)).code,409,'Desk cannot override server voice off');
 console.log('PASS Parent Desk voice: default off, prior pilot preserved, operator gate, scoped permissions and CSRF, failed save, isolated households, voice-only removal, room rotation, restart persistence'+(ui?', and actual browser toggle.':'.'));
}finally{
 await browser?.close();
 for(const s of sessions)s.terminate();
 await app?.close();
 relay.closeAllConnections();
 await new Promise(resolve=>relay.close(resolve));
 await Promise.all([rm(dir,{recursive:true,force:true}),rm(staticDir,{recursive:true,force:true}),rm(policy,{force:true})]);
}
