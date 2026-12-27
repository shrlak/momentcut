// Pictures for about.html (site/frame-basic-*.jpg): the 기본 프레임 with the app's sample photos. Same setup as make-official.mjs.
import fs from 'fs'; import path from 'path'; import { fileURLToPath } from 'url';
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const { open } = await import(process.env.SHOOT || '/tmp/design/br/shoot.mjs');
const { b, p } = await open({ width: 1280, height: 900 }, {});
await p.goto('http://app.local/index.html?demo', { waitUntil: 'load' });
await p.waitForFunction(() => window.MC && MC._ready && MC._studio, null, { timeout: 30000 });
await p.evaluate(() => document.fonts && document.fonts.ready);
const out = await p.evaluate(() => {
  const samples = (MC.frameTab && MC.frameTab._t && MC.frameTab._t.sampleImages && MC.frameTab._t.sampleImages()) || [], r = {};
  for (const id of ['mc_ivory', 'mc_ink', 'mc_claret', 'mc_sage', 'mc_sky']) { const c = document.createElement('canvas'); MC.compose(c, { ...MC.cfgFromPreset(id), layout: 'strip' }, samples, { scale: 0.5 }); r[id] = c.toDataURL('image/jpeg', 0.84); }
  return r;
});
await b.close();
for (const k in out) fs.writeFileSync(path.join(ROOT, 'site', 'frame-basic-' + k.slice(3) + '.jpg'), Buffer.from(out[k].split(',')[1], 'base64'));
console.log(Object.keys(out).length, 'pictures');
