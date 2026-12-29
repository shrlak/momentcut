// Compares the Swift drawing engine with the web app, pixel by pixel. Needs Node, Playwright (Chromium) and Swift; works on Linux and macOS.
//   node run.mjs [--only <text>[,<text>…]] [--package <MomentKit folder>] [--keep <folder>] [--fn] [--footer]
//   --footer: repairs the footer mistake of the web app (drawMcBrand) in the served copy and compares with the footer the Swift app really draws
// The Swift probe writes every canvas call down; this script plays the calls on a real canvas and compares the result with what
// the web app draws for the same case. Text widths come from the browser (second pass), so both sides use the same fonts.
import { createServer } from 'node:http';
import { readFile, writeFile, mkdir, rm } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { extname, join, normalize, resolve } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import { composeCases, helperCases } from './cases.mjs';
const { chromium } = createRequire('/')('playwright');

const HERE = fileURLToPath(new URL('.', import.meta.url)), ROOT = normalize(join(HERE, '../../..'));
const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : (process.argv[i + 1] || true); };
const ONLY = arg('only', ''), PKG = resolve(arg('package', join(ROOT, 'apple/MomentKit'))), KEEP = arg('keep', ''), FN = process.argv.includes('--fn'), FOOTER = process.argv.includes('--footer');
const OUT = KEEP ? resolve(KEEP) : join(tmpdir(), 'engine-parity-' + process.pid);
await rm(OUT, { recursive: true, force: true }); await mkdir(OUT, { recursive: true });

// the engine module of the web app with every top-level name reachable, for the helper cases; served beside core.js so that its relative imports resolve
async function engineAll() {
  let src = await readFile(join(ROOT, 'app/src/engine/legacy/core.js'), 'utf8');
  if (FOOTER) { const t = src.replace('drawMark)ctx.font=font(fs);', 'drawMark)\nctx.font=font(fs);'); if (t === src) throw new Error('drawMcBrand has changed, --footer finds nothing to repair'); src = t; }
  const names = [...new Set([...src.matchAll(/^(?:async )?(?:function|const|let) ([A-Za-z_$][\w$]*)/gm)].map((m) => m[1]))];
  return src + `\nwindow.__E={${names.map((n) => `get ${n}(){return ${n}}`).join(',')}};`;
}
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp' };
const server = createServer(async (q, r) => {
  const path = decodeURIComponent(new URL(q.url, 'http://x').pathname);
  try {
    if (path === '/app/src/engine/legacy/__engine-all.js') { r.writeHead(200, { 'content-type': 'text/javascript' }); return r.end(await engineAll()); }
    const p = normalize(join(ROOT, path.replace(/\/$/, '/index.html'))); if (!p.startsWith(ROOT)) throw 0;
    const b = await readFile(p); r.writeHead(200, { 'content-type': MIME[extname(p)] || 'application/octet-stream' }); r.end(b);
  } catch { r.writeHead(404); r.end(); }
}).listen(0);
await new Promise((k) => server.once('listening', k));

