// SPDX-License-Identifier: MIT
// node browser-preview/test-loading.mjs WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {startLocalServer} from '../game/network/browser/server.mjs';

const [web, playwright, executablePath] = process.argv.slice(2);
if (!executablePath) throw Error('Pass WEB_ROOT PLAYWRIGHT_INDEX CHROMIUM_EXE');
const {chromium} = await import(pathToFileURL(playwright).href);
const server = await startLocalServer({port:0, webRoot:resolve(web)});
let browser;
try {
	browser = await chromium.launch({executablePath, headless:true});
	const page = await browser.newPage({
		hasTouch:true, serviceWorkers:'block', reducedMotion:'no-preference', viewport:{width:667, height:375},
	});
	// Hold the real shell at each step, even on a warm cache with a fast first draw.
	await page.route('**/index.js', route => route.fulfill({contentType:'application/javascript', body:`
		class Engine {
			static getMissingFeatures() { return []; }
			startGame({onProgress}) {
				return new Promise((resolve, reject) => { window.load = {onProgress, resolve, reject}; });
			}
		}
	`}));
	const bar = page.getByRole('progressbar');
	async function openGame() {
		await page.goto('http://127.0.0.1:' + server.address.port);
		await page.waitForFunction(() => !!window.load);
	}
	async function checkBar(position) {
		assert.equal(await bar.count(), 1);
		assert.equal(await bar.evaluate(el => el.position), position);
		const box = await bar.boundingBox();
		assert.ok(box && box.width > 0 && box.height > 0 && box.y >= 0 && box.y + box.height <= page.viewportSize().height);
	}
	await openGame();
	await checkBar(-1);
	await page.evaluate(() => load.onProgress(1, 4));
	await checkBar(0.25);
	await page.fill('#signin-user', 'town_test');
	await page.fill('#signin-pass', 'disposable');
	await page.tap('#signin-submit');
	await page.evaluate(() => load.onProgress(4, 4));
	await checkBar(-1);
	assert.notEqual(await bar.evaluate(el => getComputedStyle(el).animationName), 'none');
	await page.setViewportSize({width:375, height:667});
	await checkBar(-1);
	await page.evaluate(() => {
		const gate = window.WillowbrookSignIn;
		gate.bind(() => gate.setStatus('Signing in…', true, false, false), () => {}, () => {});
		gate.setOpen(true);
		load.resolve();
	});
	await checkBar(-1);
	await page.evaluate(() => WillowbrookSignIn.firstDraw());
	assert.equal(await page.textContent('#signin-feedback'), 'Signing in…');
	await checkBar(-1);
	await page.evaluate(() => WillowbrookSignIn.setOpen(true, true));
	assert.ok(await page.isVisible('#loading-label'));
	await checkBar(-1);
	await page.evaluate(() => WillowbrookSignIn.setOpen(false));
	assert.equal(await bar.count(), 0);

	await openGame();
	await page.evaluate(() => {
		const gate = window.WillowbrookSignIn;
		gate.bind(() => {}, () => {}, () => {});
		gate.setOpen(true);
		gate.firstDraw();
		load.resolve();
	});
	assert.equal(await bar.count(), 0, 'Idle sign-in should not look busy');
	assert.ok(await page.isVisible('#signin-form'));

	await page.emulateMedia({reducedMotion:'reduce'});
	await page.evaluate(() => sessionStorage.setItem('willowbrook-account-preview-session', 'test'));
	await openGame();
	await page.evaluate(() => {
		const gate = window.WillowbrookSignIn;
		gate.bind(() => {}, () => {}, () => {});
		gate.setStatus('', true, false, true);
		gate.setOpen(true);
		load.resolve();
	});
	await checkBar(-1);
	assert.equal(await bar.evaluate(el => getComputedStyle(el).animationName), 'none');
	await page.evaluate(() => WillowbrookSignIn.setStatus('Sign in again.', false, false, false));
	assert.equal(await bar.count(), 0);
	assert.ok(await page.isVisible('#signin-form'));

	await openGame();
	await page.evaluate(() => load.reject(new Error('Download failed')));
	assert.equal(await bar.count(), 0);
	assert.ok(await page.isVisible('#status-retry'));
	console.log('PASS download, queued sign-in, Town entry, resume, reduced motion and retry');
} finally {
	await browser?.close();
	await server.close();
}
