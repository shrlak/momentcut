// The part "core": option lists, editions, dates, layouts, filters, photo borders, mark, stickers. Swift side: Tools/engine-probe/HelpersCore.swift.
// Values that are no picture become one coloured square each (the colour is a hash of the value).
const H = `
const paint = (ctx, values) => values.forEach((v, i) => { let h = 2166136261; for (const b of new TextEncoder().encode(v)) h = Math.imul(h ^ b, 16777619); h >>>= 0;
  ctx.fillStyle = '#' + ((h ^ (h >>> 24)) & 0xffffff).toString(16).padStart(6, '0'); ctx.fillRect(i % 100 * 6, Math.floor(i / 100) * 6, 6, 6); });
const I = window.MCI18N, lang = (l, f) => { const k = I._force; I._force = l; try { return f(); } finally { I._force = k; } };
const at = (ms, f) => { const D = window.Date; window.Date = class extends D { constructor(...a) { if (a.length) super(...a); else super(ms); } }; try { return f(); } finally { window.Date = D; } };
const cfgText = (c) => [c.layout, c.preset, c.bg, c.bgColor, c.top.join(','), c.corner, c.bottom, c.border, c.borderColor, c.titleText, c.titleFont, c.titleColor, c.textColor, c.message,
  c.dateOn, c.dateFmt, c.brandOn, c.brandText, c.filter, c.edition, c.mood, c.v ?? '-', c.bdayName ?? '-', c.bdayAge ?? '-'].join('|');
const layText = (L) => L.type + ':' + [L.k, ...L.ty, L.W, L.H, L.footer.y, L.footer.h, L.n, L.cols, L.rows, ...L.slots.flatMap((s) => [s.x, s.y, s.w, s.h])].map((v) => String(v)).join(',');
// the default configurations are made when the page loads; relangDefaults does this on a language change
const defaults = (E) => { const o = {}; for (const ed of E.EDS) o[ed] = { ...E.EDDEF[ed], ...E.defTexts(ed, null) }; return o; };
const days = [...Array.from({ length: 330 }, (_, i) => 1766199600 + i * 3 * 86400), ...Array.from({ length: 150 }, (_, i) => 1797303600 + i * 86400)];
const dates = (E) => days.flatMap((t) => at(t * 1000, () => [...['dot', 'en', 'ko', 'xmas', 'seollal', 'val', 'classof', 'bday'].map((f) => E.dateStr(f)),
  [E.gradYear(), E.nextYear(), E.gradMessage(), E.nyMessage(E.nextYear())].join('|'), E.edOrder().map((s) => [s.ed, s.now, s.endIn, s.startIn, s.i].join(',')).join(';')]));
`;
const one = (name, body) => ({ name: 'core-' + name, js: `(ctx, E) => { ${H}\n${body} }` });
const FILTERS = ['none', 'soft', 'warm', 'winter', 'film', 'mono', 'vintage', 'clear', 'cool', 'vivid'];
export default [
  ...FILTERS.map((f) => one('filter-' + f, `
    const c = document.createElement('canvas'); c.width = c.height = 60; const x = c.getContext('2d'), im = x.createImageData(60, 60);
    for (let i = 0; i < 3600; i++) { im.data[i * 4] = i * 37 % 256; im.data[i * 4 + 1] = i * 101 % 251; im.data[i * 4 + 2] = i * 7 % 256; im.data[i * 4 + 3] = 255; }
    x.putImageData(im, 0, 0);
    const shots = E.state.shots, was = E.state.cfg.filter; E.state.shots = [c]; E.state.cfg.filter = '${f}'; E.clearCacheFor(0);
    const d = E.filtered(0).getContext('2d').getImageData(0, 0, 60, 60).data; E.state.shots = shots; E.state.cfg.filter = was; E.clearCacheFor(0);
    paint(ctx, Array.from({ length: 3600 }, (_, i) => [...d.slice(i * 4, i * 4 + 4)].join(',')));`)),
  one('dates-ko', `paint(ctx, lang('ko', () => dates(E)));`),
  one('dates-en', `paint(ctx, lang('en', () => dates(E)));`),
  one('texts', `
    const texts = () => { const out = [];
      for (const n of ['', ' 지우 ', '아주아주아주아주긴이름', 'Mia', 'a🎂b🎂c🎂d']) for (const a of ['', '1', '2세', '3', '11', '12', '21', '103', '12345', 'abc']) { const t = E.bdayTexts(n, a); out.push(t.titleText + '|' + t.message); }
      for (let y = 1990; y <= 2050; y++) out.push(E.nyMessage(y));
      const D = defaults(E); for (const ed of E.EDS) out.push(cfgText(D[ed])); return out; };
    const all = [...lang('ko', texts), ...lang('en', texts)];
    all.push(...['MOMENT CUT', 'HAPPY NEW YEAR 2027', 'Hello', 'TWO  SPACES', '한글', 'A-1 & B', 'X'].map((t) => E.spacedBrand(t)));
    all.push(...E.EDS.map((e) => E.edName(e)), E.edName('nope'));
    all.push(...E.FILTERS.map((f) => f.id + '|' + f.name), ...E.TITLE_FONTS.map((f) => [f.id, f.name, f.f, f.m].join('|')));
    all.push(...[...E.TOPS, ...E.CORNERS, ...E.BOTTOMS, ...E.BORDERS, ...E.DATE_FMTS].map((o) => [o.id, o.name, o.ed || '-'].join('|')));
    for (const ed of E.EDS) { const e = E.ED[ed]; all.push([e.logo, e.small, e.sub, e.brand, e.first, e.stickers.join(''), e.name, e.emoji, e.demo, e.done].join('|'), ...e.intro.map((i) => i.join('|'))); }
    paint(ctx, all);`),
  one('layouts', `
    const out = [];
    for (const l of [...E.LAYOUTS.map((x) => x.id), 'nope']) {
      for (const g of [undefined, 0, 12, 33.3, 90, 400, -5]) for (const m of [undefined, 0, 8, 25.5, 200, -20, -300]) out.push(layText(E.getLayout(l, { slotGap: g, slotMargin: m })));
      out.push([E.layoutName(l), E.photoCount(l), E.shotCount(l), E.isLayout(l)].join('|'));
      out.push(...E.PHOTO_COUNTS.map((n) => E.layoutForCount(n, l)));
    }
    paint(ctx, out);`),
  one('presets', `
    const out = [], D = lang('ko', () => defaults(E));
    for (const ed of E.EDS) out.push(...E.PRESETS.map((p) => cfgText(E.cfgFromPreset(p.id, D[ed]))));
    const was = E.state.edition; E.state.edition = 'val'; out.push(cfgText(E.cfgFromPreset('nope', D.val))); E.state.edition = was;
    out.push(...E.BGS.map((b) => E.isLight({ bg: b.id, bgColor: '#2a4d7a' }) ? 'light' : 'dark'));
    const stored = [['xmas', '{"bg":"hanji","top":["moon","v_hearts","stars"],"corner":"pouch","bottom":"candy","dateFmt":"val","layout":"nope","brandText":"MERRY CUT"}'], ['ny', '{"v":2,"bg":"plum","titleText":"안녕","top":"moon"}'], ['ny', '{"bg":"plum"}'],
      ['val', '{"bg":"image","dateOn":false,"layout":"grid9","message":"하이"}'], ['bday', '{"bg":"custom","bgColor":"#112233","bdayName":"Mia","bdayAge":"7","edition":"xmas"}'], ['basic', '{"bg":"b_pink","border":"dash"}'],
      ['grad', '{}'], ['grad', 'null'], ['grad', '{broken'], ['nope', '{}']];
    for (const [ed, json] of stored) { const k = 'merrycut:cfg:' + ed, old = localStorage.getItem(k); localStorage.setItem(k, json); const c = E.loadCfg(ed); out.push(c ? cfgText(c) : 'null'); old === null ? localStorage.removeItem(k) : localStorage.setItem(k, old); }
    paint(ctx, out);`),
  one('relang', `
    // relangDefaults works on the open frame: the same comparison with the defaults of both languages
    const out = [], swap = (c, ed) => { const o = lang('ko', () => E.defTexts(ed, c)), n = lang('en', () => E.defTexts(ed, c)); let ch = false; for (const k of Object.keys(n)) if (c[k] === o[k] && o[k] !== n[k]) { c[k] = n[k]; ch = true; } return ch; };
    const D = lang('ko', () => defaults(E));
    for (const ed of E.EDS) { const a = { ...D[ed] }, b = { ...D[ed], message: '직접 쓴 문구' }; if (ed === 'bday') { a.bdayName = 'Mia'; a.message = lang('ko', () => E.bdayTexts('Mia').message); }
      out.push([swap(a, ed), a.titleText, a.message].join('|'), [swap(b, ed), b.titleText, b.message].join('|')); }
    paint(ctx, out);`),
  one('placeholder', `for (let i = 0; i < 9; i++) ctx.drawImage(E.placeholder(i), i % 3 * 200, Math.floor(i / 3) * 160, 190, 142.5);`),
  one('mark', `E.drawMcMark(ctx, 150, 200, 300, '#1f1c2b', '#fbf6ec', '#8a2433'); E.drawMcMark(ctx, 420, 300, 91.7, '#fbf6ec', '#7e2230', '#f3c7c9');`),
  one('fitfont', `ctx.fillStyle = '#123456'; let y = 60;
    for (const f of E.TITLE_FONTS) { const s = E.fitFont(ctx, f.f, 60 * f.m, '제목 Title 글자를 줄여요', 380); ctx.fillText('제목 Title 글자를 줄여요', 10, y); ctx.fillRect(500, y, s, 4); y += 70; }`),
  one('photo', `ctx.fillStyle = '#c8d8c0'; ctx.fillRect(0, 0, 600, 600); let i = 0;
    for (const b of ['none', 'line', 'white', 'round', 'card', 'dash']) for (const [r, s, w] of [[], [18], [0, 0.333, 5], [undefined, 0.625], [undefined, undefined, 40]]) {
      const c = { border: b, borderColor: '#f4c2c2', slotRadius: r, slotShadow: s, slotBorder: w && { w, c: '#8A2433' } };
      E.drawPhoto(ctx, E.placeholder(i), { x: i % 5 * 118 + 16, y: Math.floor(i / 5) * 98 + 14, w: 88, h: 66 }, c, { k: i % 2 ? 0.6 : 1 }); i++; }`),
  one('active-sticker', `const c = { ...E.cfgFromPreset('mc_ivory', 'basic'), layout: 'square' };
    const list = [{ x: 0.3, y: 0.3, s: 90, r: 0.2, a: 'v_heart' }, { x: 0.7, y: 0.3, s: 90, r: -0.2, e: '❤️' }, { x: 0.5, y: 0.6, s: 60, r: 0.1, t: 'text', e: '생일 축하해', c: '#ffffff' }];
    for (let i = 0; i < 3; i++) { const o = document.createElement('canvas'); E.compose(o, c, [], { scale: 0.25, stickers: list, active: i }); ctx.drawImage(o, i % 2 * 300, Math.floor(i / 2) * 300); }`),
  one('english-strips', `lang('en', () => { const D = defaults(E); E.EDS.forEach((ed, i) => { const o = document.createElement('canvas');
    E.compose(o, { ...E.cfgFromPreset(E.ED[ed].first, D[ed]), dateFmt: ['xmas', 'seollal', 'val', 'classof', 'bday', 'ko'][i] }, [], { scale: 0.3 }); ctx.drawImage(o, i * 100, 0, 98, 294); }); });`),
];
