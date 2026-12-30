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
const full = [...world, '--willowbrook-lazy-scene'];
assert.deepEqual(launch(''), full);
assert.deepEqual(launch('?shared-world=1'), [...full, '--shared-world']);
assert.deepEqual(launch('?shared-world=0'), full);
assert.deepEqual(launch('?classic=1&shared-world=1'), []);
assert.deepEqual(launch('?town-stream=0&shared-world=1'), full.filter(x => x !== '--town-stream'));
assert.deepEqual(launch('?island-travel=1&shared-world=1'), [...full, '--island-travel', '--shared-world']);
assert.deepEqual(launch('?home-door=1'), [...world, '--home-door', '--willowbrook-lazy-scene']);
assert.deepEqual(launch('?home-door=1&classic=1'), []);
assert.deepEqual(launch('?home-door=1&interiors-stream=0'), full.filter(x => x !== '--interiors-stream'));
assert.deepEqual(launch('?lite=0&unknown=1'), full);
assert.deepEqual(launch('?classic=1&woods-full=1&interiors-stream=1&lazy-scene=1'), []);
assert.deepEqual(launch('?classic=0&woods-full=1', {classic:true}), []);
assert.deepEqual(launch('?lazy-scene=0'), world);
assert.deepEqual(launch('?lazy-scene=1', {lazy:false}), world);
assert.deepEqual(launch('?woods-trail=1'), full.map(x => x === '--woods-full' ? '--woods-trail' : x));
assert.deepEqual(launch('?woods-full=0&interiors-stream=0'), full.filter(x => !['--woods-full','--interiors-stream'].includes(x)));
assert.deepEqual(launch('', {args:['--','--other']}), ['--','--other',...full.slice(1)]);
assert.deepEqual(launch('?classic=1', {args:['--','--other']}), ['--','--other']);
console.log('PASS Web defaults, classic rollback, stock template and individual launch options');
