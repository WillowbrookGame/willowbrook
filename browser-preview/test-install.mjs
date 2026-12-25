// SPDX-License-Identifier: MIT
// node browser-preview/test-install.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE
import assert from 'node:assert/strict';
import {channel} from 'node:diagnostics_channel';
import {mkdtemp,rm,writeFile,copyFile,rename} from 'node:fs/promises';
import {join,resolve} from 'node:path';
import {tmpdir} from 'node:os';
import {pathToFileURL} from 'node:url';
import {startLocalServer} from '../game/network/browser/server.mjs';

const [web,playwright,executablePath]=process.argv.slice(2);
if(!executablePath)throw Error('Pass WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE');
const {chromium}=await import(pathToFileURL(playwright).href);
const root=await mkdtemp(join(tmpdir(),'willowbrook-app-'));
const results=[];
const responses=channel('http.server.response.finish');
function capture({request,response}){
 if(['/index.wasm','/index.pck'].includes(request.url))results.push([request.url,response.statusCode]);
}
let browser,first,second;
try{
 first=await startLocalServer({port:0,webRoot:resolve(web)});
 browser=await chromium.launchPersistentContext(join(root,'profile'),{executablePath,headless:true,
  viewport:{width:1366,height:768},args:['--enable-unsafe-swiftshader']});
 const page=await browser.newPage();
 const cdp=await browser.newCDPSession(page);
 const origin='http://127.0.0.1:'+first.address.port;
 responses.subscribe(capture);
 await page.goto(origin,{waitUntil:'domcontentloaded'});
 await page.waitForFunction(()=>navigator.serviceWorker.controller!==null);
 const manifest=await cdp.send('Page.getAppManifest');
 assert.deepEqual(manifest.errors,[]);
 assert.equal(JSON.parse(manifest.data).display,'fullscreen');
 assert.equal(new URL(JSON.parse(manifest.data).start_url,manifest.url).href,origin+'/');
 assert.deepEqual((await cdp.send('Page.getInstallabilityErrors')).installabilityErrors,[]);
 const stored=()=>page.evaluate(async()=>{
  const cache=await caches.open('willowbrook-binaries-v1');
  return (await cache.keys()).map(r=>new URL(r.url).pathname).sort();
 });
 const deadline=Date.now()+30000;
 while((await stored()).length<2 && Date.now()<deadline)await page.waitForTimeout(250);
 assert.deepEqual(await stored(),['/index.pck','/index.wasm'],JSON.stringify(results));
 assert.deepEqual(results.sort(),[['/index.pck',200],['/index.wasm',200]]);
 results.length=0;
 await page.reload({waitUntil:'domcontentloaded'});
 await page.waitForFunction(()=>document.querySelector('#signin-feedback')?.textContent==='' &&
  document.querySelector('#signin-card')?.hidden===false,null,{timeout:90000});
 assert.deepEqual(results.sort(),[['/index.pck',304],['/index.wasm',304]]);

 // A second server on a different port gets its own app and storage. Exercise
 // upgrades on tiny fixtures without ever modifying the supplied export.
 const site=await mkdtemp(join(root,'host-'));
 await copyFile(join(web,'willowbrook-worker.js'),join(site,'willowbrook-worker.js'));
 await writeFile(join(site,'index.html'),'<title>Second host</title>');
 second=await startLocalServer({port:0,webRoot:site});
 await page.goto('http://127.0.0.1:'+second.address.port);
 assert.deepEqual(await stored(),[]);
 await page.evaluate(async()=>{
  await navigator.serviceWorker.register('./willowbrook-worker.js');
  await navigator.serviceWorker.ready;
 });
 await page.waitForFunction(()=>navigator.serviceWorker.controller!==null);
 for(const [version,status] of [['first',200],['second release',304],['first',304]]){
  results.length=0;
  await writeFile(join(site,'engine.next'),'unchanged engine');
  await rename(join(site,'engine.next'),join(site,'index.wasm'));
  assert.equal(await page.evaluate(async()=> (await fetch('/index.wasm')).text()),'unchanged engine');
  await page.waitForFunction(async()=>!!(await caches.match('/index.wasm')));
  await writeFile(join(site,'index.pck'),version);
  assert.equal(await page.evaluate(async()=> (await fetch('/index.pck')).text()),version);
  const read=()=>page.evaluate(async()=> (await caches.match('/index.pck'))?.text());
  const until=Date.now()+5000;
  while(await read()!==version && Date.now()<until)await page.waitForTimeout(50);
  assert.equal(await read(),version);
  assert.deepEqual(results,[['/index.wasm',status],['/index.pck',200]]);
 }
 await page.evaluate(()=>Promise.all(['/api/family-desk/state','/family-voice.js','/index.pck?other'].map(path=>fetch(path))));
 assert.deepEqual(await stored(),['/index.pck','/index.wasm']);
 console.log('PASS installability, cold downloads, two 304s, separate hosts, upgrade and rollback');
}finally{
 responses.unsubscribe(capture);
 await browser?.close();
 await second?.close();
 await first?.close();
 await rm(root,{recursive:true,force:true});
}
