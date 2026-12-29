// Renders the real photo strips (the live web engine draws them) into ../assets/strips/, and the sample photos into ../assets/photos/.
// Every mock screen uses these pictures, so a strip in the design looks exactly like a strip from the app.
//   node strips.mjs            all strips below
//   node strips.mjs home edit  only sets whose name starts with these words
import { createServer } from 'node:http';
import { readFile, mkdir, writeFile } from 'node:fs/promises';
import { extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import { photoSVG, PHOTOS } from './photos.mjs';
const { chromium } = createRequire('/')('playwright');

const HERE = fileURLToPath(new URL('.', import.meta.url)), ROOT = normalize(join(HERE, '../../..')), OUT = join(HERE, '../assets');
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp', '.woff2': 'font/woff2' };
const server = createServer(async (q, r) => {
  try {
    const p = join(ROOT, decodeURIComponent(new URL(q.url, 'http://x').pathname).replace(/\/$/, '/index.html'));
    if (!p.startsWith(ROOT)) throw 0;
    const b = await readFile(p); r.writeHead(200, { 'content-type': MIME[extname(p)] || 'application/octet-stream' }); r.end(b);
  } catch { r.writeHead(404); r.end(); }
}).listen(0);
await new Promise((k) => server.once('listening', k));
const base = `http://127.0.0.1:${server.address().port}/`;

// name, preset, edition, layout, photos (null = empty slots), extra cfg
const FOUR = [0, 1, 2, 3], ALT = [4, 5, 6, 7];
const SETS = [];
const add = (name, preset, ed = 'basic', layout = 'strip', photos = FOUR, cfg = {}, scale = 0.6) => SETS.push({ name, preset, ed, layout, photos, cfg, scale });
for (const [id, short] of [['mc_ivory', 'ivory'], ['mc_ink', 'ink'], ['mc_claret', 'claret'], ['mc_sage', 'sage'], ['mc_sky', 'sky'], ['mc_white', 'white'], ['mc_black', 'black'], ['mc_blush', 'blush'], ['mc_butter', 'butter']]) {
  add(`strip-${short}`, id, 'basic', 'strip', ['ink', 'sage', 'blush', 'black'].includes(short) ? ALT : FOUR);
  add(`empty-${short}`, id, 'basic', 'strip', null);
}
export { SETS, add };

const only = process.argv.slice(2);
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1200, height: 900 } });
page.on('pageerror', (e) => console.error('page:', e.message));
await page.goto(base + 'index.html', { waitUntil: 'load' });
await page.waitForFunction(() => window.MC && window.MC._ready, null, { timeout: 60000 });
await page.evaluate(() => document.fonts.ready);
const info = await page.evaluate(() => ({ layouts: (window.MC.LAYOUTS || []).map((l) => l.id), eds: Object.keys(window.MC.ED), presets: window.MC.PRESETS.map((p) => [p.id, p.ed || 'basic', p.name]) }));
console.log(JSON.stringify(info));

await mkdir(join(OUT, 'photos'), { recursive: true }); await mkdir(join(OUT, 'strips'), { recursive: true });
const svgs = Array.from({ length: PHOTOS }, (_, i) => photoSVG(i, 1280, 960));
await page.evaluate(async (list) => {
  window.__ph = await Promise.all(list.map((s) => new Promise((ok, no) => { const im = new Image(); im.onload = () => { const c = document.createElement('canvas'); c.width = 1280; c.height = 960; c.getContext('2d').drawImage(im, 0, 0, 1280, 960); ok(c); }; im.onerror = no; im.src = URL.createObjectURL(new Blob([s], { type: 'image/svg+xml' })); })));
}, svgs);
for (let i = 0; i < PHOTOS; i++) {
  const d = await page.evaluate((k) => { const c = document.createElement('canvas'); c.width = 960; c.height = 720; c.getContext('2d').drawImage(window.__ph[k], 0, 0, 960, 720); return c.toDataURL('image/jpeg', 0.9); }, i);
  await writeFile(join(OUT, 'photos', `photo-${i + 1}.jpg`), Buffer.from(d.split(',')[1], 'base64'));
}
let n = 0;
for (const s of SETS) {
  if (only.length && !only.some((w) => s.name.startsWith(w))) continue;
  const d = await page.evaluate((s) => {
    const MC = window.MC, cfg = { ...MC.cfgFromPreset(s.preset, s.ed), layout: s.layout, ...s.cfg };
    const L = MC.getLayout(cfg.layout, cfg), imgs = s.photos ? L.slots.map((_, i) => window.__ph[s.photos[i % s.photos.length]]) : [];
    const c = document.createElement('canvas'); MC.compose(c, cfg, imgs, { scale: s.scale }); return c.toDataURL('image/png');
  }, s);
  await writeFile(join(OUT, 'strips', s.name + '.png'), Buffer.from(d.split(',')[1], 'base64')); n++;
}
console.log(n, 'strips');
await browser.close(); server.close();
