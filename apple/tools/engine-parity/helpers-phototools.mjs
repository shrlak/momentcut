// The part "phototools": 배경 바꾸기, 보정, 입체 보기, 도장, 옷 색 맞춤, 포즈, 손동작, 반려동물. Swift side: Tools/engine-probe/HelpersPhotoTools.swift.
// These files of the web app hide their functions, so every case loads its file again with its own `MC` and takes the functions out.
// Both sides get the same made-up pixels (`noise`); results that are no picture become coloured squares, one per value.
const H = `
const paint = (ctx, values) => values.forEach((v, i) => { let h = 2166136261; for (const b of new TextEncoder().encode(v)) h = Math.imul(h ^ b, 16777619); h >>>= 0;
  ctx.fillStyle = '#' + ((h ^ (h >>> 24)) & 0xffffff).toString(16).padStart(6, '0'); ctx.fillRect(i % 100 * 6, Math.floor(i / 100) * 6, 6, 6); });
const load = (file, names, mc = {}, change = (s) => s) => {
  const r = new XMLHttpRequest(); r.open('GET', '/js/' + file, false); r.send();
  const hooks = new Proxy({}, { get: (o, k) => o[k] || (o[k] = []) });
  const MC = Object.assign(Object.create(window.MC), { hooks, shell: undefined, message: undefined, event: undefined, t: undefined, onScreen: () => true, state: {} }, mc);
  const src = change(r.responseText), end = src.lastIndexOf('})();');
  if (end < 0) throw new Error(file);
  const w = new Proxy({ MC }, { get: (o, k) => k in o ? o[k] : typeof window[k] === 'function' && !/^[A-Z]/.test(String(k)) ? window[k].bind(window) : window[k] });
  const out = {}; localStorage.clear(); sessionStorage.clear();
  new Function('window', '__out', src.slice(0, end) + ';Object.assign(__out,{' + names.join(',') + '});' + src.slice(end))(w, out);
  return Object.assign(out, { MC });
};
// skin, cloth and hair colours in soft patches with some noise
const noise = (E, w, h, seed) => { const R = E.mulberry32(seed), d = new Uint8ClampedArray(w * h * 4), base = [[224, 172, 148], [40, 70, 150], [30, 26, 28], [236, 232, 226], [190, 60, 70], [205, 150, 120]];
  const cell = 11, cols = Math.ceil(w / cell), pick = Array.from({ length: cols * Math.ceil(h / cell) }, () => base[Math.floor(R() * 6)]);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const c = pick[Math.floor(y / cell) * cols + Math.floor(x / cell)], i = (y * w + x) * 4; for (let k = 0; k < 3; k++) d[i + k] = Math.max(0, Math.min(255, c[k] + Math.floor((R() - 0.5) * 24))); d[i + 3] = 255; } return d; };
const conf = (E, w, h, seed, turned) => { const R = E.mulberry32(seed); return Float32Array.from({ length: w * h }, (_, i) => { const dx = (i % w) / w - 0.5, dy = Math.floor(i / w) / h - 0.55, v = Math.floor(Math.max(0, Math.min(1, 1.5 - (dx * dx * 9 + dy * dy * 4) * 1.6 + (R() - 0.5) * 0.3)) * 255); return Math.fround((turned ? 255 - v : v) / 255); }); };
const rows = (d, w) => { const o = []; for (let i = 0; i < d.length; i += w) o.push(Array.from(d.subarray(i, i + w)).join(',')); return o; };
// getImageData gives noise, putImageData is written down: for functions that read a canvas
const pixels = (E, f) => { const P = CanvasRenderingContext2D.prototype, get = P.getImageData, put = P.putImageData, log = []; let n = 0;
  P.getImageData = (x, y, w, h) => new ImageData(noise(E, w, h, 500 + n++), w, h); P.putImageData = (im, x, y) => { log.push([x, y, im.width, im.height].join(','), ...rows(im.data, im.width * 4)); };
  try { f(); } finally { P.getImageData = get; P.putImageData = put; } return log; };
const without = (f) => { const P = CanvasRenderingContext2D.prototype, get = P.getImageData, put = P.putImageData; P.getImageData = (x, y, w, h) => new ImageData(w, h); P.putImageData = () => {}; try { return f(); } finally { P.getImageData = get; P.putImageData = put; } };
const n9 = (v) => v.toFixed(9);
const blob = (E) => { const c = document.createElement('canvas'); c.width = 128; c.height = 96; const x = c.getContext('2d'); x.fillStyle = '#fff'; x.beginPath(); x.ellipse(64, 60, 30, 44, 0, 0, 7); x.fill(); return c; };
const FX = ['refineMask', 'blurF', 'boxBlurRGB', 'skinPrep', 'applyAdjust', 'bcLUT', 'composite', 'backdrop', 'sceneCanvas', 'backgrounds', 'process', 'entry', 'maskCanvas', 'FX', 'cache', 'SCENES'];
const cfgText = (c) => [c.layout, c.preset, c.bg, c.top.join(','), c.corner, c.bottom, c.border, c.borderColor, c.titleText, c.titleFont, c.titleColor, c.textColor, c.message, c.dateOn, c.dateFmt, c.brandText, c.filter, c.edition, c.mood,
  [c.bgFx.mode, c.bgFx.c1, c.bgFx.c2, c.bgFx.angle, c.bgFx.size, c.bgFx.on].join(','), (c.frameStickers || []).map((p) => [p.a, p.x, p.y, p.s, p.r].join(',')).join(';')].join('|');
const jpg = (i) => window.__photos[i];
`;
const one = (name, body) => ({ name: 'phototools-' + name, js: `(ctx, E) => { ${H}\n${body} }` });
const SCENES = ['xmas_street', 'xmas_room', 'hanok', 'ny_moon', 'sakura', 'val_hearts', 'grad_hall', 'bday_party', 'stars', 'sunset', 'studio_cream', 'studio_navy'];
const STAMP = "const S = load('stamp.js', ['placeFor', 'stampCanvas', 'glyph', 'fromMet', 'fromWmo', 'dateStr', 'draw', 'inkFor', 'WX_IDS']);";
const POSE = "const P = load('pose.js', ['POSES', 'SEQ', 'MISSIONS', 'svg', 'list', 'missions', 'cheer', 'missionFor', 'forShot', 'setOrder', 'setSticker', 'M', 'shuffle'], { state: { edition: 'xmas' } });";
const strip = (preset, ed, layout = 'strip') => `const cfg = { ...E.cfgFromPreset('${preset}', '${ed}'), layout: '${layout}' }, L = E.getLayout(cfg.layout, cfg);`;
export default [
  ...SCENES.map((id) => one('scene-' + id, `const F = load('photofx.js', FX); ctx.drawImage(F.sceneCanvas('${id}', 600, 450), 0, 0);`)),
  one('backgrounds', `const F = load('photofx.js', FX); paint(ctx, ['xmas', 'ny', 'val', 'grad', 'bday', 'basic'].flatMap((e) => F.backgrounds(e).map((b) => [b.id, b.name, b.ed || '-'].join('|'))));`),
  one('mask', `const F = load('photofx.js', FX); paint(ctx, [[64, 48, 1, 0], [64, 48, 2, 1], [300, 40, 3, 0]].flatMap(([w, h, s, t]) => { const m = F.refineMask(conf(E, w, h, s, t), w, h); return [m.w + ',' + m.h + ',' + m.inverted + ',' + n9(m.cover), ...rows(m.a, w)]; }));`),
  one('blur', `const F = load('photofx.js', FX); paint(ctx, [1, 3, 7].flatMap((r) => [...rows(F.blurF(conf(E, 61, 40, r), 61, 40, r), 61).map((s) => s.split(',').map((v) => (+v).toFixed(6)).join()), ...rows(F.boxBlurRGB(noise(E, 61, 40, r), 61, 40, r), 244)]));`),
  one('adjust', `const F = load('photofx.js', FX); paint(ctx, [[0, 20, 0, 0], [0, -35, 40, 0], [40, 0, 0, 0], [100, 10, -20, 1], [70, 0, 50, 1]].flatMap(([k, b, c, m], i) => {
    const w = 96, h = 72, d = noise(E, w, h, 40 + i), mask = m ? F.refineMask(conf(E, 48, 36, i), 48, 36) : null, prep = k ? F.skinPrep(new Uint8ClampedArray(d), w, h, mask) : null;
    F.applyAdjust(d, prep, k, b, c); return [...rows(d, w * 4), ...(prep ? rows(prep.w, w) : []), ...rows(F.bcLUT(b, c), 256)]; }));`),
  ...['blur', 'upload', 'sunset'].map((id) => one('cutout-' + id, `const F = load('photofx.js', FX); F.FX.upload = jpg(4); ctx.drawImage(without(() => F.composite(jpg(1), { canvas: blob(E) }, '${id}')), 0, 0, 600, 450);`)),
  one('process', `const F = load('photofx.js', FX), src = document.createElement('canvas'); src.width = 160; src.height = 120; const m = F.refineMask(conf(E, 64, 48, 9), 64, 48);
    paint(ctx, pixels(E, () => { for (const [i, bg, s, b, c, mask] of [[0, 'none', 0, 0, 0, 1], [0, 'none', 50, 0, 0, 1], [0, 'none', 60, 10, 0, 1], [1, 'blur', 0, 0, 0, 1], [1, 'blur', 80, 0, 20, 1], [1, 'blur', 80, 5, 20, 1], [2, 'none', 0, 30, 0, 0]]) {
      const e = F.entry(i, src); e.mask = mask ? m : null; e.maskState = 'ok'; Object.assign(F.FX, { skin: s, bright: b, contrast: c }); F.FX.bg[i] = bg; if (bg !== 'none') F.maskCanvas(m); F.process(src, i); } }));`),
  ...[['none', 'mc_ivory', 'basic'], ['stickers', 'snownight', 'xmas', 'square']].map(([k, p, ed, lay]) => one('tilt-' + k, `${strip(p, ed, lay)} const T = load('tilt.js', ['layers', 'draw', 'pathAt'], { state: { cfg, stickers: ${k === 'none' ? '[]' : "[{ x: 0.3, y: 0.4, s: 90, r: 0.3, a: E.ART_KEYS ? E.ART_KEYS[0] : Object.keys(E.ART)[0] }, { x: 0.6, y: 0.7, s: 40, r: 0, t: 'text', e: '안녕', c: '#ffffff' }, { x: 0.5, y: 0.2, s: 60, r: 0, e: '🎂' }]"} }, getLayout: E.getLayout, ART: E.ART, images: () => [jpg(0), jpg(1), jpg(2), jpg(3)] });
    T.MC.compose = (c, g, im, o) => { const run = (s) => T.MC.hooks.layer.forEach((f) => f(c.getContext('2d'), L, g, { stage: s })); const k = window.MC.hooks.layer, j = window.MC.hooks.compose; window.MC.hooks.layer = T.MC.hooks.layer; window.MC.hooks.compose = []; try { E.compose(c, g, im, o); } finally { window.MC.hooks.layer = k; window.MC.hooks.compose = j; } };
    const Ls = without(() => T.layers(600 / L.H)); const [a, b] = T.pathAt(0.4); T.draw(ctx, Ls, a, b); const c = document.createElement('canvas'); c.width = Ls.W; c.height = Ls.H; T.draw(c.getContext('2d'), Ls, -0.7, 0.2, { depth: 0.05 }); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.drawImage(c, 300, 0);`)),
  one('tilt-cut', `${strip('mc_ivory', 'basic')} const T = load('tilt.js', ['layers'], { state: { cfg, stickers: [] }, getLayout: E.getLayout, images: () => [] }); T.MC.compose = (c, g, im, o) => { const k = window.MC.hooks.layer, j = window.MC.hooks.compose; window.MC.hooks.layer = T.MC.hooks.layer; window.MC.hooks.compose = []; try { E.compose(c, g, im, o); } finally { window.MC.hooks.layer = k; window.MC.hooks.compose = j; } };
    const P = CanvasRenderingContext2D.prototype; let n = 0; const get = P.getImageData, put = P.putImageData, log = [];
    P.getImageData = (x, y, w, h) => { const i = n++, d = noise(E, w, h, 70 + (i >> 1)); if (i & 1) { const R = E.mulberry32(i); for (let j = 0; j < d.length; j++) if (R() < 0.3) d[j] = Math.min(255, d[j] + Math.floor(R() * 9)); } return new ImageData(d, w, h); };
    P.putImageData = (im, x, y) => log.push([x, y, im.width, im.height].join(','), ...rows(im.data, im.width * 4)); try { T.layers(0.25); } finally { P.getImageData = get; P.putImageData = put; } paint(ctx, log);`),
  one('stamp-sky', `${STAMP} S.WX_IDS.forEach((w, i) => { ctx.strokeStyle = '#223a6b'; ctx.fillStyle = '#223a6b'; S.glyph(ctx, w, 100 + i % 3 * 190, 100 + Math.floor(i / 3) * 190, 150); });`),
  one('stamp-all', `${STAMP} [[{ date: '2026.12.29', city: '서울', wx: 'snow', temp: -3 }, 290, '#b3263a'], [{ date: '', city: '아주아주 긴 도시 이름 테스트용', wx: '', temp: 21 }, 280, '#2f5d8a'], [{ date: '2026.12.29', city: '', wx: '', temp: null }, 133.7, '#333333'], [{ date: '', city: '', wx: 'fog', temp: null }, 270.4, '#1c1d21']]
    .forEach(([d, px, ink], i) => ctx.drawImage(S.stampCanvas(d, px, ink), i % 2 * 300, Math.floor(i / 2) * 300));`),
  ...[['auto', 'strip', ''], ['auto', 'square', 'br'], ['bl', 'strip', ''], ['photo', 'square', '']].map(([pos, lay, logo]) => one('stamp-strip-' + pos + '-' + lay, `${strip('mc_ivory', 'basic', lay)} ${logo ? `cfg.logo = { src: 'x', pos: '${logo}' };` : ''} localStorage.clear();
    const S = load('stamp.js', ['draw'], {}, (s) => s.replace('let P = load();', "let P = { ...DEF, city: '부산', wx: 'rain', temp: '18', pos: '${pos}' };")); const s = 600 / L.H; ctx.scale(s, s); S.draw(ctx, L, cfg, s);`)),
  one('stamp-words', `${STAMP} const C = ['clearsky_day', 'fair_night', 'partlycloudy_polartwilight', 'cloudy', 'fog', 'lightrain', 'heavyrainshowersandthunder_day', 'sleet', 'lightsnowshowers_night', 'drizzle', 'x', ''];
    paint(ctx, [...C.map((c) => S.fromMet(c) || '-'), ...Array.from({ length: 101 }, (_, i) => S.fromWmo(i)), S.dateStr(), ...[['#123456', '#abcdef'], ['red', '#abcdef'], ['red', 'blue'], ['A1b2C3', '#fff']].map(([a, b]) => S.inkFor({ titleColor: a, textColor: b }))]);`),
  one('outfit-colours', `const O = load('outfit.js', ['hsl', 'rgbHsl', 'contrast', 'ensure', 'mixHex', 'isSkin', 'rgbLab', 'toHex', 'colorName']); const R = E.mulberry32(5), out = [];
    for (let i = 0; i < 1500; i++) { const r = Math.floor(R() * 256), g = Math.floor(R() * 256), b = Math.floor(R() * 256), a = O.toHex(r, g, b), c = O.hsl(R() * 800 - 300, R(), R()), [h, s, l] = O.rgbHsl(r, g, b);
      out.push([a, c, n9(h), n9(s), n9(l), n9(O.contrast(a, c)), O.ensure(a, c, 4.5), O.mixHex(a, c, R()), O.isSkin(r, g, b), O.rgbLab(r, g, b).map(n9), O.colorName({ h, s, l })].join('|')); } paint(ctx, out);`),
  ...[0, 1].map((m) => one('outfit-analyse-' + m, `const sync = (s) => s.replace(/async function maskFor[\\s\\S]*?\\n  }\\n/, 'function maskFor() { return window.__mask; }\\n').replace('async function samplePixels', 'function samplePixels').replace('async function analyse', 'function analyse').replace(/await /g, (t, at) => at < s.indexOf('/* ---------------- schemes') ? '' : t);
    const shots = Array.from({ length: 4 }, () => { const c = document.createElement('canvas'); c.width = 640; c.height = 480; return c; }), out = []; const w = 40, h = 30, mc = conf(E, w, h, 3), md = new Uint8ClampedArray(w * h * 4); mc.forEach((v, i) => { md[i * 4 + 3] = Math.round(v * 255); });
    const O = load('outfit.js', ['analyse', 'schemes', 'cfgWith', 'reset: () => { cache = null; }'], { state: { shots, selected: [0, 1, 2, 3] }, BGS: [{ id: 'studio' }] }, sync); window.__mask = ${m} ? { data: md, width: w, height: h } : null;
    const base = E.cfgFromPreset('mc_ivory', 'basic'); base.bgFx = {}; const tones = [null, [20, 20, 24], [225, 225, 222], [180, 40, 60], [40, 120, 90], [240, 200, 60]];
    const P = CanvasRenderingContext2D.prototype, get = P.getImageData;
    tones.forEach((t, k) => { let n = 0; P.getImageData = (x, y, W, H) => { const d = noise(E, W, H, 900 + k * 10 + n++); if (t) { const R = E.mulberry32(k * 10 + n); for (let i = 0; i < d.length; i += 4) if (k < 3 || R() < 0.8) { const g = Math.floor(R() * 14); for (let j = 0; j < 3; j++) d[i + j] = t[j] + g; } } return new ImageData(d, W, H); };
      let r; try { O.reset(); r = O.analyse(); } finally { P.getImageData = get; }
      out.push([r.neutral, r.masked, r.main && r.main.hex, r.accent && r.accent.hex].join('|'), ...r.colors.map((c) => [c.hex, n9(c.share), n9(c.h), n9(c.s), n9(c.l)].join('|')), ...O.schemes(r).map((s) => [s.id, s.name, s.why, cfgText(O.cfgWith(base, s))].join('|'))); }); paint(ctx, out);`)),
  one('pose-svg', `${POSE} paint(ctx, [...Object.keys(P.POSES).flatMap((k) => [k, P.POSES[k].name, P.POSES[k].cap, P.POSES[k].ed || '-', P.svg(k)]), ...['xmas', 'ny', 'basic', 'val'].flatMap((e) => [P.list(e).join(), P.missions(e).join(), (P.SEQ[e] || []).join()]),
    ...Object.keys(P.MISSIONS).map((k) => { const m = P.MISSIONS[k]; return [k, m.name, m.cap, m.icon || '-', m.pose || '-', m.ed || '-'].join('|'); }), ...[[0, 0], [0, 8], [1, 8], [4, 8], [6, 8], [8, 8]].map((a) => P.cheer(...a) || '-')]);`),
  one('pose-draw', `${POSE} Object.keys(P.POSES).forEach((id, i) => { ctx.save(); ctx.translate(i % 4 * 150, Math.floor(i / 4) * 150); ctx.scale(0.75, 0.75); const at = (e, n) => +e.getAttribute(n);
    for (const e of new DOMParser().parseFromString(P.svg(id), 'image/svg+xml').documentElement.children) { let p = new Path2D(e.getAttribute('d') || ''); if (e.tagName === 'circle') p.arc(at(e, 'cx'), at(e, 'cy'), at(e, 'r'), 0, Math.PI * 2); if (e.tagName === 'line') { p.moveTo(at(e, 'x1'), at(e, 'y1')); p.lineTo(at(e, 'x2'), at(e, 'y2')); }
      if (e.tagName === 'polyline') e.getAttribute('points').split(' ').map(Number).forEach((v, j, a) => { if (j % 2 === 0) p.lineTo(v, a[j + 1]); });
      const f = e.getAttribute('fill'), s = e.getAttribute('stroke'); if (f && f !== 'none') { ctx.fillStyle = f; ctx.fill(p); } if (s && at(e, 'stroke-width') > 0) { ctx.strokeStyle = s; ctx.lineWidth = at(e, 'stroke-width'); ctx.lineCap = e.getAttribute('stroke-linecap') || 'butt'; ctx.lineJoin = e.getAttribute('stroke-linejoin') || 'miter'; ctx.miterLimit = 4; ctx.stroke(p); } } ctx.restore(); });`),
  one('pose-plan', `const out = []; ['xmas', 'ny', 'basic', 'val', 'grad', 'bday'].forEach((ed, k) => { const keep = Math.random; Math.random = E.mulberry32(77 + k); try { const P = load('pose.js', ['forShot', 'missionFor', 'setOrder'], { state: { edition: ed } });
    for (let n = 0; n <= 20; n++) out.push(P.missionFor(n).id); for (let n = 0; n <= 14; n++) out.push(P.forShot(n).id); P.setOrder('random'); for (let n = 0; n <= 14; n++) out.push(P.forShot(n).id); } finally { Math.random = keep; } }); paint(ctx, out);`),
  one('pose-labels', `${strip('mc_ivory', 'basic')} const P = load('pose.js', ['M', 'setSticker'], { state: { selected: [0, 2, 3, 5] } }); P.MC.render = () => {}; P.setSticker(true); P.M.rec = ['v3', null, 'point', 'cat', null, null]; P.M.done = new Set([2]); const s = 600 / L.H; ctx.scale(s, s); P.MC.hooks.layer.forEach((f) => f(ctx, L, cfg, { stage: 'photos' }));`),
  one('hand', `const log = []; window.__log = log; const G = load('gesture.js', ['feed', 'best', 'H', 'WORDS'], {}, (s) => s.replace('function press(src) {', 'function press(src) { window.__log.push("fire"); return "start"; } function press0(src) {').replace('function chip(src, kind, text, p) {', 'function chip(src, kind, text, p) { if (kind === "hold") window.__log.push(text + n9(p)); return; } function chip0(src, kind, text, p) {').replace("const KEY =", "const n9 = (v) => v.toFixed(9); const KEY ="));
    const R = E.mulberry32(8); let t = 5000, g = null; for (let i = 0; i < 700; i++) { if (R() < 0.18) g = [null, null, 'Victory', 'Open_Palm', 'Victory'][Math.floor(R() * 5)]; const n = log.length; G.feed(g && { categoryName: g }, t); if (log.length === n) log.push('-' + G.H.armed + (G.H.holdStart ? 1 : 0)); t += 100 + Math.floor(R() * 120); }
    const hands = [[['Victory', 0.7], ['Open_Palm', 0.9]], [['Victory', 0.59]], [], [['Victory', 0.6], ['Victory', 0.6]]]; hands.forEach((h) => { const b = G.best({ gestures: h.map(([c, s]) => [{ categoryName: c, score: s }]) }); log.push(b ? b.categoryName : '-'); });
    ['김치', '하나 둘 김 치!', 'CHEESE', '치즈요', 'kim chi', '안녕'].forEach((w) => log.push(String(G.WORDS.test(w)))); paint(ctx, log);`),
  one('pet-art', `const P = load('pet.js', ['ART']); Object.values(P.ART).forEach((f, i) => { ctx.save(); ctx.translate(110 + i % 3 * 190, 110 + Math.floor(i / 3) * 190); f(ctx, 180); ctx.restore(); });`),
  one('pet-frames', `paint(ctx, ['xmas', 'ny', 'basic', 'val'].flatMap((ed) => { const P = load('pet.js', ['frames', 'ART_NAMES', 'SOUNDS'], { state: { edition: ed, cfg: { layout: 'square' } }, _studio: undefined, ED: E.ED, cfgFromPreset: (i) => E.cfgFromPreset(i) }); return [...P.frames().flatMap((f) => [f.name, cfgText(f.cfg)]), ...Object.entries(P.ART_NAMES).map((x) => x.join('|')), ...P.SOUNDS.map((s) => s.id + s.name)]; }));`),
];
