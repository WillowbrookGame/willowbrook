// SPDX-License-Identifier: MIT
// node game/network/browser/benchmark_compression.mjs WEB_EXPORT
import assert from 'node:assert/strict';
import {mkdtemp,copyFile,readFile,rm,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {get} from 'node:http';
import {createHash} from 'node:crypto';
import {pipeline} from 'node:stream/promises';
import {createGunzip} from 'node:zlib';
import {precompress} from './game_compression.mjs';
import {startLocalServer} from './server.mjs';

const src=process.argv[2],root=await mkdtemp(join(tmpdir(),'wb-compress-'));
const app=await startLocalServer({port:0,webRoot:root});
const url='http://127.0.0.1:'+app.address.port+'/';
const names=['index.wasm','index.pck'],expected=new Map();
function request(name,encoding,tag){
 return new Promise((ok,fail)=>get(url+name,{headers:{'accept-encoding':encoding,...(tag?{'if-none-match':tag}:{})}},ok).on('error',fail));
}
async function check(name,encoding,side){
 const r=await request(name,encoding);
 assert.equal(r.statusCode,200);
 const gzip=encoding==='gzip';
 assert.equal(r.headers['content-encoding'],gzip?'gzip':undefined);
 assert.equal(r.headers.vary,'Accept-Encoding');
 let bytes=0,decoded=0;
 const hash=createHash('sha256');
 const count=async function*(chunks){for await(const b of chunks){bytes+=b.length;yield b;}};
 await pipeline(r,count,...(gzip?[createGunzip()]:[]),async chunks=>{
  for await(const b of chunks){decoded+=b.length;hash.update(b);}
 });
 if(side||!gzip)assert.equal(Number(r.headers['content-length']),bytes);
 else assert.equal(r.headers['content-length'],undefined);
 assert.equal(decoded,expected.get(name).length);
 assert.equal(hash.digest('hex'),expected.get(name).hash);
 const cached=await request(name,encoding,r.headers.etag);
 assert.equal(cached.statusCode,304);cached.resume();
 return bytes;
}
try{
 const config=JSON.parse((await readFile(join(src,'index.html'),'utf8')).match(/const GODOT_CONFIG = (.*);/)[1]);
 for(const name of names){
  await copyFile(join(src,name),join(root,name));
  const data=await readFile(join(root,name));
  assert.equal(config.fileSizes[name],data.length);
  expected.set(name,{length:data.length,hash:createHash('sha256').update(data).digest('hex')});
 }
 for(const phase of ['stream','first prepared','verified prepared']){
  if(phase==='first prepared')await precompress(root);
  const start=performance.now(),cpu=process.cpuUsage(),sizes=[];
  for(const name of names)sizes.push(await check(name,'gzip',phase!=='stream'));
  const used=process.cpuUsage(cpu);
  console.log({phase,sizes,ms:Math.round(performance.now()-start),combinedCpuMs:Math.round((used.user+used.system)/1000)});
 }
 for(const name of names){
  await check(name,'gzip;q=0, identity',true);
  const hidden=await request('.gzip/'+name+'.gz','identity');
  assert.equal(hidden.statusCode,404);hidden.resume();
  await writeFile(join(root,'.gzip',name+'.gz'),'bad');
  await check(name,'gzip',false);
 }
}finally{await app.close();await rm(root,{recursive:true,force:true});}
