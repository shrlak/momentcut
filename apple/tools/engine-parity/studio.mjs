// Compares the rules of the frame studio (js/studio.js) with the Swift app, text by text. Needs Node, Playwright (Chromium) and Swift.
//   node studio.mjs [--package <MomentKit folder>] [--keep <folder>] [--files]
// 1. Checking: several thousand broken, old and correct frames go through sanitizeCfg on both sides; the JSON must be the same text.
// 2. Editing: random steps of the layer panel and the tools; frame and layer list must be the same.
// 3. --files: the website writes frame files (PNG, JSON, share code) and the app's tests read them, then the other way round.
import { createServer } from 'node:http';
import { readFile, writeFile, mkdir, rm } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { extname, join, normalize, resolve } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
const { chromium } = createRequire('/')('playwright');

const HERE = fileURLToPath(new URL('.', import.meta.url)), ROOT = normalize(join(HERE, '../../..'));
const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : process.argv[i + 1]; };
const PKG = resolve(arg('package', join(ROOT, 'apple/MomentKit'))), KEEP = arg('keep', ''), FILES = process.argv.includes('--files');
const OUT = KEEP ? resolve(KEEP) : join(tmpdir(), 'studio-parity-' + process.pid);
await rm(OUT, { recursive: true, force: true }); await mkdir(OUT, { recursive: true });

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.webp': 'image/webp' };
const server = createServer(async (q, r) => {
  try { const p = normalize(join(ROOT, decodeURIComponent(new URL(q.url, 'http://x').pathname).replace(/\/$/, '/index.html'))); if (!p.startsWith(ROOT)) throw 0;
    const b = await readFile(p); r.writeHead(200, { 'content-type': MIME[extname(p)] || 'application/octet-stream' }); r.end(b); } catch { r.writeHead(404); r.end(); }
}).listen(0);
await new Promise((k) => server.once('listening', k));
const browser = await chromium.launch(), page = await (await browser.newContext({ timezoneId: 'Asia/Seoul', locale: 'ko-KR' })).newPage();
page.on('pageerror', (e) => console.error('page:', e.message));
await page.clock.setFixedTime(new Date(1798521600000));   // the same moment as engine-probe
await page.goto(`http://127.0.0.1:${server.address().port}/index.html`, { waitUntil: 'load' });
await page.waitForFunction(() => window.MC && window.MC._ready && window.MC._studio, null, { timeout: 60000 });

