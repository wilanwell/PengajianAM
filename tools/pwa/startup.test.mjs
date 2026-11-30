import { readFile } from 'node:fs/promises';
import vm from 'node:vm';
import assert from 'node:assert/strict';
import test from 'node:test';

test('shell catches missing bootstrap and main scripts before Flutter can report errors', async () => {
  const html = await readFile(new URL('../../web/index.html', import.meta.url), 'utf8');
  const guard = html.match(/<script id="startup-guard">([\s\S]*?)<\/script>/)?.[1];
  assert.ok(guard, 'startup failure handling must live in the cached HTML shell');
  const handlers = new Map();
  const message = { textContent: '' };
  const shell = { appendChild() {} };
  const elements = { startup: shell, 'startup-message': message };
  const window = { addEventListener: (type, handler) => handlers.set(type, handler), location: { reload() {} } };
  const document = {
    getElementById: (id) => elements[id],
    createElement: () => ({}),
    addEventListener: (type, handler) => handlers.set(type, handler),
  };
  vm.runInNewContext(guard, { window, document, setTimeout() {}, clearTimeout() {} });
  handlers.get('error')({ target: { tagName: 'SCRIPT', src: 'main.dart.js' } });
  assert.match(message.textContent, /Sambungkan Internet/);
  assert.match(html, /entry\.onerror\s*=\s*\(\)\s*=>\s*window\.paStartupFailed\(\)/);
});

test('engine startup failures reach the shell and font resources use the local origin', async () => {
  const source = (await readFile(new URL('../../web/flutter_bootstrap.js', import.meta.url), 'utf8'))
    .replace('{{flutter_js}}', '').replace('{{flutter_build_config}}', '');
  let options;
  let failures = 0;
  const window = { addEventListener() {}, paStartupFailed() { failures++; } };
  vm.runInNewContext(source, {
    window, document: { baseURI: 'https://learn.example/', getElementById: () => null }, URL,
    _flutter: { loader: { load: (value) => { options = value; return Promise.resolve(); } } },
  });
  assert.equal(typeof options.onEntrypointLoaded, 'function');
  await options.onEntrypointLoaded({ initializeEngine: async () => { throw new Error('renderer failed'); } });
  assert.equal(failures, 1);
  assert.equal(options.config.fontFallbackBaseUrl, 'https://learn.example/fonts/');
  const font = await readFile(new URL('../../web/fonts/roboto/v32/KFOmCnqEu92Fr1Me4GZLCzYlKw.woff2', import.meta.url));
  assert.equal(font.subarray(0, 4).toString(), 'wOF2');
});
