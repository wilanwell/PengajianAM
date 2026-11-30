import { readFile } from 'node:fs/promises';
import vm from 'node:vm';
import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';

const origin = 'https://learn.example';
const assets = ['index.html', 'main.dart.js', 'assets/guest/catalog.json'];

async function worker({ failAsset, windows = 1 } = {}) {
  const listeners = new Map();
  const stores = new Map();
  const calls = [];
  let skipped = 0;
  const corrupt = new Set();
  const key = (request) => typeof request === 'string' ? request : request.url;
  const network = async (request) => {
    const url = key(request);
    calls.push(url);
    if (url.endsWith(failAsset ?? '__no_failure__')) return new Response('', { status: 404 });
    const body = corrupt.has(url) ? '<html>wrong build</html>' : url.endsWith('index.html') ? '<html>shell</html>' : 'asset';
    if (request.integrity && request.integrity !== `sha256-${createHash('sha256').update(body).digest('base64')}`) {
      throw new Error('integrity mismatch');
    }
    return new Response(body);
  };
  const caches = {
    has: async (name) => stores.has(name),
    keys: async () => [...stores.keys()],
    delete: async (name) => stores.delete(name),
    open: async (name) => {
      if (!stores.has(name)) stores.set(name, new Map());
      const store = stores.get(name);
      return {
        addAll: async (requests) => {
          for (const request of requests) {
            const response = await network(request);
            if (!response.ok) throw new Error('download failed');
            store.set(key(request), response);
          }
        },
        match: async (request) => store.get(key(request))?.clone(),
        keys: async () => [...store.keys()].map((url) => new Request(url)),
      };
    },
  };
  const self = {
    registration: { scope: `${origin}/` },
    clients: {
      claim: async () => {},
      matchAll: async () => Array.from({ length: windows }, () => ({ url: `${origin}/#/quiz` })),
    },
    skipWaiting: async () => { skipped++; },
    addEventListener: (name, listener) => listeners.set(name, listener),
  };
  const source = (await readFile(new URL('../../web/pwa-worker.js', import.meta.url), 'utf8'))
    .replace('__PWA_BUILD__', JSON.stringify('test-build'))
    .replace('__PWA_ASSETS__', JSON.stringify(assets))
    .replace('__PWA_INTEGRITY__', JSON.stringify(Object.fromEntries(assets.map((name) => [
      name, `sha256-${createHash('sha256').update(name === 'index.html' ? '<html>shell</html>' : 'asset').digest('base64')}`,
    ]))));
  vm.runInNewContext(source, { self, caches, fetch: network, Request, Response, URL, console });
  return {
    stores, calls,
    corruptAsset: (name) => corrupt.add(`${origin}/${name}`),
    get skipped() { return skipped; },
    async event(name) {
      let promise;
      listeners.get(name)({ waitUntil: (p) => { promise = p; } });
      await promise;
    },
    async request(url, { method = 'GET', mode = 'cors' } = {}) {
      let result;
      listeners.get('fetch')({
        request: { url, method, mode },
        respondWith: (p) => { result = p; },
      });
      return result;
    },
    async message(type) {
      let promise;
      let reply;
      listeners.get('message')({
        data: { type },
        ports: [{ postMessage: (value) => { reply = value; } }],
        waitUntil: (p) => { promise = p; },
      });
      await promise;
      return reply;
    },
  };
}

test('offline install is ready only after every required static asset exists', async () => {
  const w = await worker();
  assert.equal((await w.message('PWA_STATUS')).ready, false);
  await w.event('install');
  assert.equal((await w.message('PWA_STATUS')).ready, true);
  assert.equal(w.skipped, 0, 'install must not interrupt the current app');
});

test('failed download removes partial cache and never reports offline ready', async () => {
  const w = await worker({ failAsset: 'catalog.json' });
  await assert.rejects(w.event('install'), /download failed/);
  assert.equal((await w.message('PWA_STATUS')).ready, false);
  assert.equal(w.stores.size, 0);
});

test('evicted cache entries invalidate offline readiness', async () => {
  const w = await worker();
  await w.event('install');
  [...w.stores.values()][0].delete(`${origin}/main.dart.js`);
  assert.equal((await w.message('PWA_STATUS')).ready, false);
});

test('retry repairs an evicted asset without requiring a different build', async () => {
  const w = await worker();
  await w.event('install');
  [...w.stores.values()][0].delete(`${origin}/main.dart.js`);
  assert.equal((await w.message('PWA_STATUS')).ready, false);
  assert.equal((await w.message('PWA_REPAIR')).ready, true);
  assert.equal(await (await w.request(`${origin}/main.dart.js`)).text(), 'asset');
});

test('HTTP 200 HTML fallback or changed release cannot become a ready cache', async () => {
  const w = await worker();
  w.corruptAsset('main.dart.js');
  await assert.rejects(w.event('install'), /integrity mismatch/);
  assert.equal((await w.message('PWA_STATUS')).ready, false);
});

test('repair refuses new-release bytes in an older active cache', async () => {
  const w = await worker();
  await w.event('install');
  [...w.stores.values()][0].delete(`${origin}/main.dart.js`);
  w.corruptAsset('main.dart.js');
  assert.equal((await w.message('PWA_REPAIR')).ready, false);
});

test('private data, callback requests and unexpected asset queries are never cached', async () => {
  const w = await worker();
  await w.event('install');
  for (const url of [
    'https://db.supabase.co/rest/v1/profiles',
    `${origin}/api/private`,
    `${origin}/auth/callback?code=private-code`,
    `${origin}/flutter_bootstrap.js?auth_entry=2`,
    `${origin}/main.dart.js?auth_entry=2`,
    `${origin}/main.dart.js?access_token=private-token`,
    `${origin}/storage/profile.jpg`,
  ]) {
    assert.equal(await w.request(url), undefined, url);
  }
  assert.equal(await w.request(`${origin}/main.dart.js`, { method: 'POST' }), undefined);
  const cached = [...w.stores.values()][0];
  assert.deepEqual([...cached.keys()].sort(), assets.map((p) => `${origin}/${p}`).sort());
});

test('cached navigation shell and guest catalog work with the network absent', async () => {
  const w = await worker();
  await w.event('install');
  const calls = w.calls.length;
  assert.match(await (await w.request(`${origin}/`, { mode: 'navigate' })).text(), /shell/);
  assert.equal(await (await w.request(`${origin}/assets/guest/catalog.json`)).text(), 'asset');
  assert.equal(w.calls.length, calls);
});

test('waiting build keeps old cache until activation and requires explicit update', async () => {
  const w = await worker();
  w.stores.set('pa-pwa-old-build', new Map());
  await w.event('install');
  assert.equal(w.stores.has('pa-pwa-old-build'), true);
  assert.equal(w.skipped, 0);
  assert.equal((await w.message('PWA_ACTIVATE')).activating, true);
  assert.equal(w.skipped, 1);
  await w.event('activate');
  assert.equal(w.stores.has('pa-pwa-old-build'), false);
});

test('update refuses activation while another app tab could still be learning', async () => {
  const w = await worker({ windows: 2 });
  await w.event('install');
  assert.equal((await w.message('PWA_ACTIVATE')).blocked, true);
  assert.equal(w.skipped, 0);
});
