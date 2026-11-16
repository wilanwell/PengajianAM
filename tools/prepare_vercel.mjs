import { mkdir, readFile, writeFile, realpath, lstat, rm } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { createHash } from 'node:crypto';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

const normalized = (value) => process.platform === 'win32'
  ? path.normalize(value).toLowerCase() : path.normalize(value);

async function assertCanonicalAncestor(target) {
  try {
    const canonical = await realpath(target);
    if (normalized(canonical) !== normalized(target) || (await lstat(target)).isSymbolicLink()) {
      throw new Error(`Unsafe staging junction or symbolic link: ${target}`);
    }
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
    const parent = path.dirname(target);
    if (parent === target) throw error;
    await assertCanonicalAncestor(parent);
  }
}

function constant(source, name) {
  const match = source.match(new RegExp(`^const ${name} = (.+);$`, 'm'));
  if (!match) throw new Error(`PWA build is missing ${name}; run node tools/build_pwa.mjs first.`);
  return JSON.parse(match[1]);
}

export async function prepareVercel({
  source = path.join(root, 'build/web'),
  destination = path.join(root, 'tmp/vercel-pwa'),
} = {}) {
  source = await realpath(source);
  destination = path.resolve(destination);
  const worker = await readFile(path.join(source, 'pwa-worker.js'), 'utf8');
  const build = constant(worker, 'BUILD');
  const assets = constant(worker, 'ASSETS');
  const integrity = constant(worker, 'INTEGRITY');
  if (!Array.isArray(assets) || !assets.includes('index.html') || !assets.includes('main.dart.js')) {
    throw new Error('Invalid PWA asset manifest.');
  }
  const files = [];
  for (const asset of assets) {
    if (typeof asset !== 'string' || asset.startsWith('/') || asset.includes('\\') ||
        asset.split('/').some((part) => !part || part === '.' || part === '..' || part.startsWith('.'))) {
      throw new Error(`Unsafe public asset path: ${asset}`);
    }
    const target = path.resolve(source, asset);
    const resolved = await realpath(target);
    if (!resolved.startsWith(`${source}${path.sep}`) || (await lstat(target)).isSymbolicLink()) {
      throw new Error(`Unsafe public asset path: ${asset}`);
    }
    const bytes = await readFile(resolved);
    const actual = `sha256-${createHash('sha256').update(bytes).digest('base64')}`;
    if (integrity[asset] !== actual) throw new Error(`PWA integrity mismatch: ${asset}`);
    files.push({ asset, bytes });
  }
  // Only replace this explicitly scoped generated output. Preserve the CLI's
  // sibling project.json so subsequent deployments target the same project.
  const output = path.resolve(destination, '.vercel', 'output');
  if (!output.startsWith(`${destination}${path.sep}`) || path.basename(output) !== 'output' ||
      path.basename(path.dirname(output)) !== '.vercel') throw new Error('Unsafe deployment output path.');
  // Canonical checks include existing ancestors when a directory is missing.
  // A Windows junction at .vercel must never redirect recursive cleanup.
  await assertCanonicalAncestor(destination);
  await assertCanonicalAncestor(path.dirname(output));
  await assertCanonicalAncestor(output);
  await rm(output, { recursive: true, force: true });
  const staticDir = path.join(output, 'static');
  await mkdir(staticDir, { recursive: true });
  for (const { asset, bytes } of files) {
    const target = path.join(staticDir, asset);
    await mkdir(path.dirname(target), { recursive: true });
    await writeFile(target, bytes);
  }
  await writeFile(path.join(staticDir, 'pwa-worker.js'), worker);
  const config = {
    version: 3,
    routes: [
      { src: '^/.*$', headers: {
        'Cache-Control': 'public, max-age=0, must-revalidate',
        'Referrer-Policy': 'no-referrer',
        'X-Content-Type-Options': 'nosniff',
      }, continue: true },
      { src: '^/(?:index\\.html|pwa-worker\\.js|flutter_bootstrap\\.js|pwa\\.js|auth/callback)?$',
        headers: { 'Cache-Control': 'no-store' }, continue: true },
      { src: '^/auth/callback$', dest: '/index.html' },
      { src: '^/$', dest: '/index.html' },
      { handle: 'filesystem' },
      { src: '^/.*$', status: 404 },
    ],
  };
  await writeFile(path.join(output, 'config.json'), `${JSON.stringify(config, null, 2)}\n`);
  return { build, files: files.length + 1, destination, output };
}

if (process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url) {
  prepareVercel().then((result) => console.log(JSON.stringify(result, null, 2)))
    .catch((error) => { console.error(error.message); process.exitCode = 1; });
}
