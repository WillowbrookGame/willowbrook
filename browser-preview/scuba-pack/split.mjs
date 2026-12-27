// SPDX-License-Identifier: MIT
// Optional post-export experiment. Run once on a fresh Web Preview before precompression.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {existsSync,readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {createPacks} from './packs.mjs';

const kit='game/scuba/reef_kit/';
// Only the leaf payloads. Keep .import descriptors, UID maps, scenes, scripts,
// shop prizes (including city-site, Kestrel hull/screw), crossing and rigs.
function diveOnly(path){
 if(path==='game/scuba/audio/scuba-bubbles.mp3.import')return true;
 if(!path.startsWith(kit))return false;
 const leaf=path.slice(kit.length);
 return /^(?:reef-[\w-]+|humpback|melody-ring)\.glb\.import$/.test(leaf) ||
  /^(?:canyon-[\w-]+|cavern-garden|hall-\d+|city-\d+|deep-[\w-]+|nursery-[\w-]+|kestrel-(?:garden|basin|cabin|pilot))\.res$/.test(leaf);
}

// Standard unencrypted standalone 4.7.2 v4 PCK only. Reuse exported directory
// records and payloads verbatim, changing offsets and alignment padding only.
export function entries(pck){
 assert.equal(pck.toString('ascii',0,4),'GDPC');
 assert.deepEqual([4,8,12,16,20].map(i=>pck.readUInt32LE(i)),[4,4,7,2,2]);
 assert.equal(pck.readBigUInt64LE(24),112n);
 const end=Number(pck.readBigUInt64LE(32));
 const count=pck.readUInt32LE(end),files=new Map();
 let i=end+4;
 for(let n=0;n<count;n++){
  const start=i, length=pck.readUInt32LE(i);
  i+=4+length;
  const path=pck.toString('utf8',start+4,i).replace(/\0+$/,'');
  const at=112+Number(pck.readBigUInt64LE(i)),size=Number(pck.readBigUInt64LE(i+8));
  assert(!files.has(path)&&at+size<=end&&pck.readUInt32LE(i+32)===0,path);
  i+=36;
  files.set(path,{record:pck.subarray(start,i),data:pck.subarray(at,at+size)});
 }
 assert.equal(i,pck.length);
 return files;
}

export function split(pck){
 const files=entries(pck),dive=new Set();
 for(const [path,{data}] of files){
  if(!diveOnly(path))continue;
  if(path.endsWith('.res'))dive.add(path);
  else{
   const target=data.toString().match(/^path="res:\/\/(\.godot\/imported\/[^"]+)"$/m)?.[1];
   assert(target&&files.has(target),'Unresolved import '+path);
   dive.add(target);
  }
 }
 assert(dive.has(kit+'city-1.res')&&dive.size>50,'Unexpected Scuba export');
 function pack(scuba){
  const header=Buffer.from(pck.subarray(0,112)),count=Buffer.alloc(4);
  const data=[header],records=[];
  let size=0;
  for(const [name,file] of files){
   if(dive.has(name)!==scuba)continue;
   const record=Buffer.from(file.record);
   record.writeBigUInt64LE(BigInt(size),record.length-36);
   records.push(record);
   const padding=(16-file.data.length%16)%16;
   data.push(file.data,Buffer.alloc(padding));
   size+=file.data.length+padding;
  }
  header.writeBigUInt64LE(BigInt(size+112),32);
  count.writeUInt32LE(records.length);
  return Buffer.concat([...data,count,...records]);
 }
 return {base:pack(false),scuba:pack(true)};
}

const digest=data=>'sha256-'+createHash('sha256').update(data).digest('base64');
function replaceOnce(text,key,value){
 assert.equal(text.split(key).length,2,'Unsupported Web template: '+key);
 return text.replace(key,()=>value);
}

function build(root,previous){
 const file=name=>join(root,name);
 assert(!existsSync(file('.gzip'))&&!existsSync(file('game-assets.json')),'Use a fresh, uncompressed export');
 const input=readFileSync(file('index.pck'));
 const {base,scuba}=split(input);
 const manifest={};
 for(const [name,bytes] of [['index.wasm',readFileSync(file('index.wasm'))],['index.pck',base],['scuba.pck',scuba]]){
  manifest[name]={size:bytes.length,integrity:digest(bytes)};
 }
 if(previous){
  const old=JSON.parse(readFileSync(join(previous,'game-assets.json'),'utf8'));
  for(const name of ['index.wasm','index.pck']){
   assert.deepEqual(manifest[name],old[name],'Scuba-only update would also replace '+name);
  }
 }
 const json=JSON.stringify(manifest);
 // Restrict interception to this template's two binary loads. Leave window.fetch,
 // account traffic, and the production service worker alone.
 const js=replaceOnce(readFileSync(file('index.js'),'utf8'),'return fetch(file).then(', 'return window.WillowbrookPacks.boot(file).then(');
 let html=replaceOnce(readFileSync(file('index.html'),'utf8'),'"index.pck":'+input.length,'"index.pck":'+base.length);
 html=replaceOnce(html,'<script src="index.js"></script>',
  '<script>window.WillowbrookPacks=('+createPacks.toString()+')("'+digest(json)+'");</script>\n'+
  '<script src="index.js" integrity="'+digest(js)+'"></script>');
 html=replaceOnce(html,'const engine = new Engine(GODOT_CONFIG);',
  'const engine = new Engine(GODOT_CONFIG);\n\twindow.WillowbrookPacks.bind(engine);');
 writeFileSync(file('scuba.pck'),scuba,{flag:'wx'});
 writeFileSync(file('game-assets.json'),json,{flag:'wx'});
 writeFileSync(file('index.pck'),base);
 writeFileSync(file('index.js'),js);
 writeFileSync(file('index.html'),html);
 console.log(manifest);
}
if(process.argv[1]===fileURLToPath(import.meta.url)){
 const [root,flag,previous,...extra]=process.argv.slice(2);
 assert(root&&(!flag||(flag==='--scuba-only'&&previous&&!extra.length)),
  'Usage: node split.mjs NEW_EXPORT [--scuba-only PREVIOUS_SPLIT_EXPORT]');
 build(root,previous);
}
