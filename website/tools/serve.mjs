// Minimal static preview server for the website (no dependencies).
// Usage: node website/tools/serve.mjs [port]
import { createServer } from 'node:http';
import { createReadStream, existsSync, statSync } from 'node:fs';
import { extname, join, normalize, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = process.argv[3] ? resolve(process.argv[3]) : join(dirname(fileURLToPath(import.meta.url)), '..');
const port = Number(process.argv[2]) || 8788;
const types = {
  '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8', '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg',
  '.pdf': 'application/pdf', '.xml': 'application/xml', '.txt': 'text/plain; charset=utf-8',
  '.wav': 'audio/wav', '.mp3': 'audio/mpeg', '.mp4': 'video/mp4', '.webmanifest': 'application/manifest+json',
  '.wasm': 'application/wasm', '.otf': 'font/otf', '.ttf': 'font/ttf',
};

createServer((request, response) => {
  const url = decodeURIComponent(new URL(request.url, 'http://localhost').pathname);
  let path = join(root, normalize(url).replace(/^(\.\.[/\\])+/, ''));
  if (!path.startsWith(root)) { response.writeHead(403).end(); return; }
  const articleMatch = url.match(/^\/article\/[^/]+$/);
  if (articleMatch) path = join(root, 'article.html');
  if (url === '/') path = join(root, 'index.html');
  if (!existsSync(path) || statSync(path).isDirectory()) {
    // Mirror Firebase Hosting's cleanUrls: /resources serves resources.html.
    if (existsSync(`${path}.html`)) path = `${path}.html`;
    else path = join(root, '404.html');
  }
  response.writeHead(path.endsWith('404.html') && !url.endsWith('404.html') ? 404 : 200, {
    'Content-Type': types[extname(path)] || 'application/octet-stream',
    'X-Content-Type-Options': 'nosniff',
    'Cache-Control': 'no-cache',
  });
  createReadStream(path).pipe(response);
}).listen(port, () => console.log(`Website preview: http://127.0.0.1:${port}`));
