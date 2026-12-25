// SPDX-License-Identifier: MIT
// Exercise the exact interval between selecting response headers and reading
// the body. Rename the original aside so this also works on Windows.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {renameSync} from 'node:fs';
import {mkdtemp,rm,writeFile,stat} from 'node:fs/promises';
import {ServerResponse} from 'node:http';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {startLocalServer} from './server.mjs';

const digest=data=>createHash('sha256').update(data).digest('hex');
const tag=data=>'W/"sha256-'+digest(data)+'"';
for(const managed of [false,true])for(const encoding of ['identity','gzip']){
 const webRoot=await mkdtemp(join(tmpdir(),'willowbrook-revision-'));
 const path=join(webRoot,'index.pck');
 const before=Buffer.alloc(256*1024,35),after=Buffer.alloc(before.length,36);
 const writeHead=ServerResponse.prototype.writeHead;
 let app,swaps=0;
 try{
  await writeFile(path,before);
  await writeFile(path+'.next',after);
  const gameDigests=managed?new Map([['/index.pck',{hash:digest(before),info:await stat(path,{bigint:true})}]]):undefined;
  app=await startLocalServer({webRoot,gameDigests,port:0});
  const get=etag=>fetch('http://127.0.0.1:'+app.address.port+'/index.pck',{
   headers:{'accept-encoding':encoding,...(etag?{'if-none-match':etag}:{})}
  });
  ServerResponse.prototype.writeHead=function(...args){
   if(this.req.url==='/index.pck'&&args[0]===200&&!swaps){
    renameSync(path,path+'.old');
    renameSync(path+'.next',path);
    swaps++;
   }
   return writeHead.apply(this,args);
  };
  const initial=await get();
  assert.equal(swaps,1);
  const body=Buffer.from(await initial.arrayBuffer());
  assert.equal(initial.headers.get('etag'),tag(body));
  assert.equal(tag(body),tag(before));
  const fresh=await get(initial.headers.get('etag'));
  assert.equal(fresh.status,200);
  assert.equal(fresh.headers.get('etag'),tag(after));
  assert.equal(digest(Buffer.from(await fresh.arrayBuffer())),digest(after));
  assert.equal((await get(tag(after))).status,304);
 }finally{
  ServerResponse.prototype.writeHead=writeHead;
  await app?.close();
  await rm(webRoot,{recursive:true,force:true});
 }
}
console.log('PASS replacement during identity/gzip responses, managed and loose, including next revalidation');
