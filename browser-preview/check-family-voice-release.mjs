// SPDX-License-Identifier: MIT
import {createHash} from 'node:crypto';
import {lstat,readFile} from 'node:fs/promises';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';

export const sdkDirectory='voice-sdk/2.26.2';
export const sdkFiles=Object.freeze({
 'livekit-client.umd.min.js':'98f28b9999472f45fb933b1ee566fefb6abed399f8154345642fce8de4aa2494',
 'LICENSE.livekit-client.txt':'09e8a9bcec8067104652c168685ab0931e7868f9c8284b66f5ae6edae5f1130b',
});
const loaderPath='./'+sdkDirectory+'/livekit-client.umd.min.js';
const digest=data=>createHash('sha256').update(data).digest('hex');
function verifyLoader(source){
 if(!source.includes("script.src='"+loaderPath+"';"))throw Error('Voice loader does not use the verified SDK URL');
}
export function verifyVoiceBytes(file,data){
 if(!Object.hasOwn(sdkFiles,file)||digest(data)!==sdkFiles[file])throw Error('Voice SHA-256 mismatch: '+file);
}
export async function verifyVoiceExport(root){
 for(const path of [root,join(root,'voice-sdk'),join(root,sdkDirectory)]){
  if(!(await lstat(path).catch(()=>null))?.isDirectory())throw Error('Missing or invalid voice release directory: '+path);
 }
 for(const file of ['family-voice.js',...Object.keys(sdkFiles)]){
  const path=join(root,file==='family-voice.js'?file:join(sdkDirectory,file));
  if(!(await lstat(path).catch(()=>null))?.isFile())throw Error('Missing or invalid voice release file: '+path);
  const data=await readFile(path);
  if(file==='family-voice.js')verifyLoader(data.toString('utf8'));else verifyVoiceBytes(file,data);
 }
}
export async function verifyPublicVoice(base){
 const origin=new URL(base);
 if(origin.protocol!=='https:'||origin.pathname!=='/'||origin.username||origin.password||origin.search||origin.hash)
  throw Error('Pass the public HTTPS origin, without a path, query, or fragment');
 async function get(path,isJavaScript){
  // Use the exact browser URL: no cache-busting query that could hide a stale edge error.
  const response=await fetch(new URL(path,origin),{signal:AbortSignal.timeout(10000),redirect:'error'});
  if(response.status!==200)throw Error(path+' returned HTTP '+response.status);
  if(isJavaScript&&!/^(?:text|application)\/javascript\b/i.test(response.headers.get('content-type')??''))
   throw Error(path+' was not served as JavaScript');
  return Buffer.from(await response.arrayBuffer());
 }
 verifyLoader((await get('/family-voice.js',true)).toString('utf8'));
 for(const file of Object.keys(sdkFiles))verifyVoiceBytes(file,await get('/'+sdkDirectory+'/'+file,file.endsWith('.js')));
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 try{
  const [mode,target]=process.argv.slice(2);
  if(process.argv.length!==4)throw Error('Usage: check-family-voice-release.mjs preflight WEB_EXPORT | public HTTPS_ORIGIN');
  if(mode==='preflight')await verifyVoiceExport(target);
  else if(mode==='public')await verifyPublicVoice(target);
  else throw Error('Expected preflight or public');
  console.log('PASS family voice release '+mode+': pinned SDK and license');
 }catch(error){console.error('STOP: '+error.message);process.exitCode=1;}
}
