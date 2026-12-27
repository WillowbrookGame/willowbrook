// SPDX-License-Identifier: MIT
// Inlined by split.mjs. The HTML pins one manifest for the lifetime of the tab.
export function createPacks(manifestIntegrity){
 const options={credentials:'omit',redirect:'error'};
 const release=fetch('./game-assets.json',{...options,cache:'no-cache',integrity:manifestIntegrity})
  .then(r=>{if(!r.ok)throw Error('Game version unavailable');return r.json()});
 const store=async()=>{
  try{return await caches.open('willowbrook-packs-v1')}catch{return null}
 };
 let engine,attempt;
 const api={
  state:'idle',percent:0,
  bind(instance){
   engine=instance;
   const install=document.getElementById('install-game');
   if(!navigator.storage?.persist||!install)return;
   const button=document.createElement('button');
   button.type='button';
   button.style.cssText='margin:8px auto;min-height:44px;border-radius:14px;padding:6px 12px;border:2px solid #397661;background:#e0f4e4;color:#163b34;font:inherit';
   button.textContent='Keep game files on this device';
   button.onclick=async()=>{
    button.disabled=true;
    let granted=false;
    try{granted=await navigator.storage.persist()}catch{}
    button.textContent=granted?'Storage reserved. Clearing site data removes files.':'Storage not reserved. You can still play.';
   };
   install.after(button);
  },
  boot(file){
   if(file!=='index.pck'&&file!=='index.wasm')throw Error('Unexpected engine request');
   return get(file);
  },
  begin(){
   if(api.state==='mounted'||api.state==='loading')return;
   const current=attempt=new AbortController();
   api.state='loading';
   api.percent=-1; // A local read has no download percentage.
   get('scuba.pck',current.signal).then(bytes=>{
    if(current!==attempt)return;
    performance.mark('scubaCopy');
    engine.copyToFS('/scuba.pck',bytes);
    performance.measure('Copy Scuba','scubaCopy');
    api.state='ready';
   }).catch(()=>{if(current===attempt)api.state='failed'});
  },
  cancel(){
   if(api.state==='mounted')return;
   attempt?.abort();
   attempt=null;
   api.state='idle';
  },
  mounting(){performance.mark('scubaMount')},
  finish(ok){
   performance.measure('Mount Scuba','scubaMount');
   api.state=ok?'mounted':'failed';
  }
 };

 async function get(name,signal){
  const {size,integrity}=(await release)[name];
  const key=new URL('./'+name,location.href);
  key.searchParams.set('version',integrity);
  const cache=await store();
  const dive=name==='scuba.pck';
  let hit;
  try{hit=await cache?.match(key)}catch{}
  // Cache.put commits atomically. Boot entries come only from complete,
  // integrity-checked responses. Recheck the optional pack before every mount.
  if(hit&&hit.status===200){
   if(!dive)return hit;
   try{return await readDive(hit,size,integrity,signal,false)}
   catch{signal.throwIfAborted();try{await cache.delete(key)}catch{}}
  }
  // Bypass both the old worker and HTTP cache. SRI buffers responses, so
  // stream the dive explicitly for progress when Web Crypto is available.
  const stream=dive&&crypto.subtle;
  if(dive)api.percent=0;
  const response=await fetch('./'+name,{...options,cache:'no-store',signal,integrity:stream?'':integrity});
  if(response.status!==200||response.headers.has('content-range'))throw Error('Incomplete game file');
  const save=body=>cache?.put(key,body).catch(()=>{});
  if(!dive){
   if(cache)save(response.clone());
   return response;
  }
  const bytes=await readDive(response,size,integrity,signal,true);
  if(cache)save(new Response(bytes));
  return bytes;
 }

 async function readDive(response,size,integrity,signal,progress){
  const bytes=new Uint8Array(size);
  let loaded=0;
  const reader=response.body.getReader();
  try{
   while(true){
    const {value,done}=await reader.read();
    signal.throwIfAborted();
    if(done)break;
    bytes.set(value,loaded);
    loaded+=value.length;
    if(progress)api.percent=Math.floor(100*loaded/size);
   }
  }finally{reader.releaseLock()}
  if(loaded!==size)throw Error('Truncated Scuba pack');
  if(crypto.subtle){
   const hash=await crypto.subtle.digest('SHA-256',bytes);
   if('sha256-'+btoa(String.fromCharCode(...new Uint8Array(hash)))!==integrity)throw Error('Scuba version changed');
  }
  return bytes.buffer;
 }
 return api;
}
