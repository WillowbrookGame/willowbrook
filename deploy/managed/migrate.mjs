// SPDX-License-Identifier: MIT
import {readFile,writeFile,mkdir,cp,lstat,realpath} from 'node:fs/promises';
import {join,resolve,isAbsolute,relative,sep} from 'node:path';
import {randomUUID} from 'node:crypto';
import {parseEnv} from 'node:util';
import {pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';
import {check,stage,digest} from './releases.mjs';
import {manage} from './manager.mjs';

const wallet='preview-accounts-v1.json';
const allowed=new Set(['HTTPS_ORIGIN','PORT','NEIGHBORHOODS','CHAT','VOICE_POLICY','VOICE_SECRET_FILE',
 'VOICE_KEY','VOICE_URL','CHECK_BROWSER','PAINTBALL_EXE','PAINTBALL_PROJECT','MANAGED_PAINTBALL'].map(k=>'WILLOWBROOK_'+k));

// Only the operator running the installer can select a source. The source
// stays intact and the new active pointer is published last, after verification.
export async function migrate({home,from,settings,source,key,media}){
 const dir=await realpath(from);
 const config=await readFile(settings,'utf8');
 const env=parseEnv(config);
 assert(Object.keys(env).every(k=>allowed.has(k)),'Unexpected server setting');
 const origin=env.WILLOWBROOK_HTTPS_ORIGIN||null;
 const port=Number(env.WILLOWBROOK_PORT);
 assert(Number.isInteger(port)&&port>=1024&&port<=65535,'Specify the existing server port');
 assert(Object.hasOwn(env,'WILLOWBROOK_HTTPS_ORIGIN'),'Specify the HTTPS origin or explicitly set it empty for local use');
 assert(Object.hasOwn(env,'WILLOWBROOK_VOICE_POLICY'),'Specify the policy or explicitly set it empty for voice off');
 const policy=env.WILLOWBROOK_VOICE_POLICY,secret=env.WILLOWBROOK_VOICE_SECRET_FILE;
 if(policy)assert(isAbsolute(policy)&&secret&&isAbsolute(secret)&&env.WILLOWBROOK_VOICE_URL&&env.WILLOWBROOK_VOICE_KEY,'Provide all existing voice settings');
 const current=await check(key,source);
 if(env.WILLOWBROOK_MANAGED_PAINTBALL){
  assert(env.WILLOWBROOK_MANAGED_PAINTBALL==='1'&&!env.WILLOWBROOK_PAINTBALL_EXE&&!env.WILLOWBROOK_PAINTBALL_PROJECT);
  assert.equal(current.paintball,current.revision,'Use a qualified Paintball release');
 }
 const parent=await realpath(resolve(home,'..'));
 const path=relative(dir,parent);
 assert(isAbsolute(path)||path==='..'||path.startsWith('..'+sep),'Keep the new household outside the source saves');
 await mkdir(home,{mode:0o700});
 await stage(home,current,source);
 const root=join(home,'releases',current.sha256);
 const {claimDeskWriter,deskLockName,requireDeskOptIn,validateFamilyDeskState}=await import(pathToFileURL(join(root,'game/network/browser/family_desk_preview.mjs')));
 requireDeskOptIn(join(dir,'.willowbrook-family-desk-opt-in'),dir);
 assert((await lstat(join(dir,deskLockName))).isFile(),'Use a stopped Family Desk server with a writer lock');
 const release=claimDeskWriter(dir);
 try{
  const data='willowbrook-family-desk-'+randomUUID(),dest=join(home,data);
  const before=await digest(join(dir,wallet));
  const snapshot=JSON.parse(await readFile(join(dir,wallet),'utf8'));
  validateFamilyDeskState(snapshot);
  assert(snapshot.familyDesk?.owner,'A Family Desk owner is required');
  await cp(dir,dest,{recursive:true,force:false,errorOnExist:true,filter:async path=>{
   if(path===join(dir,deskLockName))return false;
   const info=await lstat(path);
   assert(info.isDirectory()||info.isFile(),'Links and special files cannot be migrated');
   return true;
  }});
  assert.equal(await digest(join(dest,wallet)),before);
  await writeFile(join(home,'publisher.pem'),key,{flag:'wx'});
  await writeFile(join(home,'server.env'),config,{mode:0o600,flag:'wx'});
  const state={current,data,highest:Number(current.version),remote:{origin,port,voice:!!policy}};
  return await manage({home,port,origin,env,media,migration:{state,snapshot}});
 }finally{release();}
}
