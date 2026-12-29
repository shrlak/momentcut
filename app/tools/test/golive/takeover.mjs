// Go-live takeover test: the LIVE vanilla site (repo root, its sw.js) is served at http://localhost:<port>/momentcut/ and its
// service worker installs; then the same origin + path starts serving the assembled React site (tools/assemble-site.mjs) and
// the page is reloaded / updated. Checks: the React app appears after at most one reload or the update prompt, the new worker
// takes over, the old 'momentcut-' caches are gone, and localStorage / IndexedDB data (saved frames, gallery, settings, a
// stand-in Firebase login record) is untouched. Ends with an offline reload served from the new worker's precache.
//   node takeover.mjs [SITE=/tmp/react-rw/site] [LIVE=/mnt/project-files/christmas-4cut]   (run where @sparticuz/chromium is installed)
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import c from '@sparticuz/chromium';
import { chromium } from '/opt/node-tools/node_modules/playwright/index.mjs';

const LIVE = process.env.LIVE || '/mnt/project-files/christmas-4cut';
const SITE = process.env.SITE || '/tmp/react-rw/site';
const PORT = +(process.env.PORT || 9555);
const SHOTS = process.env.SHOTS || '/tmp/react-rw/golive/takeover';
fs.mkdirSync(SHOTS, { recursive: true });
const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.svg': 'image/svg+xml', '.json': 'application/json', '.webmanifest': 'application/manifest+json', '.jpg': 'image/jpeg', '.wasm': 'application/wasm', '.task': 'application/octet-stream', '.tflite': 'application/octet-stream' };
let ROOT = LIVE; const hits = [];
const srv = http.createServer((req, res) => {
  const u = new URL(req.url, 'http://localhost'); const p = decodeURIComponent(u.pathname);
  hits.push(p);
  if (!p.startsWith('/momentcut/')) { res.writeHead(404); return res.end('nf'); }
  let f = path.join(ROOT, p.slice('/momentcut/'.length)); if (p.endsWith('/')) f = path.join(f, 'index.html');
  if (!f.startsWith(ROOT) || !fs.existsSync(f) || !fs.statSync(f).isFile()) { res.writeHead(404); return res.end('nf'); }
  // GitHub Pages sends max-age=600; here no-cache = "after that cache has expired"
  res.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream', 'cache-control': 'no-cache' });
  res.end(fs.readFileSync(f));
}).listen(PORT, '127.0.0.1');
const BASE = `http://localhost:${PORT}/momentcut/`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const out = []; const ok = (n, v, x) => { out.push((v ? 'PASS ' : 'FAIL ') + n + (x !== undefined ? ' — ' + (typeof x === 'string' ? x : JSON.stringify(x)) : '')); console.log(out[out.length - 1]); };

