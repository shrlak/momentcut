// Compares the Swift music player with the web app: sound of every song, change of song, beeps and shutter, and the choice of songs
// and page colours. Needs Node, Playwright (Chromium) and Swift; works on Linux and macOS.
//   node music.mjs [--package <MomentKit folder>] [--scratch <build folder>] [--keep <folder>] [--only <text>[,<text>…]] [--raw] [--colours]
// The web side is the live code itself on an OfflineAudioContext. Both sides use the same seeded random numbers for the noise, so the
// samples can be subtracted from each other. Summed-up note times that should be a whole sample can miss it by 1e-11 on the web, and the
// browser then starts the note one sample (0.02 ms) late. The page rounds these times first; --raw leaves them. --colours prints the table for Sources/MomentEngine/Model/BackgroundColors.swift.
import { createServer } from 'node:http';
import { readFile, writeFile, mkdir, rm } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { extname, join, normalize, resolve } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
const { chromium } = createRequire('/')('playwright');

const HERE = fileURLToPath(new URL('.', import.meta.url)), ROOT = normalize(join(HERE, '../../..'));
const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : (process.argv[i + 1] || true); };
const ONLY = arg('only', ''), PKG = resolve(arg('package', join(ROOT, 'apple/MomentKit'))), KEEP = arg('keep', ''), SCRATCH = resolve(arg('scratch', join(PKG, '.build/music')));
const OUT = KEEP ? resolve(KEEP) : join(tmpdir(), 'music-parity-' + process.pid);
await rm(OUT, { recursive: true, force: true }); await mkdir(OUT, { recursive: true });
const RATE = 44100, BLOCK = 1024;   // BLOCK: a change of song starts at a block of MusicSynth

// ---------- web side ----------
const engine = async () => await readFile(join(ROOT, 'app/src/engine/legacy/core.js'), 'utf8') + `
window.__M={SONGS,PRESETS,BGS,EDS,ED,MOODS,cfgFromPreset,songForCfg,songListFor,moodFromColors,paletteForCfg,paletteFromPixels,pagePalette,bgSourceColors,ambApply,ambReset,ambTintStep,ambMix,
  amb,songById,playList,beep,shutter,state,use(a){actx=a;Object.assign(music,{nbuf:null,click:null,noise:null,started:false,prev:null,bus:null,dest:null,comp:null,rv:null,list:[],idx:0,token:0});clearTimeout(music.timer)}};`;
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp' };
const server = createServer(async (q, r) => {
  const path = decodeURIComponent(new URL(q.url, 'http://x').pathname);
  try {
    if (path === '/app/src/engine/legacy/__music.js') { r.writeHead(200, { 'content-type': 'text/javascript' }); return r.end(await engine()); }
    const p = normalize(join(ROOT, path.replace(/\/$/, '/index.html'))); if (!p.startsWith(ROOT)) throw 0;
    const b = await readFile(p); r.writeHead(200, { 'content-type': MIME[extname(p)] || 'application/octet-stream' }); r.end(b);
  } catch { r.writeHead(404); r.end(); }
}).listen(0);
await new Promise((k) => server.once('listening', k));
const browser = await chromium.launch();
const page = await browser.newPage();
page.on('pageerror', (e) => console.error('page:', e.message));
await page.goto(`http://127.0.0.1:${server.address().port}/index.html`, { waitUntil: 'load' });
await page.waitForFunction(() => window.MC && window.MC._ready, null, { timeout: 60000 });
await page.addScriptTag({ type: 'module', content: "import '/app/src/engine/legacy/__music.js'; window.__ok = true;" });
await page.waitForFunction(() => window.__ok);
if (!process.argv.includes('--raw')) await page.evaluate((RATE) => {
  const clean = (t) => { const n = Math.round(t * RATE); if (!(Math.abs(t * RATE - n) < 1 / 2048)) return t; let r = n / RATE; while (r * RATE > n) r -= 1e-15 * n; return r; };
  const wrap = (proto, name, i) => { const f = proto[name]; proto[name] = function (...a) { if (a.length > i) a[i] = clean(a[i]); return f.apply(this, a); }; };
  for (const n of ['setValueAtTime', 'linearRampToValueAtTime', 'exponentialRampToValueAtTime']) wrap(AudioParam.prototype, n, 1);
  for (const n of ['start', 'stop']) { wrap(AudioScheduledSourceNode.prototype, n, 0); if (Object.hasOwn(AudioBufferSourceNode.prototype, n)) wrap(AudioBufferSourceNode.prototype, n, 0); }
}, RATE);
if (process.argv.includes('--colours')) {
  console.log(await page.evaluate(() => { const M = window.__M; return M.BGS.map((b) => [b.id, M.bgSourceColors(b).map((c) => '#' + c.map((v) => v.toString(16).padStart(2, '0')).join(''))]).filter((x) => x[1].length).map(([k, v]) => `    "${k}": [${v.map((c) => `"${c}"`).join(', ')}],`).join('\n'); }));
  await browser.close(); server.close(); process.exit(0);
}

