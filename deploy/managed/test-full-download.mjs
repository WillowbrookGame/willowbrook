// SPDX-License-Identifier: MIT
// node deploy/managed/test-full-download.mjs BASE.tar.gz CANDIDATE.tar.gz [--compact-candidate]
// Only use trusted, locally built make-release archives with the verified SDK.
// Signs temporary local feeds with a disposable key. No external service.
import assert from 'node:assert/strict';
import {generateKeyPairSync,randomBytes,sign,createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {copyFile,mkdir,mkdtemp,readFile,readdir,rm,stat,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {install,manage} from './manager.mjs';
import {archiveName,manifestName,digest,check,validate} from './releases.mjs';

const [base,candidate,mode]=process.argv.slice(2);
assert(base&&candidate&&(!mode||mode==='--compact-candidate'),'Pass two local archives and optionally --compact-candidate');
const compactCandidate=mode==='--compact-candidate';
const root=await mkdtemp(join(tmpdir(),'wb-full-download-')),home=join(root,'home');
const {privateKey,publicKey}=generateKeyPairSync('ed25519');
const key=publicKey.export({type:'spki',format:'pem'});
const username='qa_owner',password=randomBytes(24).toString('hex');
const cap=512*1024*1024;
let app;
const origin=()=>'http://127.0.0.1:'+app.address.port;
async function feed(archive,version){
 const source=join(root,'feed-'+version);
 await mkdir(source);
 const revision=execFileSync('tar',['-xOf',archive,'willowbrook/BUILD-REVISION'],{encoding:'utf8'}).trim();
 const listing=execFileSync('tar',['-tzf',archive],{maxBuffer:4*1024*1024});
 const bytes=(await stat(archive)).size;
 const meta=validate({format:1,version,notes:'Local QA',revision,sha256:await digest(archive),bytes});
 assert.throws(()=>validate({...meta,bytes:cap+1}));
 const payload=JSON.stringify(meta);
 await copyFile(archive,join(source,archiveName));
 await writeFile(join(source,manifestName),JSON.stringify({payload,signature:sign(null,Buffer.from(payload),privateKey).toString('base64')}));
 assert.deepEqual(await check(key,source),meta);
 console.log({version,revision,bytes,listingBytes:listing.length,headroom:cap-bytes,freeSpaceGate:bytes*5+256*1024*1024});
 return {source,meta,path:join(home,'releases',meta.sha256)};
}
async function change(operation){
 const post=(route,body,auth={})=>fetch(origin()+'/api/family-desk/'+route,{
  method:'POST',headers:{origin:origin(),'content-type':'application/json','x-willowbrook-desk':'1',...auth},
  body:JSON.stringify(body)
 });
 const r=await post('login',{username,password});
 assert.equal(r.status,200);
 const auth={cookie:r.headers.get('set-cookie').split(';')[0],'x-willowbrook-csrf':(await r.json()).csrf};
 const result=await post('server-update',{operation},auth);
 assert.equal(result.status,202);
 await result.text();
 await app.idle();
}
async function size(dir){
 let sum=0;
 for(const f of await readdir(dir,{recursive:true,withFileTypes:true})){
  if(f.isFile())sum+=(await stat(join(f.parentPath,f.name))).size;
 }
 return sum;
}
async function downloads(pkg,prepared,compact=false){
 const web=join(pkg.path,'web-export');
 const html=await readFile(join(web,'index.html'),'utf8');
 const {fileSizes}=JSON.parse(html.match(/const GODOT_CONFIG = (.*);/)[1]);
 for(const name of ['index.wasm','index.pck']){
  const response=await fetch(origin()+'/'+name,{headers:{'accept-encoding':'gzip'}});
  assert.equal(response.status,200);
  assert.equal(response.headers.get('content-encoding'),'gzip');
  const hash=createHash('sha256');
  let loaded=0;
  for await(const chunk of response.body){
   hash.update(chunk);
   loaded+=chunk.length;
   assert(loaded<=fileSizes[name]);
  }
  assert.equal(loaded,fileSizes[name]);
  const expected=await digest(join(web,name));
  assert.equal(hash.digest('hex'),expected);
  const encoded=response.headers.get('content-length');
  if(prepared||compact)assert.equal(response.headers.get('etag'),'W/"sha256-'+expected+'"');
  if(prepared){
   assert.equal(encoded,String((await stat(join(web,'.gzip',name+'.gz'))).size));
   assert.equal((await fetch(origin()+'/.gzip/'+name+'.gz')).status,404);
  }else{
   assert.equal(encoded,null);
   if(compact)await assert.rejects(stat(join(web,'.gzip',name+'.gz')),{code:'ENOENT'});
  }
  console.log({name,loaded,encoded});
 }
}
try{
 const first=await feed(base,'1'),second=await feed(candidate,'2');
 await install({home,key,source:first.source,username,password});
 app=await manage({home,port:0,source:second.source,env:{},verifyOnStart:true});
 await downloads(first,false);
 await change('check');
 assert.equal(app.status().available,'2');
 await change('install');
 assert.equal(app.status().version,'2',app.status().message);
 await downloads(second,!compactCandidate,compactCandidate);
 const original=await size(first.path),updated=await size(second.path);
 const sidecars=compactCandidate?0:await size(join(second.path,'web-export','.gzip'));
 await change('restore');
 assert.equal(app.status().version,'1',app.status().message);
 await downloads(first,false);
 assert.equal((await readdir(join(home,'releases'))).length,2);
 console.log({original,updated,sidecars,retained:original+updated,homeAfterRestore:await size(home),
  transferDelta:second.meta.bytes-first.meta.bytes});
 console.log('PASS signed full-size upgrade, decoded download totals, retention and rollback');
}finally{
 await app?.close();
 await rm(root,{recursive:true,force:true,maxRetries:3});
}
