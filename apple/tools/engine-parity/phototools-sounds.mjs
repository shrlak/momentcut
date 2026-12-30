// Compares the pet sounds of the Swift app (PhotoTools/Pet.swift) with those of the web app (js/pet.js on an OfflineAudioContext).
//   node phototools-sounds.mjs [--package <MomentKit folder>]
import { readFile, writeFile, mkdtemp, rm } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { join, resolve } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
const { chromium } = createRequire('/')('playwright');
const ROOT = fileURLToPath(new URL('../../..', import.meta.url)), at = process.argv.indexOf('--package');
const PKG = resolve(at < 0 ? join(ROOT, 'apple/MomentKit') : process.argv[at + 1]), OUT = await mkdtemp(join(tmpdir(), 'pet-sounds-'));
const RATE = 44100, FRAMES = Math.round(1.3 * RATE), IDS = ['squeak', 'whistle', 'chime', 'bell', 'kiss'];
execFileSync('swift', ['build', '--product', 'engine-probe'], { cwd: PKG, stdio: ['ignore', 'ignore', 'inherit'] });
const bin = join(execFileSync('swift', ['build', '--show-bin-path'], { cwd: PKG }).toString().trim(), 'engine-probe');
await writeFile(join(OUT, 'cases.json'), JSON.stringify([{ name: 'sounds', kind: 'fn', fn: 'phototools-pet-sounds' }]));
execFileSync(bin, [join(OUT, 'cases.json'), join(OUT, 'none.json'), OUT], { env: { ...process.env, PET_SOUNDS: OUT } });
const src = await readFile(join(ROOT, 'js/pet.js'), 'utf8');
const part = src.slice(src.indexOf('  function env('), src.indexOf('  let rot = 0;'));
const browser = await chromium.launch(), page = await browser.newPage();
let bad = 0;
// a time that should be a whole sample can miss it by 1e-11, and the browser then starts the tone one sample late (see music.mjs)
await page.evaluate((RATE) => {
  const clean = (t) => { const n = Math.round(t * RATE); if (!(Math.abs(t * RATE - n) < 1 / 2048)) return t; let r = n / RATE; while (r * RATE > n) r -= 1e-15 * n; return r; };
  const wrap = (proto, name, i) => { const f = proto[name]; proto[name] = function (...a) { a[i] = clean(a[i]); return f.apply(this, a); }; };
  for (const n of ['setValueAtTime', 'linearRampToValueAtTime', 'exponentialRampToValueAtTime']) wrap(AudioParam.prototype, n, 1);
  for (const n of ['start', 'stop']) wrap(AudioScheduledSourceNode.prototype, n, 0);
}, RATE);
for (const id of IDS) {
  const web = await page.evaluate(async ([part, id, RATE, FRAMES]) => {
    const SYN = new Function(part + ';return SYN;')(), a = new OfflineAudioContext(1, FRAMES, RATE), out = a.createGain();
    out.gain.value = 0.8; out.connect(a.destination); SYN[id](a, out, 0); return Array.from((await a.startRendering()).getChannelData(0));
  }, [part, id, RATE, FRAMES]);
  const raw = await readFile(join(OUT, id + '.f32')), swift = new Float32Array(raw.buffer, raw.byteOffset, raw.length / 4);
  let max = 0, err = 0, sum = 0; web.forEach((v, i) => { const d = Math.abs(v - swift[i]); max = Math.max(max, d); err += d * d; sum += v * v; });
  const db = 10 * Math.log10(err / sum); if (!(db < -50)) bad++;
  console.log(id.padEnd(8), `difference ${db.toFixed(1)} dB, largest ${max.toExponential(1)}`);
}
await browser.close(); await rm(OUT, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
