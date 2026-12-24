// SPDX-License-Identifier: MIT
import {readFile,writeFile,mkdir,rename,cp,access} from 'node:fs/promises';
import {join,isAbsolute} from 'node:path';
import {pathToFileURL} from 'node:url';
import {randomUUID} from 'node:crypto';
import {DatabaseSync} from 'node:sqlite';
import {get} from 'node:http';
import assert from 'node:assert/strict';
import {isDeepStrictEqual} from 'node:util';
import {check,stage,verifyTree,digest} from './releases.mjs';
import {verifyService} from './verify.mjs';
import {packagedWorker,checkRounds} from './worker.mjs';

const marker='.willowbrook-family-desk-opt-in',wallet='preview-accounts-v1.json';
const json=async file=>JSON.parse(await readFile(file,'utf8'));
const load=(pkg,name)=>import(pathToFileURL(join(pkg,'game/network/browser',name+'.mjs')));
const fresh=()=>'willowbrook-family-desk-'+randomUUID();
function health(port,origin){
 return new Promise((ok,fail)=>{
  const headers=origin?{host:new URL(origin).host}:{};
  const req=get({host:'127.0.0.1',port,path:'/health',headers,signal:AbortSignal.timeout(5000)},res=>{
   let body='';
   res.on('data',chunk=>{body+=chunk;});
   res.on('error',fail);
   res.on('end',()=>{
    try{assert(res.statusCode===200&&JSON.parse(body).ok);ok();}
    catch(e){fail(e);}
   });
  });
  req.on('error',fail);
 });
}
async function commit(home,state){
 const temp=join(home,randomUUID()+'.tmp');
 await writeFile(temp,JSON.stringify(state),{mode:0o600,flag:'wx',flush:true});
 await rename(temp,join(home,'active.json'));
}
export async function install({home,key,source,username,password}){
 // Only initialize a new folder. An existing installation is never reseeded.
 await mkdir(home,{mode:0o700});
 const current=await check(key,source);
 await stage(home,current,source);
 const pkg=join(home,'releases',current.sha256);
 const data=fresh(),dir=join(home,data);
 await mkdir(dir,{mode:0o700});
 await writeFile(join(dir,marker),'willowbrook-local-family-desk-v1\n',{flag:'wx',mode:0o600});
 const {selectRuntime}=await load(pkg,'runtime_source');
 const runtime=await selectRuntime();
 const {makeStore,characters}=await runtime.load('world-store.mjs');
 const {openPreviewAccounts}=await load(pkg,'preview_accounts');
 const {createFamilyDesk}=await load(pkg,'family_desk_preview');
 const accounts=await openPreviewAccounts({accountsDir:dir,source:runtime.root,site:null,makeStore,allowEmpty:true,parentDeskEnabled:true});
 try{
  createFamilyDesk({accounts,accountFile:accounts.accountFile,makeStore,characters}).bootstrapOwner(username,password);
 }finally{accounts.releaseWriter();}
 await writeFile(join(home,'publisher.pem'),key,{flag:'wx'});
 await commit(home,{current,data,highest:Number(current.version)});
}

function reserve(home){
 const lock=new DatabaseSync(join(home,'manager.sqlite'));
 try{lock.exec('BEGIN IMMEDIATE');}catch(e){
  lock.close();
  if(e.code==='ERR_SQLITE_ERROR'&&e.errcode===5){
   throw Object.assign(Error('This Willowbrook household is already in use.'),{code:'HOUSEHOLD_BUSY'});
  }
  throw e;
 }
 return lock;
}

// Advisory only. The reset always acquires its own exclusive lock again.
export function recoveryReady(home){
 try{reserve(home).close();return true;}
 catch(e){if(e.code==='HOUSEHOLD_BUSY')return false;throw e;}
}

// Local launcher only. Never expose a password reset action on the game server.
export async function recoverOwner(home,password){
 const lock=reserve(home);
 try{
  const state=await json(join(home,'active.json'));
  assert.match(state.data,/^willowbrook-family-desk-[a-f0-9-]+$/);
  const pkg=join(home,'releases',state.current.sha256),dir=join(home,state.data);
  await verifyTree(pkg,state.current);
  const {selectRuntime}=await load(pkg,'runtime_source');
  const {makeStore,characters}=await (await selectRuntime()).load('world-store.mjs');
  const {createFamilyDesk,requireDeskOptIn,claimDeskWriter}=await load(pkg,'family_desk_preview');
  requireDeskOptIn(join(dir,marker),dir);
  const release=claimDeskWriter(dir);
  try{
   const before=await json(join(dir,wallet));
   const username=before.familyDesk.owner.username;
   // Use the installed version's own password checks and credential format.
   const scratch=makeStore(null);
   createFamilyDesk({accounts:scratch,accountFile:join(dir,wallet),makeStore,characters}).bootstrapOwner(username,password);
   const data=fresh(),copy=join(home,data);
   await cp(dir,copy,{recursive:true,force:false,errorOnExist:true,filter:p=>p!==join(dir,'.willowbrook-family-desk-lock.sqlite')});
   const file=join(copy,wallet);
   const next=structuredClone(before);
   next.familyDesk.owner=scratch.state.familyDesk.owner;
   await writeFile(file,JSON.stringify(next),{flush:true,mode:0o600});
   assert.deepEqual(await json(file),next);
   const desk=createFamilyDesk({accounts:makeStore(file),accountFile:file,makeStore,characters});
   assert.equal(desk.login(username,password).actor.role,'owner');
   await commit(home,{...state,data});
  }finally{release();}
 }finally{lock.close();}
}

