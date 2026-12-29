// Shared: the real Worker in-process (node:sqlite D1) + a Playwright page serving the working copy with a stub backend.
import c from '/tmp/design/br/node_modules/@sparticuz/chromium/build/index.js';
import { chromium } from '/opt/node-tools/node_modules/playwright/index.mjs';
import { DatabaseSync } from 'node:sqlite';
import { execFileSync } from 'node:child_process';
import fs, { mkdtempSync, readFileSync, readdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path, { join } from 'node:path';
import crypto from 'node:crypto';
export const ROOT = process.env.ROOT || '/mnt/project-files/christmas-4cut';
const worker = (await import(ROOT + '/server/src/index.js')).default;
const { b64urlEncode } = await import(ROOT + '/server/src/util.js');
class Stmt {
  constructor(db, sql, args = []) { this.db = db; this.sql = sql; this.args = args; }
  bind(...a) { return new Stmt(this.db, this.sql, a); }
  _p() { return this.db.prepare(this.sql); }
  async first() { const r = this._p().get(...this.args); return r === undefined ? null : { ...r }; }
  async all() { return { results: this._p().all(...this.args).map((r) => ({ ...r })), success: true }; }
  async run() { const r = this._p().run(...this.args); return { success: true, meta: { changes: r.changes } }; }
}
function makeD1(dir) {
  const db = new DatabaseSync(':memory:');
  for (const f of readdirSync(dir).filter((x) => /^\d+_.*\.sql$/.test(x)).sort()) db.exec(readFileSync(join(dir, f), 'utf8'));
  return { raw: db, prepare: (sql) => new Stmt(db, sql), async batch(st) { db.exec('BEGIN'); try { const o = []; for (const s of st) o.push(await s.run()); db.exec('COMMIT'); return o; } catch (e) { db.exec('ROLLBACK'); throw e; } } };
}
export const DB = makeD1(ROOT + '/server/migrations');
export const MDB = makeD1(ROOT + '/server/migrations-market');
const tmp = mkdtempSync(join(tmpdir(), 'mc-acct-'));
execFileSync('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', join(tmp, 'k'), '-out', join(tmp, 'c'), '-subj', '/CN=st', '-days', '2'], { stdio: 'ignore' });
const der = (p) => Buffer.from(p.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, '').replace(/\s+/g, ''), 'base64');
const key = await crypto.subtle.importKey('pkcs8', der(readFileSync(join(tmp, 'k'), 'utf8')), { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
globalThis.fetch = async (url) => {
  if (String(url).startsWith('https://www.googleapis.com/robot/v1/metadata/x509/')) return new Response(JSON.stringify({ k1: readFileSync(join(tmp, 'c'), 'utf8') }), { headers: { 'content-type': 'application/json' } });
  throw new Error('unexpected server fetch ' + url);
};
const T = () => Math.floor(Date.now() / 1000);
async function idToken(uid) {
  const h = b64urlEncode(JSON.stringify({ alg: 'RS256', kid: 'k1', typ: 'JWT' }));
  const p = b64urlEncode(JSON.stringify({ iss: 'https://securetoken.google.com/p1', aud: 'p1', auth_time: T() - 5, sub: uid, user_id: uid, iat: T() - 5, exp: T() + 3600, email: 'test@example.com', email_verified: true, firebase: { sign_in_provider: 'google.com', identities: {} } }));
  return h + '.' + p + '.' + b64urlEncode(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(h + '.' + p)));
}
export const SDB = makeD1(ROOT + '/server/migrations-social');
export const ADB = makeD1(ROOT + '/server/migrations-album');
export const env = { DB, MARKET_DB: MDB, SOCIAL_DB: SDB, ALBUM_DB: ADB, FIREBASE_PROJECT_ID: 'p1', RATE_LIMIT_SALT: 's', PAYMENT_MODE: 'test', ALLOWED_ORIGINS: 'https://app.local' };
let ipn = 1;
export async function api(uid, name, body) {
  const res = await worker.fetch(new Request('https://api.test/v1/' + name, { method: 'POST', headers: { 'content-type': 'application/json', Authorization: 'Bearer ' + await idToken(uid), Origin: 'https://app.local', 'cf-connecting-ip': '198.51.100.' + (ipn++ % 250) }, body: JSON.stringify(body || {}) }), env);
  let j = null; try { j = await res.json(); } catch (e) { j = null; }
  return { status: res.status, j };
}
const FONTS = '/tmp/design/fonts';
const fontCss = fs.existsSync(FONTS + '/fonts.css') ? fs.readFileSync(FONTS + '/fonts.css', 'utf8') : '';
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.svg': 'image/svg+xml', '.json': 'application/json', '.webmanifest': 'application/manifest+json', '.mp3': 'audio/mpeg', '.jpg': 'image/jpeg', '.woff2': 'font/woff2' };
const STUB = readFileSync('/tmp/mcshots/backend-stub.js', 'utf8');
export async function launch() { return chromium.launch({ executablePath: await c.executablePath(), args: [...c.args, '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream', '--use-file-for-fake-video-capture=/tmp/mcshots/demo/cam.y4m', '--use-file-for-fake-audio-capture=/tmp/mcshots/demo/silence.wav%noloop', '--autoplay-policy=no-user-gesture-required', '--disable-features=WebRtcHideLocalIpsWithMdns', '--allow-loopback-in-peer-connection'], headless: true }); }
export const DEV = {
  iphone: { w: 393, h: 852, dpr: 3, mobile: true, ua: 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Mobile/15E148 Safari/604.1' },
  ipad: { w: 820, h: 1180, dpr: 2, mobile: true, ua: 'Mozilla/5.0 (iPad; CPU OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Mobile/15E148 Safari/604.1' },
  desktop: { w: 1440, h: 900, dpr: 2, mobile: false },
};
export async function page(b, { dev = 'iphone', lang = 'ko', uid = 'test', signedOut = false, tz, url = 'index.html', wait = true, storage = {} } = {}) {
  const D = DEV[dev];
  const ctx = await b.newContext({ viewport: { width: D.w, height: D.h }, deviceScaleFactor: D.dpr, locale: lang === 'en' ? 'en-US' : 'ko-KR', timezoneId: tz || (lang === 'en' ? 'America/New_York' : 'Asia/Seoul'), hasTouch: D.mobile, isMobile: D.mobile, userAgent: D.ua, reducedMotion: 'reduce', permissions: ['camera', 'microphone'] });
  await ctx.route('**/*', async (route) => {
    const u = new URL(route.request().url());
    if (u.hostname === 'app.local') {
      if (u.pathname.startsWith('/__demo/')) return route.fulfill({ status: 200, body: fs.readFileSync('/tmp/mcshots/demo/' + u.pathname.slice(8)), headers: { 'content-type': 'image/jpeg' } });
      if (u.pathname === '/lib/peerjs.min.js') return route.fulfill({ status: 200, body: fs.readFileSync('/tmp/mcshots/fakepeer.js'), headers: { 'content-type': 'text/javascript' } });
      if (u.pathname === '/js/backend.js') return route.fulfill({ status: 200, body: STUB, headers: { 'content-type': 'text/javascript' } });
      let p = path.join(ROOT, decodeURIComponent(u.pathname)); if (p.endsWith('/')) p += 'index.html';
      if (fs.existsSync(p) && fs.statSync(p).isFile()) return route.fulfill({ status: 200, body: fs.readFileSync(p), headers: { 'content-type': types[path.extname(p)] || 'application/octet-stream' } });
      return route.fulfill({ status: 404, body: 'nf' });
    }
    if (u.hostname === 'api.test' && route.request().method() === 'GET') { const r = await worker.fetch(new Request(u.href, { method: 'GET' }), env); return route.fulfill({ status: r.status, body: Buffer.from(await r.arrayBuffer()), headers: { 'content-type': r.headers.get('content-type') || 'image/jpeg', 'access-control-allow-origin': '*' } }); }
    if (u.hostname === 'fonts.googleapis.com' && fontCss) return route.fulfill({ status: 200, body: fontCss, headers: { 'content-type': 'text/css', 'access-control-allow-origin': '*' } });
    if (u.hostname === 'fonts.gstatic.com') { const n = crypto.createHash('md5').update(u.href + '\n').digest('hex').slice(0, 16); const f = FONTS + '/f/' + n; if (fs.existsSync(f)) return route.fulfill({ status: 200, body: fs.readFileSync(f), headers: { 'content-type': 'font/woff2', 'access-control-allow-origin': '*' } }); }
    return route.abort();
  });
  const p = await ctx.newPage();
  p.errs = [];
  p.on('pageerror', (e) => p.errs.push('PAGEERR ' + e.message.slice(0, 200)));
  p.on('console', (m) => { if (m.type() === 'error' && !/Failed to load resource|net::ERR|Failed to fetch/i.test(m.text())) p.errs.push(m.text().slice(0, 200)); });
  await p.exposeFunction('__api', (name, body) => api(uid, name, body));
  await p.addInitScript((o) => { window.__stubUser = o.signedOut ? { signedOut: true } : { id: o.uid, is_anonymous: false, provider: 'google', name: '민지', email: 'test@example.com' }; try { if (!sessionStorage.getItem('__init')) { sessionStorage.setItem('__init', '1'); localStorage.setItem('momentcut:lang', o.lang); localStorage.setItem('momentcut:consent-asked:' + o.uid, '1'); for (const k in o.storage) localStorage.setItem(k, o.storage[k]); } } catch (e) {} }, { uid, lang, signedOut, storage });
  await p.goto('https://app.local/' + url + (url.includes('?') ? '&' : '?') + 'lang=' + lang, { waitUntil: 'load' });
  if (wait) await p.waitForFunction(() => window.MC && MC._ready && !document.getElementById('edChoices').hidden, null, { timeout: 20000 });
  await p.waitForTimeout(500);
  return p;
}
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// demo accounts: 'demo' = filled profile (locked), Pro monthly, Moments; 'fresh' = nothing yet
export function seed() {
  const t = Date.now(), D = 86400000, r = DB.raw;
  r.prepare("INSERT OR REPLACE INTO entitlements (user_id, entitlement, expires_at, product_id, store, environment, updated_at) VALUES ('demo','pro',?, 'pro_monthly','stripe','test',?)").run(t + 24 * D, t);
  r.prepare("INSERT OR REPLACE INTO profiles (uid, display_name, phone, contact_email, birthday, marketing_opt_in, bio, seller_name, created_at, updated_at, birthday_set_at) VALUES ('demo','민지','+821012345678','test@example.com','2000-05-14',0,'','민지네 프레임',?,?,?)").run(t - 90 * D, t - 60 * D, t - 60 * D);
  r.prepare("INSERT OR REPLACE INTO wallets (uid, balance, earned, updated_at) VALUES ('demo', 12, 3, ?)").run(t);
  const O = r.prepare("INSERT OR REPLACE INTO web_orders (id, uid, product_id, kind, price, currency, status, livemode, created_at, paid_at) VALUES (?, ?, 'custom_frame', 'frame', 4900, 'krw', 'paid', 0, ?, ?)");
  for (const [id, uid] of [['w_d1', 'demo'], ['w_d2', 'demo'], ['w_d3', 'demo'], ['w_f1', 'fresh']]) O.run(id, uid, t - 3 * D, t - 3 * D);
  const L = r.prepare("INSERT OR REPLACE INTO ledger (id, uid, kind, bucket, amount, balance_after, ref, idem, test, memo, created_at) VALUES (?,?,?,?,?,?,?,?,1,?,?)");
  L.run('l1', 'demo', 'topup', 'balance', 10, 10, 'o1', 'i1', 'Moments 10개', t - 20 * D);
  L.run('l2', 'demo', 'adjust', 'balance', 5, 15, 'inv', 'i2', '친구 초대', t - 12 * D);
  L.run('l3', 'demo', 'purchase', 'balance', -1, 14, 's1', 'i3', '프레임 구매', t - 6 * D);
  L.run('l4', 'demo', 'purchase', 'balance', -2, 12, 's2', 'i4', '프레임 구매', t - 2 * D);
  L.run('l5', 'demo', 'sale', 'earned', 3, 3, 's3', 'i5', '프레임 판매', t - 1 * D);
}
export async function seedMarket() {
  const t = Date.now(), r = DB.raw;
  r.prepare("INSERT OR REPLACE INTO profiles (uid, display_name, seller_name, seller_agreed_at, created_at, updated_at) VALUES ('seller1','하늘','하늘 스튜디오',?,?,?)").run(t, t, t);
  r.prepare("INSERT OR REPLACE INTO profiles (uid, display_name, seller_name, seller_agreed_at, created_at, updated_at) VALUES ('seller2','도윤','도윤의 프레임',?,?,?)").run(t, t, t);
  r.prepare("UPDATE profiles SET seller_agreed_at = ? WHERE uid = 'demo'").run(t);
  const files = MDB.raw.prepare('SELECT item_id, file, thumb FROM market_files ORDER BY item_id').all();
  const pick = (i) => files[i % files.length];
  const items = [['seller1', '봄날 피크닉', '연한 초록 프레임이에요. 소풍 사진에 잘 어울려요.', ['봄', '피크닉'], 1, 3], ['seller2', '우리 반 졸업 네컷', '졸업 기념으로 만든 프레임.', ['졸업', '학교'], 0, 7], ['seller1', '여름 바다', '파란 바다 느낌.', ['여름', '바다'], 1, 12], ['demo', '민지네 생일 프레임', '친구 생일에 쓰려고 만들었어요.', ['생일'], 1, 15], ['seller2', '커플 100일', '100일 기념 프레임.', ['커플', '기념일'], 1, 9]];
  const ids = [];
  for (const [uid, title, description, tags, price, fi] of items) {
    const f = pick(fi);
    const res = await api(uid, 'market-upload', { title, description, tags, price, file: f.file, thumb: f.thumb });
    ids.push(res.j && res.j.item && res.j.item.id);
    if (res.status !== 200) console.log('seed upload', res.status, JSON.stringify(res.j).slice(0, 200));
  }
  const buy = await api('demo', 'market-buy', { id: ids[2] });
  if (buy.status !== 200) console.log('seed buy', buy.status, JSON.stringify(buy.j).slice(0, 200));
  await api('demo', 'market-buy', { id: ids[1] });
  const sb = await api('seller1', 'market-buy', { id: ids[3] }).catch(() => null);
  return ids;
}
export { idToken };
