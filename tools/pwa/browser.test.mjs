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