const b = await chromium.launch({ executablePath: await c.executablePath(), headless: true,
  args: [...c.args, '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost', '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });

const swInfo = (p) => p.evaluate(async () => {
  const r = await navigator.serviceWorker.getRegistration();
  const ver = (w) => new Promise((res) => { if (!w) return res(null); const ch = new MessageChannel(); ch.port1.onmessage = (e) => res(e.data.version); w.postMessage({ type: 'VERSION' }, [ch.port2]); setTimeout(() => res('?'), 1500); });
  return { scope: r && r.scope, active: r && r.active && r.active.scriptURL, activeVer: await ver(r && r.active), waitingVer: await ver(r && r.waiting),
    controller: !!navigator.serviceWorker.controller, controllerVer: await ver(navigator.serviceWorker.controller), caches: await caches.keys() };
});
const isReact = (p) => p.evaluate(() => !!document.getElementById('root') && document.getElementById('root').children.length > 0 && !document.getElementById('s-edition'));
const isLive = (p) => p.evaluate(() => !!document.getElementById('s-edition') || !!document.querySelector('section.screen'));

/** Seeds data through the LIVE app's own modules (frames, gallery) and the same storages a login uses. */
async function seed(p) {
  return p.evaluate(async () => {
    const S = MC._studio; S.addFrame({ id: 'tk1', name: '테이크오버 프레임', at: Date.now(), cfg: S.sanitizeCfg(JSON.parse(JSON.stringify(MC.state.cfg))) });
    const cv = document.createElement('canvas'); cv.width = 60; cv.height = 180; cv.getContext('2d').fillRect(0, 0, 60, 180);
    const blob = await new Promise((r) => cv.toBlob(r, 'image/png'));
    await MC.library.add(blob, { via: 'save', edition: 'basic', layout: 'strip' });
    localStorage.setItem('momentcut:lang', 'ko');
    try { localStorage.setItem('merrycut:cfg:basic', localStorage.getItem('merrycut:cfg:basic') || JSON.stringify(MC.state.cfg)); } catch (e) {}
    // stand-in for a signed-in Firebase session (Firebase keeps it in this IndexedDB database / store)
    await new Promise((res, rej) => { const rq = indexedDB.open('firebaseLocalStorageDb', 1); rq.onupgradeneeded = () => rq.result.createObjectStore('firebaseLocalStorage', { keyPath: 'fbase_key' });
      rq.onsuccess = () => { const tx = rq.result.transaction('firebaseLocalStorage', 'readwrite'); tx.objectStore('firebaseLocalStorage').put({ fbase_key: 'firebase:authUser:test:[DEFAULT]', value: { uid: 'u-test', email: 't@example.com' } }); tx.oncomplete = () => { rq.result.close(); res(); }; tx.onerror = () => rej(tx.error); }; rq.onerror = () => rej(rq.error); });
    return true;
  });
}
const snapshot = (p) => p.evaluate(async () => {
  const ls = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); ls[k] = localStorage.getItem(k); }
  const dbs = indexedDB.databases ? (await indexedDB.databases()).map((d) => d.name).sort() : [];
  const fb = await new Promise((res) => { const rq = indexedDB.open('firebaseLocalStorageDb'); rq.onsuccess = () => { try { const g = rq.result.transaction('firebaseLocalStorage').objectStore('firebaseLocalStorage').getAll(); g.onsuccess = () => { res(JSON.stringify(g.result)); rq.result.close(); }; } catch (e) { res('none'); } }; rq.onerror = () => res('err'); });
  const lib = await new Promise((res) => { const rq = indexedDB.open('momentcut-library'); rq.onsuccess = () => { try { const db = rq.result; const st = [...db.objectStoreNames]; const tx = db.transaction(st); const n = {}; let left = st.length; st.forEach((s) => { const c = tx.objectStore(s).count(); c.onsuccess = () => { n[s] = c.result; if (!--left) { db.close(); res(n); } }; }); if (!left) res(n); } catch (e) { res('err ' + e); } }; rq.onerror = () => res('err'); });
  return { ls, dbs, fb, lib };
});

async function liveFirst(ctx, label) {
  ROOT = LIVE;
  const p = await ctx.newPage(); const errs = []; p.on('pageerror', (e) => errs.push(e.message.slice(0, 200)));
  await p.goto(BASE); await p.waitForFunction(() => window.MC && MC._ready && MC._studio && MC.library, null, { timeout: 30000 });
  await p.evaluate(() => navigator.serviceWorker.ready); await p.waitForFunction(() => !!navigator.serviceWorker.controller, null, { timeout: 15000 });
  await p.reload(); await p.waitForFunction(() => window.MC && MC._ready && MC._studio && MC.library, null, { timeout: 30000 });
  const sw = await swInfo(p);
  ok(`[${label}] live app + live sw.js installed and controlling`, await isLive(p) && sw.controller && /momentcut-2026-/.test(sw.caches.join()), sw);
  await seed(p); await sleep(300);
  const before = await snapshot(p);
  ok(`[${label}] seeded: saved frame, gallery item, settings, login record`, /테이크오버 프레임/.test(before.ls['momentcut:myframes'] || '') && JSON.stringify(before.lib).includes('1') && before.fb.includes('u-test'), { keys: Object.keys(before.ls).length, lib: before.lib, dbs: before.dbs });
  await p.screenshot({ path: `${SHOTS}/${label}-1-live.png` });
  return { p, before, errs };
}
async function after(p, before, label) {
  const sw = await swInfo(p);
  ok(`[${label}] new worker active and controlling, old caches cleared`, sw.controller && /^[0-9a-f]{12}$/.test(sw.controllerVer || '') && sw.caches.length === 1 && /^momentcut-v2-[0-9a-f]{12}$/.test(sw.caches[0]), sw);
  const now = await snapshot(p);
  const lost = Object.keys(before.ls).filter((k) => now.ls[k] === undefined);
  const changed = Object.keys(before.ls).filter((k) => now.ls[k] !== undefined && now.ls[k] !== before.ls[k]);
  ok(`[${label}] every localStorage key kept`, lost.length === 0, { lost, changed, before: Object.keys(before.ls).length, now: Object.keys(now.ls).length });
  ok(`[${label}] IndexedDB kept (gallery counts, login record)`, JSON.stringify(now.lib) === JSON.stringify(before.lib) && now.fb === before.fb && before.dbs.every((d) => now.dbs.includes(d)), { lib: now.lib, dbs: now.dbs });
  const inApp = await p.evaluate(async () => ({ frames: (MC._studio && MC._studio.frames ? MC._studio.frames() : JSON.parse(localStorage.getItem('momentcut:myframes') || '[]')).map((f) => f.name),
    gallery: MC.library ? (await MC.library.list()).length : -1, pwa: !!(MC.pwa && MC.pwa._register) }));
  ok(`[${label}] the React app reads them (내 프레임, 갤러리) and runs its own MC.pwa`, inApp.frames.includes('테이크오버 프레임') && inApp.gallery >= 1 && inApp.pwa, inApp);
}

/* ---------- scenario A: the old page stays open; its own js/pwa.js prompt (새로고침) brings the React app ---------- */
{
  const ctx = await b.newContext({ viewport: { width: 393, height: 852 }, locale: 'ko-KR' });
  const { p, before, errs } = await liveFirst(ctx, 'A');
  ROOT = SITE;                                                     // deploy
  await p.evaluate(() => navigator.serviceWorker.getRegistration().then((r) => r.update()));   // what js/pwa.js does on visibilitychange
  await p.waitForSelector('.mcpwa-up', { timeout: 20000 }).catch(() => null);
  const toast = await p.evaluate(() => { const e = document.querySelector('.mcpwa-up'); return e ? e.textContent : null; });
  ok('[A] the old page shows its "새 버전이 있어요 · 새로고침" prompt', !!toast && /새 버전이 있어요/.test(toast), toast);
  await p.screenshot({ path: `${SHOTS}/A-2-old-toast.png` });
  const nav = p.waitForNavigation({ timeout: 20000 }).catch(() => null);
  await p.click('.mcpwa-up .go'); await nav;
  await p.waitForFunction(() => window.MC && MC._ready && document.getElementById('root'), null, { timeout: 30000 }); await sleep(1500);
  ok('[A] one tap → the React app', await isReact(p), await p.title());
  await p.screenshot({ path: `${SHOTS}/A-3-react.png` });
  await after(p, before, 'A');
  ok('[A] no page errors', errs.length === 0, errs);
  await ctx.close();
}

/* ---------- scenario B: the user just reloads; the React app appears at once, then its own prompt switches the worker ---------- */
{
  const ctx = await b.newContext({ viewport: { width: 1440, height: 900 }, locale: 'ko-KR' });
  const { p, before } = await liveFirst(ctx, 'B');
  ROOT = SITE;                                                     // deploy
  const errs = []; p.on('pageerror', (e) => errs.push(e.message.slice(0, 200)));
  await p.reload(); await p.waitForFunction(() => window.MC && MC._ready && document.getElementById('root'), null, { timeout: 30000 });
  ok('[B] a plain reload already shows the React app (old worker serves pages network-first)', await isReact(p), await p.title());
  const sw1 = await swInfo(p);
  await p.waitForFunction(() => /새 버전이 있어요/.test(document.body.innerText), null, { timeout: 20000 }).catch(() => null);
  const hasToast = await p.evaluate(() => /새 버전이 있어요/.test(document.body.innerText));
  ok('[B] the React app shows its own update prompt while the new worker waits', hasToast && !!sw1, sw1);
  await p.screenshot({ path: `${SHOTS}/B-2-react-toast.png` });
  const nav = p.waitForNavigation({ timeout: 20000 }).catch(() => null);
  await p.getByRole('button', { name: '새로고침', exact: true }).click(); await nav;
  await p.waitForFunction(() => window.MC && MC._ready && document.getElementById('root'), null, { timeout: 30000 }); await sleep(1500);
  ok('[B] after 새로고침: still the React app', await isReact(p));
  await after(p, before, 'B');
  // 설정 > 앱 is now listed (the worker is registered)
  await p.evaluate(() => { location.hash = '#/settings/app'; }); await sleep(800);
  const appPane = await p.evaluate(() => ({ row: [...document.querySelectorAll('nav button')].some((x) => /^앱/.test(x.textContent.trim())), body: (document.querySelector('[id^="mcsPane-app"]') || {}).innerText || '' }));
  ok('[B] 설정 > 앱 row and page (live drawApp texts)', appPane.row && /설치|브라우저/.test(appPane.body), appPane);
  await p.screenshot({ path: `${SHOTS}/B-3-settings-app.png` });
  // offline: the precache serves the app shell and the bundle
  await ctx.setOffline(true);
  await p.reload(); await p.waitForFunction(() => window.MC && MC._ready && document.getElementById('root'), null, { timeout: 30000 }).catch(() => null); await sleep(1000);
  ok('[B] offline reload: the React app from the precache', await isReact(p));
  await p.screenshot({ path: `${SHOTS}/B-4-offline.png` });
  await ctx.setOffline(false);
  ok('[B] no page errors', errs.length === 0, errs);
  await ctx.close();
}

/* ---------- worker routing rules (self.__mc.route), checked inside the new worker's scope ---------- */
{
  ROOT = SITE;
  const ctx = await b.newContext(); const p = await ctx.newPage();
  await p.goto(BASE); await p.waitForFunction(() => window.MC && MC._ready, null, { timeout: 30000 }); await p.evaluate(() => navigator.serviceWorker.ready); await sleep(500);
  const swsrc = fs.readFileSync(path.join(SITE, 'sw.js'), 'utf8');
  const pre = swsrc.match(/PRECACHE_OPTIONAL = (\[[\s\S]*?\]);/)[1]; const req = swsrc.match(/PRECACHE_REQUIRED = (\[[\s\S]*?\]);/)[1];
  const lists = { required: JSON.parse(req), optional: JSON.parse(pre) };
  ok('precache: index.html + assets required; legacy scripts, pages, manifest optional; nothing from lib/mediapipe',
    lists.required[0] === 'index.html' && lists.required.slice(1).every((f) => f.startsWith('assets/')) && lists.optional.some((f) => f === 'legacy/backend.js') && lists.optional.includes('privacy.html') && ![...lists.required, ...lists.optional].some((f) => /mediapipe/.test(f)),
    { required: lists.required.length, optional: lists.optional.length });
  const caches1 = await p.evaluate(async () => { const c = await caches.open((await caches.keys())[0]); return (await c.keys()).map((r) => new URL(r.url).pathname); });
  ok('the install stored every precached file (and no mediapipe)', [...lists.required, ...lists.optional].every((f) => caches1.includes('/momentcut/' + f)) && !caches1.some((u) => /mediapipe/.test(u)), { stored: caches1.length });
  await ctx.close();
}
await b.close(); srv.close();
const fails = out.filter((l) => l.startsWith('FAIL')).length;
console.log(`SUMMARY takeover: ${out.length - fails} / ${out.length} pass`);
