// Run against an isolated Web export with Playwright and Chromium.
import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';
import {startLocalServer} from './server.mjs';
import {makeStore} from './standalone-runtime/world-store.mjs';

const [webRoot,playwright,executablePath] = process.argv.slice(2);
if (!executablePath) throw Error('Pass WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE');
const {chromium} = await import(pathToFileURL(playwright).href);
const accountsDir = await mkdtemp(join(tmpdir(),'willowbrook-flight-reload-'));
const account = {username:'qa_pilot',password:'disposable pilot test'};
const options = {port:0,webRoot,accountsDir,chatEnabled:true};
let browser, app;
try {
  app = await startLocalServer({...options,seedAccounts:[account]});
  await app.close();
  const file = join(accountsDir,'preview-accounts-v1.json');
  const store = makeStore(file);
  const pilot = store.state.profiles[account.username];
  pilot.flightGear = ['jetpack'];
  pilot.stars = 37;
  store.save();
  app = await startLocalServer(options);
  browser = await chromium.launch({executablePath,headless:true,args:['--enable-unsafe-swiftshader']});
  const page = await browser.newPage({viewport:{width:880,height:554},hasTouch:true});
  const canvas = page.locator('#canvas');
  const ready = () => page.locator('#family-chat-toggle').waitFor({state:'visible',timeout:90000});
  async function boost(socket) {
    await canvas.focus();
    await socket.waitForEvent('framesent',{predicate:({payload}) => {
      const pose = JSON.parse(payload);
      return pose.type === 'move' && pose.zone === 'town' && pose.grounded && pose.jetpack === 'worn';
    }});
    const airborne = socket.waitForEvent('framesent',{timeout:15000,predicate:({payload}) => {
      const pose = JSON.parse(payload);
      return pose.type === 'move' && pose.zone === 'town' && pose.y > 3 && pose.jetpack === 'boost';
    }});
    await page.keyboard.down('Space');
    await airborne;
    await page.keyboard.up('Space');
  }
  await page.goto('http://127.0.0.1:'+app.address.port);
  await page.locator('#signin-user').fill(account.username,{timeout:90000});
  await page.locator('#signin-pass').fill(account.password);
  const connected = page.waitForEvent('websocket');
  await page.locator('#signin-submit').click();
  const socket = await connected;
  await ready();
  // A fresh browser has no local license files. Use the actual HUD button.
  await canvas.tap({position:{x:70,y:130}});
  await page.keyboard.press('Enter');
  await page.keyboard.press('Escape');
  await boost(socket);
  const resumed = page.waitForEvent('websocket',{timeout:90000});
  await page.reload();
  const next = await resumed;
  await ready();
  await boost(next);
  assert.equal(makeStore(file).state.profiles[account.username].stars,37);
  console.log('PASS account jetpack equips from the Town HUD and boosts after reload without another purchase');
} finally {
  await browser?.close();
  await app?.close();
  await rm(accountsDir,{recursive:true,force:true});
}
