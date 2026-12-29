// Opens the real website (index.html + js) in a browser that cannot reach the live server:
//   files      from this repository, under the address the site has online
//   server     ../tools/api-server.mjs, the real Worker code with a demo account (민지) on a fixed clock
//   sign-in    a stand-in for lib/firebase.js; users: pro, free, new (no profile yet), out (nobody)
//   camera     the drawn sample photos; PeerJS' signalling only says "you are connected"
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { extname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
const { chromium } = createRequire('/')('playwright');

const here = fileURLToPath(new URL('.', import.meta.url)), repo = join(here, '../../..'), PORT = 8797;
const HOME = 'https://shrlak.github.io/momentcut/', API = 'https://moment-cut-api.spencerkim1235.workers.dev', T0 = Date.parse('2026-12-29T14:20:00+09:00');
const TYPE = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.json': 'application/json', '.webmanifest': 'application/manifest+json', '.wasm': 'application/wasm' };

const FIREBASE = (who, token) => `(() => {
  const real = ${JSON.stringify(who === 'out' ? null : { uid: 'x', displayName: '민지', email: 'test@example.com', providerId: 'google.com' })};
  const user = real && Object.assign(real, { uid: JSON.parse(atob('${token}'.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'))).sub, isAnonymous: false, photoURL: '', providerData: [{ providerId: 'google.com' }] });
  const auth = { currentUser: user, authStateReady: async () => {} }, no = async () => { throw Object.assign(new Error('off'), { code: 'auth/operation-not-allowed' }); };
  class P { setCustomParameters() {} addScope() {} static credentialFromError() { return null; } }
  window.MCFirebase = { initializeApp: () => ({}), initializeAuth: () => auth, onIdTokenChanged: (a, fn) => { setTimeout(() => fn(auth.currentUser), 0); return () => {}; },
    getIdToken: async () => '${token}', getIdTokenResult: async () => ({ signInProvider: 'google.com', claims: {} }),
    signInAnonymously: async () => { auth.currentUser = { uid: 'demoAnon0', isAnonymous: true, providerData: [] }; return { user: auth.currentUser }; }, signOut: async () => { auth.currentUser = null; },
    GoogleAuthProvider: P, OAuthProvider: P, linkWithPopup: no, linkWithCredential: no, signInWithPopup: no, signInWithCredential: no, signInWithCustomToken: no, updateProfile: no, deleteUser: no };
})();`;

// runs before the site's own scripts
const PAGE = ({ t0, photo }) => {
  const Real = Date, off = t0 - Real.now();
  window.Date = class extends Real { constructor(...a) { super(...(a.length ? a : [Real.now() + off])); } static now() { return Real.now() + off; } };
  // window.__still = true (flatten.mjs) stops the page: nothing is drawn or laid out again while it is being read
  for (const k of ['MutationObserver', 'ResizeObserver', 'IntersectionObserver']) { const R = window[k]; window[k] = class extends R { constructor(cb, o) { super((...a) => { if (!window.__still) cb(...a); }, o); } }; }
  for (const k of ['setTimeout', 'setInterval', 'requestAnimationFrame']) { const f = window[k].bind(window); window[k] = (cb, ...a) => f(typeof cb === 'function' ? (...x) => { if (!window.__still) cb(...x); } : cb, ...a); }
  addEventListener('resize', (e) => { if (window.__still) e.stopImmediatePropagation(); }, true);
  const pics = photo.map((u) => { const im = new Image(); im.src = u; return im; });
  navigator.mediaDevices.enumerateDevices = async () => [];
  navigator.mediaDevices.getUserMedia = async (want) => {
    const out = new MediaStream();
    if (want && want.audio) { const ac = new AudioContext(); ac.createMediaStreamDestination().stream.getAudioTracks().forEach((t) => out.addTrack(t)); }
    if (want && want.video) {
      await Promise.all(pics.map((x) => x.decode())); const c = document.createElement('canvas'); c.width = 960; c.height = 720; const g = c.getContext('2d');
      const draw = () => { g.save(); g.translate(960, 0); g.scale(-1, 1); g.drawImage(pics[(window.MC?.state.shots.length || 0) % 8], 0, 0); g.restore(); }; draw(); setInterval(draw, 100);
      c.captureStream(10).getVideoTracks().forEach((t) => out.addTrack(t));
    }
    return out;
  };
};

let server, browser; const tokens = {};
const market = here + '../.build/web/market/', serve = async () => {
  server = spawn(process.execPath, ['--no-warnings', here + '../tools/api-server.mjs', String(PORT), market], { stdio: ['ignore', 'pipe', 'inherit'] });
  await new Promise((ok, bad) => { server.stdout.on('data', (d) => /api ready/.test(d) && ok()); server.on('exit', () => bad(new Error('the local API did not start'))); });
  for (const w of ['pro', 'free', 'new', 'out']) tokens[w] = await (await fetch(`http://127.0.0.1:${PORT}/__token?user=${w}`)).text();
};
export async function start() {
  await serve(); browser = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required'] });
  // the first time, the site draws the pictures of the market's frames itself; the local server hands them out from then on
  const items = (await sql('SELECT id, preview_cfg FROM market_items')).filter((x) => !existsSync(`${market}${x.id}.jpg`)); if (!items.length) return;
  const p = await open('pro', [1440, 900]); await p.go();
  for (const x of items) {
    const [cfg, jpg] = await p.evaluate(async (c) => { const r = JSON.parse(c), full = Object.keys(r).length > 6 ? r : { ...MC.cfgFromPreset(r.preset, r.edition), layout: r.layout }; return [full, await MC.market._t.makeThumb({ cfg: MC._studio.sanitizeCfg(full) })]; }, x.preview_cfg);
    writeFileSync(`${market}${x.id}.json`, JSON.stringify(cfg)); writeFileSync(`${market}${x.id}.jpg`, Buffer.from(jpg, 'base64'));
  }
  await p.context().close(); const old = server; await new Promise((k) => { old.once('exit', k); old.kill(); }); await serve();
}
export async function stop() { await browser?.close(); server?.kill(); }
export const sql = (q, args = [], db) => fetch(`http://127.0.0.1:${PORT}/__sql`, { method: 'POST', body: JSON.stringify({ sql: q, args, db }) }).then((r) => r.json());

// a fresh browser profile for one person: open('pro', [393, 852], true)
export async function open(who, [width, height], phone, { lang = 'ko', storage = {} } = {}) {
  const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 2, isMobile: phone, hasTouch: phone, locale: lang === 'ko' ? 'ko-KR' : 'en-US', timezoneId: 'Asia/Seoul', reducedMotion: 'reduce', serviceWorkers: 'block', permissions: ['camera', 'microphone'] });
  await ctx.addInitScript(PAGE, { t0: T0, photo: [1, 2, 3, 4, 5, 6, 7, 8].map((n) => `${HOME}design/source/assets/photos/photo-${n}.jpg`) });
  await ctx.addInitScript((s) => { for (const k in s) if (localStorage.getItem(k) == null) localStorage.setItem(k, s[k]); }, storage);
  // one line that is too long makes a phone page wider than the phone; the frames in Figma keep the phone's width
  if (phone) await ctx.addInitScript(() => addEventListener('DOMContentLoaded', () => { const st = document.createElement('style'); st.textContent = 'html{overflow-x:hidden}'; document.head.append(st); }));
  await ctx.route('**/*', async (route) => {
    const u = new URL(route.request().url());
    if (u.href.startsWith(API)) { const r = route.request(); try { const a = await fetch(`http://127.0.0.1:${PORT}${u.pathname}${u.search}`, { method: r.method(), headers: { 'content-type': r.headers()['content-type'] || 'application/json', authorization: r.headers().authorization || '' }, body: r.postDataBuffer() || undefined }); return route.fulfill({ status: a.status, headers: Object.fromEntries(a.headers), body: Buffer.from(await a.arrayBuffer()) }); } catch { return route.abort(); } }
    if (u.href.startsWith(HOME)) {
      const p = decodeURIComponent(u.pathname.slice('/momentcut/'.length)) || 'index.html', f = join(repo, p);
      if (p === 'lib/firebase.js') return route.fulfill({ contentType: 'text/javascript', body: FIREBASE(who, tokens[who]) });
      return existsSync(f) ? route.fulfill({ contentType: TYPE[extname(f)] || 'application/octet-stream', body: readFileSync(f) }) : route.fulfill({ status: 404 });
    }
    if (/^fonts\.(googleapis|gstatic)\.com$/.test(u.hostname) || /^(data|blob):/.test(u.protocol)) return route.continue();
    if (u.hostname === '0.peerjs.com') return route.fulfill({ body: 'peer0', headers: { 'access-control-allow-origin': '*' } });
    return route.abort();
  });
  await ctx.routeWebSocket(/peerjs/, (ws) => { ws.send(JSON.stringify({ type: 'OPEN' })); });
  const p = await ctx.newPage(); p.errors = [];
  p.on('pageerror', (e) => p.errors.push(e.message));
  p.go = async (q = '') => { await p.goto(HOME + q, { waitUntil: 'load' }); if (!/\.html/.test(q)) await p.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 }); await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(500); };
  return p;
}
mkdirSync(market, { recursive: true });
