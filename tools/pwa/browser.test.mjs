import { readFile } from 'node:fs/promises';
import vm from 'node:vm';
import test from 'node:test';
import assert from 'node:assert/strict';

async function runtime(href, { tabAvailable = true } = {}) {
  const replacements = [];
  const window = {
    location: { href, origin: new URL(href).origin },
    history: { replaceState: (...args) => replacements.push(args[2]) },
    addEventListener() {},
    matchMedia: () => ({ matches: false }),
  };
  const navigator = {
    locks: { request: async (_name, options, action) =>
      action ? action(tabAvailable ? {} : null) : options() },
  };
  vm.runInNewContext(await readFile(new URL('../../web/pwa.js', import.meta.url), 'utf8'), {
    window, navigator, URL, Set, Promise, JSON, console,
    setTimeout, clearTimeout,
  });
  return { api: window.paBrowser, replacements };
}

test('auth URL is captured and scrubbed before Flutter starts', async () => {
  const href = 'https://learn.example/auth/callback?flow=recovery&code=private#access_token=also-private';
  const { api, replacements } = await runtime(href);
  assert.equal(api.initialAuthUrl, href);
  assert.deepEqual(replacements, ['/#/auth/callback']);
  api.clearAuthUrl();
  assert.equal(api.initialAuthUrl, null);
  assert.equal(api.stateJson().includes('private'), false);
});

test('ordinary learning links are not rewritten or mistaken for auth', async () => {
  const { api, replacements } = await runtime('https://learn.example/#/topics');
  assert.equal(api.initialAuthUrl, null);
  assert.deepEqual(replacements, []);
  assert.equal(JSON.parse(api.stateJson()).ready, false);
});

test('recovery token hash is captured privately and removed from the address bar', async () => {
  const href = 'https://learn.example/auth/callback?flow=recovery#token_hash=private-hash&type=recovery';
  const { api, replacements } = await runtime(href);
  assert.equal(api.initialAuthUrl, href);
  assert.deepEqual(replacements, ['/#/auth/callback']);
  assert.equal(api.stateJson().includes('private-hash'), false);
  api.clearAuthUrl();
  assert.equal(api.initialAuthUrl, null);
});

test('refreshing a scrubbed callback routes safely instead of leaving a spinner', async () => {
  const { api } = await runtime('https://learn.example/#/auth/callback');
  assert.equal(new URL(api.initialAuthUrl).searchParams.get('error_code'), 'callback_lost');
});

test('guest transaction uses a browser lock and propagates storage failure', async () => {
  const { api } = await runtime('https://learn.example/');
  assert.equal(await api.withGuestLock(async () => 'saved'), 'saved');
  await assert.rejects(api.withGuestLock(async () => { throw new Error('quota'); }), /quota/);
});

test('a second app tab cannot edit learning records concurrently', async () => {
  const { api } = await runtime('https://learn.example/', { tabAvailable: false });
  const state = JSON.parse(api.stateJson());
  assert.equal(state.tabActive, false);
  assert.equal(state.tabBlocked, true);
});

test('callback loads fresh bootstrap and Dart entrypoint despite an old worker', async () => {
  const html = await readFile(new URL('../../web/index.html', import.meta.url), 'utf8');
  const entry = html.match(/<script id="flutter-entry">([\s\S]*?)<\/script>/)?.[1];
  assert.ok(entry, 'shell must choose its entrypoint before Flutter starts');
  const bootstrap = (await readFile(new URL('../../web/flutter_bootstrap.js', import.meta.url), 'utf8'))
    .replace('{{flutter_js}}', '').replace('{{flutter_build_config}}', '');
  for (const callback of [false, true]) {
    const scripts = [];
    let startupFailed = false;
    const window = { paBrowser: { initialAuthUrl: callback ? 'captured' : null }, addEventListener() {}, paStartupFailed() { startupFailed = true; } };
    const document = { baseURI: 'https://learn.example/', createElement: () => ({}), body: { appendChild: (script) => scripts.push(script) } };
    vm.runInNewContext(entry, { window, document });
    const scriptUrl = new URL(scripts[0].src, document.baseURI);
    assert.equal(scriptUrl.pathname, '/flutter_bootstrap.js');
    assert.equal(scriptUrl.searchParams.has('auth_entry'), callback);
    scripts[0].onerror();
    assert.equal(startupFailed, true);
    const _flutter = { buildConfig: { builds: [{ mainJsPath: 'main.dart.js' }] }, loader: { load: async () => {} } };
    vm.runInNewContext(bootstrap, { window, document, _flutter, URL });
    const mainUrl = new URL(_flutter.buildConfig.builds[0].mainJsPath, document.baseURI);
    assert.equal(mainUrl.pathname, '/main.dart.js');
    assert.equal(mainUrl.searchParams.has('auth_entry'), callback);
  }
});
