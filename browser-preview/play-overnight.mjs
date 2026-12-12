// SPDX-License-Identifier: MIT
// Loopback rehearsal only. The preview store is outside both the export and project.
import {access, mkdir, readFile, realpath, writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {startLocalServer} from '../game/network/browser/server.mjs';
import {openPreviewAccounts} from '../game/network/browser/preview_accounts.mjs';
import {makeStore} from '../game/network/browser/standalone-runtime/world-store.mjs';

const [folder, godot, mode] = process.argv.slice(2);
if (!folder || !godot || (mode && mode !== '--qa')) {
  throw Error('Usage: node browser-preview/play-overnight.mjs EXPORT_PARENT GODOT_CONSOLE [--qa]');
}
const base = await realpath(folder);
const webRoot = await realpath(join(base, 'release'));
const project = await realpath(join(base, 'stage'));
const exe = await realpath(godot);
const source = fileURLToPath(new URL('../', import.meta.url));
await access(join(webRoot, 'index.pck'));
await access(join(project, 'game/network/paintball/match_worker.gd'));
const port = mode ? 24974 : 24971;
const data = join(base, mode ? 'overnight-qa' : 'morning-playtest');
const accountsDir = join(data, 'accounts');
const marker = join(data, 'willowbrook-overnight-v1');
const seeds = ['maple','clover'].map(username => ({username, password:'meadow42'}));
let fresh = false;
try {
  await mkdir(data);
  fresh = true;
} catch (err) {
  if (err.code !== 'EEXIST') throw err;
  if (await readFile(marker,'utf8') !== 'Disposable local accounts only') throw Error('Unknown test folder');
}
if (fresh) {
  const store = await openPreviewAccounts({accountsDir, source, site:webRoot, makeStore, seeds});
  for (const [i, {username}] of seeds.entries()) {
    const p = store.state.profiles[username];
    p.character = ['male-c','female-b'][i];
    p.stars = 45;
    p.hasJob = true;
    p.starter.unlocked = true;
    const error = store.bank(p, {action:'apply',home:[1,4][i]}, {x:-54,z:-48,interiorBusiness:'bank'});
    if (error) throw Error(error);
  }
  store.save();
  await writeFile(marker,'Disposable local accounts only',{flag:'wx'});
} else {
  // Never seed again or replace an unreadable/missing save.
  await access(join(accountsDir,'preview-accounts-v1.json'));
}
process.env.APPDATA = join(data, 'godot');
await mkdir(process.env.APPDATA, {recursive:true});
const server = await startLocalServer({
  port, accountsDir, webRoot, enableHomeVisits:true, enableNeighborhoods:true,
  enableHideSeek:true, enablePaintballLobbyTransport:true, paintballWorker:{exe, project}
});
console.log('Willowbrook test branch   http://127.0.0.1:' + server.address.port + '/');
console.log('Use maple or clover with password meadow42. Ctrl+C stops this preview.');
process.once('SIGINT', async () => {await server.close(); process.exit(0);});
