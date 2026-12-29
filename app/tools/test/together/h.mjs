// Harness: live app + React build in one Chromium, real lib/peerjs.min.js on both, signalling through a LOCAL PeerServer
// (0.peerjs.com is routed to it: HTTP /peerjs/id and the WebSocket), the real Worker in-process for login/billing/rooms/relay.
import { createRequire } from 'node:module';
import fs from 'node:fs'; import path from 'node:path'; import crypto from 'node:crypto';
import { api, launch, seed, env, DB, idToken } from './env.mjs';
const require = createRequire('/tmp/react-rw/peersrv/');
const { PeerServer } = require('peer');
export const PORT = +(process.env.PEER_PORT || 9017);
let srv = null;
export function startPeer() { if (!srv) srv = PeerServer({ port: PORT, host: '127.0.0.1', path: '/' }); return new Promise((r) => setTimeout(r, 400)); }
const LIVE = '/mnt/project-files/christmas-4cut', NEXT = process.env.NEXT || '/tmp/react-rw/work-together/dist';
// SITE=<assembled site>: serve it at /momentcut/ (the go-live layout) and the live app at /live/momentcut/
const SITE = process.env.SITE || '';
const STUB = fs.readFileSync('/tmp/react-rw/t-together/stub.js', 'utf8');
const FONTS = '/tmp/design/fonts'; const fontCss = fs.existsSync(FONTS + '/fonts.css') ? fs.readFileSync(FONTS + '/fonts.css', 'utf8') : '';
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.svg': 'image/svg+xml', '.json': 'application/json', '.webmanifest': 'application/manifest+json', '.jpg': 'image/jpeg', '.woff2': 'font/woff2', '.mp3': 'audio/mpeg', '.wasm': 'application/wasm' };
let workerP = import(LIVE + '/server/src/index.js');
export { seed, DB, api };
export async function browser() { return launch(); }
export async function page(b, { w = 393, h = 852, mobile = true, uid = 'demo', rooms = !!process.env.ROOMS, lang = 'ko', storage = {}, signedOut = false } = {}) {
  const worker = (await workerP).default;
  const ctx = await b.newContext({ viewport: { width: w, height: h }, locale: lang === 'en' ? 'en-US' : 'ko-KR', hasTouch: mobile, isMobile: mobile, permissions: ['camera', 'microphone'], reducedMotion: 'reduce', serviceWorkers: 'block' });
  // PeerJS's cloud signalling → the local PeerServer (127.0.0.1 counts as secure, so ws:// is allowed on the https page)
  await ctx.addInitScript((port) => { const WS = window.WebSocket; window.WebSocket = function (u, p) { u = String(u).replace(/^wss:\/\/0\.peerjs\.com(:443)?/, 'ws://127.0.0.1:' + port); return p ? new WS(u, p) : new WS(u); };
    window.WebSocket.prototype = WS.prototype; Object.assign(window.WebSocket, { CONNECTING: 0, OPEN: 1, CLOSING: 2, CLOSED: 3 }); }, PORT);
  await ctx.route('**/*', async (route) => {
    const u = new URL(route.request().url());
    if (u.hostname === '0.peerjs.com') return route.fulfill({ status: 200, body: crypto.randomUUID(), headers: { 'content-type': 'text/html', 'access-control-allow-origin': '*' } });
    if (u.hostname === 'app.local') {
      const p = decodeURIComponent(u.pathname);
      if (p === '/momentcut/js/backend.js' || p === '/momentcut/next/legacy/backend.js' || (SITE && (p === '/momentcut/legacy/backend.js' || p === '/live/momentcut/js/backend.js'))) return route.fulfill({ status: 200, body: STUB, headers: { 'content-type': 'text/javascript' } });
      let file = SITE ? (p.startsWith('/momentcut/') ? path.join(SITE, p.slice(11)) : p.startsWith('/live/momentcut/') ? path.join(LIVE, p.slice(16)) : null)
        : p.startsWith('/momentcut/next/') ? path.join(NEXT, p.slice(16)) : p.startsWith('/momentcut/') ? path.join(LIVE, p.slice(11)) : null;
      if (file && (file.endsWith('/') || file === NEXT || file === LIVE || file === SITE)) file = path.join(file, 'index.html');
      if (file && fs.existsSync(file) && fs.statSync(file).isFile()) return route.fulfill({ status: 200, body: fs.readFileSync(file), headers: { 'content-type': types[path.extname(file)] || 'application/octet-stream' } });
      return route.fulfill({ status: 404, body: 'nf' });
    }
    if (u.hostname === 'api.test' && route.request().method() === 'GET') { const r = await worker.fetch(new Request(u.href, { method: 'GET', headers: { origin: 'https://app.local', 'cf-connecting-ip': '198.51.100.7' } }), env); return route.fulfill({ status: r.status, body: Buffer.from(await r.arrayBuffer()), headers: { 'content-type': r.headers.get('content-type') || 'image/jpeg', 'access-control-allow-origin': '*' } }); }
    if (u.hostname === 'api.test' && route.request().method() === 'POST') {   // raw uploads (relay-cut, album-upload)
      const rq = route.request(); const hd = { ...rq.headers() }; delete hd.authorization; delete hd.origin; const r = await worker.fetch(new Request(u.href, { method: 'POST', headers: { ...hd, Authorization: 'Bearer ' + (await tok(uid)), origin: 'https://app.local', 'cf-connecting-ip': '198.51.100.9' }, body: rq.postDataBuffer() }), env);
      return route.fulfill({ status: r.status, body: Buffer.from(await r.arrayBuffer()), headers: { 'content-type': r.headers.get('content-type') || 'application/json', 'access-control-allow-origin': '*' } });
    }
    if (u.hostname === 'fonts.googleapis.com' && fontCss) return route.fulfill({ status: 200, body: fontCss, headers: { 'content-type': 'text/css', 'access-control-allow-origin': '*' } });
    if (u.hostname === 'fonts.gstatic.com') { const n = crypto.createHash('md5').update(u.href + '\n').digest('hex').slice(0, 16); const f = FONTS + '/f/' + n; if (fs.existsSync(f)) return route.fulfill({ status: 200, body: fs.readFileSync(f), headers: { 'content-type': 'font/woff2', 'access-control-allow-origin': '*' } }); }
    return route.abort();
  });
  const p = await ctx.newPage();
  p.errs = [];
  p.on('pageerror', (e) => p.errs.push('PAGEERR ' + e.message.slice(0, 300)));
  p.on('console', (m) => { if (m.type() === 'error' && !/Failed to load resource|net::ERR|Failed to fetch/i.test(m.text())) p.errs.push(m.text().slice(0, 300)); });
  await p.exposeFunction('__api', (name, body) => api(uid, name, body));
  await p.addInitScript((o) => { window.__rooms = o.rooms; window.__stubUser = o.signedOut ? { signedOut: true } : { id: o.uid, is_anonymous: false, provider: 'google', name: '민지', email: 'test@example.com' };
    try { if (!sessionStorage.getItem('__init')) { sessionStorage.setItem('__init', '1'); localStorage.setItem('momentcut:lang', o.lang); localStorage.setItem('momentcut:consent-asked:' + o.uid, '1'); for (const k in o.storage) localStorage.setItem(k, o.storage[k]); } } catch (e) {} }, { uid, rooms, lang, storage, signedOut });
  return p;
}
// a Bearer token for raw POSTs (the Worker verifies it)
async function tok(uid) { return idToken(uid); }
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
export const LIVE_URL = SITE ? 'https://app.local/live/momentcut/' : 'https://app.local/momentcut/', NEXT_URL = SITE ? 'https://app.local/momentcut/' : 'https://app.local/momentcut/next/';
