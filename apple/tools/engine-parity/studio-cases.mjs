// The frame studio (js/studio.js) for the comparison: loads it onto the engine under test and makes its cases.

/** Loads js/studio.js onto the engine's own window.MC and puts a frame picture and a logo in, both partly see-through. */
export async function loadStudio(page) {
  // the app does this at the start (app/src/engine/services.ts, installCompat)
  await page.evaluate(() => { const MC = window.MC, E = window.__E; MC._ready = true;
    for (const n of ['EDS', 'edOk', 'ED', 'ART', 'ART_NAMES', 'BGS', 'LIGHT_BGS', 'TITLE_FONTS', 'PRESETS', 'FILTERS', 'getLayout', 'compose', 'cfgFromPreset', 'state']) MC[n] = E[n];
    for (const n of ['toast', 'render', 'markAll', 'refreshPreviews']) MC[n] = () => {};
    MC.$ = (s) => document.querySelector(s); MC.$$ = (s) => [...document.querySelectorAll(s)]; MC.onScreen = () => false; });
  await page.addScriptTag({ url: '/js/studio.js' });
  return page.evaluate(async () => {
    const S = window.MC._studio, x2 = (w, h, f) => { const c = document.createElement('canvas'); c.width = w; c.height = h; f(c.getContext('2d')); return c; };
    S.setPro(true);
    // photos 10 and 11 of the player: no layout has that many
    window.__photos[10] = x2(600, 1800, (x) => { x.fillStyle = 'rgba(40,120,90,.35)'; x.fillRect(0, 0, 600, 1800); x.fillStyle = '#f2c14e'; for (let i = 0; i < 9; i++) x.fillRect(30 + i * 60, 40 + i * 190, 90, 60); });
    window.__photos[11] = x2(300, 120, (x) => { x.fillStyle = '#c0283a'; x.beginPath(); x.arc(60, 60, 55, 0, 7); x.fill(); x.fillStyle = '#1f1c2b'; x.fillRect(130, 30, 160, 60); });
    const id = 'ov_testpicture', src = window.__photos[11].toDataURL();
    await S.putImage(id, window.__photos[10].toDataURL());
    const probe = document.createElement('canvas'), cfg = { ...window.__E.cfgFromPreset('mc_ivory', 'basic'), overlay: { pos: 'over', strip: id }, logo: { src, pos: 'br', size: 0.7, opacity: 1 } };
    const until = Date.now() + 10000, seen = () => { probe.width = probe.height = 1; window.__E.compose(probe, cfg, [], { scale: 0.1 }); return !!S.getOverlay(id); };
    while (!seen() && Date.now() < until) await new Promise((r) => setTimeout(r, 50));
    await new Promise((r) => setTimeout(r, 300));   // the logo has no question of its own; it starts loading with the first drawing
    // the player must draw the decoded files too: a browser scales a file and a canvas differently
    for (const i of [10, 11]) { const img = new Image(); img.src = window.__photos[i].toDataURL(); await img.decode(); window.__photos[i] = img; }
    window.__studio = { id, src };
    window.__draw = {
      cut: (c) => S.frameCanvas(c.cfg, { scale: c.scale }),
      template: (c) => S.makeTemplate(c.cfg.layout, c.cfg),
      sample: (c) => c.photos >= 9 ? null : window.__samples()[c.photos],
    };
    return { id, src };
  });
}