const browser = await chromium.launch();
const ctx = await browser.newContext({ timezoneId: 'Asia/Seoul', locale: 'ko-KR' });
const page = await ctx.newPage();
page.on('pageerror', (e) => console.error('page:', e.message));
await page.clock.setFixedTime(new Date(1798521600000));
await page.goto(`http://127.0.0.1:${server.address().port}/index.html`, { waitUntil: 'load' });
await page.waitForFunction(() => window.MC && window.MC._ready, null, { timeout: 60000 });
await page.addScriptTag({ type: 'module', content: "import '/app/src/engine/legacy/__engine-all.js'; window.__ok = true;" });
await page.waitForFunction(() => window.__ok);
await page.evaluate(() => { window.MC.ART = window.__E.ART; });   // the app does this at the start (app/src/engine/services.ts, installCompat); the official frames draw stickers through it
await page.evaluate(async () => {
  await Promise.all(['Jua', 'Playfair Display', 'Dancing Script', 'Gaegu', 'Mountains of Christmas', 'Nanum Brush Script', 'Song Myung', 'IBM Plex Sans KR'].flatMap((f) => ['400', '500', '700', 'italic 700'].map((w) => document.fonts.load(`${w} 24px '${f}'`, 'Aa가힣복생일').catch(() => 0))));
  await document.fonts.ready;
  window.__photos = Array.from({ length: 12 }, (_, i) => { const c = document.createElement('canvas'); c.width = 1280; c.height = 960; const x = c.getContext('2d');
    x.fillStyle = `hsl(${i * 47} 60% 60%)`; x.fillRect(0, 0, 1280, 960); x.fillStyle = `hsl(${i * 47 + 160} 50% 35%)`; x.fillRect(120 + i * 30, 200, 400, 560); x.fillStyle = '#fff'; x.beginPath(); x.arc(900, 420, 180, 0, 7); x.fill(); return c; });
  window.__play = (ops) => {
    const cv = {}, src = (r) => r[0] === 'canvas' ? cv[r[1]] : window.__photos[+r[1].replace('photo', '')];
    const paint = (x, v) => { if (typeof v === 'string') return v; if (v.pattern) return x.createPattern(src(v.pattern), v.repeat);
      const g = v.linear ? x.createLinearGradient(...v.linear) : x.createRadialGradient(...v.radial); v.stops.forEach((s) => g.addColorStop(s[0], s[1])); return g; };
    for (const [id, op, ...a] of ops) {
      if (op === 'canvas') { const c = cv[id] = document.createElement('canvas'); c.width = a[0]; c.height = a[1]; continue; }
      const c = cv[id], x = c.getContext('2d');
      if (op === 'resize') { c.width = a[0]; c.height = a[1]; } else if (op === 'set') { if (a[0] === 'lineDash') x.setLineDash(a[1]); else x[a[0]] = /Style$/.test(a[0]) ? paint(x, a[1]) : a[1]; }
      else if (op === 'drawImage') x.drawImage(src(a[0]), ...a.slice(1)); else x[op](...a);
    }
    return cv[0];
  };
  window.__web = (c) => {
    const MC = window.MC, out = document.createElement('canvas');
    if (window.__draw && window.__draw[c.kind]) return window.__draw[c.kind](c);   // whole pictures of the frame studio
    if (c.kind === 'fn') { out.width = out.height = 600; (0, eval)('(' + c.js + ')')(out.getContext('2d'), window.__E); return out; }
    const keep = MC.hooks.compose, layer = MC.hooks.layer;
    if (!c.modules) { MC.hooks.compose = []; MC.hooks.layer = []; }
    try { window.__E.compose(out, c.cfg, Array.from({ length: c.photos || 0 }, (_, i) => window.__photos[i]), { scale: c.scale || 1, stickers: c.stickers || [] }); } finally { MC.hooks.compose = keep; MC.hooks.layer = layer; }
    return out;
  };
  window.__compare = (c, ops) => {
    const a = window.__web(c), b = window.__play(ops);
    if (a.width !== b.width || a.height !== b.height) return { size: [a.width, a.height, b.width, b.height] };
    const A = a.getContext('2d').getImageData(0, 0, a.width, a.height).data, B = b.getContext('2d').getImageData(0, 0, a.width, a.height).data;
    let n = 0, max = 0, x0 = 1e9, y0 = 1e9, x1 = -1, y1 = -1;
    for (let i = 0; i < A.length; i += 4) { const d = Math.max(Math.abs(A[i] - B[i]), Math.abs(A[i + 1] - B[i + 1]), Math.abs(A[i + 2] - B[i + 2]), Math.abs(A[i + 3] - B[i + 3])); if (d > 1) { n++; if (d > max) max = d; const p = i / 4, X = p % a.width, Y = (p / a.width) | 0; x0 = Math.min(x0, X); x1 = Math.max(x1, X); y0 = Math.min(y0, Y); y1 = Math.max(y1, Y); } }
    return { n, max, box: n ? [x0, y0, x1, y1] : null, web: n && window.__keep ? a.toDataURL() : null, swift: n && window.__keep ? b.toDataURL() : null };
  };
});
await page.evaluate((k) => { window.__keep = k; }, !!KEEP);

