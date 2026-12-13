
import {mkdir,readdir,readFile,realpath,lstat,unlink,writeFile} from 'node:fs/promises';
import {basename,dirname,isAbsolute,join,relative,sep,resolve} from 'node:path';
import {claimDeskWriter,deskLockName,validateFamilyDeskState} from './family_desk_preview.mjs';

const marker='willowbrook-godot-local-account-preview-v1\n';
const contains=(dir,child)=>{
 const r=relative(dir,child);
 return !r||(!isAbsolute(r)&&r!=='..'&&!r.startsWith('..'+sep));
};

// Resolve existing parents before mkdir or writer creation, including junctions.
async function canonicalCandidate(target){
 try{return await realpath(target);}
 catch(error){
  const parent=dirname(target);
  if(error.code!=='ENOENT'||parent===target)throw error;
  return join(await canonicalCandidate(parent),basename(target));
 }
}
export async function validatePreviewDirectory({accountsDir,source,projectRoot=null,site}){
 if(typeof accountsDir!=='string'||!isAbsolute(accountsDir))throw Error('Use an absolute path for the separate account preview data folder.');
 const target=resolve(accountsDir);
 const protectedRoots=await Promise.all([source,projectRoot,site].filter(Boolean).map(p=>realpath(p)));
 for(const candidate of [target,await canonicalCandidate(target)]){
  if(protectedRoots.some(root=>contains(root,candidate)||contains(candidate,root)))throw Error('Account preview data must be outside the project, runtime source and static preview.');
 }
 return target;
}

async function inspectAccounts(dir,{makeStore,seeds=[],seedLimit=16,allowEmpty=false,parentDeskEnabled=false}){
 const markerFile=join(dir,'.willowbrook-preview-store');
 const listing=await readdir(dir);
 const names=parentDeskEnabled?listing.filter(n=>!['.willowbrook-family-desk-opt-in',deskLockName].includes(n)):listing;
 if(names.includes('.willowbrook-family-desk-writer'))throw Error('Legacy Family Desk writer lock found. Verify the older server has stopped before removing it.');
 if(names.length&&(!names.includes('.willowbrook-preview-store')||await readFile(markerFile,'utf8')!==marker))throw Error('Use a new empty preview data folder; an existing non-preview store was not opened.');
 const primary='preview-accounts-v1.json',backup=primary+'.bak';
 const temps=[primary+'.tmp',backup+'.tmp'];
 for(const name of names){
  if(!['.willowbrook-preview-store',primary,backup,...temps,'backups'].includes(name))throw Error('Account preview folder contains unrelated files.');
  const info=await lstat(join(dir,name));
  if(info.isSymbolicLink())throw Error('Unexpected link in the preview account folder.');
  if(name!=='backups'&&!info.isFile())throw Error('Expected a regular file in the preview account folder.');
 }
 if(!names.includes(primary)&&(names.includes(backup)||names.includes(backup+'.tmp')))throw Error('Missing primary account save; preserve files and restore backup.');
 const file=join(dir,primary);
 const store=makeStore(file);
 validateFamilyDeskState(store.state);
 if(!Array.isArray(seeds)||seeds.length>seedLimit||!Number.isSafeInteger(seedLimit)||seedLimit<1||seedLimit>64)throw Error('Invalid disposable account seed list.');
 const empty=!Object.keys(store.state.profiles).length;
 if(empty&&!seeds.length&&!allowEmpty)throw Error('Provide disposable preview accounts at first startup via WILLOWBROOK_PREVIEW_ACCOUNTS.');
 if(empty&&seeds.length){
  const names=new Set();
  for(const seed of seeds){
   const user=typeof seed?.username==='string'?seed.username.toLowerCase().trim():'';
   if(!/^[a-z0-9_-]{3,20}$/.test(user)||names.has(user)||typeof seed.password!=='string'||seed.password.length<6||seed.password.length>100)throw Error('Use distinct disposable preview usernames and passwords.');
   names.add(user);
  }
 }
 return {store,file,seeds:empty?seeds:[],markerFile:names.length?null:markerFile,temps:temps.filter(name=>names.includes(name))};
}

export async function openPreviewAccounts(options){
 const target=await validatePreviewDirectory(options);
 await mkdir(target,{recursive:true});
 const dir=await realpath(target);
 await validatePreviewDirectory({...options,accountsDir:dir});
 let releaseWriter=()=>{};
 if(options.parentDeskEnabled){
  // Preflight older stores before creating the permanent lock file. Always
  // read again under the reservation so a competing writer cannot race us.
  if(!(await readdir(dir)).includes(deskLockName))await inspectAccounts(dir,options);
  releaseWriter=claimDeskWriter(dir);
 }
 try{
  const store=await initializeAccounts(dir,options);
  return Object.assign(store,{releaseWriter});
 }catch(error){
  releaseWriter();
  throw error;
 }
}

async function initializeAccounts(dir,options){
 const {store,file,seeds,markerFile,temps}=await inspectAccounts(dir,options);
 if(markerFile)await writeFile(markerFile,marker,{flag:'wx',mode:0o600});
 for(const temp of temps)await unlink(join(dir,temp));
 if(seeds.length){
  store.setSettings({registrationEnabled:true,chatEnabled:false});
  for(const seed of seeds){
   const result=store.auth({type:'register',username:seed.username,password:seed.password});
   if(result.error)throw Error('Could not create a disposable preview account.');
   store.logout(result.session);
  }
 }
 store.setSettings({registrationEnabled:false,chatEnabled:false});
 return Object.assign(store,{accountFile:file});
}

