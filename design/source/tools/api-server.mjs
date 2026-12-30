// Local stand-in for the Moment Cut API, used only while capturing screens for the design file.
// It runs the real Worker (server/src/index.js) with its real migrations on in-memory SQLite and a demo account, on a fixed clock.
// Nothing here talks to the live server: every outside call the Worker would make is answered in this process or refused.
//   node --no-warnings lib/api-server.mjs <port> <thumb-dir>
import { DatabaseSync } from 'node:sqlite';
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

export const T0 = Date.parse('2026-12-29T14:20:00+09:00');            // "now" in every captured screen
const boot = performance.now(), RealDate = Date;
globalThis.Date = class extends RealDate { constructor(...a) { super(...(a.length ? a : [T0 + Math.round(performance.now() - boot)])); } static now() { return T0 + Math.round(performance.now() - boot); } };

const here = dirname(fileURLToPath(import.meta.url)), repo = join(here, '..', '..', '..'), srv = join(repo, 'server');
const [port, thumbDir] = [Number(process.argv[2] || 8791), process.argv[3] || ''];
const worker = (await import(join(srv, 'src/index.js'))).default;
const { b64urlEncode } = await import(join(srv, 'src/util.js'));

/* ---------- D1 on node:sqlite (same shim as server/test) ---------- */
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
  return { raw: db, prepare: (sql) => new Stmt(db, sql),
    async batch(stmts) { db.exec('BEGIN'); try { const out = []; for (const s of stmts) out.push(await s.run()); db.exec('COMMIT'); return out; } catch (e) { db.exec('ROLLBACK'); throw e; } } };
}
const kv = new Map();
const MSG = { async get(k, o) { const v = kv.get(k); if (!v) return null; const t = typeof o === 'string' ? o : o && o.type; return t === 'arrayBuffer' ? v.b : t === 'json' ? JSON.parse(Buffer.from(v.b).toString()) : t === 'stream' ? new Response(v.b).body : Buffer.from(v.b).toString(); },
  async getWithMetadata(k, o) { const v = kv.get(k); return v ? { value: await this.get(k, o), metadata: v.m } : { value: null, metadata: null }; },
  async put(k, v, o) { kv.set(k, { b: typeof v === 'string' ? new TextEncoder().encode(v).buffer : v instanceof ArrayBuffer ? v : await new Response(v).arrayBuffer(), m: (o && o.metadata) || null }); },
  async delete(k) { kv.delete(k); }, async list() { return { keys: [...kv.keys()].map((name) => ({ name })), list_complete: true }; } };