export async function manage({home,source,port=24863,origin=null,env=process.env,media,verifyOnStart=false,migration=null}){
 // Keep the process reservation through the entire swap, including server.close().
 const lock=reserve(home);
 let state,key,app,offer,job,maintenance=true,message='Check for a new version.',busy=false,checked=false;
 const pkg=release=>join(home,'releases',release.sha256);
 const saves=s=>join(home,s.data);
 let policy=env.WILLOWBROOK_VOICE_POLICY,degraded=false;
 const bundled=env.WILLOWBROOK_MANAGED_PAINTBALL==='1';
 const voiceStamp=async()=>policy?[await digest(policy),env.WILLOWBROOK_VOICE_SECRET_FILE?await digest(env.WILLOWBROOK_VOICE_SECRET_FILE):null]:[];
 const verify=(s,instance)=>verifyService({root:pkg(s.current),home,origin,app:instance,controls,voiceConfig:instance.voiceConfig,env,media});
 const controls={
  get maintenance(){return maintenance;},
  get voiceReady(){return !maintenance&&app?.mediaVerified===true;},
  status:()=>({version:state.current.version,available:offer?.version,notes:offer?.notes,previous:state.previous?.version,
   players:app.connections(),busy,message,checked}),
  request(op){
   if(degraded){message='Voice is unavailable. Repair the local relay and restart before updating.';return false;}
   if(busy||maintenance||!['check','install','restore'].includes(op))return false;
   const target=op==='install'?offer:state.previous;
   if(op!=='check'&&(!target||app.connections()))return false;
   busy=true;
   message=op==='check'?'Looking for updates…':'Checking the release and preparing your backup…';
   job=new Promise(resolve=>setImmediate(resolve)).then(async()=>{
    if(op==='check'){
     offer=null;checked=true;
     const next=await check(key,source);
     if(Number(next.version)>=state.highest&&Number(next.version)>Number(state.current.version))offer=next;
     message=offer?'Version '+offer.version+' is available.':'You’re up to date.';
    }else{
     if((bundled||env.WILLOWBROOK_PAINTBALL_PROJECT)&&target.paintball!==target.revision)
      throw Object.assign(Error('Missing qualified worker'),{check:'Paintball package'});
     if(op==='install')await stage(home,target,source);
     else await verifyTree(pkg(target),target);
     message='Checking player sign-in and voice before restarting…';
     await verify(state,app);
     if(app.connections()){message='Someone joined. Try again when everyone has left.';return;}
     await swap(target);
    }
   }).catch(e=>{
    if(e.recoveryFailed)message='Recovery needs attention. Check the server window before trying again.';
    else if(e.check)message='The '+e.check+' check failed. '+(e.restored?'Previous version restored and verified.':'The current version is unchanged.');
    else message=op==='check'?'Could not check for updates. Try again later.':'Update stopped. Your previous version and saves are still in use.';
    console.error('Willowbrook '+op+' stopped:',e.check??e.code??e.name);
   }).finally(()=>{busy=false;});
   return true;
  }
 };
 async function boot(s){
  const root=pkg(s.current),dir=saves(s);
  const {startLocalServer}=await load(root,'server');
  const {voiceConfigFromEnv}=await load(root,'family_voice');
  const voiceConfig=voiceConfigFromEnv(policy,env);
  if(policy){
   assert(voiceConfig?.secret?.length>=32&&/^[A-Za-z0-9_-]{3,128}$/.test(voiceConfig.key??''));
   const relay=new URL(voiceConfig.url);
   assert(relay.origin===voiceConfig.url&&(relay.protocol==='wss:'||
    (relay.protocol==='ws:'&&['127.0.0.1','localhost'].includes(relay.hostname))));
   await access(policy);
  }
  if(bundled)assert.equal(s.current.paintball,s.current.revision,'This release has no verified Paintball worker');
  const qualified=bundled||!!(env.WILLOWBROOK_PAINTBALL_PROJECT&&s.current.paintball===s.current.revision);
  const {exe,project}=qualified?await packagedWorker(root,s.current.revision):
   {exe:env.WILLOWBROOK_PAINTBALL_EXE,project:env.WILLOWBROOK_PAINTBALL_PROJECT};
  if(exe||project){
   assert(exe&&project&&isAbsolute(exe)&&isAbsolute(project),'Specify absolute worker and project paths');
   await access(exe);await access(join(project,'project.godot'));
   if(!qualified)assert.equal((await readFile(join(project,'BUILD-REVISION'),'utf8')).trim(),s.current.revision,'Mismatched legacy worker');
  }
  const instance=await startLocalServer({port,accountsDir:dir,webRoot:join(root,'web-export'),parentDeskFile:join(dir,marker),
   enablePaintballLobbyTransport:!!exe,paintballWorker:exe?{exe,project}:null,
   onWorkerLost:()=>{
    if(qualified&&!maintenance){
     console.error('Paintball worker lost. Restarting the managed server.');
     maintenance=true;process.exitCode=1;void instance.close();
    }
   },
   enableWeather:true,enableHomeVisits:true,enableHideSeek:true,enableNeighborhoods:env.WILLOWBROOK_NEIGHBORHOODS==='1',
   privateHttpsOrigin:origin,voiceConfig,chatEnabled:env.WILLOWBROOK_CHAT==='1',updates:controls});
  try{
   assert.equal(typeof instance.connections,'function');
   if(exe)assert(instance.paintballWorkerPid,'Paintball worker unavailable');
   if(exe)await checkRounds(instance.worker);
   await health(instance.address.port,origin);
   instance.voiceConfig=voiceConfig;
   return instance;
  }catch(e){await instance.close();throw e;}
 }
 async function swap(target){
  // No await between the final connection check and closing admission.
  maintenance=true;
  const old=state,next={...old,current:target,data:fresh(),previous:old.current,highest:Math.max(old.highest,Number(target.version))};
  let candidate;
  try{
   await app.close();
   const before=await voiceStamp();
   const latest=await json(join(saves(old),wallet));
   await cp(saves(old),saves(next),{recursive:true,force:false,errorOnExist:true});
   candidate=await boot(next);
   await verify(next,candidate);
   if(candidate.worker)assert(candidate.worker.healthy(),'Paintball worker unavailable');
   // Reject migrations that silently discard or rewrite existing family data.
   assert(isDeepStrictEqual(await json(join(saves(next),wallet)),latest),'Candidate changed household data');
   assert.deepEqual(await voiceStamp(),before);
   await commit(home,next);
   state=next;app=candidate;offer=null;
   message='Version '+target.version+' is running. Your previous version is available under Recovery.';
  }catch(e){
   try{
    if(candidate)await candidate.close();
    app=await boot(old);
    await verify(old,app);
    if(app.worker)assert(app.worker.healthy(),'Recovered Paintball worker unavailable');
    e.restored=true;
   }catch{
    e.recoveryFailed=true;
    console.error('Could not verify recovery. Check the previous server, network and voice relay.');
   }
   throw e;
  }finally{maintenance=false;}
 }
 try{
  state=migration?.state??await json(join(home,'active.json'));
  if(state.remote){
   assert.equal(origin,state.remote.origin,'Restore the configured HTTPS origin');
   assert.equal(port,state.remote.port,'Restore the configured port');
   if(state.remote.voice)assert(policy,'Restore the voice configuration');
  }
  key=await readFile(join(home,'publisher.pem'));
  await verifyTree(pkg(state.current),state.current);
  try{
   app=await boot(state);
   if(verifyOnStart||migration)await verify(state,app);
  }catch(error){
   // Only the optional same-machine relay can degrade at cold start.
   // Never waive candidate, restore, migration or external relay checks.
   if(migration||!verifyOnStart||!policy||env.WILLOWBROOK_VPS_RELAY!=='1'||
      (app&&!error.check?.startsWith('voice')))throw error;
   if(app)await app.close();
   app=null;
   console.error('Local voice failed during '+(error.check||'configuration')+'. Starting the game without voice. Check the relay and retry setup.');
   degraded=true;policy=null;checked=true;
   message='Local voice failed. Repair the relay and restart before updating.';
   app=await boot(state);
   await verify(state,app);
  }
  if(app.worker)assert(app.worker.healthy(),'Paintball worker unavailable');
  if(migration){
   assert(isDeepStrictEqual(await json(join(saves(state),wallet)),migration.snapshot),'Migration changed household data');
   await commit(home,state);
  }
  maintenance=Boolean(migration);
 }catch(e){if(app)await app.close();lock.close();throw e;}
 return {get address(){return app.address;},get workerPid(){return app.paintballWorkerPid;},status:controls.status,idle:()=>job,
  async close(){await job;maintenance=true;await app.close();lock.close();}};
}
