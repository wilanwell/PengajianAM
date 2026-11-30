import { readdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { spawnSync } from 'node:child_process';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

export async function makeAssetManifest(directory, workerSource = '') {
  const hash = createHash('sha256').update(workerSource);
  const assets = [];
  const integrity = {};
  async function walk(relative = '') {
    const entries = (await readdir(path.join(directory, relative), { withFileTypes: true }))
      .sort((a, b) => a.name.localeCompare(b.name, 'en'));
    for (const entry of entries) {
      if (entry.name.startsWith('.')) continue;
      const name = relative ? `${relative}/${entry.name}` : entry.name;
      if (entry.isDirectory()) await walk(name);
      else if (!['pwa-worker.js', 'flutter_service_worker.js'].includes(name) && !name.endsWith('.map')) {
        assets.push(name);
        const bytes = await readFile(path.join(directory, name));
        hash.update(name).update(bytes);
        integrity[name] = `sha256-${createHash('sha256').update(bytes).digest('base64')}`;
      }
    }
  }
  await walk();
  return { build: hash.digest('hex').slice(0, 20), assets: assets.sort(), integrity };
}

async function main() {
  const args = ['build', 'web', '--release', '--pwa-strategy=none', '--no-web-resources-cdn', '--no-wasm-dry-run'];
  const result = process.platform === 'win32'
    ? spawnSync('cmd.exe', ['/d', '/s', '/c', `flutter ${args.join(' ')}`], { cwd: root, stdio: 'inherit' })
    : spawnSync('flutter', args, { cwd: root, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) { process.exitCode = result.status ?? 1; return; }
  const output = path.join(root, 'build', 'web');
  const template = await readFile(path.join(root, 'web', 'pwa-worker.js'), 'utf8');
  const { build, assets, integrity } = await makeAssetManifest(output, template);
  for (const required of ['index.html', 'main.dart.js', 'flutter_bootstrap.js', 'pwa.js', 'assets/assets/guest/catalog.json', 'fonts/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2']) {
    if (!assets.includes(required)) throw new Error(`Required offline resource missing: ${required}`);
  }
  const worker = template.replace('__PWA_BUILD__', JSON.stringify(build))
    .replace('__PWA_ASSETS__', JSON.stringify(assets))
    .replace('__PWA_INTEGRITY__', JSON.stringify(integrity));
  await writeFile(path.join(output, 'pwa-worker.js'), worker);
  console.log(`PWA ${build}: ${assets.length} offline resources. Preview: node tools/serve_pwa.mjs`);
}

if (process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url) {
  main().catch((error) => { console.error(error.message); process.exitCode = 1; });
}
