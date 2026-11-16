import { mkdtemp, mkdir, writeFile, readFile, readdir, rm, symlink } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { createHash } from 'node:crypto';
import assert from 'node:assert/strict';
import test from 'node:test';
import { prepareVercel } from '../prepare_vercel.mjs';

async function fixture() {
  const root = await mkdtemp(path.join(tmpdir(), 'pa-vercel-'));
  const source = path.join(root, 'web');
  const destination = path.join(root, 'deployment');
  await mkdir(source);
  const assets = ['index.html', 'main.dart.js'];
  const contents = { 'index.html': '<html>PWA</html>', 'main.dart.js': 'app();' };
  const integrity = {};
  for (const name of assets) {
    await writeFile(path.join(source, name), contents[name]);
    integrity[name] = `sha256-${createHash('sha256').update(contents[name]).digest('base64')}`;
  }
  const writeWorker = async () => writeFile(path.join(source, 'pwa-worker.js'),
    `const BUILD = "test-build";\nconst ASSETS = ${JSON.stringify(assets)};\nconst INTEGRITY = ${JSON.stringify(integrity)};\n`);
  await writeWorker();
  return { root, source, destination, assets, integrity, writeWorker };
}

test('deployment contains verified PWA assets only and preserves account linkage', async () => {
  const f = await fixture();
  try {
    await writeFile(path.join(f.source, '.env'), 'private');
    await writeFile(path.join(f.root, 'thesis-private.txt'), 'private');
    await mkdir(path.join(f.destination, '.vercel'), { recursive: true });
    await writeFile(path.join(f.destination, '.vercel/project.json'), '{"projectId":"existing"}');
    const result = await prepareVercel(f);
    const staticDir = path.join(f.destination, '.vercel/output/static');
    assert.deepEqual((await readdir(staticDir)).sort(), ['index.html', 'main.dart.js', 'pwa-worker.js']);
    assert.equal(await readFile(path.join(f.destination, '.vercel/project.json'), 'utf8'), '{"projectId":"existing"}');
    assert.equal(result.build, 'test-build');
    assert.equal(result.files, 3);
    const config = JSON.parse(await readFile(path.join(f.destination, '.vercel/output/config.json'), 'utf8'));
    assert.equal(config.version, 3);
    assert.ok(config.routes.some((r) => r.src === '^/auth/callback$' && r.dest === '/index.html'));
    assert.ok(config.routes.some((r) => r.status === 404));
    const cache = config.routes.find((r) => r.headers?.['Cache-Control']);
    assert.match(cache.headers['Cache-Control'], /no-store|must-revalidate/);
  } finally { await rm(f.root, { recursive: true, force: true }); }
});

test('packaging refuses changed bytes rather than publishing a broken offline cache', async () => {
  const f = await fixture();
  try {
    await writeFile(path.join(f.source, 'main.dart.js'), 'wrong build');
    await assert.rejects(prepareVercel(f), /integrity/i);
  } finally { await rm(f.root, { recursive: true, force: true }); }
});

test('packaging rejects paths that could upload files outside the public build', async () => {
  const f = await fixture();
  try {
    f.assets.push('../thesis-private.txt');
    await f.writeWorker();
    await assert.rejects(prepareVercel(f), /unsafe|path/i);
  } finally { await rm(f.root, { recursive: true, force: true }); }
});

test('staging junction cannot delete or overwrite an external output directory', async () => {
  const f = await fixture();
  try {
    const outside = path.join(f.root, 'outside');
    await mkdir(path.join(outside, 'output'), { recursive: true });
    await writeFile(path.join(outside, 'output/keep.txt'), 'unrelated content');
    await mkdir(f.destination);
    await symlink(outside, path.join(f.destination, '.vercel'), 'junction');
    await assert.rejects(prepareVercel(f), /unsafe|canonical|junction/i);
    assert.equal(await readFile(path.join(outside, 'output/keep.txt'), 'utf8'), 'unrelated content');
  } finally { await rm(f.root, { recursive: true, force: true }); }
});
