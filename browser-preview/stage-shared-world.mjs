// Run before importing either a disposable Web project or the Paintball worker.
// This also works in git archives, without Python, editor state or a survey run.
import {constants, copyFileSync, readFileSync, realpathSync, writeFileSync} from 'node:fs';
import {basename, join, resolve, sep} from 'node:path';
import {chartFiles, chartId} from '../tools/island_i1/release_chart.mjs';

import {mainlandId, mainlandDir, clientFiles} from '../tools/mainland_m2/release.mjs';

const root = resolve(import.meta.dirname, '..');
const island = join(root, 'tools/island_i1');
const scripts = [
  'model', 'ocean', 'helm', 'voyage', 'voyage_crew', 'voyage_cross', 'voyage_islands',
  'voyage_bay_art', 'voyage_festival', 'voyage_key', 'voyage_platform', 'voyage_race',
  'voyage_village', 'shared_flight', 'flight_controls', 'ocean_field', 'ocean_pickup',
  'connected_coast', 'connected_desk', 'connected_link', 'connected_pad',
  'connected_shallows', 'connected_voyage'
];
const models = [
  'beach_art/charter_boats/island-offshore-charter.glb',
  'beach_art/charter_boats/island-inshore-charter.glb',
  'beach_art/deep_sea_charters/deep-sea-charters.glb', 'ferry_art/willowbrook-shuttle.glb'
];

const [target, mode] = process.argv.slice(2);
if (!target || !['web','worker'].includes(mode)) throw Error('Expected a staged project and web or worker.');
const stage = realpathSync(target);
if (stage === root || stage.startsWith(root + sep)) throw Error('Stage outside the source tree.');
function copy(src) {
  if (realpathSync(src) !== src) throw Error('Expected a regular source path: ' + src);
  copyFileSync(src, join(stage, basename(src)), constants.COPYFILE_EXCL);
}
for (const file of [...chartFiles, ...scripts.map(s => s+'.gd'), 'voyage_shallows.res', 'voyage_fish.res'])
  copy(join(island, file));
for (const file of models) copy(join(root, 'game', file));
const id = chartId(stage);
if (mode === 'web') {
  const shell = join(stage, 'browser-preview/loading-shell.html');
  const html = readFileSync(shell, 'utf8');
  if (!html.includes('<head>')) throw Error('Missing game shell head.');
  if (!html.includes('const classicBuild = true;')) {
    const terrain = mainlandId({validateClient:true});
    for (const file of clientFiles) copy(join(mainlandDir, file));
    writeFileSync(shell, html.replace('<head>', '<head>\n\t\t<meta name="willowbrook-chart" content="'+id+'">'+
      '\n\t\t<meta name="willowbrook-mainland" content="'+terrain+'">'));
  }
}
console.log('Staged shared world for '+mode+' with chart '+id);
