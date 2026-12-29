/* Moment Cut service worker for the React (Vite) build — web / installed PWA only; never registered inside the Capacitor app.
 * GENERATED from app/tools/sw.template.js by app/tools/sw-build.mjs (vite build, then tools/assemble-site.mjs). Don't edit sw.js.
 *
 * It replaces the live vanilla sw.js at the same URL and scope (/momentcut/sw.js, scope /momentcut/), so browsers treat it as an
 * update of the existing registration: the old page's js/pwa.js shows "새 버전이 있어요 · 새로고침", and the React app
 * (src/engine/pwa.ts) shows the same prompt. Until it activates, the old worker keeps serving pages network-first, so the next
 * reload already gets the React index.html from the network.
 *
 * VERSION is a hash of every precached file, so any deploy that changes them shows the update prompt — no manual bump.
 * On activate every cache whose name starts with 'momentcut-' except this one is deleted (the old 'momentcut-2026-…' caches too).
 * The app's own data (localStorage, IndexedDB 'momentcut-library', the login) is never touched.
 *
 * Rules (same safety rules as the live sw.js)
 *  - Only same-origin GET requests inside this worker's scope are handled. Everything else (fonts.googleapis.com,
 *    fonts.gstatic.com, Firebase/Google APIs, the Cloudflare Worker API, PeerJS signalling, TURN, Kakao, analytics,
 *    POST/PUT, Range/media requests, cache:'no-store') goes straight to the network: no respondWith, nothing cached.
 *  - Page navigations and *.html: network-first (4 s timeout), cached copy when offline. A navigation with a query string
 *    (?get=, ?demo, ?join=, ?ticket=, ?error= …) is never written to the cache; offline it falls back to the cached app shell.
 *  - assets/* (Vite output, content-hashed file names): cache-first, never refreshed (a new build has new names).
 *  - legacy/*.js, legacy-frames/studio.js, js/*.js: network-first (they must match the bundle), cached copy when offline.
 *  - lib/mediapipe/*: never precached (~20 MB); cached on first use and kept (fixed version).
 *  - lib/*, icons/*, frames, images, manifest, anything with ?v=…: cache-first, refreshed in the background.
 *  - Only complete 200 "basic" responses are stored.
 */
'use strict';

const VERSION = '__VERSION__';
const PREFIX = 'momentcut-';
const CACHE = PREFIX + 'v2-' + VERSION;

// Paths relative to the worker's scope (e.g. https://shrlak.github.io/momentcut/).
const SHELL = 'index.html';
const PRECACHE_REQUIRED = __REQUIRED__;
const PRECACHE_OPTIONAL = __OPTIONAL__;

const NET_TIMEOUT_MS = 4000;

const scopeURL = () => new URL(self.registration ? self.registration.scope : './', self.location.href);
const abs = (p) => new URL(p, scopeURL()).href;

