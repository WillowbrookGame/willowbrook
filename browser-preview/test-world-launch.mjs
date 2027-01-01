// SPDX-License-Identifier: MIT
// Exercise the actual launch block without a Godot install or browser.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {runInNewContext} from 'node:vm';

const html = readFileSync(new URL('./loading-shell.html', import.meta.url), 'utf8');
const begin = html.indexOf('function willowbrookLaunchArgs(');
const end = html.indexOf('(function () {', begin);
assert(begin > 0 && end > begin);
function launch(search, {classic = false, lazy = true, args = []} = {}) {
	const config = {args: [...args]};
	const source = html.slice(begin, end)
		.replace('const lazyTemplate = false;', 'const lazyTemplate = ' + lazy + ';')
		.replace('const classicBuild = false;', 'const classicBuild = ' + classic + ';');
	runInNewContext(source, {GODOT_CONFIG: config, location: {search}, URLSearchParams});
	return config.args;
}
const world = ['--', '--woods-full', '--town-stream', '--ferry-stream',
	'--airfield-stream', '--library-stream', '--interiors-stream'];
const previous = [...world, '--willowbrook-lazy-scene'];
const homes = ['--home-door', '--cedar-grove', '--maple-hollow'];
const connected = ['--island-travel', '--shared-world', '--shared-reef'];
const mainland = ['--mainland-dir=res:/', '--mainland-park'];
const full = [...world, ...homes, '--willowbrook-lazy-scene', ...connected, ...mainland];
const without = (...flags) => full.filter(x => !flags.includes(x));
assert.deepEqual(launch(''), full);
assert.deepEqual(launch('?mainland=0'), without(...mainland));
assert.deepEqual(launch('?maple=0'), without('--maple-hollow',...mainland));
assert.deepEqual(launch('?airfield-stream=0'), without('--airfield-stream','--island-travel','--shared-reef',...mainland));
assert.deepEqual(launch('?shared-world=1'), full);
assert.deepEqual(launch('?shared-world=0'), previous);
assert.deepEqual(launch('?classic=1&shared-world=1'), []);
assert.deepEqual(launch('?town-stream=0&shared-world=1'), previous.filter(x => x !== '--town-stream'));
assert.deepEqual(launch('?island-travel=1&shared-world=1'), full);
assert.deepEqual(launch('?island-travel=0'), without('--island-travel','--shared-reef'));
assert.deepEqual(launch('?ferry-stream=0'), without('--ferry-stream','--island-travel','--shared-reef',...mainland));
assert.deepEqual(launch('?shared-reef=0'), without('--shared-reef'));
assert.deepEqual(launch('?home-door=0'), without(...homes,...mainland));
assert.deepEqual(launch('?cedar=0'), without('--cedar-grove','--maple-hollow',...mainland));
assert.deepEqual(launch('?home-door=1&classic=1'), []);
assert.deepEqual(launch('?home-door=1&interiors-stream=0'), without('--interiors-stream',...homes,...mainland));
assert.deepEqual(launch('?lite=0&unknown=1'), full);
assert.deepEqual(launch('?classic=1&woods-full=1&interiors-stream=1&lazy-scene=1'), []);
assert.deepEqual(launch('?classic=0&woods-full=1', {classic:true}), []);
assert.deepEqual(launch('?lazy-scene=0'), without('--willowbrook-lazy-scene'));
assert.deepEqual(launch('?lazy-scene=1', {lazy:false}), without('--willowbrook-lazy-scene'));
assert.deepEqual(launch('?woods-trail=1'), without(...mainland).map(x => x === '--woods-full' ? '--woods-trail' : x));
assert.deepEqual(launch('?woods-full=0&interiors-stream=0'), without('--woods-full','--interiors-stream',...homes,...mainland));
assert.deepEqual(launch('', {args:['--','--other']}), ['--','--other',...full.slice(1)]);
assert.deepEqual(launch('?classic=1', {args:['--','--other']}), ['--','--other']);
console.log('PASS Web defaults, classic rollback, stock template and individual launch options');
