// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {cp,mkdtemp,mkdir,readFile,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {sdkDirectory,sdkFiles,verifyVoiceExport,verifyPublicVoice} from './check-family-voice-release.mjs';

const fixture=await mkdtemp(join(tmpdir(),'wb-voice-gate-'));
const loader=await readFile(new URL('./family-voice.js',import.meta.url));
const js='livekit-client.umd.min.js';
const license='LICENSE.livekit-client.txt';
try{
 await writeFile(join(fixture,'family-voice.js'),loader);
 await assert.rejects(verifyVoiceExport(fixture),/Missing or invalid voice release directory/);
 await mkdir(join(fixture,sdkDirectory),{recursive:true});
 await assert.rejects(verifyVoiceExport(fixture),/Missing or invalid voice release file.*livekit-client/);
 await writeFile(join(fixture,sdkDirectory,js),'wrong bundle');
 await assert.rejects(verifyVoiceExport(fixture),/SHA-256 mismatch/);
 const originalFetch=globalThis.fetch;
 const seen=[];
 try{
  globalThis.fetch=async url=>{
   seen.push(url.pathname+url.search);
   return url.pathname==='/family-voice.js'?
    new Response(loader,{headers:{'content-type':'text/javascript'}}):new Response(null,{status:404});
  };
  await assert.rejects(verifyPublicVoice('https://voice-test.invalid'),/returned HTTP 404/);
  assert.deepEqual(seen,['/family-voice.js','/'+sdkDirectory+'/'+js]);
  globalThis.fetch=async url=>new Response(url.pathname==='/family-voice.js'?loader:'wrong JS',{headers:{'content-type':'text/javascript'}});
  await assert.rejects(verifyPublicVoice('https://voice-test.invalid'),/SHA-256 mismatch/);
  if(process.argv[2]){
   const original=process.argv[2];
   await verifyVoiceExport(original);
   await cp(join(original,sdkDirectory,js),join(fixture,sdkDirectory,js));
   await assert.rejects(verifyVoiceExport(fixture),/Missing or invalid voice release file.*LICENSE/);
   await cp(join(original,sdkDirectory,license),join(fixture,sdkDirectory,license));
   await verifyVoiceExport(fixture);
   globalThis.fetch=async url=>{
    const name=url.pathname.split('/').pop();
    const body=name==='family-voice.js'?loader:await readFile(join(fixture,sdkDirectory,name));
    return new Response(body,{headers:{'content-type':'text/javascript'}});
   };
   await verifyPublicVoice('https://voice-test.invalid');
   console.log('PASS real pinned bundle and license accepted locally and by exact public URL check');
  }
 }finally{globalThis.fetch=originalFetch;}
 assert.equal(Object.keys(sdkFiles).length,2);
 console.log('PASS voice release gate rejects missing directory, missing SDK, corrupt SDK, and cached HTTP 404');
}finally{await rm(fixture,{recursive:true,force:true});}
