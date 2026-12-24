// SPDX-License-Identifier: MIT
// Run with an isolated Web export, Playwright's index.mjs and a Chromium executable.
import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';
import {startLocalServer} from './server.mjs';

const [webRoot,playwright,executablePath] = process.argv.slice(2);
if (!executablePath) throw Error('Pass WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE');
const {chromium} = await import(pathToFileURL(playwright).href);
const accountsDir = await mkdtemp(join(tmpdir(),'willowbrook-movement-'));
const account = {username:'qa_walker',password:'disposable movement test'};
const app = await startLocalServer({port:0,webRoot,accountsDir,seedAccounts:[account],chatEnabled:true});
let browser;
try {
  browser = await chromium.launch({executablePath,headless:true,args:['--enable-unsafe-swiftshader']});
  // The download hold below needs Playwright to own the pack request.
  const page = await browser.newPage({viewport:{width:880,height:554},hasTouch:true,serviceWorkers:'block'});
  await page.addInitScript(() => {
    const pad = {id:'Test pad',index:0,connected:true,mapping:'standard',
      axes:[0,0,0,0],buttons:Array.from({length:17},()=>({value:0}))};
    navigator.getGamepads = () => [pad.connected ? pad : null];
    window.testPad = pad;
  });
  // Hold the pack so even a fast machine exercises the pre-download form.
  let release;
  const hold = new Promise(resolve => { release = resolve; });
  await page.route('**/index.pck', async route => { await hold; await route.continue(); });
  let connections = 0;
  page.on('websocket', () => connections++);
  await page.goto('http://127.0.0.1:'+app.address.port,{waitUntil:'domcontentloaded'});
  await page.locator('#signin-user').fill(account.username,{timeout:90000});
  await page.locator('#signin-pass').fill('cancel this attempt');
  await page.locator('#signin-submit').click();
  assert.ok(await page.locator('#signin-submit').isDisabled());
  await page.locator('#signin-cancel').click();
  assert.equal(await page.locator('#signin-pass').inputValue(),'');
  await page.locator('#signin-pass').fill(account.password);
  const connected = page.waitForEvent('websocket',{timeout:90000});
  await page.locator('#signin-submit').click();
  assert.equal(connections,0);
  release();
  const socket = await connected;
  const chat = page.locator('#family-chat-toggle');
  await chat.waitFor({state:'visible',timeout:90000});
  assert.equal(connections,1);
  assert.equal(await page.locator('#signin-pass').inputValue(),'');

  // Inspect the actual movement the game shares with other players.
  async function pose(moving) {
    const frame = await socket.waitForEvent('framesent',{timeout:10000,predicate:({payload}) => {
      const p = JSON.parse(payload);
      return p.type === 'move' && p.zone === 'town' && (moving === undefined || p.moving === moving);
    }});
    return JSON.parse(frame.payload);
  }
  async function checkStopped(reason) {
    // Skip one in-flight update. Check the next two samples without waiting
    // for an idle one, since even a runaway player eventually hits a wall.
    await pose();
    const start = await pose();
    const end = await pose();
    assert.equal(start.moving || end.moving,false,reason);
    assert.deepEqual([end.x,end.z],[start.x,start.z],reason);
  }
  const canvas = page.locator('#canvas');
  // Simulate the page receiving a release that does not reach Godot.
  const intercept = type => canvas.evaluate((el,type) => {
    el.addEventListener(type,e=>e.stopImmediatePropagation(),{capture:true,once:true});
  },type);
  for (const keys of [['w'],['ArrowRight'],['s','a']]) {
    await canvas.focus();
    for (const key of keys) await page.keyboard.down(key);
    await pose(true);
    await chat.click();
    await page.locator('#family-chat-entry').waitFor();
    for (const key of keys) await page.keyboard.up(key);
    await page.keyboard.press('Escape');
    await chat.waitFor();
    await checkStopped('Still moving after releasing '+keys.join('+')+' in chat');
  }
  for (const key of ['w','ArrowUp']) {
    await page.keyboard.down(key);
    await pose(true);
    await intercept('keyup');
    await page.keyboard.up(key);
    await checkStopped('Missed keyup for '+key);
  }

  // Upper half of the movement stick at this viewport size.
  await page.mouse.move(60,442);
  await page.mouse.down();
  await pose(true);
  await intercept('mouseup');
  await page.mouse.up();
  await checkStopped('Missed mouse release');
  const cdp = await page.context().newCDPSession(page);
  const touch = (type,touchPoints=[]) => cdp.send('Input.dispatchTouchEvent',{type,touchPoints});
  await touch('touchStart',[{x:60,y:442,id:6}]);
  await pose(true);
  await intercept('touchend');
  await touch('touchEnd');
  await checkStopped('Missed touch release');
  await touch('touchStart',[{x:60,y:496,id:7}]);
  await pose(true);
  await touch('touchCancel');
  await checkStopped('New stick contact failed to release');

  // The browser can drop a controller without delivering a disconnect event.
  await page.evaluate(()=>{ window.testPad.axes[1] = -1; });
  await pose(true);
  await page.evaluate(()=>{ window.testPad.connected = false; });
  await checkStopped('Missing controller left the player running');
  await page.keyboard.down('w');
  await pose(true);
  await page.keyboard.up('w');
  await checkStopped('Still moving after a normal W release');
  console.log('PASS keyboard, mouse, touch and controller movement recover without a reload');
} finally {
  await browser?.close();
  await app.close();
  await rm(accountsDir,{recursive:true,force:true});
}