// Exposed for tests (self.__mc). Pure function: decides what to do with a request.
function route(req) {
  let url;
  try { url = new URL(req.url); } catch (e) { return 'bypass'; }
  if (req.method !== 'GET') return 'bypass';
  if (url.origin !== self.location.origin) return 'bypass';                 // fonts, Firebase, Worker API, PeerJS, TURN …
  const scope = scopeURL();
  if (!url.pathname.startsWith(scope.pathname)) return 'bypass';            // other sites on the same github.io origin
  if (req.headers && req.headers.get && req.headers.get('range')) return 'bypass';
  if (req.cache === 'no-store') return 'bypass';
  const rel = url.pathname.slice(scope.pathname.length);
  if (rel === 'sw.js' || rel.startsWith('__/') || rel.startsWith('api/')) return 'bypass';
  const isNav = req.mode === 'navigate' || rel === '' || /\.html?$/.test(rel);
  if (isNav) return url.search ? 'page-nostore' : 'page';
  if (/^assets\//.test(rel)) return 'cache-static';                         // content-hashed: immutable
  if (/^lib\/mediapipe\//.test(rel)) return 'cache-static';               // ~20 MB, fixed version: never re-download in the background
  if (/^(legacy\/.+|legacy-frames\/[^/]+|js\/.+)\.js$/.test(rel) && !url.searchParams.has('v')) return 'network-first';
  if (url.searchParams.has('v')) return 'cache-first';
  if (/^(lib|icons)\//.test(rel) || /\.(png|jpe?g|webp|gif|svg|ico|webmanifest|woff2?|mp3|m4a|ogg)$/.test(rel)) return 'cache-first';
  return 'network-first';
}

function storable(res) {
  return res && res.status === 200 && res.type === 'basic' && !res.redirected;
}

async function put(req, res) {
  if (!storable(res)) return;
  try { const c = await caches.open(CACHE); await c.put(req, res); } catch (e) { /* quota etc. */ }
}

function fetchWithTimeout(req, ms) {
  return new Promise((resolve, reject) => {
    let done = false;
    const t = setTimeout(() => { if (!done) { done = true; reject(new Error('timeout')); } }, ms);
    fetch(req).then((r) => { if (!done) { done = true; clearTimeout(t); resolve(r); } },
                    (e) => { if (!done) { done = true; clearTimeout(t); reject(e); } });
  });
}

async function fromCache(req, opts) {
  const c = await caches.open(CACHE);
  return c.match(req, opts);
}

async function shellFallback() {
  const c = await caches.open(CACHE);
  return (await c.match(abs(SHELL))) || (await c.match(abs('./')));
}

async function page(req, store) {
  try {
    const res = await fetchWithTimeout(req, NET_TIMEOUT_MS);
    if (store) {
      // The scope root and index.html are the same document: keep one copy under index.html.
      const u = new URL(req.url);
      const key = u.pathname === scopeURL().pathname ? abs(SHELL) : req;
      put(key, res.clone());
    }
    return res;
  } catch (e) {
    const hit = store ? (await fromCache(req, { ignoreSearch: false })) : null;
    return hit || (await shellFallback()) || offline();
  }
}

async function networkFirst(req) {
  try {
    const res = await fetchWithTimeout(req, NET_TIMEOUT_MS);
    put(req, res.clone());
    return res;
  } catch (e) {
    return (await fromCache(req)) || offline(true);
  }
}

async function cacheFirst(req, event) {
  const hit = await fromCache(req);
  const refresh = fetch(req).then((res) => { put(req, res.clone()); return res; });
  if (hit) {
    if (event && event.waitUntil) event.waitUntil(refresh.catch(() => {}));
    else refresh.catch(() => {});
    return hit;
  }
  try { return await refresh; } catch (e) { return offline(true); }
}

async function cacheStatic(req) {
  const hit = await fromCache(req);
  if (hit) return hit;
  try { const res = await fetch(req); if (res && res.ok) put(req, res.clone()); return res; } catch (e) { return offline(true); }
}

function offline(asset) {
  if (asset) return new Response('', { status: 504, statusText: 'offline' });
  return new Response(
    '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<title>Moment Cut</title><body style="margin:0;display:grid;place-items:center;min-height:100vh;background:#f4ecdf;' +
    'color:#1f1c2b;font-family:system-ui,sans-serif;text-align:center"><div><p style="font-size:20px">인터넷에 연결되어 있지 않아요</p>' +
    '<p style="color:#57505d">연결한 뒤 다시 열어 주세요.</p></div>',
    { status: 503, headers: { 'Content-Type': 'text/html; charset=utf-8' } });
}

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const c = await caches.open(CACHE);
    // index.html and the bundle must be there; a missing optional file must not break the install.
    await c.addAll(PRECACHE_REQUIRED.map((p) => new Request(abs(p), { cache: 'reload' })));
    await Promise.allSettled(PRECACHE_OPTIONAL.map(async (p) => {
      const res = await fetch(new Request(abs(p), { cache: 'reload' }));
      if (storable(res)) await c.put(abs(p), res);
    }));
    // No skipWaiting here: an update waits until the user taps 새로고침 (src/engine/pwa.ts, or the live js/pwa.js on a page
    // that is still the old app, sends SKIP_WAITING), so a page in the middle of a shoot never gets new code under it.
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter((k) => k.startsWith(PREFIX) && k !== CACHE).map((k) => caches.delete(k)));
    if (self.registration.navigationPreload) { try { await self.registration.navigationPreload.disable(); } catch (e) {} }
    await self.clients.claim();
  })());
});

self.addEventListener('message', (event) => {
  const d = event.data || {};
  if (d.type === 'SKIP_WAITING') self.skipWaiting();
  else if (d.type === 'VERSION' && event.ports && event.ports[0]) event.ports[0].postMessage({ version: VERSION });
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  const r = route(req);
  if (r === 'bypass') return;                         // browser handles it normally
  if (r === 'page') event.respondWith(page(req, true));
  else if (r === 'page-nostore') event.respondWith(page(req, false));
  else if (r === 'network-first') event.respondWith(networkFirst(req));
  else if (r === 'cache-first') event.respondWith(cacheFirst(req, event));
  else if (r === 'cache-static') event.respondWith(cacheStatic(req));
});

self.__mc = { route, VERSION, CACHE, PRECACHE_REQUIRED, PRECACHE_OPTIONAL };
