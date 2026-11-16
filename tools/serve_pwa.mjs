import http from 'node:http';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.woff2': 'font/woff2', '.ttf': 'font/ttf', '.otf': 'font/otf', '.svg': 'image/svg+xml' };

export function createPreviewServer(directory) {
  const root = path.resolve(directory);
  return http.createServer(async (request, response) => {
    response.setHeader('Cache-Control', 'no-store');
    response.setHeader('Referrer-Policy', 'no-referrer');
    response.setHeader('X-Content-Type-Options', 'nosniff');
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      response.writeHead(405).end(); return;
    }
    try {
      const url = new URL(request.url, 'http://localhost');
      const pathname = decodeURIComponent(url.pathname);
      const relative = pathname === '/' || pathname === '/auth/callback' ? 'index.html' : pathname.slice(1);
      const target = path.resolve(root, relative);
      if (!target.startsWith(`${root}${path.sep}`)) { response.writeHead(403).end(); return; }
      const data = await readFile(target);
      response.setHeader('Content-Type', types[path.extname(target)] ?? 'application/octet-stream');
      response.writeHead(200).end(request.method === 'HEAD' ? undefined : data);
    } catch (_) { response.writeHead(404).end('Not found'); }
  });
}

if (process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url) {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../build/web');
  const port = Number(process.env.PWA_PORT ?? 8787);
  createPreviewServer(root).listen(port, '127.0.0.1', () => console.log(`PA STPM PWA: http://localhost:${port}`));
}