// every song for 8 seconds; two songs in turn; a change of song after 3 seconds; the camera sounds
const songs = await page.evaluate(() => window.__M.SONGS.map((s) => s.id));
const at = (sec) => Math.round(sec * RATE / BLOCK) * BLOCK;
const sounds = [
  ...songs.map((id, i) => ({ name: 'song-' + id, seed: 100 + i, frames: 8 * RATE, events: [{ at: 0, songs: [id], fade: 0.25 }] })),
  { name: 'turn-b_hbd_band+b_party', seed: 7, frames: 70 * RATE, events: [{ at: 0, songs: ['b_hbd_band', 'b_party'], fade: 0.25 }] },
  { name: 'change-jingle-v_waltz-arirang3', seed: 8, frames: 14 * RATE, events: [{ at: 0, songs: ['jingle'], fade: 0.25 }, { at: at(3), songs: ['v_waltz'], fade: 1 }, { at: at(8), songs: ['arirang3'], fade: 1 }] },
  { name: 'beep-880', seed: 1, frames: RATE / 2, events: [{ at: 0, beep: 880 }] },
  { name: 'beep-1320', seed: 1, frames: RATE / 2, events: [{ at: 0, beep: 1320 }] },
  { name: 'shutter', seed: 3, frames: RATE / 2, events: [{ at: 0, shutter: true }] },
].filter((s) => !ONLY || ONLY.split(',').some((t) => s.name.includes(t)));

