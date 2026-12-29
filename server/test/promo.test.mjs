// Offline tests for 프로모 코드 · 친구 초대 · 광고성 정보 수신 동의 (promo.js) via the real Worker (src/index.js).
// D1 = node:sqlite with the real migrations; Google (x509 certs, service-account token, accounts:lookup) = a fake fetch.
// Run: node --no-warnings test/promo.test.mjs
import { DatabaseSync } from 'node:sqlite';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, readdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import worker from '../src/index.js';
import { b64urlEncode } from '../src/util.js';

const here = dirname(fileURLToPath(import.meta.url));
let fails = 0, passes = 0;
const ok = (c, m) => { if (c) passes++; else { fails++; console.log('FAIL ' + m); } if (process.env.VERBOSE) console.log((c ? 'ok   ' : 'FAIL ') + m); };

/* ---------- D1 shim ---------- */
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
  return {
    raw: db, prepare: (sql) => new Stmt(db, sql),
    async batch(stmts) { db.exec('BEGIN'); try { const out = []; for (const s of stmts) out.push(await s.run()); db.exec('COMMIT'); return out; } catch (e) { db.exec('ROLLBACK'); throw e; } }
  };
}
// an old single marketing flag, set before migration 0007, must turn into both channels
const DB = (() => {
  const dir = join(here, '..', 'migrations');
  const db = new DatabaseSync(':memory:');
  const files = readdirSync(dir).filter((x) => /^\d+_.*\.sql$/.test(x)).sort();
  for (const f of files) {
    if (f.startsWith('0007_')) db.exec("INSERT INTO profiles (uid, marketing_opt_in, marketing_opt_at, created_at, updated_at) VALUES ('old1', 1, 1700000000000, 1, 1)");
    db.exec(readFileSync(join(dir, f), 'utf8'));
  }
  // test-only codes (the real ones live only in the production database)
  db.exec("INSERT INTO promo_codes (code_hash, grant_kind, max_uses, uses, active, label, created_at) VALUES ('2230333bb8e52e2608121599f2414fa09f1c9db2936b9f5f530ae116dd3b4e64', 'pro_lifetime', 1, 0, 1, 'lifetime pro #1', 1), ('d4d2b09fb33f2d03da343eda6f8043c94269114afd50b552ace3f30ad8c84df4', 'pro_lifetime', 1, 0, 1, 'lifetime pro #2', 1)");
  return {
    raw: db, prepare: (sql) => new Stmt(db, sql),
    async batch(stmts) { db.exec('BEGIN'); try { const out = []; for (const s of stmts) out.push(await s.run()); db.exec('COMMIT'); return out; } catch (e) { db.exec('ROLLBACK'); throw e; } }
  };
})();
void makeD1;

/* ---------- Firebase ID tokens ---------- */
const tmp = mkdtempSync(join(tmpdir(), 'mc-promo-test-'));
const sh = (...a) => execFileSync('openssl', a, { stdio: ['ignore', 'pipe', 'ignore'] });
sh('req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', join(tmp, 'st.key'), '-out', join(tmp, 'st.crt'), '-subj', '/CN=securetoken', '-days', '2');
sh('genpkey', '-algorithm', 'RSA', '-pkeyopt', 'rsa_keygen_bits:2048', '-out', join(tmp, 'sa.key'));
const pem = (f) => readFileSync(join(tmp, f), 'utf8');
const RS = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
const der = (p, label) => Buffer.from(p.replace(new RegExp('-----(BEGIN|END) ' + label + '-----', 'g'), '').replace(/\s+/g, ''), 'base64');
const stKey = await crypto.subtle.importKey('pkcs8', der(pem('st.key'), 'PRIVATE KEY'), RS, false, ['sign']);
const PROJECT = 'moment-cut-test';
const T = () => Math.floor(Date.now() / 1000);
async function idToken(uid, provider = 'google.com') {
  const h = b64urlEncode(JSON.stringify({ alg: 'RS256', kid: 'k1', typ: 'JWT' }));
  const p = b64urlEncode(JSON.stringify({ iss: 'https://securetoken.google.com/' + PROJECT, aud: PROJECT, auth_time: T() - 10, user_id: uid, sub: uid,
    iat: T() - 10, exp: T() + 3600, firebase: { identities: {}, sign_in_provider: provider } }));
  const s = await crypto.subtle.sign(RS, stKey, new TextEncoder().encode(h + '.' + p));
  return h + '.' + p + '.' + b64urlEncode(s);
}

