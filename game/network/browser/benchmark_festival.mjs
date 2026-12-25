// SPDX-License-Identifier: MIT
// Use a disposable instrumented Web export only. Arguments are
// WEB_ROOT PLAYWRIGHT_INDEX CHROME TRIAL [additional trials...].
// FestivalProbe
// In a temporary checkout, copy browser-preview/benchmark_festival.gd.txt to game/benchmark_festival.gd
// and append FestivalProbe="*res://game/benchmark_festival.gd" to [autoload] in project.godot.
// Build Web Preview with browser-preview/build-web.sh or build.ps1 into a fresh directory.
// node game/network/browser/benchmark_festival.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROME
// Never distribute the instrumented export.
import {startLocalServer} from './server.mjs';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';
const [webRoot,pw,executablePath,...trials]=process.argv.slice(2);
const {chromium}=await import(pathToFileURL(pw).href);
const accountsDir=await mkdtemp(join(tmpdir(),'wb-graphics-'));
const profile={username:'graphics_qa',password:'fixture password 987'};
let app,browser;
try{
 app=await startLocalServer({port:0,accountsDir,webRoot,seedAccounts:[profile],chatEnabled:true});
 browser=await chromium.launch({headless:true,executablePath,args:['--enable-unsafe-swiftshader']});
 for(const trial of trials.length?trials:["festival"]){
  const page=await browser.newPage({viewport:{width:960,height:600},hasTouch:true,serviceWorkers:'block'});
  page.setDefaultTimeout(90000);
  page.on('console',m=>{if(m.type()==='error'||/PROFILE|SCRIPT ERROR|Parse Error|Invalid call/.test(m.text()))console.log(m.text().slice(0,200));});
  await page.goto('http://127.0.0.1:'+app.address.port+'/?lite=0&trial='+trial,{waitUntil:'domcontentloaded'});
  await page.fill('#signin-user',profile.username);
  await page.fill('#signin-pass',profile.password);
  await page.click('#signin-submit');
  await page.locator('#family-chat-toggle').waitFor({state:'visible'});
  console.log(trial,'Town ms',await page.evaluate(()=>Math.round(performance.now())));
   const captures=await mkdtemp(join(tmpdir(),'wb-festival-'));
   console.log('Screenshots',captures);
   for(let i=0;;i++){
    await page.waitForFunction(()=>window.capture||window.probeDone);
    if(await page.evaluate(()=>!!window.probeDone))break;
    await page.screenshot({path:join(captures,'festival-'+i+'.png')});
    await page.evaluate(()=>{window.capture=false;});
   }

  await page.close();
 }
}finally{
 await browser?.close();
 await app?.close();
 await rm(accountsDir,{recursive:true,force:true});
}
