import assert from 'node:assert/strict';
import {mkdtemp,rm,writeFile,rename} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {startLocalServer} from './server.mjs';

const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-download-'));
const app=await startLocalServer({webRoot,port:0});
try{
 const base='http://127.0.0.1:'+app.address.port;
 for(const [name,type] of [['index.wasm','application/wasm'],['index.pck','application/octet-stream']]){
  const file=join(webRoot,name),url=base+'/'+name;
  const data=Buffer.alloc(256*1024,42);
  await writeFile(file,data);
  const first=await fetch(url);
  assert.equal(first.headers.get('content-type'),type);
  assert.equal(first.headers.get('content-encoding'),'gzip');
  assert.equal(first.headers.get('vary'),'Accept-Encoding');
  assert.equal(first.headers.get('cache-control'),'private, no-cache');
  assert.deepEqual(Buffer.from(await first.arrayBuffer()),data);
  const tag=first.headers.get('etag');
  assert.ok(tag);
  const cached=await fetch(url,{headers:{'if-none-match':tag}});
  assert.equal(cached.status,304);
  assert.equal((await cached.arrayBuffer()).byteLength,0);
  const plain=await fetch(url,{headers:{'accept-encoding':'gzip;q=0, identity'}});
  assert.equal(plain.headers.get('content-encoding'),null);
  assert.equal(Number(plain.headers.get('content-length')),data.length);
  assert.deepEqual(Buffer.from(await plain.arrayBuffer()),data);
  // A newly extracted release changes inode and timestamps even for identical bytes.
  async function install(bytes,previousTag){
   await writeFile(file+'.next',bytes);
   await rename(file+'.next',file);
   return fetch(url,{headers:{'if-none-match':previousTag}});
  }
  const unchanged=await install(data,tag);
  console.log(name,'same bytes, new generation',unchanged.status);
  assert.equal(unchanged.status,304);
  assert.equal((await unchanged.arrayBuffer()).byteLength,0);
  const changed=await install(Buffer.alloc(data.length,43),tag);
  assert.equal(changed.status,200);
  assert.deepEqual(Buffer.from(await changed.arrayBuffer()),Buffer.alloc(data.length,43));
  const rollback=await install(data,changed.headers.get('etag'));
  assert.equal(rollback.status,200);
  assert.equal(rollback.headers.get('etag'),tag);
  assert.deepEqual(Buffer.from(await rollback.arrayBuffer()),data);
  await writeFile(file,'new release');
  const next=await fetch(url,{headers:{'if-none-match':tag}});
  assert.equal(next.status,200);
  assert.notEqual(next.headers.get('etag'),tag);
  assert.equal(await next.text(),'new release');
 }
 await writeFile(join(webRoot,'index.html'),'shell');
 for(const path of ['/','/index.html','/missing.pck']){
  const result=await fetch(base+path);
  assert.equal(result.headers.get('cache-control'),'no-store');
  await result.text();
 }
 console.log('PASS compressed game downloads, revalidation, changed releases and uncached shell');
}finally{
 await app.close();
 await rm(webRoot,{recursive:true,force:true});
}
