import { mkdtemp, mkdir, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import assert from 'node:assert/strict';
import test from 'node:test';
import { makeAssetManifest } from '../build_pwa.mjs';
import { createPreviewServer } from '../serve_pwa.mjs';

test('build hash changes with assets and worker is not included in its own cache', async () => {
  const dir = await mkdtemp(path.join(tmpdir(), 'pa-pwa-build-'));
  try {
    await writeFile(path.join(dir, 'index.html'), '<html>version one</html>');
    await writeFile(path.join(dir, 'pwa-worker.js'), 'generated worker');
    const first = await makeAssetManifest(dir);
    assert.deepEqual(first.assets, ['index.html']);
    await writeFile(path.join(dir, 'index.html'), '<html>version two</html>');
    assert.notEqual((await makeAssetManifest(dir)).build, first.build);
  } finally { await rm(dir, { recursive: true, force: true }); }
});

test('preview serves callback shell, real 404 assets, MIME and no-store worker', async () => {
  const dir = await mkdtemp(path.join(tmpdir(), 'pa-pwa-server-'));
  let server;
  try {
    await writeFile(path.join(dir, 'index.html'), '<html>shell</html>');
    await writeFile(path.join(dir, 'pwa-worker.js'), 'worker');
    await writeFile(path.join(dir, 'renderer.wasm'), 'wasm');
    await mkdir(path.join(dir, 'assets'));
    server = createPreviewServer(dir);
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    const base = `http://127.0.0.1:${server.address().port}`;
    const callback = await fetch(`${base}/auth/callback?code=private`);
    assert.equal(callback.status, 200);
    assert.match(await callback.text(), /shell/);
    assert.equal(callback.headers.get('cache-control'), 'no-store');
    assert.equal((await fetch(`${base}/assets/missing.json`)).status, 404);
    assert.equal((await fetch(`${base}/unrecognised`)).status, 404);
    assert.match((await fetch(`${base}/renderer.wasm`)).headers.get('content-type'), /application\/wasm/);
    assert.equal((await fetch(`${base}/pwa-worker.js`)).headers.get('cache-control'), 'no-store');
    assert.equal((await fetch(`${base}/%2e%2e%2foutside`)).status, 403);
  } finally {
    if (server) await new Promise((resolve) => server.close(resolve));
    await rm(dir, { recursive: true, force: true });
  }
});