const web = {};
for (const s of sounds) {
  const b64 = await page.evaluate(async ([s, RATE]) => {
    const M = window.__M, off = new OfflineAudioContext(2, s.frames, RATE), go = off.resume.bind(off);
    Object.defineProperty(off, 'resume', { value: () => {} });   // the live code calls resume() on a waiting context
    const random = Math.random, later = window.setTimeout, waiting = [];
    let a = s.seed | 0;
    const seeded = () => { a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
    window.setTimeout = (f, ms) => { waiting.push([f, ms]); return 0; };
    try {
      M.use(off); M.state.sound = true;
      const run = (e) => {
        waiting.length = 0; Math.random = seeded;   // only here: the falling snow of the page asks for random numbers too
        if (e.songs) { M.playList(e.songs.map(M.songById), e.fade);
          // the timer for the next song: due 1.5 seconds before the end of this one
          for (let i = 0; i < waiting.length && i < 8; i++) if (/nextSong/.test(waiting[i][0]) && waiting[i][1] / 1000 < s.frames / RATE) waiting[i][0](); }
        if (e.beep) M.beep(e.beep);
        if (e.shutter) M.shutter();
        Math.random = random;
      };
      for (const e of s.events) if (e.at) off.suspend(e.at / RATE).then(() => { run(e); go(); });
      s.events.filter((e) => !e.at).forEach(run);
      const buf = await off.startRendering(), all = new Float32Array(s.frames * 2);
      all.set(buf.getChannelData(0)); all.set(buf.getChannelData(1), s.frames);
      const u = new Uint8Array(all.buffer); let t = ''; for (let i = 0; i < u.length; i += 32768) t += String.fromCharCode(...u.subarray(i, i + 32768));
      return btoa(t);
    } finally { Math.random = random; window.setTimeout = later; }
  }, [s, RATE]);
  const b = Buffer.from(b64, 'base64'); web[s.name] = new Float32Array(b.buffer, b.byteOffset, b.length / 4);
  if (KEEP) await writeFile(join(OUT, s.name + '.web.f32'), b);
}

// frames for the choice of song and the page colours
const { frames, pixels, expected } = await page.evaluate(() => {
  const M = window.__M, frames = [], base = M.cfgFromPreset('mc_ivory', 'basic'), eds = M.EDS, col = ['#ffffff', '#101418', '#8a2433', '#2a4d7a', '#f2d9d7', '#00ff66', '#808080', '#ffd166'];
  const clean = (c) => JSON.parse(JSON.stringify(c));
  for (const ed of eds) {
    for (const p of M.PRESETS) if (!p.ed || p.ed === ed) frames.push({ ...M.cfgFromPreset(p.id, ed), edition: ed });
    for (const p of M.PRESETS.filter((x) => x.ed && x.ed !== ed).slice(0, 12)) frames.push({ ...base, preset: p.id, bg: p.bg, edition: ed });
    for (const b of M.BGS) for (const mood of ['', ...M.MOODS]) frames.push({ ...base, preset: '', bg: b.id, mood, edition: ed });
    col.forEach((c, i) => { frames.push({ ...base, preset: '', bg: 'custom', bgColor: c, titleColor: col[(i + 3) % 8], borderColor: col[(i + 5) % 8], edition: ed });
      for (const mode of ['solid', 'grad', 'dots']) frames.push({ ...base, preset: '', bg: 'studio', bgFx: { mode, c1: c, c2: col[(i + 2) % 8], angle: 180, size: 28 }, edition: ed }); });
  }
  let n = 1; const r = () => (n = (n * 48271) % 2147483647) / 2147483647, pixels = [];
  for (let k = 0; k < 30; k++) { const main = [r() * 255, r() * 255, r() * 255], second = [r() * 255, r() * 255, r() * 255], share = r(), noise = r() * 120, d = [];
    for (let i = 0; i < 400; i++) { const c = r() < share ? main : second; d.push(...c.map((v) => Math.max(0, Math.min(255, Math.round(v + (r() - 0.5) * noise)))), r() < 0.1 ? 0 : 255); } pixels.push(d); }
  const page = (p) => p && { colors: [p.top, p.bottom, p.glowA, p.glowB, p.glowC], tint: p.tint, check: [p.check.faint, p.check.muted, p.check.text] };
  const clear = clean(frames);
  M.state.bgImg = null;
  const expected = { songs: clear.map((c) => M.songForCfg(c).id), moods: clear.map((c) => M.moodFromColors(c)), pages: clear.map((c) => page(M.pagePalette(M.paletteForCfg(c), c.edition))),
    pixelPages: pixels.map((d) => page(M.pagePalette(M.paletteFromPixels(d), 'val'))), lists: M.SONGS.map((s) => M.songListFor(s).map((x) => x.id)) };
  M.amb.tint = null; M.amb.k = 0; M.amb.cur = [150, 160, 180];
  expected.mixes = clear.slice(0, 40).map((c, i) => { if (i % 7 === 6) M.ambReset(); else M.ambApply(M.pagePalette(M.paletteForCfg(c), c.edition)); for (let j = 0; j < 5; j++) M.ambTintStep(); return M.ambMix('#ffffff') + M.ambMix('#e23a4b', 0.4); });
  return { frames: clear, pixels, expected };
});
await browser.close(); server.close();

// ---------- Swift side ----------
await writeFile(join(OUT, 'jobs.json'), JSON.stringify({ sounds, frames, pixels }));
await writeFile(join(OUT, 'cases.json'), JSON.stringify([{ name: 'music', kind: 'fn', fn: 'music' }])); await writeFile(join(OUT, 'widths.json'), '{}');
const flags = ['-c', 'release', '-Xswiftc', '-enable-testing', '--scratch-path', SCRATCH];
execFileSync('swift', ['build', '--product', 'engine-probe', ...flags], { cwd: PKG, stdio: ['ignore', 'ignore', 'inherit'] });
const bin = join(execFileSync('swift', ['build', '--show-bin-path', ...flags], { cwd: PKG }).toString().trim(), 'engine-probe');
const log = execFileSync(bin, [join(OUT, 'cases.json'), join(OUT, 'widths.json'), OUT], { env: { ...process.env, MUSIC_JOBS: OUT } }).toString();
if (/no such case|music:/.test(log)) { console.log(log); process.exit(1); }
const answers = JSON.parse(await readFile(join(OUT, 'answers.json'), 'utf8'));

// ---------- comparison ----------
const db = (v) => 10 * Math.log10(v + 1e-20);
/** Mean power in windows of `size` samples, in dB. */
function curve(x, size) { const o = []; for (let i = 0; i + size <= x.length; i += size) { let p = 0; for (let j = 0; j < size; j++) p += x[i + j] ** 2; o.push(db(p / size)); } return o; }
/** Times (in seconds) at which the loudness jumps up: 5 ms windows against the 30 ms before. */
function onsets(x) {
  const c = curve(x, 221), o = []; let last = -99;
  for (let i = 6; i < c.length; i++) { const before = Math.max(...c.slice(i - 6, i)); if (c[i] > before + 1.5 && c[i] > -50 && i - last > 10) { o.push(i * 221 / RATE); last = i; } }
  return o;
}
/** Power in thirds of an octave from 50 Hz to 16 kHz, in dB. */
function bands(x) {
  const N = 4096, sum = new Float64Array(N / 2), win = Float64Array.from({ length: N }, (_, i) => 0.5 - 0.5 * Math.cos(2 * Math.PI * i / N));
  for (let s = 0; s + N <= x.length; s += N / 2) {
    const re = Float64Array.from(win, (w, i) => w * x[s + i]), im = new Float64Array(N);
    for (let i = 1, j = 0; i < N; i++) { let b = N >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) [re[i], re[j]] = [re[j], re[i]]; }
    for (let h = 1; h < N; h *= 2) for (let k = 0; k < h; k++) { const c = Math.cos(Math.PI * k / h), n = -Math.sin(Math.PI * k / h);
      for (let i = k; i < N; i += 2 * h) { const a = re[i + h] * c - im[i + h] * n, b = re[i + h] * n + im[i + h] * c; re[i + h] = re[i] - a; im[i + h] = im[i] - b; re[i] += a; im[i] += b; } }
    for (let i = 0; i < N / 2; i++) sum[i] += re[i] ** 2 + im[i] ** 2;
  }
  const o = []; for (let f = 50; f < 16000; f *= 2 ** (1 / 3)) { let p = 0; for (let i = Math.max(1, Math.round(f * N / RATE)); i < Math.max(2, Math.round(f * 2 ** (1 / 3) * N / RATE)); i++) p += sum[i]; o.push(db(p)); } return o;
}
const LIMIT = { residual: -40, loud: 0.2, onset: 5.1, band: 0.5 };
let bad = 0; const rows = [];
for (const s of sounds) {
  const w = web[s.name], b = await readFile(join(OUT, s.name + '.swift.f32')), x = new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length));
  let e = 0, p = 0, peak = 0; for (let i = 0; i < w.length; i++) { e += (w[i] - x[i]) ** 2; p += w[i] ** 2; peak = Math.max(peak, Math.abs(w[i])); }
  const mono = (v) => Float32Array.from({ length: s.frames }, (_, i) => (v[i] + v[i + s.frames]) / 2), W = mono(w), X = mono(x);
  const cw = curve(W, 2205), cx = curve(X, 2205), loud = Math.max(...cw.map((v, i) => v > -60 ? Math.abs(v - cx[i]) : 0));
  const ow = onsets(W), ox = onsets(X), far = (l, m) => l.length ? Math.max(...l.map((t) => Math.min(9, ...m.map((u) => Math.abs(u - t))))) : 0;
  const bw = bands(W), bx = bands(X), top = Math.max(...bw), band = Math.max(...bw.map((v, i) => v > top - 60 ? Math.abs(v - bx[i]) : 0));
  const r = { name: s.name, peak: +peak.toFixed(3), 'level dB': +db(p / w.length).toFixed(2), 'difference dB': +db(e / p).toFixed(1), 'loudness ±dB': +loud.toFixed(3), onsets: `${ow.length}/${ox.length}`, 'onset ±ms': +(Math.max(far(ow, ox), far(ox, ow)) * 1000).toFixed(1), 'spectrum ±dB': +band.toFixed(3), 'x real time': Math.round(s.frames / RATE / answers.times[s.name]) };
  r.ok = r['difference dB'] <= LIMIT.residual && loud <= LIMIT.loud && band <= LIMIT.band && r['onset ±ms'] <= LIMIT.onset; if (!r.ok) bad++;
  rows.push(r);
}
console.table(rows);
const near = (a, b) => a === b || (typeof a === 'number' && typeof b === 'number' && Math.abs(a - b) < 1e-9) || (a && b && typeof a === 'object' && Object.keys(a).every((k) => near(a[k], b[k])));
for (const k of Object.keys(expected)) {
  const miss = expected[k].map((v, i) => i).filter((i) => !near(expected[k][i], answers[k][i] ?? null));
  if (miss.length) bad++;
  console.log(`${k}: ${expected[k].length - miss.length} of ${expected[k].length} identical`);
  for (const i of miss.slice(0, 3)) console.log('  web', JSON.stringify(expected[k][i]), '\n  swift', JSON.stringify(answers[k][i]), /pixel|lists/.test(k) ? '' : JSON.stringify({ ed: frames[i].edition, bg: frames[i].bg, preset: frames[i].preset, mood: frames[i].mood, bgFx: frames[i].bgFx }));
}
console.log(bad ? `${bad} differences` : 'all equal');
if (!KEEP) await rm(OUT, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
