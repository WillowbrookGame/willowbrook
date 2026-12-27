// SPDX-License-Identifier: MIT
import {createHash} from 'node:crypto';
import {createReadStream,createWriteStream,existsSync} from 'node:fs';
import {mkdir,open,realpath} from 'node:fs/promises';
import {join,dirname,basename,resolve} from 'node:path';
import {pipeline} from 'node:stream/promises';
import {createGzip,createGunzip} from 'node:zlib';
import {fileURLToPath} from 'node:url';

export async function precompress(root){
 const folder=join(root,'.gzip');
 await mkdir(folder);
 const files=['index.wasm','index.pck'];
 if(existsSync(join(root,'scuba.pck')))files.push('scuba.pck');
 for(const name of files){
  await pipeline(createReadStream(join(root,name)),createGzip({level:3}),
   createWriteStream(join(folder,name+'.gz'),{flags:'wx'}));
 }
}

async function matches(file,hash){
 const decoded=createHash('sha256');
 await pipeline(file.createReadStream({autoClose:false,start:0}),createGunzip(),decoded);
 return decoded.digest('hex')===hash;
}

// Compare against the digest of the already-open identity representation.
// The caller owns a successful handle through the end of the HTTP response.
const checked=new Map();
export async function compressedFile(path,hash){
 const candidate=join(dirname(path),'.gzip',basename(path)+'.gz');
 let file;
 try{
  if(await realpath(candidate)!==candidate)return null;
  file=await open(candidate,'r');
  const info=await file.stat({bigint:true});
  if(!info.isFile())return null;
  const key=[hash,info.dev,info.ino,info.size,info.mtimeNs,info.ctimeNs].join('/');
  let row=checked.get(path);
  if(row?.key!==key){
   if(checked.size>=8)checked.clear();
   row={key,valid:matches(file,hash)};
   checked.set(path,row);
  }
  if(!await row.valid)return null;
  const end=await file.stat({bigint:true});
  if(end.size!==info.size||end.mtimeNs!==info.mtimeNs||end.ctimeNs!==info.ctimeNs)return null;
  const result={file,info};
  file=null;
  return result;
 }catch{
  // Loose builds can omit, replace or invalidate a sidecar at any time.
  return null;
 }finally{await file?.close();}
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 if(!process.argv[2])throw Error('Pass a fresh web export directory');
 await precompress(process.argv[2]);
}
