// SPDX-License-Identifier: MIT
// Offline packaging of a separately unpacked and pinned npm browser bundle.
import {createHash} from 'node:crypto';
import {mkdir,readFile,writeFile,stat} from 'node:fs/promises';
import {join,resolve} from 'node:path';

const [unpacked,web]=process.argv.slice(2);
if(!unpacked||!web||!(await stat(resolve(web,'index.html'))).isFile())throw Error('Usage: node browser-preview/stage-voice-sdk.mjs UNPACKED_NPM_PACKAGE WEB_EXPORT');
const files=[
 ['dist/livekit-client.umd.js','livekit-client.umd.min.js','98f28b9999472f45fb933b1ee566fefb6abed399f8154345642fce8de4aa2494'],
 ['LICENSE','LICENSE.livekit-client.txt','09e8a9bcec8067104652c168685ab0931e7868f9c8284b66f5ae6edae5f1130b']
];
const verified=await Promise.all(files.map(async([source,name,sha])=>{
 const data=await readFile(join(unpacked,source));
 if(createHash('sha256').update(data).digest('hex')!==sha)throw Error('Unexpected LiveKit 2.26.2 file: '+source);
 return {data,name};
}));
const out=resolve(web,'voice-sdk');
await mkdir(out);
for(const {name,data} of verified)await writeFile(join(out,name),data,{flag:'wx'});
console.log('Staged the checksum-verified LiveKit 2.26.2 browser bundle and license.');