const jobs = await page.evaluate(() => {
  const MC = window.MC, X = window.__merrycut, S = MC._studio;
  let a = 20261229; const R = () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const pick = (l) => l[Math.floor(R() * l.length)], some = (n, f) => Array.from({ length: Math.floor(R() * (n + 1)) }, (_, i) => f(i));
  const ids = (l) => l.map((x) => x.id), EDS = MC.EDS;
  const PNG = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
  // any JSON value, for members that expect something else
  const junk = () => pick([null, true, false, 0, 1, -7, 3.75, 1e9, 1e-7, '', ' ', '12', ' 4.5 ', '1e2', 'abc', '0x10', '<b>', [], [5], ['7'], [1, 2], {}, { a: 1 }, '가나다', '👨‍👩‍👧‍👦'.repeat(8), 'x'.repeat(80), 'a\u0001\u0002b\nc']);
  const maybe = (v) => (R() < 0.12 ? junk() : v), num = (lo, hi) => maybe(pick([lo, hi, lo - 3, hi + 3, lo + R() * (hi - lo), Math.round(lo + R() * (hi - lo)), String(lo + 1)]));
  const col = () => maybe(pick(['#ffffff', '#A1B2C3', '#123', 'red', '#0a0b0c', '#gggggg']));
  const str = () => maybe(pick(['', '  앞뒤 공백  ', '우리 사진', 'Merry Christmas', '아주 긴 제목을 넣어도 스물두 글자에서 잘려요 그리고 더', '😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀😀', '"따옴표" \\ /', '\u00a0', '\ttab']));
  const tid = () => maybe(pick(['a', 'b1', 'abc123', 'A', 'x'.repeat(17), '한글', 'dup']));
  const text = () => maybe({ id: tid(), t: str(), font: maybe(pick(ids(MC.TITLE_FONTS))), size: num(6, 160), c: col(), o: col(), ow: num(0, 12), x: num(0, 1), y: num(0, 1), r: num(-180, 180) });
  const pin = () => { const p = { id: tid(), x: num(0, 1), y: num(0, 1), s: num(8, 400), r: num(-20, 20), k: num(0.5, 3) }; if (R() < 0.3) delete p.id;
    return maybe(pick([{ ...p, a: pick(Object.keys(MC.ART).filter((a) => !/^pet_/.test(a))) }, { ...p, e: pick(['🎂', '❤️', '<x>', '아주아주 긴 이모지 아님']) }, { ...p, t: 'text', e: str(), c: col() }, { ...p, a: 'Bad Name' }, { ...p, a: '', e: '✨' }])); };
  const keyOf = (c) => maybe(pick(['bg', 'photos', 'overlay', 'deco', 'title', 'msg', 'date', 'brand', 'logo', 't_a', 't_b1', 't_abc123', 'p_a', 'p_p0', 'p_p1', 'p_p2', 't_TOO', 'nothing']));
  const option = (list) => maybe(pick(ids(list)));
  const raw = () => {
    const ed = pick(EDS), start = R() < 0.6 ? MC.cfgFromPreset(pick(MC.PRESETS).id, ed) : {};
    const c = JSON.parse(JSON.stringify(start)), set = (k, f) => { if (R() < 0.3) c[k] = f(); };
    set('edition', () => maybe(pick(EDS))); set('layout', () => option(MC.LAYOUTS)); set('preset', () => option(MC.PRESETS)); set('bg', () => maybe(pick([...ids(MC.BGS), 'studio', 'image'])));
    set('top', () => maybe(some(4, () => option(X.TOPS)))); set('corner', () => option(X.CORNERS)); set('bottom', () => option(X.BOTTOMS)); set('border', () => option(X.BORDERS)); set('dateFmt', () => option(X.DATE_FMTS));
    set('filter', () => option(MC.FILTERS)); set('titleFont', () => option(MC.TITLE_FONTS)); for (const k of ['bgColor', 'borderColor', 'titleColor', 'textColor']) set(k, col);
    for (const k of ['titleText', 'message', 'brandText', 'mood', 'bdayName', 'bdayAge']) set(k, str); set('dateOn', () => maybe(R() < 0.5)); set('brandOn', () => maybe(R() < 0.5)); set('v', junk); set('unknown', junk);
    set('bgFx', () => maybe({ mode: maybe(pick(['solid', 'grad', 'dots', 'stripes', 'check'])), c1: col(), c2: col(), angle: num(0, 360), size: num(8, 80), on: junk() }));
    set('slotRadius', () => num(0, 60)); set('slotGap', () => num(0, 60)); set('slotMargin', () => num(-50, 60)); set('slotShadow', () => num(0, 1)); set('slotBorder', () => maybe({ w: num(0, 12), c: col() }));
    set('texts', () => maybe(some(7, text))); set('frameStickers', () => maybe(R() < 0.05 ? some(40, pin) : some(5, pin)));
    set('overlay', () => maybe({ pos: maybe(pick(['over', 'under'])), ...Object.fromEntries(some(3, () => [option(MC.LAYOUTS), maybe(pick(['ov_abcdef123', 'ov_abc', 'OV_ABCDEF', 'ov_' + 'z'.repeat(40)]))])) }));
    set('logo', () => maybe({ src: maybe(pick([PNG, 'data:image/svg+xml;base64,AAAA', 'data:image/jpeg;base64,AA=A', 'https://example.com/x.png'])), pos: maybe(pick(['bc', 'bl', 'br', 'tc'])), size: num(0.3, 1), opacity: num(0.2, 1) }));
    set('layers', () => maybe({ order: maybe(some(6, keyOf)), hide: maybe(some(5, keyOf)), lock: maybe(some(5, keyOf)), names: maybe(some(4, () => maybe({ k: keyOf(), n: str() }))),
      stash: maybe(pick([{}, { title: str(), msg: str() }, { deco: maybe({ top: maybe(some(3, () => option(X.TOPS))), corner: option(X.CORNERS), bottom: option(X.BOTTOMS) }) }])) }));
    return c;
  };
  const raws = [null, 5, 'x', [], {}, ...Array.from({ length: 4000 }, raw)];
  const steps = (c) => {
    const free = S.layers.order(c), keys = [...free, ...free, 'overlay', 'deco', 'title', 'msg', 'date', 'brand', 'photos', 'nothing'], key = () => pick(keys), on = () => pick([[], [true], [false]]);
    return Array.from({ length: 1 + Math.floor(R() * 7) }, () => pick([() => ['hide', key(), ...on()], () => ['lock', key(), ...on()], () => ['rename', key(), pick(['새 이름', '', '  ', '제목', '로고', 'a\nb'])], () => ['move', key(), pick([1, -1])],
      () => ['moveTo', key(), pick([-1, 0, 1, 2, 9])], () => ['dup', key()], () => ['delete', key()], () => ['addText'], () => ['setText', pick(['바뀐 글자', '']), pick([2, 40, 900])], () => ['delText'], () => ['fx', pick(['solid', 'dots', 'grad']), pick(['#101010', '#fefefe', 'red'])],
      () => ['bg', pick(['custom', 'studio', 'mcb_ivory', 'candy', 'nothing'])], () => ['border', pick(['', '0', '4']), pick(['#123456', 'x'])], () => ['resetSlots'], () => ['plain'], () => ['pos', pick(['bc', 'tc', 'xx'])], () => ['removeOverlay'], () => ['hit', R(), R()]])());
  };
  const edits = raws.filter((c) => c && typeof c === 'object' && !Array.isArray(c)).map((c) => S.sanitizeCfg(c)).filter((c) => c.texts || c.frameStickers || c.layers || c.logo || c.overlay).slice(0, 1500).map((cfg) => ({ cfg, steps: steps(cfg) }));
  const numbers = [0, 1, -1, 0.1, 1 / 3, 1e21, 1e20, 123456789012345680000, 1e-6, 1e-7, 1.5e-7, 0.00001234, 5e-324, 1.7976931348623157e308, 100, 1200.5, -0.000001, ...Array.from({ length: 500 }, () => (R() - 0.5) * 10 ** Math.floor(R() * 50 - 25))];
  // half a character at the cut is dropped by the app and kept by the website, everything else must be the same text
  const whole = (v) => JSON.parse(JSON.stringify(v), (k, x) => (typeof x === 'string' && x.length && /[\ud800-\udbff]$/.test(x) ? x.slice(0, -1) : x));
  const T = (cfg) => ({ cfg, sel: '', render() {}, soon() {}, mark() {}, sync() {}, lists() {} });
  const run = ({ cfg, steps }) => {
    const c = JSON.parse(JSON.stringify(cfg)), t = T(c), O = S.ops, results = [], first = () => (c.texts && c.texts[0] ? c.texts[0].id : 'none');
    for (const [op, k, v] of steps) {
      // `_stDark` is a memory of the open page: give the page the memory it has after the first change (see setFx in StudioEdit.swift)
      if (op === 'fx' && c.bg === 'studio') { const f = S.fxOf(c), l = (h) => { const n = parseInt(h.slice(1), 16); return (0.299 * (n >> 16 & 255) + 0.587 * (n >> 8 & 255) + 0.114 * (n & 255)) / 255; }; c._stDark = (f.mode === 'solid' ? l(f.c1) : f.mode === 'grad' ? (l(f.c1) + l(f.c2)) / 2 : l(f.c1) * 0.65 + l(f.c2) * 0.35) < 0.55; }
      if (op === 'hide') O.layerHide(k, v, t); else if (op === 'lock') O.layerLock(k, v, t); else if (op === 'rename') O.layerRename(k, v, t); else if (op === 'move') O.layerMove(k, v, t);
      else if (op === 'moveTo') results.push(!!O.layerMoveTo(k, v, t)); else if (op === 'dup') results.push(!!O.layerDup(k, t)); else if (op === 'delete') results.push(!!O.layerDelete(k, t));
      else if (op === 'addText') O.addText(t); else if (op === 'setText') O.setTxt({ t: k, size: v, r: 400 }, false, t, first()); else if (op === 'delText') O.delText(t, first()); else if (op === 'fx') O.setFx({ mode: k, c1: v }, t);
      else if (op === 'bg') { if (k === 'studio') O.setFx({}, t); else { const B = MC.BGS.find((b) => b.id === k); if (B) { c.bg = k; c.preset = ''; if (B.title) { c.titleColor = B.title; c.textColor = B.text; } else { const n = parseInt(c.bgColor.slice(1), 16), d = (0.299 * (n >> 16 & 255) + 0.587 * (n >> 8 & 255) + 0.114 * (n & 255)) / 255 < 0.55; c.titleColor = d ? '#ffffff' : '#b3263a'; c.textColor = d ? '#e8eefc' : '#3b4a66'; } } } }
      else if (op === 'border') O.setSlotBorder({ w: k === '' ? null : +k, c: v }, t); else if (op === 'resetSlots') O.resetSlots(t); else if (op === 'plain') O.plainFrame(t); else if (op === 'pos') O.setPos(k, t);
      else if (op === 'removeOverlay') O.removeOverlay(t); else if (op === 'hit') results.push(S.layers.hit({ x: k, y: v }, c));
    }
    delete c._stDark;
    S.layers.tidy(c);   // hiding an empty title leaves an empty stash behind until the frame is saved
    const rows = S.layers.list(c).map((r) => `${r.key} ${r.kind} ${r.name} ` + ['hidden', 'locked', 'canHide', 'canLock', 'canMove', 'up', 'down', 'canDup', 'canDel', 'fixed'].map((f) => (r[f] ? 1 : 0)).join(''));
    return { cfg: c, results, rows };
  };
  // hit tests on texts need the browser's text widths, which the probe does not have here
  for (const e of edits) if (e.cfg.texts || e.steps.some((s) => s[0] === 'addText')) e.steps = e.steps.filter((s) => s[0] !== 'hit');
  return { raw: raws, edits, numbers, want: { clean: raws.map((c) => whole(S.sanitizeCfg(c))), edited: edits.map((e) => whole(run(e))), numbers: numbers.map(String) } };
});
const { want, ...ask } = jobs;
await writeFile(join(OUT, 'jobs.json'), JSON.stringify(ask));
await writeFile(join(OUT, 'cases.json'), JSON.stringify([{ name: 'studio', kind: 'fn', fn: 'studio' }])); await writeFile(join(OUT, 'widths.json'), '{}');
execFileSync('swift', ['build', '--product', 'engine-probe'], { cwd: PKG, stdio: ['ignore', 'ignore', 'inherit'] });
const bin = join(execFileSync('swift', ['build', '--show-bin-path'], { cwd: PKG, stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim(), 'engine-probe');
console.log(execFileSync(bin, [join(OUT, 'cases.json'), join(OUT, 'widths.json'), OUT], { env: { ...process.env, STUDIO_JOBS: OUT } }).toString().trim());
const got = JSON.parse(await readFile(join(OUT, 'answers.json'), 'utf8'));

// New ids are random on both sides: every id that the job did not contain gets a number in the order it appears.
const plain = (v, known) => { const seen = new Map(), name = (id) => { if (known.includes(`"${id}"`)) return id; if (!seen.has(id)) seen.set(id, 'new' + seen.size); return seen.get(id); };
  const walk = (x, key) => (Array.isArray(x) ? x.map((y) => walk(y, key)) : x && typeof x === 'object' ? Object.fromEntries(Object.entries(x).map(([k, y]) => [k, walk(y, k)]))
    : typeof x !== 'string' ? x : key === 'id' ? name(x) : ['order', 'hide', 'lock', 'k', 'rows'].includes(key) ? x.replace(/^([tp]_)([a-z0-9]+)/, (_, p, id) => p + name(id)) : x);
  return JSON.stringify(walk(v)); };
// Foundation on Linux reads a number with 17 digits a last digit off
const rounded = (v) => JSON.parse(JSON.stringify(v), (k, x) => (typeof x === 'number' ? +x.toPrecision(13) : x));
// members get their fixed order when the frame is saved, not while it is edited
const sorted = (v) => JSON.parse(JSON.stringify(v), (k, x) => (x && typeof x === 'object' && !Array.isArray(x) ? Object.fromEntries(Object.entries(x).sort(([p], [q]) => (p < q ? -1 : 1))) : x));
let bad = 0;
const compare = (what, mine, theirs, sources) => { let n = 0; theirs.forEach((w, i) => { const known = JSON.stringify(sources[i]), a = plain(mine[i], known), b = plain(w, known); if (a !== b && n++ < 3) console.log(`DIFF ${what} ${i}\n  in    ${known.slice(0, 900)}\n  swift ${a}\n  web   ${b}`); });
  console.log(`${what}: ${theirs.length - n} of ${theirs.length} identical`); bad += n; };
compare('checking', got.clean, want.clean, ask.raw);
compare('checking, read by Foundation', rounded(got.foundation), rounded(want.clean), ask.raw);
compare('editing', sorted(got.edited), sorted(want.edited), ask.edits);
compare('numbers', got.numbers, want.numbers, ask.numbers);

if (FILES) {
  const web = await page.evaluate(async () => {
    const S = window.MC._studio, x2 = (w, h, c) => { const e = document.createElement('canvas'); e.width = w; e.height = h; const x = e.getContext('2d'); x.fillStyle = c; x.fillRect(0, 0, w, h); return e.toDataURL(); };
    S.setPro(true); await S.putImage('ov_webpicture1', x2(60, 180, 'rgba(200,60,80,.4)'));
    const frames = [];
    for (const [i, ed] of window.MC.EDS.entries()) {
      const cfg = S.sanitizeCfg({ ...window.MC.cfgFromPreset(window.MC.ED[ed].first, ed), layout: window.MC.LAYOUTS[i].id, titleText: '한글 "제목" \\ 😀', slotRadius: 12.5, slotShadow: 0.3, texts: [{ id: 'a', t: '글자 & <b>', size: 30.25, x: 0.1 + 0.2, y: 1e-7, r: -12 }],
        frameStickers: [{ id: 's1', x: 0.2, y: 0.3, s: 90, r: 0.1, k: 1, e: '🎂' }], layers: { order: ['s', 'p_s1', 't_a'], lock: ['t_a'], names: [{ k: 't_a', n: '이름' }] }, logo: i % 2 ? { src: x2(40, 20, '#c0283a'), pos: 'bl', size: 0.5, opacity: 0.8 } : undefined, overlay: i % 3 ? undefined : { pos: 'under', [window.MC.LAYOUTS[i].id]: 'ov_webpicture1' } });
      const fr = { id: 'web' + i, name: `웹 프레임 ${i} 😀`, at: 1, cfg }, png = await S.framePng(fr, { scale: 0.2 }), b = new Uint8Array(await png.blob.arrayBuffer());
      let s = ''; for (const v of b) s += String.fromCharCode(v);
      const data = await S.frameData(fr); frames.push({ name: fr.name, file: png.name, cfg: JSON.stringify(cfg), png: btoa(s), json: JSON.stringify(data), code: await S.makeShareCode(cfg, fr.name) });
    }
    // a file from before stickers had ids, with one broken text, and a name cut in the middle of an emoji
    const old = JSON.stringify({ kind: 'momentcut-frame', v: 1, name: '옛 프레임', cfg: { ...window.MC.cfgFromPreset('snownight'), titleText: '제목 ' + '😀'.slice(0, 1), texts: [{ t: 'ok' }, 5], frameStickers: [{ x: 0.5, y: 0.5, s: 80, r: 0, a: 'santa' }] } });
    return { frames, old, oldCfg: JSON.stringify(S.sanitizeCfg(JSON.parse(old).cfg)) };
  });
  await writeFile(join(OUT, 'web.json'), JSON.stringify(web));
  execFileSync('swift', ['test', '-j', '2', '--filter', 'FrameFileWebTests'], { cwd: PKG, env: { ...process.env, FRAME_FILES: OUT }, stdio: ['ignore', KEEP ? 'inherit' : 'ignore', 'inherit'] });
  const app = JSON.parse(await readFile(join(OUT, 'app.json'), 'utf8'));
  const back = await page.evaluate(async (list) => {
    const S = window.MC._studio, out = [];
    for (const f of list) {
      const bytes = Uint8Array.from(atob(f.png), (c) => c.charCodeAt(0)), r = await S.png.read(bytes), data = r.status === 'ok' ? JSON.parse(r.text) : {}, code = await S.readShareCode(f.code);
      localStorage.setItem(S.KEY, '[]');
      const opened = await S.importFile(new File([bytes], f.file, { type: 'image/png' })), typed = await S.importFile(new File([f.json], 'frame.json', { type: 'application/json' }));
      out.push({ status: r.status, name: data.name, cfg: JSON.stringify(S.sanitizeCfg(data.cfg || {})), code: code && JSON.stringify(S.sanitizeCfg(code.cfg)), codeName: code && code.name, opened: !!(opened && opened.frame && !!opened.frame.cfg.overlay === !!data.cfg.overlay && !!opened.frame.cfg.logo === !!data.cfg.logo), typed: !!(typed && typed.frame) });
    }
    return out;
  }, app.frames);
  let n = 0;
  back.forEach((b, i) => { const f = web.frames[i], c = JSON.parse(f.cfg); delete c.logo; delete c.overlay; const ok = b.status === 'ok' && b.name === f.name && b.cfg === f.cfg && b.code === JSON.stringify(c) && b.codeName === f.name && b.opened && b.typed && app.frames[i].file === f.file; if (!ok) { n++; console.log('DIFF file', i, JSON.stringify(b).slice(0, 1500), '\n', f.cfg.slice(0, 1500)); } });
  console.log(`files, website → app → website: ${back.length - n} of ${back.length} identical`); bad += n + (back.length === web.frames.length ? 0 : 1);
}
await browser.close(); server.close(); if (!KEEP) await rm(OUT, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