/* ---------- fake Google ---------- */
const created = new Map();      // uid → createdAt ms (accounts:lookup)
let lookups = 0;
const json = (status, body) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });
globalThis.fetch = async (url, init = {}) => {
  const u = String(url);
  if (u.startsWith('https://www.googleapis.com/robot/v1/metadata/x509/')) return json(200, { k1: pem('st.crt') });
  if (u === 'https://oauth2.googleapis.com/token') return json(200, { access_token: 'ya29.test', expires_in: 3599 });
  if (u === 'https://identitytoolkit.googleapis.com/v1/accounts:delete') return json(200, {});
  if (u === 'https://identitytoolkit.googleapis.com/v1/projects/' + PROJECT + '/accounts:lookup') {
    lookups++;
    const id = JSON.parse(init.body).localId[0];
    return json(200, { users: created.has(id) ? [{ localId: id, createdAt: String(created.get(id)) }] : [] });
  }
  throw new Error('unexpected fetch ' + u);
};

/* ---------- env / helpers ---------- */
const env = {
  DB, FIREBASE_PROJECT_ID: PROJECT, FIREBASE_SA_EMAIL: 'firebase-adminsdk-x@' + PROJECT + '.iam.gserviceaccount.com', FIREBASE_SA_PRIVATE_KEY: pem('sa.key'),
  RATE_LIMIT_SALT: 'salt', ALLOWED_ORIGINS: 'https://shrlak.github.io', PAYMENT_MODE: 'test'
};
let ipN = 1;
async function call(name, body, { token, e = env, ip } = {}) {
  const headers = { 'content-type': 'application/json', 'cf-connecting-ip': ip || '203.0.113.' + (ipN++ % 250), Origin: 'https://shrlak.github.io' };
  if (token) headers.Authorization = 'Bearer ' + token;
  const res = await worker.fetch(new Request('https://api.example.workers.dev/v1/' + name, { method: 'POST', headers, body: JSON.stringify(body || {}) }), e);
  let j = null; try { j = await res.json(); } catch (err) { j = null; }
  return { status: res.status, j };
}
const bal = (uid) => { const r = DB.raw.prepare('SELECT balance FROM wallets WHERE uid = ?').get(uid); return r ? r.balance : 0; };
const tiers = async (tok) => (await call('entitlements', {}, { token: tok })).j;
const NOW = Date.now();
const users = {};
async function user(uid, { provider = 'google.com', age = 0 } = {}) {
  created.set(uid, NOW - age);
  users[uid] = await idToken(uid, provider);
  return users[uid];
}

/* ---------- promo codes ---------- */
{
  const a = await user('ua'), b = await user('ub'), c = await user('uc'), anon = await user('uanon', { provider: 'anonymous' });
  let r = await call('promo-redeem', { code: 'TESTCODE1' }, { token: anon });
  ok(r.status === 403 && r.j.error === 'login_required', 'anonymous session cannot redeem');
  r = await call('promo-redeem', { code: 'TESTCODE1' });
  ok(r.status === 401, 'no token → 401');
  r = await call('promo-redeem', { code: 'NOPE123' }, { token: a });
  ok(r.status === 404 && r.j.error === 'invalid_code', 'unknown code → invalid_code');
  r = await call('promo-redeem', { code: '<script>' }, { token: a });
  ok(r.status === 404 && r.j.error === 'invalid_code', 'malformed code → invalid_code');
  let e = await tiers(a);
  ok(e.tiers.pro === 0, 'no pro before redeeming');
  r = await call('promo-redeem', { code: '  testcode1 ' }, { token: a });
  ok(r.status === 200 && r.j.ok && r.j.tier === 'pro' && r.j.lifetime === true, 'TESTCODE1 (lower case, spaces) → lifetime pro');
  e = await tiers(a);
  ok(e.tiers.pro > Date.now(), '/v1/entitlements reports pro after the code');
  r = await call('promo-status', {}, { token: a });
  ok(r.status === 200 && r.j.lifetimePro === true, 'promo-status: lifetimePro');
  r = await call('promo-redeem', { code: 'TESTCODE1' }, { token: a });
  ok(r.status === 200 && r.j.already === true, 'same account again → ok, already (idempotent)');
  r = await call('promo-redeem', { code: 'TESTCODE1' }, { token: b });
  ok(r.status === 409 && r.j.error === 'code_used', 'second account → code_used');
  r = await call('promo-redeem', { code: 'Testcode1' }, { token: c });
  ok(r.status === 409 && r.j.error === 'code_used', 'third account, other case → code_used');
  ok(DB.raw.prepare("SELECT uses FROM promo_codes WHERE label = 'lifetime pro #1'").get().uses === 1, 'use count stays 1');
  r = await call('promo-redeem', { code: 'TESTCODE2' }, { token: a });
  ok(r.status === 409 && r.j.error === 'already_lifetime', 'an account with lifetime pro can not use up the other code');
  r = await call('promo-redeem', { code: 'testcode2' }, { token: b });
  ok(r.status === 200 && r.j.lifetime, 'TESTCODE2 → account b');
  r = await call('promo-redeem', { code: 'TESTCODE2' }, { token: c });
  ok(r.status === 409 && r.j.error === 'code_used', 'TESTCODE2 single use');
  ok(DB.raw.prepare('SELECT COUNT(*) AS n FROM promo_redemptions').get().n === 2, 'two redemptions in total');
  // a RevenueCat re-sync can drop the mirrored entitlement row: promo-status puts it back
  DB.raw.prepare("DELETE FROM entitlements WHERE user_id = 'ua'").run();
  r = await call('promo-status', {}, { token: a });
  const mirror = DB.raw.prepare("SELECT expires_at, store FROM entitlements WHERE user_id = 'ua' AND entitlement = 'pro'").get();
  ok(r.j.lifetimePro && mirror && mirror.expires_at == null && mirror.store === 'promo' && (await tiers(a)).tiers.pro > Date.now(), 'promo-status restores the mirrored entitlement');
  r = await call('promo-status', {}, { token: anon });
  ok(r.status === 200 && r.j.signedIn === false && r.j.lifetimePro === false, 'promo-status for an anonymous session');
  // codes are not in the client or in plain text in the database
  ok(!DB.raw.prepare("SELECT 1 FROM promo_codes WHERE code_hash LIKE '%TESTCODE1%' OR label LIKE '%TESTCODE1%'").get(), 'code not stored in plain text');
  // rate limit: 8 attempts per hour per account
  const d = await user('ud');
  let last = null;
  for (let i = 0; i < 9; i++) last = await call('promo-redeem', { code: 'WRONG' + i }, { token: d });
  ok(last.status === 429 && last.j.error === 'rate_limited', 'rate limit per account (9th try → 429)');
  // … and per IP across accounts
  let ipHit = null;
  for (let i = 0; i < 31; i++) { const tk = await user('ip' + i); ipHit = await call('promo-redeem', { code: 'WRONGX' }, { token: tk, ip: '198.51.100.7' }); }
  ok(ipHit.status === 429, 'rate limit per IP (31st try → 429)');
}