/* ---------- demo ID tokens, signed with a throw-away key ---------- */
const tmp = mkdtempSync(join(tmpdir(), 'mc-design-api-'));
const sh = (...a) => execFileSync('openssl', a, { stdio: ['ignore', 'pipe', 'ignore'] });
sh('req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', join(tmp, 'st.key'), '-out', join(tmp, 'st.crt'), '-subj', '/CN=securetoken', '-days', '3650');
const pem = (f) => readFileSync(join(tmp, f), 'utf8');
const key = await crypto.subtle.importKey('pkcs8', Buffer.from(pem('st.key').replace(/-----[^-]+-----|\s+/g, ''), 'base64'), { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
const PROJECT = 'moment-cut-design';
async function idToken(uid, provider, email) {
  const t = Math.floor(Date.now() / 1000), enc = (o) => b64urlEncode(JSON.stringify(o));
  const s = enc({ alg: 'RS256', kid: 'k1', typ: 'JWT' }) + '.' + enc({ iss: 'https://securetoken.google.com/' + PROJECT, aud: PROJECT, auth_time: t - 60, user_id: uid, sub: uid, iat: t - 60, exp: t + 3600,
    email: email || undefined, email_verified: !!email, firebase: { identities: {}, sign_in_provider: provider } });
  return s + '.' + b64urlEncode(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(s)));
}
globalThis.fetch = async (url) => {
  if (String(url).startsWith('https://www.googleapis.com/robot/v1/metadata/x509/')) return Response.json({ k1: pem('st.crt') });
  if (String(url).startsWith('https://rtc.live.cloudflare.com/')) return Response.json({ iceServers: [{ urls: ['stun:127.0.0.1:9'] }] });
  throw new Error('blocked outside call');
};

/* ---------- env (test mode; no real key anywhere) ---------- */
const DB = makeD1(join(srv, 'migrations')), MARKET_DB = makeD1(join(srv, 'migrations-market'));
const env = { DB, MARKET_DB, ALBUM_DB: makeD1(join(srv, 'migrations-album')), SOCIAL_DB: makeD1(join(srv, 'migrations-social')), MSG,
  FIREBASE_PROJECT_ID: PROJECT, FIREBASE_SA_EMAIL: 'x@' + PROJECT + '.iam.gserviceaccount.com', FIREBASE_SA_PRIVATE_KEY: pem('st.key'), RATE_LIMIT_SALT: 'design', CF_TURN_KEY_ID: 'demo', CF_TURN_API_TOKEN: 'demo',
  ALLOWED_ORIGINS: 'https://shrlak.github.io', WEB_RETURN_URLS: 'https://shrlak.github.io/momentcut/', WALLET_RETURN_URL: 'https://shrlak.github.io/momentcut/', PUBLIC_BASE_URL: 'https://api.example.com',
  ALBUM_VIEW_URL: 'https://shrlak.github.io/momentcut/', SOCIAL_VIEW_URL: 'https://shrlak.github.io/momentcut/', PAYMENT_MODE: 'test', WALLET_TEST_TOPUP: 'true', WALLET_MAX_BALANCE: '300', MARKET_COMMISSION_BPS: '0',
  MARKET_FRAME_PRICE: '1', ENFORCE_ENTITLEMENTS: 'false', INVITE_CREDITS: '5', INVITE_MAX: '5' };

/* ---------- demo data (the same people and frames as the screenshots in design/screens) ---------- */
const DAY = 86400000, sql = (db, q, ...a) => db.raw.prepare(q).run(...a);
const MIN = 'demoMinjiPro01', FREE = 'demoMinjiFree1', NEW = 'demoMinjiNew01';
export const USERS = { pro: { uid: MIN, name: '민지' }, free: { uid: FREE, name: '민지' }, new: { uid: NEW, name: '민지' } };
for (const uid of [MIN, FREE]) {
  sql(DB, `INSERT INTO profiles (uid, display_name, phone, contact_email, birthday, birthday_set_at, seller_name, seller_agreed_at, created_at, updated_at) VALUES (?,?,?,?,?,?,?,?,?,?)`,
    uid, '민지', '+821012345678', 'test@example.com', '2000-05-14', T0 - 30 * DAY, uid === MIN ? '민지네 프레임' : '', uid === MIN ? T0 - 20 * DAY : null, T0 - 40 * DAY, T0 - 20 * DAY);
  for (const ch of ['sms', 'email']) sql(DB, 'INSERT INTO marketing_consents (uid, channel, opt_in, changed_at) VALUES (?,?,0,?)', uid, ch, T0 - 30 * DAY);
}
sql(DB, "INSERT INTO entitlements (user_id, entitlement, expires_at, product_id, store, environment, updated_at) VALUES (?, 'pro', ?, 'pro_monthly', 'STRIPE', 'SANDBOX', ?)", MIN, Date.parse('2027-01-22T14:00:00+09:00'), T0);
sql(DB, `INSERT INTO web_subscriptions (id, uid, product_id, customer_id, status, current_period_end, livemode, updated_at) VALUES ('sub_demo', ?, 'pro_monthly', 'cus_demo', 'active', ?, 0, ?)`, MIN, Date.parse('2027-01-22T14:00:00+09:00'), T0);
sql(DB, "INSERT INTO stripe_customers (uid, customer_id, livemode, created_at) VALUES (?, 'cus_demo', 0, ?)", MIN, T0);
for (let i = 0; i < 3; i++) sql(DB, "INSERT INTO web_orders (id, uid, product_id, kind, price, currency, status, livemode, session_id, created_at, paid_at) VALUES (?,?,'custom_frame','frame',4900,'krw','paid',0,?,?,?)", 'w_demo' + i, MIN, 'cs_demo' + i, T0 - DAY, T0 - DAY);
sql(DB, 'INSERT INTO wallets (uid, balance, earned, updated_at) VALUES (?,11,3,?)', MIN, T0);
sql(DB, 'INSERT INTO wallets (uid, balance, earned, updated_at) VALUES (?,5,0,?)', FREE, T0);
[['adjust', 'balance', 5, 15, '친구 초대', 12], ['purchase', 'balance', -1, 14, '프레임 구매', 6], ['purchase', 'balance', -2, 12, '프레임 구매', 2], ['sale', 'earned', 3, 3, '프레임 판매', 1], ['purchase', 'balance', -1, 11, '여름 바다', 0]]
  .forEach(([kind, bucket, amount, after, memo, ago], i) => sql(DB, 'INSERT INTO ledger (id, uid, kind, bucket, amount, balance_after, ref, idem, test, memo, created_at) VALUES (?,?,?,?,?,?,NULL,?,1,?,?)', 'l_demo' + i, MIN, kind, bucket, amount, after, 'demo' + i, memo, T0 - ago * DAY - 3600000));
export const ITEMS = [   // id, seller, seller name, title, description, tags, edition, preset, price, days ago, sales, likes, rating sum, ratings
  ['demo-couple-100d', 'demoSellerDoyun', '도윤의 프레임', '커플 100일', '100일 기념으로 만든 프레임이에요. 날짜를 바꿔서 써 보세요.', '커플,100일,기념일', 'grad', 'g_green', 1, 1, 12, 34, 23, 5],
  ['demo-minji-bdayf', MIN, '민지네 프레임', '민지네 생일 프레임', '친구 생일에 만든 분홍 프레임이에요.', '생일,파티,핑크', 'val', 'v_blush', 1, 2, 3, 8, 0, 0],
  ['demo-summer-sea1', 'demoSellerHaneul', '하늘 스튜디오', '여름 바다', '바다색을 담은 시원한 네컷 프레임. 여행 사진에 잘 어울려요.', '여름,바다,여행', 'grad', 'g_navy', 1, 3, 41, 87, 43, 9],
  ['demo-class-grad1', 'demoSellerDoyun', '도윤의 프레임', '우리 반 졸업 네컷', '우리 반 졸업식에 쓰려고 만들었어요. 무료로 나눠요!', '졸업,학교,무료', 'val', 'v_rose', 0, 4, 58, 102, 0, 0],
  ['demo-spring-pic1', 'demoSellerHaneul', '하늘 스튜디오', '봄날 피크닉', '벚꽃 아래 피크닉 분위기로 만든 프레임이에요.', '봄,피크닉,벚꽃', 'ny', 'hanji', 1, 5, 17, 40, 14, 3]
];
const thumbs = {};
for (const [id, seller, sname, title, desc, tags, ed, preset, price, ago, sales, likes, rs, rn] of ITEMS) {
  const cfgFile = join(thumbDir, id + '.json'), cfg = existsSync(cfgFile) ? JSON.parse(readFileSync(cfgFile, 'utf8')) : { edition: ed, layout: 'strip', preset, v: 2 };
  const file = JSON.stringify({ kind: 'momentcut-frame', v: 2, name: title, edition: ed, created: new Date(T0 - ago * DAY).toISOString(), cfg });
  const jpg = join(thumbDir, id + '.jpg'), th = existsSync(jpg) ? readFileSync(jpg).toString('base64') : '';
  thumbs[id] = !!th;
  sql(DB, `INSERT INTO market_items (id, seller_id, seller_name, title, description, tags, edition, layout, price, preview_cfg, pictures, status, sales, likes, rating_sum, rating_n, created_at, updated_at) VALUES (?,?,?,?,?,?,?,'strip',?,?,0,'live',?,?,?,?,?,?)`,
    id, seller, sname, title, desc, tags, ed, price, JSON.stringify(cfg), sales, likes, rs, rn, T0 - ago * DAY, T0 - ago * DAY);
  sql(MARKET_DB, 'INSERT INTO market_files (item_id, file, thumb, file_size, thumb_size, updated_at) VALUES (?,?,?,?,?,?)', id, file, th, file.length, th.length, T0);
}
const lic = DB.raw.prepare('PRAGMA table_info(market_licenses)').all().map((c) => c.name);
for (const [id, price, ago] of [['demo-class-grad1', 0, 3], ['demo-summer-sea1', 1, 0]]) {
  const row = { item_id: id, uid: MIN, price, version: 1, sale_id: null, created_at: T0 - ago * DAY - 3600000 }, cols = lic.filter((c) => c in row);
  sql(DB, `INSERT INTO market_licenses (${cols.join(',')}) VALUES (${cols.map(() => '?').join(',')})`, ...cols.map((c) => row[c]));
}
const rv = DB.raw.prepare('PRAGMA table_info(market_reviews)').all().map((c) => c.name);
[['demo-summer-sea1', 'demoReviewer1', 5, '색이 정말 예뻐요. 제주 여행 사진에 딱이에요!', '지우', 1], ['demo-summer-sea1', 'demoReviewer2', 4, '글자 색만 조금 바꿔서 잘 쓰고 있어요.', '현우', 2], ['demo-couple-100d', 'demoReviewer1', 5, '기념일에 최고예요.', '서연', 1]].forEach(([item_id, uid, rating, body, author, ago]) => {
  const row = { item_id, uid, rating, body, author, hidden: 0, created_at: T0 - ago * DAY, updated_at: T0 - ago * DAY }, cols = rv.filter((c) => c in row);
  sql(DB, `INSERT INTO market_reviews (${cols.join(',')}) VALUES (${cols.map(() => '?').join(',')})`, ...cols.map((c) => row[c]));
});

/* ---------- http ---------- */
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' };
createServer(async (req, res) => {
  const chunks = []; for await (const c of req) chunks.push(c);
  const u = new URL(req.url, 'https://api.example.com');
  try {
    if (u.pathname === '/__token') { const w = u.searchParams.get('user'); const t = USERS[w] ? await idToken(USERS[w].uid, 'google.com', 'test@example.com') : await idToken('demoAnon' + (w || '0'), 'anonymous'); res.writeHead(200, CORS); return res.end(t); }
    if (u.pathname === '/__sql') { const b = JSON.parse(Buffer.concat(chunks)); const db = { DB, MARKET_DB, ALBUM_DB: env.ALBUM_DB, SOCIAL_DB: env.SOCIAL_DB }[b.db || 'DB']; const out = /^\s*(select|pragma)/i.test(b.sql) ? db.raw.prepare(b.sql).all(...(b.args || [])) : db.raw.prepare(b.sql).run(...(b.args || [])); res.writeHead(200, CORS); return res.end(JSON.stringify(out, (k, v) => (typeof v === 'bigint' ? Number(v) : v))); }
    if (req.method === 'OPTIONS') { res.writeHead(204, CORS); return res.end(); }
    DB.raw.exec('DELETE FROM rate_limits');                                    // captures repeat calls; never hit a limit
    const headers = {}; for (const [k, v] of Object.entries(req.headers)) if (!/^(host|connection|content-length|origin)$/.test(k)) headers[k] = v;
    headers.origin = 'https://shrlak.github.io'; headers['cf-connecting-ip'] = '203.0.113.7';
    const r = await worker.fetch(new Request(u, { method: req.method, headers, body: /GET|HEAD/.test(req.method) ? undefined : Buffer.concat(chunks) }), env, { waitUntil() {} });
    const h = { ...CORS }; r.headers.forEach((v, k) => { if (!/^access-control|^content-(length|encoding)|^cache-control/.test(k)) h[k] = v; });
    res.writeHead(r.status, h); res.end(Buffer.from(await r.arrayBuffer()));
  } catch (e) { console.error('[api]', u.pathname, e.message); res.writeHead(500, CORS); res.end(JSON.stringify({ error: 'server' })); }
}).listen(port, '127.0.0.1', () => console.log('api ready ' + port));
