// SPDX-License-Identifier: MIT
// Audit a Godot 4.7 pack and compare fresh/resumed renderer memory in desktop Chromium.
// node game/network/browser/benchmark_export.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROME
import {readFile,mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';
import {startLocalServer} from './server.mjs';
const [webRoot,pw,executablePath]=process.argv.slice(2);
function audit(pack){
 assert.equal(pack.toString('ascii',0,4),'GDPC');
 assert.equal(pack.readUInt32LE(4),4,'Expected PCK v4');
 const flags=pack.readUInt32LE(20);
 assert.equal(flags&1,0,'Encrypted pack');
 const base=Number(pack.readBigUInt64LE(24));
 let pos=Number(pack.readBigUInt64LE(32));
 const count=pack.readUInt32LE(pos);pos+=4;
 const rows=[],types={};
 for(let i=0;i<count;i++){
  const n=pack.readUInt32LE(pos);pos+=4;
  const path=pack.toString('utf8',pos,pos+n).replace(/\0+$/,'');pos+=n;
  const offset=Number(pack.readBigUInt64LE(pos)),bytes=Number(pack.readBigUInt64LE(pos+8));pos+=36;
  assert.ok(base+offset+bytes<=pack.length);
  rows.push({path,bytes});
  const suffix=path.split('.').at(-1);
  types[suffix]=(types[suffix]??0)+bytes;
 }
 console.log({bytes:pack.length,count,types,largest:rows.sort((a,b)=>b.bytes-a.bytes).slice(0,10)});
}
audit(await readFile(join(webRoot,'index.pck')));
if(pw){
 const {chromium}=await import(pathToFileURL(pw).href);
 const accountsDir=await mkdtemp(join(tmpdir(),'wb-export-'));
 const user={username:'pack_fixture',password:'local test account 47'};
 let app,browser;
 try{
  app=await startLocalServer({webRoot,accountsDir,seedAccounts:[user],port:0,chatEnabled:true});
  browser=await chromium.launch({executablePath,headless:true,args:['--enable-unsafe-swiftshader']});
  const page=await browser.newPage();
  const cdp=await page.context().newCDPSession(page);
  for(const visit of ['fresh','resume']){
   const samples=[];
   let measuring=true;
   const watch=(async()=>{
    while(measuring){
     const {usedSize,backingStorageSize}=await cdp.send('Runtime.getHeapUsage');
     samples.push({usedSize,backingStorageSize});
     await page.waitForTimeout(200);
    }
   })();
   try{
    await page.goto('http://127.0.0.1:'+app.address.port,{waitUntil:'domcontentloaded'});
    if(visit==='fresh'){
     await page.fill('#signin-user',user.username);
     await page.fill('#signin-pass',user.password);
     await page.click('#signin-submit');
    }
    await page.locator('#family-chat-toggle').waitFor({state:'visible',timeout:90000});
   }finally{measuring=false;await watch;}
   // These are separate V8 counters. Neither measures total RAM or GPU memory.
   console.log({visit,samples:samples.length,peakJS:Math.max(...samples.map(x=>x.usedSize)),
    peakBacking:Math.max(...samples.map(x=>x.backingStorageSize)),atTown:samples.at(-1)});
  }
 }finally{
  await browser?.close();
  await app?.close();
  await rm(accountsDir,{recursive:true,force:true});
 }
}
