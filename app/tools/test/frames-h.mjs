// frames-area harness: serves live (/momentcut/) and next (/momentcut/next/ = work-frames/dist) on app.local,
// stub backend (signed in, invoke → the real Worker in node), api.test routed to the Worker (raw uploads, thumbs).
import c from '/tmp/design/br/node_modules/@sparticuz/chromium/build/index.js';
import { chromium } from '/opt/node-tools/node_modules/playwright/index.mjs';
import fs from 'node:fs'; import path from 'node:path'; import crypto from 'node:crypto';
const E = await import('/tmp/acct-ed/h/env.mjs');
export const { api, env, DB } = E;
const worker = (await import('/mnt/project-files/christmas-4cut/server/src/index.js')).default;
const LIVE = '/mnt/project-files/christmas-4cut', NEXT = process.env.NEXT || '/tmp/react-rw/work-frames/dist';
const FONTS = '/tmp/design/fonts'; const fontCss = fs.readFileSync(FONTS + '/fonts.css', 'utf8');
const STUB = fs.readFileSync('/tmp/acct-ed/h/backend-stub.js', 'utf8');
const types = { '.html':'text/html', '.js':'text/javascript', '.css':'text/css', '.png':'image/png', '.svg':'image/svg+xml', '.json':'application/json', '.webmanifest':'application/manifest+json', '.jpg':'image/jpeg', '.woff2':'font/woff2', '.wasm':'application/wasm', '.mp3':'audio/mpeg' };
export const sleep = (ms) => new Promise(r => setTimeout(r, ms));
export async function launch() { return chromium.launch({ executablePath: await c.executablePath(), args: [...c.args, '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'], headless: true }); }
export async function page(b, { w = 393, h = 852, lang = 'ko', uid = 'pwuser', signedOut = false, stub = true, dpr = 1 } = {}) {
  const mobile = w < 900;
  const ctx = await b.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: dpr, locale: lang === 'en' ? 'en-US' : 'ko-KR', hasTouch: w < 1100, isMobile: mobile, reducedMotion: 'reduce', permissions: ['camera', 'microphone'], acceptDownloads: true });
  await ctx.route('**/*', async (route) => {
    const req = route.request(), u = new URL(req.url());
    if (u.hostname === 'app.local') {
      const p = decodeURIComponent(u.pathname);
      if (stub && (p === '/momentcut/js/backend.js' || p === '/momentcut/next/legacy/backend.js')) return route.fulfill({ status: 200, body: STUB, headers: { 'content-type': 'text/javascript' } });
      let file = p.startsWith('/momentcut/next/') ? path.join(NEXT, p.slice('/momentcut/next/'.length)) : p.startsWith('/momentcut/') ? path.join(LIVE, p.slice('/momentcut/'.length)) : null;
      if (file && (file.endsWith('/') || file === NEXT || file === LIVE)) file = path.join(file, 'index.html');
      if (file && fs.existsSync(file) && fs.statSync(file).isFile()) return route.fulfill({ status: 200, body: fs.readFileSync(file), headers: { 'content-type': types[path.extname(file)] || 'application/octet-stream' } });
      return route.fulfill({ status: 404, body: 'nf' });
    }
    if (u.hostname === 'api.test') {
      const headers = { Origin: 'https://app.local', 'cf-connecting-ip': '198.51.100.9' };
      let body;
      if (req.method() === 'POST') {
        // raw upload: re-sign as the stub user
        const r = await api(uid, u.pathname.replace(/^\/v1\//, ''), JSON.parse(req.postData() || '{}'));
        return route.fulfill({ status: r.status, body: JSON.stringify(r.j), headers: { 'content-type': 'application/json', 'access-control-allow-origin': '*' } });
      }
      const res = await worker.fetch(new Request('https://api.test' + u.pathname + u.search, { method: 'GET', headers }), env);
      body = Buffer.from(await res.arrayBuffer());
      return route.fulfill({ status: res.status, body, headers: { 'content-type': res.headers.get('content-type') || 'application/octet-stream', 'access-control-allow-origin': '*' } });
    }
    if (u.hostname === 'fonts.googleapis.com') return route.fulfill({ status: 200, body: fontCss, headers: { 'content-type': 'text/css', 'access-control-allow-origin': '*' } });
    if (u.hostname === 'fonts.gstatic.com') { const n = crypto.createHash('md5').update(u.href + '\n').digest('hex').slice(0, 16); const f = FONTS + '/f/' + n; if (fs.existsSync(f)) return route.fulfill({ status: 200, body: fs.readFileSync(f), headers: { 'content-type': 'font/woff2', 'access-control-allow-origin': '*' } }); }
    return route.abort();
  });
  const p = await ctx.newPage();
  p.errs = [];
  p.on('pageerror', (e) => p.errs.push('PAGEERR ' + e.message.slice(0, 300)));
  p.on('console', (m) => { if (m.type() === 'error' && !/Failed to load resource|net::ERR|Failed to fetch/i.test(m.text())) p.errs.push('CONSOLE ' + m.text().slice(0, 300)); });
  await p.exposeFunction('__api', (name, body) => api(uid, name, body));
  await p.addInitScript((o) => { window.__stubUser = o.signedOut ? { signedOut: true } : { id: o.uid, is_anonymous: false, provider: 'google', name: 'Spencer Kim', email: o.uid + '@example.com' }; try { localStorage.setItem('momentcut:lang', o.lang); localStorage.setItem('momentcut:consent-asked:' + o.uid, '1'); } catch (e) {} }, { uid, lang, signedOut });
  return p;
}
export async function live(b, o = {}) {
  const p = await page(b, o);
  await p.goto('https://app.local/momentcut/index.html' + (o.lang === 'en' ? '?lang=en' : ''), { waitUntil: 'load' });
  await p.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await sleep(600);
  return p;
}
export async function next(b, o = {}, hash = '#/frames') {
  const p = await page(b, o);
  await p.goto('https://app.local/momentcut/next/' + (o.lang === 'en' ? '?lang=en' : '') + hash, { waitUntil: 'load' });
  await p.waitForFunction(() => window.MC && MC._ready && MC._studio, null, { timeout: 20000 });
  await sleep(600);
  return p;
}
