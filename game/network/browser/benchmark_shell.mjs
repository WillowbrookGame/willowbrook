// SPDX-License-Identifier: MIT
// node game/network/browser/benchmark_shell.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROME
import {startLocalServer} from './server.mjs';
import {mkdtemp,rm} from 'node:fs/promises';
import {statSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';
import {channel} from 'node:diagnostics_channel';

const [webRoot,pw,executablePath]=process.argv.slice(2);
const {chromium}=await import(pathToFileURL(pw).href);
const account={username:'shell_fixture',password:'temporary loopback only 47'};
const accountsDir=await mkdtemp(join(tmpdir(),'wb-shell-'));
let browser,app,log=[];
function capture({request,response}){
 if(/\.(js|css|webp|woff2|svg|png)$/.test(request.url))
  log.push([request.url,response.statusCode,response.statusCode===200?statSync(join(webRoot,request.url)).size:0]);
}
const responses=channel('http.server.response.finish');
try{
 app=await startLocalServer({webRoot,accountsDir,seedAccounts:[account],chatEnabled:true,port:0});
 responses.subscribe(capture);
 browser=await chromium.launch({headless:true,executablePath,args:['--enable-unsafe-swiftshader']});
 const page=await browser.newPage({viewport:{width:1366,height:768}});
 const url='http://127.0.0.1:'+app.address.port;
 await page.addInitScript(()=>{
  window.controllerAtStart=!!navigator.serviceWorker.controller;
  const register=navigator.serviceWorker.register.bind(navigator.serviceWorker);
  navigator.serviceWorker.register=(...args)=>{window.registrationAt=performance.now();return register(...args);};
  navigator.serviceWorker.addEventListener('controllerchange',()=>{window.controlledAt=performance.now();});
 });
 for(const visit of ['fresh','resume','online again']){
  log=[];
  await page.goto(url,{waitUntil:'domcontentloaded'});
  if(visit==='fresh'){
   await page.fill('#signin-user',account.username);
   await page.fill('#signin-pass',account.password);
   await page.click('#signin-submit');
  }
  await page.locator('#family-chat-toggle').waitFor({state:'visible',timeout:90000});
  const metrics=await page.evaluate(async()=>{
   const town=Math.round(performance.now());
   const engine=performance.getEntriesByType('resource').find(e=>e.name.endsWith('/index.wasm'));
   const sdk=await fetch('/voice-sdk/2.26.2/livekit-client.umd.min.js');
   if(!sdk.ok)throw Error('Pass an export with the voice SDK');
   await sdk.arrayBuffer();
   return {town,registrationAt:Math.round(window.registrationAt),controller:window.controllerAtStart,controlledAt:Math.round(window.controlledAt??0),engineStart:Math.round(engine.startTime)};
  });
  const bytes=log.reduce((s,row)=>s+row[2],0);
  console.log({visit,...metrics,bytes,validated:log.filter(r=>r[1]===304).length,sdk:log.find(r=>r[0].includes('voice-sdk'))});
  if(visit==='resume'){
   await page.context().setOffline(true);
   assert.equal(await page.evaluate(()=>fetch('/welcome/signin.css').then(()=>true,()=>false)),false);
   await page.context().setOffline(false);
  }
 }
}finally{
 responses.unsubscribe(capture);
 await browser?.close();
 await app?.close();
 await rm(accountsDir,{recursive:true,force:true});
}
