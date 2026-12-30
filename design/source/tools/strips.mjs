// Renders the real photo strips (the live web engine draws them) into ../assets/strips/, and the sample photos into ../assets/photos/.
// Every mock screen uses these pictures, so a strip in the design looks exactly like a strip from the app.
//   node strips.mjs            all strips below
//   node strips.mjs home edit  only sets whose name starts with these words
import { createServer } from 'node:http';
import { readFile, mkdir, writeFile } from 'node:fs/promises';
import { extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import { photoSVG, PHOTOS, personSVG, backdropSVG, BACKDROPS } from './photos.mjs';
const { chromium } = createRequire('/')('playwright');

const HERE = fileURLToPath(new URL('.', import.meta.url)), ROOT = normalize(join(HERE, '../../..')), OUT = join(HERE, '../assets');
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp', '.woff2': 'font/woff2' };
const server = createServer(async (q, r) => {
  try {
    const p = join(ROOT, decodeURIComponent(new URL(q.url, 'http://x').pathname).replace(/\/$/, '/index.html'));
    if (!p.startsWith(ROOT)) throw 0;
    let b = await readFile(p);
    // The website hides one line behind a comment, so its footer words come out tiny. The new app draws them right, so the design does too.
    if (p.endsWith('/index.html')) b = b.toString().replace('(js/billing.js drawMark)ctx.font=font(fs);', '(js/billing.js drawMark)\nctx.font=font(fs);');
    r.writeHead(200, { 'content-type': MIME[extname(p)] || 'application/octet-stream' }); r.end(b);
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
add('pick-ivory', 'mc_ivory', 'basic', 'strip', [1, 3, 6, null]);
const SHORT = { ivory: FOUR, white: ALT, sky: FOUR, ink: ALT, claret: FOUR };
for (const [c, ph] of Object.entries(SHORT)) { add(`wide-${c}`, `mc_${c}`, 'basic', 'wide', ph); add(`square-${c}`, `mc_${c}`, 'basic', 'square', ph); add(`six-${c}`, `mc_${c}`, 'basic', 'grid6', [0, 1, 2, 3, 4, 5]); add(`nine-${c}`, `mc_${c}`, 'basic', 'grid9', [0, 1, 2, 3, 4, 5, 6, 7, 1]); }
// 9 to 12 are the pictures of two friends in different places, on one background (see DUO)
add('duo-ivory', 'mc_ivory', 'basic', 'strip', [8, 9, 10, 11]); add('duo-ink', 'mc_ink', 'basic', 'strip', [11, 10, 9, 8]);
add('named-ivory', 'mc_ivory', 'basic', 'strip', FOUR, { titleText: '민지와 준호', message: '우리의 첫 겨울', dateOn: true, bottom: 'none' });
add('party-claret', 'mc_claret', 'basic', 'strip', ALT, { titleText: '지우의 열 번째 생일', dateOn: true, bottom: 'none' }); add('empty-party', 'mc_claret', 'basic', 'strip', null, { titleText: '지우의 열 번째 생일', bottom: 'none' });
add('relay-sky', 'mc_sky', 'basic', 'strip', [0, 5, null, null]);
for (const p of ['bday', 'xmas', 'ny', 'val', 'grad']) add(`theme-${p}-1`, `@${p}:0`, p, 'strip', FOUR), add(`theme-${p}-2`, `@${p}:1`, p, 'strip', ALT), add(`theme-${p}-3`, `@${p}:2`, p, 'strip', FOUR), add(`theme-${p}-4`, `@${p}:3`, p, 'strip', ALT);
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
// backgrounds and cut-out people, for shooting with a friend who is far away
const draw = (svg, w, h, type) => page.evaluate(({ svg, w, h, type }) => new Promise((ok, no) => { const im = new Image(); im.onload = () => { const c = document.createElement('canvas'); c.width = w; c.height = h; c.getContext('2d').drawImage(im, 0, 0, w, h); ok(c.toDataURL(type, 0.9)); }; im.onerror = no; im.src = URL.createObjectURL(new Blob([svg], { type: 'image/svg+xml' })); }), { svg, w, h, type });
if (!only.length || only.includes('backdrop')) {
  for (const name of BACKDROPS) await writeFile(join(OUT, 'photos', `backdrop-${name}.jpg`), Buffer.from((await draw(backdropSVG(name), 960, 720, 'image/jpeg')).split(',')[1], 'base64'));
  for (const who of [0, 1]) for (const pose of ['v', 'heart', 'laugh']) await writeFile(join(OUT, 'photos', `person-${who + 1}-${pose}.png`), Buffer.from((await draw(personSVG(who, pose), 576, 720, 'image/png')).split(',')[1], 'base64'));
}
// Two friends in one picture. one: a single background; blend: both rooms melt into each other; split: side by side, as on the website.
const DUO = [['one', 'sunset', '', 'v'], ['one', 'sunset', '', 'heart'], ['one', 'sunset', '', 'laugh'], ['one', 'sunset', '', 'v'], ['blend', 'room', 'forest', 'v'], ['split', 'room', 'forest', 'v']];
for (const [k, [mode, a, b, pose]] of DUO.entries()) {
  const url = await page.evaluate(async ({ mode, a, b, p1, p2, swap }) => {
    const W = 1280, H = 960, load = (s) => new Promise((ok, no) => { const im = new Image(); im.onload = () => ok(im); im.onerror = no; im.src = URL.createObjectURL(new Blob([s], { type: 'image/svg+xml' })); });
    const cv = () => Object.assign(document.createElement('canvas'), { width: W, height: H }), c = cv(), g = c.getContext('2d');
    g.drawImage(await load(a), 0, 0, W, H);
    if (b) { const t = cv(), u = t.getContext('2d'); u.drawImage(await load(b), 0, 0, W, H); u.globalCompositeOperation = 'destination-in'; const s = mode === 'blend' ? 0.24 : 0.001, l = u.createLinearGradient(W * (0.5 - s), 0, W * (0.5 + s), 0); l.addColorStop(0, 'rgba(0,0,0,0)'); l.addColorStop(1, '#000'); u.fillStyle = l; u.fillRect(0, 0, W, H); g.drawImage(t, 0, 0); }
    const h = 900, w = h * 0.8, xs = swap ? [0.7, 0.3] : [0.3, 0.7], ims = [await load(p1), await load(p2)];
    ims.forEach((im, i) => g.drawImage(im, W * xs[i] - w / 2, H - h + 4, w, h));
    window.__ph.push(c); return c.toDataURL('image/jpeg', 0.9);
  }, { mode, a: backdropSVG(a), b: b && backdropSVG(b), p1: personSVG(0, pose), p2: personSVG(1, k === 1 ? 'v' : pose), swap: k === 3 });
  await writeFile(join(OUT, 'photos', `duo-${k < 4 ? k + 1 : mode}.jpg`), Buffer.from(url.split(',')[1], 'base64'));
}
let n = 0;
for (const s of SETS) {
  if (only.length && !only.some((w) => s.name.startsWith(w))) continue;
  const d = await page.evaluate((s) => {
    const MC = window.MC, id = s.preset[0] === '@' ? MC.PRESETS.filter((p) => p.ed === s.ed)[+s.preset.split(':')[1]].id : s.preset;
    const cfg = { ...MC.cfgFromPreset(id, s.ed), layout: s.layout, ...s.cfg };
    const L = MC.getLayout(cfg.layout, cfg), imgs = s.photos ? L.slots.map((_, i) => window.__ph[s.photos[i % s.photos.length]] ?? null) : [];
    const c = document.createElement('canvas'); MC.compose(c, cfg, imgs, { scale: s.scale });
    const g = c.getContext('2d'); g.setTransform(1, 0, 0, 1, 0, 0); g.globalCompositeOperation = 'destination-over'; g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height); return c.toDataURL('image/jpeg', 0.92);
  }, s);
  await writeFile(join(OUT, 'strips', s.name + '.jpg'), Buffer.from(d.split(',')[1], 'base64')); n++;
}
console.log(n, 'strips');
await browser.close(); server.close();
