// Run from the checkout being measured so the server and Web export match.
// node game/network/browser/benchmark_startup.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE [auto|lite|full]
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {startLocalServer} from './server.mjs';

const [webRoot,playwright,executablePath,mode='auto']=process.argv.slice(2);
if(!executablePath||!['auto','lite','full'].includes(mode)){
 throw Error('Pass WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE [auto|lite|full]');
}
const {chromium}=await import(pathToFileURL(playwright).href);
const account={username:'startup_fixture',password:'disposable local benchmark'};
const accountsDir=await mkdtemp(join(tmpdir(),'willowbrook-startup-'));
let app,browser;
try{
 app=await startLocalServer({port:0,webRoot:resolve(webRoot),accountsDir,seedAccounts:[account],chatEnabled:true});
 browser=await chromium.launch({executablePath,headless:true,args:['--enable-unsafe-swiftshader']});
 // Page-level CDP throttling and transferSize do not measure worker fetches.
 // Keep this benchmark comparable across releases. Test app reuse separately.
 const page=await browser.newPage({viewport:{width:1366,height:768},serviceWorkers:'block'});
 const cdp=await page.context().newCDPSession(page);
 await cdp.send('Network.enable');
 await cdp.send('Network.emulateNetworkConditions',{offline:false,latency:40,downloadThroughput:5000000,uploadThroughput:1000000});
 await cdp.send('Emulation.setCPUThrottlingRate',{rate:2});
 await page.addInitScript(()=>{
  const metrics=window.startupMetrics={links:0,longestTaskMs:0};
  const gl=WebGL2RenderingContext.prototype;
  const link=gl.linkProgram;
  gl.linkProgram=function(program){metrics.links++;return link.call(this,program);};
  new PerformanceObserver(list=>{
   for(const entry of list.getEntries())metrics.longestTaskMs=Math.max(metrics.longestTaskMs,Math.round(entry.duration));
  }).observe({entryTypes:['longtask']});
 });
 const url=new URL('http://127.0.0.1:'+app.address.port);
 if(mode!=='auto')url.searchParams.set('lite',mode==='lite'?'1':'0');
 page.setDefaultTimeout(150000);
 for(const visit of ['fresh','resume']){
  const start=Date.now();
  let formFilledMs;
  if(visit==='fresh'){
   await page.goto(url.href,{waitUntil:'commit'});
   await page.locator('#signin-user').fill(account.username);
   await page.locator('#signin-pass').fill(account.password);
   formFilledMs=Date.now()-start;
   await page.locator('#signin-submit').click();
  }else{
   await page.reload({waitUntil:'commit'});
  }
  await page.locator('#family-chat-toggle').waitFor({state:'visible'});
  const townMs=Date.now()-start;
  const data=await page.evaluate(()=>{
   const files=performance.getEntriesByType('resource').filter(r=>/\/index\.(pck|wasm)$/.test(r.name));
   return {...window.startupMetrics,lite:window.willowbrookLite,
    gameBytes:files.reduce((n,r)=>n+r.transferSize,0),
    downloadEndMs:Math.round(Math.max(...files.map(r=>r.responseEnd)))};
  });
  // Cross the park grass draw distance on foot. A stationary sign-in misses
  // shader work that only starts as the camera moves.
  await page.locator('#canvas').focus();
  await page.evaluate(()=>{
   window.walkFrames=[performance.now()];
   requestAnimationFrame(function sample(t){
    if(!window.walkFrames)return;
    window.walkFrames.push(t);
    requestAnimationFrame(sample);
   });
  });
  await page.keyboard.down('w');
  await page.waitForTimeout(2000);
  await page.keyboard.up('w');
  const walk=await page.evaluate(()=>{
   const times=window.walkFrames;
   window.walkFrames=null;
   const gaps=times.slice(1).map((t,i)=>t-times[i]);
   return {links:window.startupMetrics.links,frames:gaps.length,
    worstFrameMs:Math.round(Math.max(0,...gaps)),over50ms:gaps.filter(g=>g>50).length};
  });
  walk.links-=data.links;
  console.log(JSON.stringify({visit,formFilledMs,townMs,...data,walk}));
 }
}finally{
 await browser?.close();
 await app?.close();
 await rm(accountsDir,{recursive:true,force:true});
}
