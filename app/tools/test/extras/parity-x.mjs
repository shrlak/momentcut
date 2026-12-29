// Extras pixel parity: the same synthetic shots + the same extension state in the live app and the React app,
// exported through each app's own path; PNGs/GIF bytes compared.
import { open } from '../rw-test.mjs';
import fs from 'fs';
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const RUN = `async () => {
  const FONTS = ["400 20px 'IBM Plex Sans KR'", "600 20px 'IBM Plex Sans KR'", "700 20px 'IBM Plex Sans KR'", "20px 'Jua'", "italic 700 20px 'Playfair Display'"];
  await Promise.all(FONTS.map(f => document.fonts.load(f, '가나다 서울 MOMENT CUT 2026.12.28 넘겨 보세요').catch(() => null))); await document.fonts.ready;
  const shots = []; for (let i = 0; i < 8; i++) { const c = document.createElement('canvas'); c.width = 1280; c.height = 960; const x = c.getContext('2d');
    const g = x.createLinearGradient(0, 0, 1280, 960); g.addColorStop(0, 'hsl(' + (i * 37) + ',60%,55%)'); g.addColorStop(1, 'hsl(' + (i * 37 + 140) + ',50%,35%)'); x.fillStyle = g; x.fillRect(0, 0, 1280, 960);
    x.fillStyle = 'rgba(230,190,160,1)'; x.beginPath(); x.arc(640, 420, 180, 0, 7); x.fill(); x.fillStyle = '#2a4d9a'; x.fillRect(420, 640, 440, 320); shots.push(c); }
  const S = MC.state; const out = {};
  const reset = (cfg) => { S.edition = cfg.edition; S.cfg = cfg; S.bgImg = null; S.stickers = [{ e: '🎂', x: .5, y: .3, s: 80, r: .2 }]; S.shots = shots.slice(); S.selected = [0, 1, 2, 3];
    for (let i = 0; i < 12; i++) MC.clearCacheFor(i); };
  const png = (k) => { const c = MC.exportCanvas(); out[k] = c.toDataURL('image/png'); };
  const base = () => ({ ...MC.cfgFromPreset('mc_ivory', 'basic'), layout: 'strip' });
  // 1. doodle: three strokes (pen, brush with varying width, highlighter) + eraser
  reset(base());
  const T = MC.doodle._t, L = MC.getLayout('strip');
  const pts = (n, f) => { const a = []; for (let i = 0; i < n; i++) { const [x, y, w] = f(i / (n - 1)); a.push(x, y, w); } return a; };
  T.addStroke({ t: 'pen', c: '#e0344a', s: 6, p: pts(30, (u) => [100 + u * 400, 200 + Math.sin(u * 6) * 80, 1]), lw: L.W, lh: L.H });
  T.addStroke({ t: 'brush', c: '#3d5afe', s: 11, p: pts(40, (u) => [80 + u * 440, 900 + u * 300, 0.4 + u]), lw: L.W, lh: L.H });
  T.addStroke({ t: 'hl', c: '#ffe14d', s: 6, p: pts(10, (u) => [300, 400 + u * 900, 1]), lw: L.W, lh: L.H });
  T.addStroke({ t: 'eraser', c: '#000000', s: 6, p: pts(12, (u) => [200 + u * 200, 1000, 1]), lw: L.W, lh: L.H });
  png('doodle');
  MC.doodle.clear();
  // 2. photofx 보정 (skin + brightness + contrast; no segmentation)
  reset(base()); MC.photofx.setAdjust({ skin: 60, bright: 12, contrast: -10 }, true); for (let i = 0; i < 12; i++) MC.clearCacheFor(i); png('photofx-adjust');
  MC.photofx.setAdjust({ skin: 0, bright: 0, contrast: 0 }, true);
  // 3. photofx scene drawings (no person → the scene canvas itself, via the module's own sceneCanvas)
  for (const id of ['xmas_street', 'bday_party', 'sunset']) { try { const c = MC.photofx._t.sceneCanvas(id, 640, 480); if (c) out['scene-' + id] = c.toDataURL('image/png'); } catch (e) { out['scene-' + id] = 'ERR ' + e.message; } }
  // 3b. person cut-out over a scene and over its blurred background, from a synthetic confidence mask (no model needed)
  { const T2 = MC.photofx._t, w = 256, h = 192, conf = new Float32Array(w * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const dx = (x - 128) / 60, dy = (y - 110) / 80; conf[y * w + x] = dx * dx + dy * dy < 1 ? 0.95 : 0.05; }
    const mask = T2.refineMask(conf, w, h);
    for (const id of ['xmas_street', 'blur']) { const c = T2.composite(shots[1], mask, id); out['composite-' + id] = c.toDataURL('image/png'); } }
  // 4. stamp (manual city/weather), bottom right
  reset(base()); MC.stamp2.set({ on: true, mode: 'manual', city: '서울', wx: 'snow', temp: '-3', pos: 'auto' }); png('stamp'); MC.stamp2.set({ on: false });
  // 5. pose mission names on the photos
  // 6. motion GIF from injected clips (the ring buffer is camera-only)
  reset(base()); const M = MC.motion._t.M; M.clips = [];
  for (let k = 0; k < 4; k++) { const frames = []; for (let t = 0; t < MC.motion._t.LEN; t++) { const c = document.createElement('canvas'); c.width = 288; c.height = 216; const x = c.getContext('2d');
      x.fillStyle = 'hsl(' + (k * 60 + t * 9) + ',60%,50%)'; x.fillRect(0, 0, 288, 216); x.fillStyle = '#fff'; x.fillRect(20 + t * 10, 60, 40, 40); frames.push(x.getImageData(0, 0, 288, 216)); }
    M.clips[k] = { id: 100 + k, shot: S.shots[k], frames }; }
  M.gif = null;
  const gif = await MC.motion.makeGif(); out['motion-gif'] = gif ? await new Promise((r) => { const fr = new FileReader(); fr.onload = () => r(fr.result); fr.readAsDataURL(gif); }) : 'none';
  // 7. tilt layers (frame layer + photo layer)
  reset(base()); const Ls = MC.tilt.layers(0.5); const c7 = document.createElement('canvas'); c7.width = Ls.W; c7.height = Ls.H; MC.tilt.draw(c7.getContext('2d'), Ls, 0.3, -0.2); out['tilt'] = c7.toDataURL('image/png');
  // 8. flipbook frame at t=2.5 s
  reset(base()); M.clips = [];
  const sc = MC.flipbook._t.buildScene(360, { strips: 12 }); const c8 = document.createElement('canvas'); c8.width = sc.W; c8.height = sc.H; sc.draw(c8.getContext('2d'), 2.5); out['flipbook'] = c8.toDataURL('image/png');
  // 9. pet art sticker + frames
  reset(base()); S.stickers = [{ a: 'pet_dog', x: .5, y: .4, s: 120, r: 0 }, { a: 'pet_paw', x: .3, y: .7, s: 80, r: .3 }]; png('pet-stickers');
  return out;
}`;
const res = {};
for (const [app, url] of [['live', 'http://app.local/momentcut/index.html?demo'], ['next', 'http://app.local/momentcut/next/?demo']]) {
  const { b, p, errs } = await open({ width: 1440, height: 900 });
  await p.addInitScript(`{const D=Date;const t=new D('2026-12-28T12:00:00').getTime();const off=t-D.now();class FD extends D{constructor(...a){if(a.length)super(...a);else super(D.now()+off)}static now(){return D.now()+off}};window.Date=FD;Math.random=(()=>{let s=1;return()=>{s=(s*16807)%2147483647;return (s-1)/2147483646}})()}`);
  await p.goto(url, { waitUntil: 'load' });
  await p.waitForFunction(() => window.MC && MC._ready && MC.billing && MC.exportCanvas && MC.doodle && MC.photofx && MC.motion && window.MCGif, null, { timeout: 30000 });
  await sleep(1500);
  try { res[app] = await p.evaluate(`(${RUN})()`); } catch (e) { console.log(app, 'RUN ERR', e.message.slice(0, 400)); }
  console.log(app, 'errors', errs.length, errs.slice(0, 5));
  await b.close();
}
fs.mkdirSync('/tmp/react-rw/parity-extras', { recursive: true });
for (const k of Object.keys(res.live || {})) for (const app of ['live', 'next']) {
  const v = res[app] && res[app][k]; if (!v || !v.startsWith('data:')) { console.log(k, app, v); continue; }
  const ext = v.startsWith('data:image/gif') ? 'gif' : 'png';
  fs.writeFileSync(`/tmp/react-rw/parity-extras/${k}-${app}.${ext}`, Buffer.from(v.split(',')[1], 'base64'));
}
console.log('keys', Object.keys(res.live || {}).join(','));