/** Free texts, pinned stickers, layers, frame picture, logo, own background, cut-out photo windows, template. */
export async function studioCases(page) {
  const samples = (await page.evaluate(() => fetch('/js/frametab.js').then((r) => r.text()))).match(/function sampleImages\(\) \{[\s\S]*?\n\}\n/)[0];
  await page.evaluate((src) => { window.__samples = (0, eval)(`(() => { let samples = null; const rng = window.__E.mulberry32; ${src}; return sampleImages; })()`); }, samples);
  return page.evaluate(() => {
    const MC = window.MC, E = window.__E, out = [], LAY = MC.LAYOUTS.map((l) => l.id), { id, src } = window.__studio;
    const base = (ed) => E.cfgFromPreset(E.ED[ed].first, ed);
    const add = (name, cfg, o = {}) => out.push({ name: 'studio-' + name, kind: 'compose', modules: true, photos: MC.layInfo(cfg.layout).n, scale: 0.7, cfg: JSON.parse(JSON.stringify(cfg)), ...o });
    const text = (n, o) => ({ id: 't' + n, t: '우리 사진 Text', font: 'jua', size: 30, c: '#ffffff', o: '#000000', ow: 0, x: 0.5, y: 0.2 + n * 0.15, r: 0, ...o });
    const texts = E.TITLE_FONTS.slice(0, 5).map((f, i) => text(i, { font: f.id, size: 20 + i * 9, ow: i % 3 * 2.5, r: i * 17 - 30, x: 0.3 + i * 0.1, c: i % 2 ? '#8a2433' : '#ffffff' }));
    const arts = Object.keys(E.ART), pin = (n, o) => ({ id: 'p' + n, x: 0.2 + (n % 3) * 0.3, y: 0.1 + Math.floor(n / 3) * 0.2, s: 90, r: n * 0.3 - 0.5, k: 1, ...o });
    const pins = [pin(0, { a: arts[0] }), pin(1, { a: arts[21], k: 1.4 }), pin(2, { e: '🎂' }), pin(3, { t: 'text', e: '안녕', c: '#ffffff' }), pin(4, { t: 'text', e: 'Hello', c: '#1f1c2b', s: 50 }), pin(5, { a: arts[40], s: 160 })];
    const logo = (pos, o) => ({ src, pos, size: 0.7, opacity: 1, ...o }), over = (pos) => ({ pos, ...Object.fromEntries(LAY.map((l) => [l, id])) });
    for (const layout of LAY) {
      const all = { ...base('xmas'), layout, texts, frameStickers: pins, logo: logo('br'), overlay: over('over') };
      add(`all-${layout}`, all);
      add(`cut-${layout}`, { ...all, slotRadius: 18 }, { kind: 'cut' });
      add(`template-${layout}`, all, { kind: 'template', scale: 1 });
    }
    E.TITLE_FONTS.forEach((f, i) => add(`font-${f.id}`, { ...base('basic'), texts: [text(1, { font: f.id, size: 44, ow: 3 }), text(3, { font: f.id, t: 'Aa 가나다', size: 70, c: '#123456', r: 90 })] }));
    for (const ed of ['basic', 'ny', 'bday']) for (const pos of ['bc', 'bl', 'br', 'tc']) add(`logo-${ed}-${pos}`, { ...base(ed), logo: logo(pos, { size: 1, opacity: 0.6 }), brandOn: pos !== 'bc' });
    add('logo-long-title', { ...base('val'), logo: logo('bl', { size: 0.3 }), titleText: '아주 긴 제목을 넣어도 줄어들어요', message: '긴 문구도 하나 더 넣어 볼게요' });
    add('logo-empty-footer', { ...base('val'), logo: logo('bc'), titleText: '', message: '', dateOn: false, brandOn: false });
    add('logo-title-only', { ...base('val'), logo: logo('bc'), message: '', dateOn: false, brandOn: false });
    add('overlay-under', { ...base('basic'), overlay: over('under') });
    add('overlay-other-layout', { ...base('basic'), overlay: { pos: 'over', wide: id } });
    const mixed = { ...base('grad'), texts: [text(0, { size: 80 }), text(1, { size: 60, c: '#c0283a' })], frameStickers: pins.slice(0, 3), logo: logo('tc', { size: 1 }), overlay: over('over') };
    add('layers-order', { ...mixed, layers: { order: ['p_p0', 't_t1', 'logo', 'p_p2', 't_t0'] } });
    add('layers-hidden', { ...mixed, layers: { order: ['t_t1', 't_t0'], hide: ['overlay', 'p_p1', 't_t0'], lock: ['logo'] } });
    add('layers-hidden-logo', { ...mixed, layers: { hide: ['logo'] } });
    for (const mode of ['solid', 'grad', 'dots', 'stripes', 'check']) for (const [k, c1, c2, angle, size] of [['light', '#f7f1e6', '#c98f8f', 35, 8], ['dark', '#1f2a44', '#8a2433', 200, 55]])
      add(`bg-${mode}-${k}`, { ...base('xmas'), bg: 'studio', bgFx: { mode, c1, c2, angle, size, on: true }, corner: 'none', layout: k === 'dark' ? 'grid9' : 'strip' });
    for (const border of ['none', 'round', 'white']) add(`cut-border-${border}`, { ...base('basic'), border, overlay: over(border === 'white' ? 'under' : 'over') }, { kind: 'cut' });
    for (let i = 0; i < 9; i++) add(`sample-${i}`, base('basic'), { kind: 'sample', photos: i, scale: 1 });
    return out;
  });
}