/* ---------- invites ---------- */
{
  const inv = await user('inviter');
  let r = await call('invite-get', {}, { token: inv });
  ok(r.status === 200 && /^[A-Z2-9]{8}$/.test(r.j.code) && r.j.invited === 0 && r.j.max === 5 && r.j.perInvite === 5, "invite-get: code, 0/5, 5 per friend");
  const code = r.j.code;
  r = await call('invite-get', {}, { token: inv });
  ok(r.j.code === code, 'same code every time');
  r = await call('invite-claim', { code }, { token: inv });
  ok(r.status === 409 && r.j.error === 'self_invite', 'self-invite refused');
  const anon = await user('anonfriend', { provider: 'anonymous' });
  r = await call('invite-claim', { code }, { token: anon });
  ok(r.status === 403 && r.j.error === 'login_required', 'anonymous session refused');
  r = await call('invite-claim', { code: 'ZZZZZZZZ' }, { token: await user('fx') });
  ok(r.status === 404 && r.j.error === 'invalid_invite', 'unknown invite code');
  const old = await user('oldfriend', { age: 30 * 86400000 });
  r = await call('invite-claim', { code }, { token: old });
  ok(r.status === 409 && r.j.error === 'not_new', 'an existing (30-day-old) account is not counted');
  for (let i = 1; i <= 5; i++) {
    const f = await user('friend' + i, { age: 60000 });
    r = await call('invite-claim', { code: code.toLowerCase() }, { token: f });
    ok(r.status === 200 && r.j.credited === 5, `friend ${i} counted`);
    ok(bal('friend' + i) === 5, `friend ${i} got 5`);
  }
  ok(bal('inviter') === 25, 'inviter got 5 × 5');
  r = await call('invite-claim', { code }, { token: users.friend1 });
  ok(r.status === 409 && r.j.error === 'already_claimed', 'double count refused');
  ok(bal('inviter') === 25 && bal('friend1') === 5, 'no extra credit on the double claim');
  const f6 = await user('friend6');
  r = await call('invite-claim', { code }, { token: f6 });
  ok(r.status === 409 && r.j.error === 'invite_full', '6th friend not credited (invite_full)');
  ok(bal('inviter') === 25 && bal('friend6') === 0, 'no credit for the 6th friend or the inviter');
  r = await call('invite-get', {}, { token: inv });
  ok(r.j.invited === 5 && r.j.earned === 25, 'invite-get: 5/5, 25 earned');
  // a friend counted for one inviter can't be counted again for another
  const inv2 = await user('inviter2');
  const code2 = (await call('invite-get', {}, { token: inv2 })).j.code;
  r = await call('invite-claim', { code: code2 }, { token: users.friend2 });
  ok(r.status === 409 && r.j.error === 'already_claimed', 'one invite per new account');
  // a friend with history here (e.g. a ledger row) is not new, even without the service account
  const noSA = Object.assign({}, env, { FIREBASE_SA_EMAIL: '', FIREBASE_SA_PRIVATE_KEY: '' });
  const before = lookups;
  const f7 = await user('friend7');
  DB.raw.prepare("INSERT INTO ledger (id, uid, kind, bucket, amount, test, memo, created_at) VALUES ('l_x', 'friend7', 'adjust', 'balance', 0, 1, '', 1)").run();
  r = await call('invite-claim', { code: code2 }, { token: f7, e: noSA });
  ok(r.status === 409 && r.j.error === 'not_new' && lookups === before, 'without the service account: history → not new');
  const f8 = await user('friend8', { age: 400 * 86400000 });
  r = await call('invite-claim', { code: code2 }, { token: f8, e: noSA });
  ok(r.status === 200, 'without the service account: no history → counted');
  // ledger rows
  const rows = DB.raw.prepare("SELECT kind, memo, amount FROM ledger WHERE uid = 'inviter'").all();
  ok(rows.length === 5 && rows.every((x) => x.kind === 'adjust' && x.memo === 'invite' && x.amount === 5), 'inviter ledger: 5 × adjust/invite');
  const w = await call('wallet-get', {}, { token: users.friend3 });
  ok(w.status === 200 && w.j.balance === 5 && w.j.history[0].memo === 'invite_welcome', 'friend sees the welcome credit in wallet-get');
  r = await call('invite-claim', { code: code2 }, { token: await user('friend9'), e: Object.assign({}, env, { INVITES_ENABLED: 'false' }) });
  ok(r.status === 403 && r.j.error === 'invites_off', 'INVITES_ENABLED=false turns claims off');
}

