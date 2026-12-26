// node browser-preview/test-travel.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE [CAPTURE_DIR]
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {startLocalServer} from '../game/network/browser/server.mjs';

const [web, playwright, executablePath, captures] = process.argv.slice(2);
const {chromium} = await import(pathToFileURL(playwright).href);
const server = await startLocalServer({port:0,webRoot:resolve(web)});
let browser;
try {
  browser = await chromium.launch({executablePath,headless:true});
  const page = await browser.newPage({hasTouch:true,serviceWorkers:'block'});
  const url = 'http://127.0.0.1:'+server.address.port;
  // Load the exported shell and its stylesheet, without opening a game account.
  await page.route('**/index.js',route=>route.fulfill({contentType:'application/javascript',body:`
    class Engine { static getMissingFeatures(){return []} startGame(){return new Promise(()=>{})} }`}));
  await page.goto(url);
  await page.evaluate(()=>document.getElementById('status').remove());
  for (const [key,title,width,height] of [
    ['town','Willowbrook Town',1100,640],['ferry','Sailing to the Island',360,690],
    ['woods','Firefly Woods',640,320],['plane','Airfield',960,540],['cafe','Sunny Cafe',820,540],
    ['skate','Skate Park',760,480],['library','Willowbrook Library',320,560],
    ['paint','Warehouse Yard',390,844],['plane','Air Mail Dash',960,540],
    ['dive','Dive Shop',400,840],['snowbell','Snowbell Island',760,480],
    ['skyhill','Skyhill Park',768,576],['academy','Jetpack Academy',320,560],
    ['museum','Bug Museum',1024,576],['home','The Neighborhood',390,844],
    ['arcade','Willowbrook Arcade',320,560],['city_hall','City Hall',960,540],
    ['store','General Store',820,540],['vet','Willowbrook Vet',320,560],
    ['salon','Salon',820,540],
  ]) {
    await page.setViewportSize({width,height});
    await page.evaluate(([key,title])=>{
      const trip=window.WillowbrookTravel;
      trip.prepare(key);
      trip.begin(key,title);
    },[key,title]);
    await page.waitForFunction(()=>{
      const film = document.querySelector('#wb-trip video');
      return film.loop && film.muted && film.currentTime > .15 && film.videoWidth === 1024;
    },null,{timeout:5000});
    const poster = page.locator('#wb-trip img');
    await poster.evaluate(img=>img.decode());
    if (key==='paint') assert.ok(await poster.evaluate(img=>img.naturalHeight>img.naturalWidth));
    if (key==='home' || key==='arcade') {
      for (const media of ['img','video']) {
        const focus = await page.locator('#wb-trip '+media).evaluate(el=>getComputedStyle(el).objectPosition);
        assert.equal(focus,'38% 50%',key+' portrait crop');
      }
    }
    assert.equal(await page.locator('#wb-trip').count(),1);
    assert.equal(await page.locator('#wb-trip .title').textContent(),title);
    const frame = await page.locator('#wb-trip .film').boundingBox();
    const caption = await page.locator('#wb-trip .caption').boundingBox();
    assert.ok(frame.width>=width && frame.height>=height && caption.y>=0 && caption.y+caption.height<=height+1 && caption.width<=width,key);
    assert.ok(await page.locator('#wb-trip .caption').evaluate(el=>el.scrollWidth<=el.clientWidth));
    if (captures) await page.screenshot({path:resolve(captures,key+'.png')});
    assert.ok(await page.evaluate(()=>{
      const film = document.querySelector('#wb-trip video');
      WillowbrookTravel.finish();
      return !document.querySelector('#wb-trip') && film.paused;
    }));
  }
  const failed = page.waitForEvent('requestfailed',req=>req.url().endsWith('/travel/bank.mp4'));
  await page.route('**/travel/bank.mp4',route=>route.abort(),{times:1});
  await page.evaluate(()=>WillowbrookTravel.begin('bank','Willowbrook Bank'));
  await failed;
  await page.locator('#wb-trip img').evaluate(img=>img.decode());
  assert.equal(await page.locator('#wb-trip video').getAttribute('src'),null);
  await page.evaluate(()=>WillowbrookTravel.begin('bank','Willowbrook Bank'));
  await page.waitForFunction(()=>document.querySelector('#wb-trip video').currentTime>.15);
  await page.emulateMedia({reducedMotion:'reduce'});
  await page.waitForSelector('#wb-trip video',{state:'detached'});
  await page.evaluate(()=>WillowbrookTravel.begin('paint','Warehouse Yard'));
  assert.equal(await page.locator('#wb-trip video').count(),0);
  assert.equal(await page.locator('#wb-trip .film').evaluate(el=>getComputedStyle(el).animationName),'none');
  await page.emulateMedia({reducedMotion:'no-preference'});
  await page.evaluate(()=>WillowbrookTravel.begin('paint','Warehouse Yard'));
  await page.waitForFunction(()=>document.querySelector('#wb-trip video').currentTime>.15);
  await page.evaluate(()=>WillowbrookTravel.finish());
  await page.waitForSelector('#wb-trip',{state:'detached'});
  console.log('PASS 20 silent travel loops, poster fallback and retry, repeated trips, tablet and portrait fit, reduced motion and cleanup');
} finally {
  await browser?.close();
  await server.close();
}
