/* Build placeholders are replaced by tools/build_pwa.mjs. */
const BUILD = __PWA_BUILD__;
const ASSETS = __PWA_ASSETS__;
const INTEGRITY = __PWA_INTEGRITY__;
const CACHE = `pa-pwa-${BUILD}`;
const scope = self.registration.scope;
const assetUrls = ASSETS.map((asset) => new URL(asset, scope).href);
const allowed = new Set(assetUrls);
const shell = new URL('index.html', scope).href;

const assetRequest = (asset) => new Request(new URL(asset, scope).href, {
  cache: 'reload',
  integrity: INTEGRITY[asset],
});

async function repairCache() {
  const cache = await caches.open(CACHE);
  const keys = new Set((await cache.keys()).map((request) => request.url));
  const missing = ASSETS.filter((asset) => !keys.has(new URL(asset, scope).href));
  if (missing.length) await cache.addAll(missing.map(assetRequest));
  return offlineReady();
}

async function offlineReady() {
  if (!await caches.has(CACHE)) return false;
  const cache = await caches.open(CACHE);
  const keys = new Set((await cache.keys()).map((request) => request.url));
  return assetUrls.every((url) => keys.has(url));
}

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    try {
      const cache = await caches.open(CACHE);
      await cache.addAll(ASSETS.map(assetRequest));
    } catch (error) {
      await caches.delete(CACHE);
      throw error;
    }
    // A new build waits until the learner requests it or all old tabs close.
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const name of await caches.keys()) {
      if (name.startsWith('pa-pwa-') && name !== CACHE) await caches.delete(name);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  const url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== new URL(scope).origin) return;
  // Callback query/fragment credentials are handled by the page, never cached.
  if (url.pathname === '/auth/callback' || url.search) return;
  if (request.mode === 'navigate' && url.pathname === new URL(scope).pathname) {
    event.respondWith((async () => {
      const cached = await (await caches.open(CACHE)).match(shell);
      return cached ?? fetch(request);
    })());
  } else if (allowed.has(url.href)) {
    event.respondWith((async () => {
      const cached = await (await caches.open(CACHE)).match(url.href);
      return cached ?? fetch(request);
    })());
  }
});

self.addEventListener('message', (event) => {
  const reply = (value) => event.ports?.[0]?.postMessage(value);
  if (event.data?.type === 'PWA_STATUS') {
    event.waitUntil((async () => reply({ ready: await offlineReady(), build: BUILD }))());
  } else if (event.data?.type === 'PWA_REPAIR') {
    event.waitUntil((async () => {
      try { reply({ ready: await repairCache(), build: BUILD }); }
      catch (_) { reply({ ready: false, build: BUILD }); }
    })());
  } else if (event.data?.type === 'PWA_ACTIVATE') {
    event.waitUntil((async () => {
      const tabs = (await self.clients.matchAll({ type: 'window', includeUncontrolled: true }))
        .filter((client) => client.url.startsWith(scope));
      if (tabs.length > 1 || !await offlineReady()) {
        reply({ blocked: true });
        return;
      }
      reply({ activating: true });
      await self.skipWaiting();
    })());
  }
});
