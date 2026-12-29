import { open } from './rw-test-site.mjs';
import fs from 'fs';
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const CASES = `[
 ['basic-ivory-strip', "({...MC.cfgFromPreset('mc_ivory','basic'),layout:'strip'})", 'none'],
 ['basic-ivory-strip-photos', "({...MC.cfgFromPreset('mc_ivory','basic'),layout:'strip'})", 'photos'],
 ['basic-ink-square-photos', "({...MC.cfgFromPreset('mc_ink','basic'),layout:'square'})", 'photos'],
 ['bday-pink-strip', "({...MC.cfgFromPreset('b_pink','bday'),layout:'strip'})", 'none'],
 ['bday-pink-strip-photos-film', "({...MC.cfgFromPreset('b_pink','bday'),layout:'strip',filter:'film',bdayName:'민지',titleText:'Happy Birthday 민지'})", 'photos'],
 ['bday-night-grid6-photos', "({...MC.cfgFromPreset('b_night','bday'),layout:'grid6'})", 'photos'],
]`;
// same synthetic "photos" in both pages; export through each app's own export path (state → images() → compose ×2)
const RUN = `async (cases) => {
  const FONTS = ["400 20px 'IBM Plex Sans KR'", "500 20px 'IBM Plex Sans KR'", "600 20px 'IBM Plex Sans KR'", "20px 'Jua'", "italic 700 20px 'Playfair Display'", "italic 500 20px 'Playfair Display'", "600 20px 'Playfair Display'", "700 20px 'Dancing Script'", "700 20px 'Gaegu'", "700 20px 'Mountains of Christmas'", "20px 'Nanum Brush Script'", "20px 'Song Myung'"];
  await Promise.all(FONTS.map(f => document.fonts.load(f, '가나다라 생일 축하 안녕 민지 오늘의 주인공 2026.12.28 Moment Cut').catch(() => null))); await document.fonts.ready;
  const shots = []; for (let i = 0; i < 12; i++) { const c = document.createElement('canvas'); c.width = 1280; c.height = 960; const x = c.getContext('2d');
    const g = x.createLinearGradient(0, 0, 1280, 960); g.addColorStop(0, 'hsl(' + (i * 37) + ',60%,55%)'); g.addColorStop(1, 'hsl(' + (i * 37 + 140) + ',50%,35%)'); x.fillStyle = g; x.fillRect(0, 0, 1280, 960);
    x.fillStyle = 'rgba(255,255,255,.8)'; x.beginPath(); x.arc(640, 420, 180, 0, 7); x.fill(); x.fillRect(420, 640, 440, 320); shots.push(c); }
  const out = {};
  for (const [name, cfgSrc, mode] of cases) {
    const cfg = eval(cfgSrc); const S = MC.state;
    S.edition = cfg.edition; S.cfg = cfg; S.bgImg = null; S.stickers = mode === 'photos' ? [{ e: '🎂', x: .5, y: .3, s: 80, r: .2 }, { t: 'text', e: '안녕', c: '#ff3366', x: .4, y: .6, s: 50, r: 0 }] : [];
    S.shots = mode === 'photos' ? shots.slice() : []; S.selected = mode === 'photos' ? Array.from({ length: MC.photoCount() }, (_, i) => i) : [];
    try { MC.clearCacheFor && [...Array(12).keys()].forEach(i => MC.clearCacheFor(i)); } catch (e) {}
    const c = MC.exportCanvas(); out[name] = { w: c.width, h: c.height, url: c.toDataURL('image/png') };
  }
  return out;
}`;
const res = {};
for (const [app, url] of [['live', 'http://app.local/live/momentcut/index.html?demo'], ['next', 'http://app.local/momentcut/?demo']]) {
  const { b, p, errs } = await open({ width: 1440, height: 900 });
  await p.addInitScript(`{const D=Date;const t=new D('2026-12-28T12:00:00').getTime();const off=t-D.now();class FD extends D{constructor(...a){if(a.length)super(...a);else super(D.now()+off)}static now(){return D.now()+off}};window.Date=FD}`);
  await p.goto(url, { waitUntil: 'load' });
  await p.waitForFunction(() => window.MC && MC._ready && MC.billing && MC.exportCanvas, null, { timeout: 30000 });
  await sleep(1500);
  res[app] = await p.evaluate(`(${RUN})(${CASES})`);
  console.log(app, 'errors', errs.length, errs.slice(0, 5));
  await b.close();
}
fs.mkdirSync('/tmp/react-rw/golive/parity', { recursive: true });
for (const k of Object.keys(res.live)) for (const app of ['live', 'next']) fs.writeFileSync(`/tmp/react-rw/golive/parity/${k}-${app}.png`, Buffer.from(res[app][k].url.split(',')[1], 'base64'));
console.log(JSON.stringify(Object.keys(res.live).map(k => [k, res.live[k].w + 'x' + res.live[k].h, res.next[k].w + 'x' + res.next[k].h])));
