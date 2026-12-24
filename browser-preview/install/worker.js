// Only public engine and game data. Never cache a login, voice, Desk or game session.
const cacheName = 'willowbrook-binaries-v1';
const files = new Map([
  [new URL('./index.wasm', self.registration.scope).href, 'application/wasm'],
  [new URL('./index.pck', self.registration.scope).href, 'application/octet-stream'],
]);
self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));
self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET' || !files.has(request.url) || request.destination !== '' ||
      request.headers.has('range') || request.headers.has('authorization') ||
      request.headers.has('if-none-match') || request.cache === 'no-store') return;
  const game = download(request);
  event.respondWith(game.then(result => result.response));
  event.waitUntil(game.then(result => result.write).catch(() => {}));
});

async function download(request) {
  let cache, saved;
  try {
    cache = await caches.open(cacheName);
    saved = await cache.match(request);
  } catch {
    return {response:await fetch(request)};
  }
  // Always ask this server. A rollback must take effect on the next launch too.
  const headers = new Headers(request.headers);
  const tag = saved?.headers.get('etag');
  if (tag) headers.set('If-None-Match', tag);
  const response = await fetch(request, {headers, cache:'no-store', credentials:'omit'});
  if (response.status === 304 && tag) return {response:saved};
  if (response.status !== 200 || response.redirected || !response.headers.get('etag') ||
      response.headers.get('content-type')?.split(';')[0] !== files.get(request.url) ||
      /no-store/i.test(response.headers.get('cache-control') || '')) return {response};
  // Stream the response to Godot even when device storage is full.
  return {response, write:cache.put(request, response.clone())};
}