/* ---------- 광고성 정보 수신 동의 ---------- */
{
  const m = DB.raw.prepare("SELECT channel, opt_in FROM marketing_consents WHERE uid = 'old1' ORDER BY channel").all();
  ok(m.length === 2 && m.every((x) => x.opt_in === 1), 'old single marketing flag migrated to sms + email');
  const u = await user('cons');
  let r = await call('consent-get', {}, { token: u });
  ok(r.status === 200 && r.j.sms.on === false && r.j.email.on === false && r.j.asked === false, 'both off by default, not asked yet');
  r = await call('consent-set', { sms: false, email: true }, { token: u });
  ok(r.j.sms.on === false && r.j.email.on === true && r.j.sms.at && r.j.email.at && r.j.asked, 'email on, sms off (both answers recorded with a time)');
  const at = r.j.email.at;
  const p = DB.raw.prepare("SELECT marketing_opt_in FROM profiles WHERE uid = 'cons'").get();
  ok(p && p.marketing_opt_in === 1, 'old flag kept in step (any consent)');
  await new Promise((res) => setTimeout(res, 5));
  r = await call('consent-set', { email: true }, { token: u });
  ok(r.j.email.at === at, 'unchanged answer keeps its time');
  r = await call('consent-set', { email: false }, { token: u });
  ok(r.j.email.on === false && r.j.email.at > at, 'withdrawing is one call, with a new time');
  ok(DB.raw.prepare("SELECT marketing_opt_in FROM profiles WHERE uid = 'cons'").get().marketing_opt_in === 0, 'old flag off');
  r = await call('consent-set', { sms: 'yes' }, { token: u });
  ok(r.status === 400, 'non-boolean refused');
  r = await call('consent-get', {}, { token: await user('cons-anon', { provider: 'anonymous' }) });
  ok(r.status === 403, 'anonymous: no consent record');
}

/* ---------- account deletion ---------- */
{
  const tok = users.ua;
  const r = await call('delete-account', { confirm: 'DELETE' }, { token: tok });
  ok(r.status === 200, 'delete-account works with promo module');
  ok(!DB.raw.prepare("SELECT 1 FROM promo_redemptions WHERE uid = 'ua'").get() && DB.raw.prepare("SELECT COUNT(*) AS n FROM promo_redemptions").get().n === 2, 'redemption kept under a pseudonym (code stays used)');
  const r2 = await call('promo-redeem', { code: 'TESTCODE1' }, { token: await user('ua2') });
  ok(r2.status === 409 && r2.j.error === 'code_used', 'code still used after the account is deleted');
  const h = await worker.fetch(new Request('https://api.example.workers.dev/health'), env);
  const hj = await h.json();
  ok(hj.promo === true && hj.invites === true, '/health lists promo + invites');
}

console.log(fails ? `${fails} FAILED, ${passes} passed` : `all ${passes} promo tests passed`);
process.exit(fails ? 1 : 0);
