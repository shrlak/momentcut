// Pixel parity: the same frame (texts, pinned stickers, logo, frame picture, layers, custom background, slot tweaks)
// drawn by the live app and by the React app — preview with sample photos, the transparent frame PNG, and the
// PNG's embedded frame data (re-import gives the same cfg).
import { launch, page, sleep } from './frames-h.mjs';
import fs from 'node:fs';
const b = await launch();
const ctx = (await page(b, { w: 1280, h: 860 })).context();
const [L, N] = [await ctx.newPage(), await ctx.newPage()];
for (const p of [L, N]) { p.errs = []; p.on('pageerror', (e) => p.errs.push(e.message)); p.on('console', (m) => { if (m.type() === 'error' && !/Failed to load|net::/.test(m.text())) p.errs.push(m.text()); }); }
await L.goto('https://app.local/momentcut/index.html'); await L.waitForFunction(() => window.MC && MC._ready && MC._studio && MC.frameTab);
await N.goto('https://app.local/momentcut/next/#/frames'); await N.waitForFunction(() => window.MC && MC._ready && MC._studio);
await sleep(1500);
// a logo and a frame picture (made in the live page; IndexedDB is shared — same origin)
const assets = await L.evaluate(async () => {
  const c = document.createElement('canvas'); c.width = 120; c.height = 60; const x = c.getContext('2d');
  x.fillStyle = '#c0283a'; x.beginPath(); x.arc(30, 30, 26, 0, 7); x.fill(); x.fillStyle = '#2257b0'; x.fillRect(64, 8, 50, 44);
  const logo = c.toDataURL('image/png');
  const L = MC.getLayout('strip'), o = document.createElement('canvas'); o.width = Math.round(L.W * 2); o.height = Math.round(L.H * 2);
  const y = o.getContext('2d'); y.fillStyle = 'rgba(90,37,88,.9)'; y.fillRect(0, 0, o.width, o.height);
  y.scale(2, 2); for (const s of L.slots) y.clearRect(s.x + 6, s.y + 6, s.w - 12, s.h - 12);
  y.fillStyle = '#f2c14e'; y.beginPath(); y.arc(40, 40, 20, 0, 7); y.fill();
  const ov = o.toDataURL('image/png');
  await MC._studio.putImage('ov_paritytest01', ov);
  return { logo };
});
const base = await L.evaluate(() => MC.cfgFromPreset(MC.ED.basic.first, 'basic'));
const cases = {
  texts_pins_layers: { ...base, layout: 'strip', bg: 'studio', bgFx: { mode: 'stripes', c1: '#ffd6e0', c2: '#a9c8ff', angle: 30, size: 24 },
    texts: [{ id: 't1', t: '우리 송년회', font: 'jua', size: 40, c: '#ffffff', o: '#1a1a1a', ow: 3, x: 0.5, y: 0.2, r: -8 }, { id: 't2', t: 'Moment', size: 28, c: '#c0283a', x: 0.3, y: 0.7 }],
    frameStickers: [{ id: 'p1', x: 0.2, y: 0.3, s: 70, r: 0.2, k: 1, e: '🎄' }, { id: 'p2', x: 0.8, y: 0.6, s: 50, r: -0.1, k: 1, t: 'text', e: 'HI', c: '#2257b0' }],
    layers: { order: ['p_p1', 't_t1', 'p_p2', 't_t2'], hide: [], lock: ['t_t2'], names: [{ k: 't_t1', n: '제목 글자' }] },
    slotRadius: 18, slotGap: 14, slotMargin: 8, slotBorder: { w: 3, c: '#ffffff' }, slotShadow: 0.4 },
  logo_overlay: { ...base, layout: 'strip', logo: { src: assets.logo, pos: 'br', size: 0.8, opacity: 0.9 }, overlay: { pos: 'over', strip: 'ov_paritytest01' },
    texts: [{ id: 't1', t: 'LOGO', size: 30, x: 0.5, y: 0.93 }] },
  under_square: { ...base, layout: 'square', logo: { src: assets.logo, pos: 'tc', size: 0.5, opacity: 1 }, overlay: { pos: 'under', strip: 'ov_paritytest01' }, bg: 'studio', bgFx: { mode: 'dots', c1: '#1a1a1a', c2: '#f2c14e', size: 20 } },
};
const draw = (p, cfg, mode) => p.evaluate(async ({ cfg, mode }) => {
  const S = MC._studio, c = S.sanitizeCfg(cfg); c.layout = cfg.layout;
  S.setPro(true);
  for (const id of S.overlayIds(c)) S.getOverlay(id);
  const L0 = new Image(); if (c.logo) { L0.src = c.logo.src; await L0.decode().catch(() => {}); }
  await new Promise((r) => setTimeout(r, 400));   // async image loads (logo, frame picture)
  let cv;
  if (mode === 'preview') { cv = document.createElement('canvas'); S.renderPreview(cv, c, { scale: 1, images: MC.frameTab._t.sampleImages() }); }
  else cv = S.frameCanvas(c, {});
  return { w: cv.width, h: cv.height, url: cv.toDataURL('image/png') };
}, { cfg, mode });
const res = [];
for (const [name, cfg] of Object.entries(cases)) for (const mode of ['preview', 'framePng']) {
  // draw twice (first call warms the image caches)
  await draw(L, cfg, mode); await draw(N, cfg, mode);
  const a = await draw(L, cfg, mode), z = await draw(N, cfg, mode);
  const diff = a.w !== z.w || a.h !== z.h ? -1 : await N.evaluate(async ({ u1, u2 }) => {
    const ld = (u) => new Promise((r) => { const i = new Image(); i.onload = () => r(i); i.src = u; });
    const [i1, i2] = [await ld(u1), await ld(u2)];
    const px = (i) => { const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const x = c.getContext('2d'); x.drawImage(i, 0, 0); return x.getImageData(0, 0, c.width, c.height).data; };
    const A = px(i1), Z = px(i2); let d = 0;
    for (let k = 0; k < A.length; k += 4) if (A[k] !== Z[k] || A[k + 1] !== Z[k + 1] || A[k + 2] !== Z[k + 2] || A[k + 3] !== Z[k + 3]) d++;
    return d;
  }, { u1: a.url, u2: z.url });
  fs.writeFileSync(`/tmp/react-rw/shots-frames/parity-${name}-${mode}-live.png`, Buffer.from(a.url.split(',')[1], 'base64'));
  fs.writeFileSync(`/tmp/react-rw/shots-frames/parity-${name}-${mode}-next.png`, Buffer.from(z.url.split(',')[1], 'base64'));
  console.log(`${diff === 0 && a.w === z.w ? 'PASS' : 'FAIL'} ${name} ${mode}: ${a.w}x${a.h} vs ${z.w}x${z.h}, differing pixels ${diff}`);
  res.push(`${diff === 0 && a.w === z.w ? 'PASS' : 'FAIL'} ${name} ${mode}: ${a.w}x${a.h} vs ${z.w}x${z.h}, differing pixels ${diff}`);
}
// frame data round trip: a PNG made by one app opens in the other with the same cfg
const rt = await N.evaluate(async (cfg) => {
  const S = MC._studio, c = S.sanitizeCfg(cfg); c.layout = cfg.layout;
  const out = await S.framePng({ id: 'rt1', name: '왕복 테스트', cfg: c }, {});
  const bytes = new Uint8Array(await out.blob.arrayBuffer());
  let bin = ''; for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000)); return { b64: btoa(bin), sig: S.sig(c) };
}, cases.texts_pins_layers);
const back = await L.evaluate(async (b64) => {
  const S = MC._studio, bin = atob(b64), u = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) u[i] = bin.charCodeAt(i);
  const r = await S.png.read(u); if (r.status !== 'ok') return { status: r.status };
  const raw = JSON.parse(r.text); return { status: 'ok', v: raw.v, kind: raw.kind, sig: S.sig(S.sanitizeCfg(raw.cfg)) };
}, rt.b64);
res.push(`${back.status === 'ok' && back.v === 3 && back.sig === rt.sig ? 'PASS' : 'FAIL'} React PNG → live: iTXt v${back.v} ${back.kind}, same cfg ${back.sig === rt.sig}`);
console.log(res.join('\n'));
console.log('errors live', L.errs, 'next', N.errs);
await b.close();
