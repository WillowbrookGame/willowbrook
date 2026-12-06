// SPDX-License-Identifier: MIT
import {mkdir,readFile,writeFile,stat} from 'node:fs/promises';
import {join,resolve} from 'node:path';
import {sdkDirectory,verifyVoiceBytes,verifyVoiceExport} from './check-family-voice-release.mjs';

const [unpacked,web,mode]=process.argv.slice(2);
if(!unpacked||!web||(mode&&mode!=='--from-verified-export')||process.argv.length>5||
   !(await stat(resolve(web,'index.html'))).isFile())
 throw Error('Usage: stage-voice-sdk.mjs SOURCE WEB_EXPORT [--from-verified-export]');
const js='livekit-client.umd.min.js',license='LICENSE.livekit-client.txt';
const candidates=mode?[
 [[sdkDirectory,js],[sdkDirectory,license]], [['voice-sdk',js],['voice-sdk',license]],
]:[[['dist','livekit-client.umd.js'],['LICENSE']]];
let verified;
for(const files of candidates){
 try{
  const data=await Promise.all(files.map(path=>readFile(join(unpacked,...path))));
  verifyVoiceBytes(js,data[0]);verifyVoiceBytes(license,data[1]);
  verified=data;break;
 }catch(error){if(error.code!=='ENOENT')throw error;}
}
if(!verified)throw Error('Pinned LiveKit SDK and license not found in source');
const out=resolve(web,sdkDirectory);
await mkdir(out,{recursive:true});
for(const [i,name] of [js,license].entries())await writeFile(join(out,name),verified[i],{flag:'wx'});
await verifyVoiceExport(web);
console.log('Staged the checksum-verified LiveKit 2.26.2 browser bundle and license.');
