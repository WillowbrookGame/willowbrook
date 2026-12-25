// SPDX-License-Identifier: MIT
// The publisher signs the exact archive and release notes. No URL, shell
// command, release path or key can be supplied by a Family Desk request.
import {createHash,verify} from 'node:crypto';
import {createReadStream,createWriteStream} from 'node:fs';
import {open,readFile,mkdir,mkdtemp,statfs,lstat,readdir,rm,rename} from 'node:fs/promises';
import {join,resolve} from 'node:path';
import {pipeline} from 'node:stream/promises';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';

const feed='https://github.com/WillowbrookGame/willowbrook/releases/latest/download/';
export const archiveName='willowbrook-family.tar.gz', manifestName='willowbrook-family.json';
export async function digest(path){
 const h=createHash('sha256');
 for await(const chunk of createReadStream(path))h.update(chunk);
 return h.digest('hex');
}
export function validate(meta){
 assert.equal(meta.format,1);
 assert(typeof meta.version==='string'&&/^[1-9]\d{0,7}$/.test(meta.version));
 assert.match(meta.revision,/^[0-9a-f]{40}$/);
 assert.match(meta.sha256,/^[0-9a-f]{64}$/);
 assert(Number.isSafeInteger(meta.bytes)&&meta.bytes>0&&meta.bytes<=512*1024*1024);
 assert(typeof meta.notes==='string'&&meta.notes.length<=1500);
 return meta;
}
async function* source(dir,name,limit){
 let stream;
 if(dir)stream=createReadStream(join(dir,name));
 else{
  const res=await fetch(feed+name,{signal:AbortSignal.timeout(300000),cache:'no-store'});
  if(!res.ok||!res.url.startsWith('https://'))throw Error('Release unavailable');
  stream=res.body;
 }
 let total=0;
 for await(const chunk of stream){
  total+=chunk.length;
  if(total>limit)throw Error('Release too large');
  yield chunk;
 }
}
export async function check(key,dir){
 const parts=[];
 for await(const chunk of source(dir,manifestName,16384))parts.push(chunk);
 const {payload,signature}=JSON.parse(Buffer.concat(parts));
 assert.equal(typeof payload,'string');
 assert(verify(null,Buffer.from(payload),key,Buffer.from(signature,'base64')),'Invalid release signature');
 return validate(JSON.parse(payload));
}
const portable=name=>name.split('/').every(p=>p&&!['.','..'].includes(p)&&!/[\\:\x00-\x1f]/.test(p));
export async function verifyTree(pkg,meta){
 assert.equal((await readFile(join(pkg,'BUILD-REVISION'),'utf8')).trim(),meta.revision);
 const sums=(await readFile(join(pkg,'SHA256SUMS'),'utf8')).trimEnd().split('\n');
 const gameDigests=new Map();
 const expected=new Set(['SHA256SUMS']);
 for(const line of sums){
  const file=line.slice(66);
  assert(portable(file)&&line.slice(64,66)==='  '&&!expected.has(file));
  expected.add(file);
  const hash=line.slice(0,64);
  if(['web-export/index.wasm','web-export/index.pck'].includes(file)){
   const handle=await open(join(pkg,file),'r');
   try{
    const info=await handle.stat({bigint:true});
    const h=createHash('sha256');
    for await(const chunk of handle.createReadStream({autoClose:false}))h.update(chunk);
    assert.equal(h.digest('hex'),hash);
    assert.equal((await handle.stat({bigint:true})).ctimeNs,info.ctimeNs);
    gameDigests.set(file.slice('web-export'.length),{hash,info});
   }finally{await handle.close();}
  }else assert.equal(await digest(join(pkg,file)),hash);
 }
 for(const entry of await readdir(pkg,{recursive:true,withFileTypes:true})){
  if(entry.isDirectory())continue;
  const path=join(entry.parentPath,entry.name);
  assert(entry.isFile()&&(await lstat(path)).nlink===1);
  const file=path.slice(resolve(pkg).length+1).replaceAll('\\','/');
  assert(expected.delete(file),'Unexpected release file');
 }
 assert.equal(expected.size,0);
 for(const file of ['index.html','index.js','index.pck','index.wasm','parent.html','family-desk.js','family-voice.js']){
  assert((await lstat(join(pkg,'web-export',file))).size>0);
 }
 const {verifyVoiceExport}=await import(pathToFileURL(join(pkg,'browser-preview/check-family-voice-release.mjs')));
 await verifyVoiceExport(join(pkg,'web-export'));
 return gameDigests;
}
export async function stage(home,meta,dir){
 const disk=await statfs(home);
 assert(disk.bavail*disk.bsize>meta.bytes*5+256*1024*1024,'Insufficient space');
 const dest=join(home,'releases',meta.sha256);
 await mkdir(join(home,'releases'),{recursive:true});
 const temp=await mkdtemp(join(home,'staging-'));
 try{
  const archive=join(temp,archiveName);
  await pipeline(source(dir,archiveName,meta.bytes),createWriteStream(archive,{flags:'wx'}));
  assert.equal((await lstat(archive)).size,meta.bytes);
  assert.equal(await digest(archive),meta.sha256);
  const tar=promisify(execFile);
  const {stdout}=await tar('tar',['-tzf',archive],{maxBuffer:4*1024*1024});
  for(const name of stdout.trimEnd().split(/\r?\n/)){
   assert(name.startsWith('willowbrook/')&&portable(name.replace(/\/$/,'')));
  }
  await tar('tar',['-xzf',archive,'-C',temp,'--no-same-owner','--no-same-permissions']);
  const pkg=join(temp,'willowbrook');
  const gameDigests=await verifyTree(pkg,meta);
  try{await rename(pkg,dest);return gameDigests;}
  catch(e){
   if(!['EEXIST','ENOTEMPTY','EPERM'].includes(e.code))throw e;
   return await verifyTree(dest,meta);
  }
 }finally{await rm(temp,{recursive:true,force:true});}
}