const every = FN ? helperCases : await composeCases(page), all = every.filter((c) => !ONLY || ONLY.split(',').some((t) => c.name.includes(t)));
await writeFile(join(OUT, 'cases.json'), JSON.stringify(all.map(({ js, ...c }) => c)));
execFileSync('swift', ['build', '--product', 'engine-probe'], { cwd: PKG, stdio: ['ignore', 'ignore', 'inherit'] });
const bin = join(execFileSync('swift', ['build', '--show-bin-path'], { cwd: PKG }).toString().trim(), 'engine-probe');
let widths = {};
// The web fonts come in parts (unicode-range) that load on first use. Load the parts of a text before it is measured or drawn, else one side
// gets the stand-in font.
const loaded = new Set();
async function loadFonts(list) {
  const todo = list.filter(([f, t]) => { const k = f + '|' + t; return !loaded.has(k) && loaded.add(k); });
  if (todo.length) await page.evaluate((l) => Promise.all(l.map(([f, t]) => document.fonts.load(f, t))), todo);
}
// a text that shrinks until it fits asks for one new width per pass (0.92 each time), so go on until nothing is missing
let missing = [];
for (let pass = 0; pass < 60; pass++) {
  await writeFile(join(OUT, 'widths.json'), JSON.stringify(widths));
  const log = execFileSync(bin, [join(OUT, 'cases.json'), join(OUT, 'widths.json'), OUT], { maxBuffer: 1 << 28, env: { ...process.env, ENGINE_WEB_FOOTER_BUG: FOOTER ? '0' : '1' } }).toString().trim(); if (pass === 0) console.log(log);
  missing = JSON.parse(await readFile(join(OUT, '_unmeasured.json'), 'utf8'));
  if (!missing.length) break;
  await loadFonts(missing.map((k) => { const i = k.indexOf('|'); return [k.slice(0, i), k.slice(i + 1)]; }));
  Object.assign(widths, await page.evaluate((list) => { const x = document.createElement('canvas').getContext('2d'), o = {}; for (const k of list) { const i = k.indexOf('|'); x.font = '10px sans-serif'; x.font = k.slice(0, i); o[k] = x.measureText(k.slice(i + 1)).width; } return o; }, missing));
}
if (missing.length) throw new Error(`${missing.length} text widths are still missing, the comparison would be wrong`);
console.log(`${all.length} of all ${every.length} ${FN ? 'helper' : 'compose'} cases chosen`);
if (new Set(every.map((c) => c.name)).size !== every.length) throw new Error('two cases have the same name');
if (!all.length) throw new Error('no case has this name: ' + ONLY);
let bad = 0;
for (const c of all) {
  let ops; try { ops = JSON.parse(await readFile(join(OUT, c.name + '.json'), 'utf8')); } catch { console.log('MISSING', c.name); bad++; continue; }
  const fonts = new Set(), texts = new Set();
  for (const o of ops) { if (o[1] === 'set' && o[2] === 'font') fonts.add(o[3]); if (/Text$/.test(o[1])) texts.add(o[2]); }
  await loadFonts([...fonts].flatMap((f) => [...texts].map((t) => [f, t])));
  const r = await page.evaluate(([c, ops]) => { try { return window.__compare(c, ops); } catch (e) { return { error: String(e) }; } }, [c, ops]);
  if (r.error || r.size || r.n) { bad++; console.log('DIFF', c.name, r.error || (r.size ? 'size ' + r.size.join(' ') : `${r.n} px, max ${r.max}, box ${r.box.join(',')}`));
    if (KEEP && r.web) for (const s of ['web', 'swift']) await writeFile(join(OUT, `${c.name}.${s}.png`), Buffer.from(r[s].split(',')[1], 'base64')); }
}
console.log(`${all.length - bad} of ${all.length} identical` + (KEEP ? `, files in ${OUT}` : ''));
await browser.close(); server.close(); if (!KEEP) await rm(OUT, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
