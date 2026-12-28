// SPDX-License-Identifier: MIT
// Use a disposable instrumented Web export only. Arguments are
// WEB_ROOT PLAYWRIGHT_INDEX CHROME.
// Copy browser-preview/benchmark_touch.gd.txt to game/touch_probe.gd and add
// TouchProbe="*res://game/touch_probe.gd" under [autoload] in a temporary checkout.
// Run browser-preview/build.ps1 or build-web.sh, then pass the output as WEB_ROOT.
import {startLocalServer} from './server.mjs';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';
const [webRoot,pw,executablePath]=process.argv.slice(2);
const {chromium}=await import(pathToFileURL(pw).href);
const accountsDir=await mkdtemp(join(tmpdir(),'wb-graphics-'));
const profile={username:'graphics_qa',password:'fixture password 987'};
let app,browser;
try{
 app=await startLocalServer({port:0,accountsDir,webRoot,seedAccounts:[profile],chatEnabled:true});
 browser=await chromium.launch({headless:true,executablePath,args:['--enable-unsafe-swiftshader']});
 for(const trial of ['touch']){
  const page=await browser.newPage({viewport:{width:960,height:600},hasTouch:true,serviceWorkers:'block'});
  page.setDefaultTimeout(90000);
  page.on('console',m=>{if(m.type()==='error'||/PROFILE|SCRIPT ERROR|Parse Error|Invalid call/.test(m.text()))console.log(m.text().slice(0,200));});
  await page.addInitScript(()=>{
   const rect=HTMLCanvasElement.prototype.getBoundingClientRect;
   const touch=Object.getOwnPropertyDescriptor(Navigator.prototype,'maxTouchPoints').get;
   window.count={stickHeld:0,padConnected:0,rect:0,touch:0,frames:0,bridgeMs:0};
   function measure(name,fn,that){
    const start=performance.now();
    const result=fn.call(that);
    count[name]++;count.bridgeMs+=performance.now()-start;
    return result;
   }
   HTMLCanvasElement.prototype.getBoundingClientRect=function(){return measure('rect',rect,this);};
   Object.defineProperty(navigator,'maxTouchPoints',{get(){return measure('touch',touch,this);}});
   requestAnimationFrame(function sample(){count.frames++;requestAnimationFrame(sample);});
   addEventListener('touchstart',()=>{window.tapped=performance.now();},{capture:true,passive:true});
  });
  await page.goto('http://127.0.0.1:'+app.address.port+'/?lite=0&trial='+trial,{waitUntil:'domcontentloaded'});
  await page.fill('#signin-user',profile.username);
  await page.fill('#signin-pass',profile.password);
  await page.click('#signin-submit');
  await page.locator('#family-chat-toggle').waitFor({state:'visible'});
  console.log(trial,'Town ms',await page.evaluate(()=>Math.round(performance.now())));
  await page.waitForFunction(()=>!!window.jumpAt);
  await page.waitForTimeout(300);
  await page.evaluate(()=>{
   for(const key of ['stickHeld','padConnected']){
    const original=WillowbrookMovement[key];
    WillowbrookMovement[key]=function(...args){
     const start=performance.now();
     const result=original.apply(this,args);
     count[key]++;count.bridgeMs+=performance.now()-start;
     return result;
    };
   }
  });
  console.log('idle',await page.evaluate(async()=>{
   window.count={stickHeld:0,padConnected:0,rect:0,touch:0,frames:0,bridgeMs:0};
   await new Promise(resolve=>setTimeout(resolve,2000));
   return {...count};
  }));
  const [x,y]=await page.evaluate(()=>{
   const box=document.querySelector('#canvas').getBoundingClientRect();
   return [box.x+box.width*jumpAt[0],box.y+box.height*jumpAt[1]];
  });
  for(let i=0;i<6;i++){
   if(i===3)await page.evaluate(()=>{
    window.dispatchEvent(new Event('blur'));
    window.dispatchEvent(new Event('focus'));
   });
   await page.evaluate(()=>{window.jumped=window.tapped=0;});
   await page.touchscreen.tap(x,y);
   await page.waitForFunction(()=>window.tapped&&window.jumped>=window.tapped,null,{timeout:3000});
   console.log('tap to rising frame ms',await page.evaluate(()=>jumped-tapped));
   await page.waitForTimeout(1200);
  }
  const cdp=await page.context().newCDPSession(page);
  await page.evaluate(()=>{window.count={stickHeld:0,padConnected:0,rect:0,touch:0,frames:0,bridgeMs:0};});
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:82,y:510}]});
  await page.waitForTimeout(1000);
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  console.log('held',await page.evaluate(()=>({...count})));
  await page.close();
 }
}finally{
 await browser?.close();
 await app?.close();
 await rm(accountsDir,{recursive:true,force:true});
}
