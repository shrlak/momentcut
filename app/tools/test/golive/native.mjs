// iOS-app glue test: the native build (npm run build:app + assemble-site --native) served at http://localhost:<port>/ with a stub
// window.Capacitor (Media / Share / Haptics plugins that record their calls). Checks html.mc-native, no fullscreen button, no
// service worker, MC.saveBlob / the editor's 저장 / <a download> clicks → Media.savePhoto into the "Moment Cut" album, the
// "앨범에 저장했어요 · 공유하기" bar + Share.share, the haptic hook. Then the web build at /momentcut/ with an iPhone UA:
// MC.pwa.install() opens the 홈 화면에 추가 help sheet.
//   WWW=/tmp/react-rw/www-test SITE=/tmp/react-rw/site node native.mjs
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import c from '@sparticuz/chromium';
import { chromium } from '/opt/node-tools/node_modules/playwright/index.mjs';

const WWW = process.env.WWW || '/tmp/react-rw/www-test', SITE = process.env.SITE || '/tmp/react-rw/site';
const PORT = +(process.env.PORT || 9556); const SHOTS = '/tmp/react-rw/golive/native'; fs.mkdirSync(SHOTS, { recursive: true });
const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.svg': 'image/svg+xml', '.json': 'application/json', '.webmanifest': 'application/manifest+json', '.jpg': 'image/jpeg' };
http.createServer((req, res) => {
  const p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  const [root, rel] = p.startsWith('/momentcut/') ? [SITE, p.slice(11)] : [WWW, p.slice(1)];
  let f = path.join(root, rel); if (p.endsWith('/')) f = path.join(f, 'index.html');
  if (!fs.existsSync(f) || !fs.statSync(f).isFile()) { res.writeHead(404); return res.end('nf'); }
  res.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream', 'cache-control': 'no-cache' }); res.end(fs.readFileSync(f));
}).listen(PORT, '127.0.0.1');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const out = []; const ok = (n, v, x) => { out.push((v ? 'PASS ' : 'FAIL ') + n + (x !== undefined ? ' — ' + JSON.stringify(x) : '')); console.log(out[out.length - 1]); };
const b = await chromium.launch({ executablePath: await c.executablePath(), headless: true, args: [...c.args, '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost', '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });

{
  const ctx = await b.newContext({ viewport: { width: 393, height: 852 }, locale: 'ko-KR', hasTouch: true, isMobile: true });
  await ctx.addInitScript(() => {
    const calls = window.__cap = [];
    const rec = (n) => (o) => { calls.push([n, o && o.path ? { ...o, path: String(o.path).slice(0, 30) } : o]); return Promise.resolve(n === 'savePhoto' ? { filePath: '/var/mobile/x.png', identifier: 'ID1' } : n === 'getAlbums' ? { albums: calls.some((c) => c[0] === 'createAlbum') ? [{ name: 'Moment Cut', identifier: 'ALB1', type: 'user' }] : [] } : {}); };
    window.Capacitor = { isNativePlatform: () => true, getPlatform: () => 'ios', Plugins: {
      Media: { getAlbums: rec('getAlbums'), createAlbum: rec('createAlbum'), savePhoto: rec('savePhoto'), saveVideo: rec('saveVideo'), getMediaByIdentifier: rec('getMediaByIdentifier') },
      Share: { share: rec('share') }, Haptics: { impact: rec('impact') } } };
  });
  const p = await ctx.newPage(); const errs = []; p.on('pageerror', (e) => errs.push(e.message.slice(0, 200)));
  await p.goto(`http://localhost:${PORT}/?demo#/start`); await p.waitForFunction(() => window.MC && MC._ready, null, { timeout: 30000 }); await sleep(800);
  const st = await p.evaluate(async () => ({ cls: document.documentElement.className, fs: [...document.querySelectorAll('button')].some((x) => x.getAttribute('aria-label') === '전체 화면'),
    sw: navigator.serviceWorker ? (await navigator.serviceWorker.getRegistrations()).length : 0, pwa: MC.pwa && MC.pwa.state(), native: MC.native && MC.native.platform,
    save: String(MC.saveBlob).includes('nativeSave') || String(MC.saveBlob).length < 80 }));
  ok('html.mc-native mc-ios, no 전체 화면 button, no service worker, MC.native', /mc-native/.test(st.cls) && /mc-ios/.test(st.cls) && !st.fs && st.sw === 0 && st.native === 'ios' && st.pwa && st.pwa.supported === false, st);
  // haptic hook
  const hap = await p.evaluate(async () => { const h = MC.hooks.afterShot.filter((f) => /impact/.test(String(f))); h.forEach((f) => f(0)); await new Promise((r) => setTimeout(r, 50)); return { hooks: h.length, calls: __cap.filter((c) => c[0] === 'impact') }; });
  ok('a light haptic hook on every shot', hap.hooks === 1 && hap.calls.length === 1 && hap.calls[0][1].style === 'LIGHT', hap);
  // the editor's big save button
  await p.evaluate(() => { const S = MC.state; const shots = []; for (let i = 0; i < 8; i++) { const c = document.createElement('canvas'); c.width = 640; c.height = 480; const x = c.getContext('2d'); x.fillStyle = `hsl(${i * 40},60%,50%)`; x.fillRect(0, 0, 640, 480); shots.push(c); } S.shots = shots; S.selected = [0, 1, 2, 3]; });
  await p.evaluate(() => { location.hash = '#/edit'; }); await sleep(1500);
  await p.getByRole('button', { name: /사진 저장하기/ }).first().click();
  // (the bar stays 6 s; this sandbox's CPU makes the 2× export slow, so wait for it and tap 공유하기 in the same turn)
  await p.waitForFunction(() => document.body.innerText.includes('사진을 ‘Moment Cut’ 앨범에 저장했어요'), null, { timeout: 20000 }).catch(() => null);
  await p.screenshot({ path: SHOTS + '/saved-bar.png' });
  const sv = await p.evaluate(() => { const bar = [...document.querySelectorAll('[role=status]')].find((x) => /앨범에 저장했어요/.test(x.textContent));
    const r = { calls: __cap.map((c) => c[0]), save: __cap.find((c) => c[0] === 'savePhoto'), bar: !!bar };
    const btn = bar && [...bar.querySelectorAll('button')].find((x) => x.textContent === '공유하기'); if (btn) btn.click(); r.shareBtn = !!btn; return r; });
  ok('저장 → Media.savePhoto into the "Moment Cut" album (album created once) + saved bar', sv.save && sv.save[1].albumIdentifier === 'ALB1' && /^data:image\/png;base64,/.test(sv.save[1].path) && /^momentcut-\d{8}-\d{6}$/.test(sv.save[1].fileName) && sv.calls.includes('createAlbum') && sv.bar, sv);
  await sleep(400);
  const sh = await p.evaluate(() => __cap.filter((c) => c[0] === 'share').map((c) => c[1]));
  ok('공유하기 → Share.share with the saved file', sv.shareBtn && sh.length === 1 && sh[0].files && sh[0].files[0] === 'file:///var/mobile/x.png', sh);
  // <a download href=blob:> (raw photos, receive page) and MC.saveBlob from a module
  const n0 = await p.evaluate(() => __cap.filter((c) => c[0] === 'savePhoto').length);
  await p.evaluate(async () => { const b = await new Promise((r) => MC.state.shots[0].toBlob(r, 'image/jpeg')); const a = document.createElement('a'); a.href = URL.createObjectURL(b); a.download = 'raw-1.jpg'; document.body.appendChild(a); a.click(); a.remove(); await MC.saveBlob(b, 'mod.jpg'); });
  await sleep(800);
  const n1 = await p.evaluate(() => __cap.filter((c) => c[0] === 'savePhoto').map((c) => c[1].fileName));
  ok('<a download> clicks and MC.saveBlob also go to the album', n1.length === n0 + 2 && n1.includes('raw-1') && n1.includes('mod'), n1);
  ok('no page errors (native)', errs.length === 0, errs);
  await ctx.close();
}
{
  const ctx = await b.newContext({ viewport: { width: 393, height: 852 }, locale: 'ko-KR', hasTouch: true, isMobile: true,
    userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1' });
  const p = await ctx.newPage(); const errs = []; p.on('pageerror', (e) => errs.push(e.message.slice(0, 200)));
  await p.goto(`http://localhost:${PORT}/momentcut/#/settings/app`); await p.waitForFunction(() => window.MC && MC._ready && MC.pwa, null, { timeout: 30000 }); await sleep(1200);
  const s = await p.evaluate(() => ({ st: MC.pwa.state(), body: (document.querySelector('[id^="mcsPane-app"]') || {}).innerText || '' }));
  ok('iPhone Safari: 설정 > 앱 offers 📲 앱으로 설치 (installKind ios)', s.st.installKind === 'ios' && /앱으로 설치/.test(s.body), s);
  await p.getByRole('button', { name: /앱으로 설치/ }).click(); await sleep(400);
  const sheet = await p.evaluate(() => { const d = [...document.querySelectorAll('[role=dialog]')].pop(); return d ? d.innerText : ''; });
  ok('… which opens the 홈 화면에 추가하기 steps (live texts)', /홈 화면에 추가하기/.test(sheet) && /공유/.test(sheet) && /알겠어요/.test(sheet), sheet);
  await p.screenshot({ path: SHOTS + '/ios-install-help.png' });
  await p.goto(`http://localhost:${PORT}/momentcut/?lang=en#/settings/app`); await sleep(1500);
  await p.evaluate(() => MC.pwa.showInstallHelp()); await sleep(300);
  const en = await p.evaluate(() => { const d = [...document.querySelectorAll('[role=dialog]')].pop(); return d ? d.innerText : ''; });
  ok('… in English too', /Add to Home Screen/.test(en) && !/[가-힣]/.test(en), en);
  await p.screenshot({ path: SHOTS + '/ios-install-help-en.png' });
  ok('no page errors (iPhone web)', errs.length === 0, errs);
  await ctx.close();
}
await b.close();
const fails = out.filter((l) => l.startsWith('FAIL')).length; console.log(`SUMMARY native+pwa: ${out.length - fails} / ${out.length} pass`); process.exit(0);
