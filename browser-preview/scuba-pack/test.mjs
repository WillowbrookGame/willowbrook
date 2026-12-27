// SPDX-License-Identifier: MIT
// node browser-preview/scuba-pack/test.mjs [path/to/unsplit/index.pck]
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {setTimeout as wait} from 'node:timers/promises';
import {entries,split} from './split.mjs';
import {createPacks} from './packs.mjs';

if(process.argv[2])test('partition preserves every exported payload and isolates a scenery edit',()=>{
 const original=readFileSync(process.argv[2]);
 const files=entries(original),{base,scuba}=split(original);
 const town=entries(base),reef=entries(scuba);
 assert.equal(town.size+reef.size,files.size);
 for(const [path,{data}] of files){
  assert.deepEqual((town.get(path)??reef.get(path)).data,data,path);
  if(reef.has(path))assert.match(path,/^(?:\.godot\/imported\/.+\.(?:scn|mp3str)|game\/scuba\/reef_kit\/.+\.res)$/);
 }
 for(const name of ['city-site-3.res','kestrel-hull.res','kestrel-screw.res']){
  assert(town.has('game/scuba/reef_kit/'+name));
 }
 for(const name of ['dive-islands','molded-dive-fin','reef-twin-tank']){
  assert([...town.keys()].some(k=>k.startsWith('.godot/imported/'+name+'.glb-')));
 }
 const target='game/scuba/reef_kit/city-1.res';
 assert(reef.has(target));
 files.get(target).data[0]^=1; // synthetic change, never mounted
 const update=split(original);
 assert(base.equals(update.base));
 assert(!scuba.equals(update.scuba));
});

test('only complete, correct Scuba bytes reach Godot, including after a retry',async()=>{
 const good='verified dive',manifest={'scuba.pck':{size:good.length,
  integrity:'sha256-'+createHash('sha256').update(good).digest('base64')}};
 const files=new Map(),loaded=[],requests=[];
 let body='short',storage='ok';
 globalThis.location=new URL('https://example.test/');
 globalThis.document={getElementById:()=>null};
 globalThis.caches={open:async()=>{
  if(storage==='denied')throw Error('denied');
  return {
   match:key=>files.get(key.href)?.clone(),
   delete:key=>files.delete(key.href),
   put:async(key,r)=>{if(storage==='full')throw Error('full');files.set(key.href,r)}
  };
 }};
 globalThis.fetch=async(url,options)=>{
  assert.equal(options.credentials,'omit');
  if(url==='./game-assets.json'){
   assert.equal(options.cache,'no-cache');
   return Response.json(manifest);
  }
  assert.equal(url,'./scuba.pck');
  requests.push(url);
  return new Response(body);
 };
 function open(){
  const api=createPacks('test');
  api.bind({copyToFS:(path,bytes)=>{assert.equal(path,'/scuba.pck');loaded.push(Buffer.from(bytes).toString())}});
  return api;
 }
 async function dive(api,state){
  api.begin();
  for(let i=0;i<100&&api.state==='loading';i++)await wait(2);
  assert.equal(api.state,state);
 }
 const api=open();
 for(const url of ['/api/family-desk/state','/play','index.pck?other','scuba.pck'])assert.throws(()=>api.boot(url));
 assert.equal(requests.length,0);
 await dive(api,'failed');
 body='x'.repeat(good.length);
 await dive(api,'failed');
 assert.equal(files.size,0);
 assert.deepEqual(loaded,[]);
 body=good;
 await dive(api,'ready');
 assert.equal(files.size,1);
 assert.equal(api.percent,100);
 await dive(open(),'ready');
 assert.equal(requests.length,3);
 files.set([...files.keys()][0],new Response('bad cache'));
 await dive(open(),'ready');
 assert.equal(requests.length,4);
 files.clear();
 for(storage of ['denied','full'])await dive(open(),'ready');
 assert.equal(files.size,0);
 assert.deepEqual(loaded,Array(5).fill(good));
});
