// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {renameSync} from 'node:fs';
import {mkdtemp,rm,writeFile,mkdir} from 'node:fs/promises';
import {ServerResponse} from 'node:http';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {gzipSync} from 'node:zlib';
import {startLocalServer} from './server.mjs';

const root=await mkdtemp(join(tmpdir(),'willowbrook-sidecar-'));
const name='index.wasm',source=join(root,name),side=join(root,'.gzip',name+'.gz');
const data=Buffer.alloc(128*1024,7),other=Buffer.alloc(data.length,8);
const good=gzipSync(data),stale=gzipSync(other);
const tag=bytes=>'W/"sha256-'+createHash('sha256').update(bytes).digest('hex')+'"';
const original=ServerResponse.prototype.writeHead;
let app;
try{
 await mkdir(join(root,'.gzip'));
 await writeFile(source,data);
 await writeFile(side,good);
 await writeFile(side+'.next',stale);
 app=await startLocalServer({port:0,webRoot:root});
 const base='http://127.0.0.1:'+app.address.port+'/';
 const get=(encoding='gzip',etag,method='GET')=>fetch(base+name,{
  method,headers:{'accept-encoding':encoding,...(etag?{'if-none-match':etag}:{})}
 });
 async function check(response,content,length,encoding='gzip'){
  assert.equal(response.status,200);
  assert.equal(response.headers.get('etag'),tag(content));
  assert.equal(response.headers.get('content-encoding'),encoding);
  assert.equal(response.headers.get('content-length'),length===null?null:String(length));
  assert.equal(response.headers.get('vary'),'Accept-Encoding');
  assert.equal(tag(Buffer.from(await response.arrayBuffer())),tag(content));
 }
 // Prime the verification cache, then replace just the sidecar after
 // selecting the cached representation but before streaming it.
 await check(await get(),data,good.length);
 let swapped=false;
 ServerResponse.prototype.writeHead=function(...args){
  if(!swapped&&this.req.url==='/'+name&&args[0]===200){
   renameSync(side,side+'.old');
   renameSync(side+'.next',side);
   swapped=true;
  }
  return original.apply(this,args);
 };
 await check(await get(),data,good.length);
 assert(swapped);
 await check(await get(),data,null); // Valid gzip, wrong payload.
 await check(await get('gzip;q=0, identity'),data,data.length,null);
 assert.equal((await get('identity',tag(data))).status,304);
 await writeFile(source,other);
 await check(await get('gzip',tag(data)),other,stale.length);
 const head=await get('gzip',null,'HEAD');
 assert.equal(head.headers.get('content-length'),String(stale.length));
 assert.equal((await head.arrayBuffer()).byteLength,0);
 await writeFile(side,'corrupt');
 await check(await get(),other,null);
 for(const dir of ['.gzip','%2egzip']){
  const r=await fetch(base+dir+'/'+name+'.gz');
  assert.equal(r.status,404);
  assert.equal(r.headers.get('cache-control'),'no-store');
 }
 console.log('PASS opened sidecar replacement, stale and corrupt fallback, validators, HEAD and privacy');
}finally{
 ServerResponse.prototype.writeHead=original;
 await app?.close();
 await rm(root,{recursive:true,force:true});
}
