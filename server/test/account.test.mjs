// Offline tests for 내 계정 (account.js: 한 번만 등록, E.164 phone numbers) and 생일 Moments (birthday.js) via the real Worker.
// D1 = node:sqlite with the real migrations; Google (x509 certs, service-account token, accounts:lookup) = a fake fetch.
// Run: node --no-warnings test/account.test.mjs
import { DatabaseSync } from 'node:sqlite';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, readdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import worker, { daily } from '../src/index.js';
import * as bday from '../src/birthday.js';
import { _test as acct } from '../src/account.js';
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
// a birthday saved before migration 0009 gets birthday_set_at = its profile's updated_at
const DB = (() => {
  const dir = join(here, '..', 'migrations');
  const db = new DatabaseSync(':memory:');
  const files = readdirSync(dir).filter((x) => /^\d+_.*\.sql$/.test(x)).sort();
  for (const f of files) {
    if (f.startsWith('0009_')) db.exec("INSERT INTO profiles (uid, display_name, birthday, created_at, updated_at) VALUES ('old1', '옛 이름', '1990-05-05', 1, 1700000000000)");
    db.exec(readFileSync(join(dir, f), 'utf8'));
  }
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


const DAY = 86400000;
const ledger = (uid) => DB.raw.prepare("SELECT * FROM ledger WHERE uid = ? AND memo = 'birthday' ORDER BY created_at").all(uid);
const grants = (uid) => DB.raw.prepare('SELECT * FROM birthday_grants WHERE uid = ? ORDER BY year').all(uid);
const setBday = (uid, birthday, setAt) => { DB.raw.prepare("INSERT INTO profiles (uid, created_at, updated_at) VALUES (?, 1, 1) ON CONFLICT (uid) DO NOTHING").run(uid); DB.raw.prepare('UPDATE profiles SET birthday = ?, birthday_set_at = ? WHERE uid = ?').run(birthday, setAt, uid); };
const md = (t) => new Date(t).toISOString().slice(5, 10);
const iso = (y, m, d) => Date.UTC(y, m - 1, d, 12);

/* ---------- migration ---------- */
{
  const r = DB.raw.prepare("SELECT birthday_set_at FROM profiles WHERE uid = 'old1'").get();
  ok(r && r.birthday_set_at === 1700000000000, 'migration 0009: an existing birthday gets birthday_set_at = updated_at');
}

/* ---------- E.164 phone numbers ---------- */
{
  const P = acct.cleanPhone;
  const good = [['+82 10-1234-5678', '+821012345678'], ['+82 010-1234-5678', '+821012345678'], ['+1 (412) 555-0123', '+14125550123'],
    ['+44 07911 123456', '+447911123456'], ['+39 06 6982 1234', '+390669821234'], ['+86 138 0013 8000', '+8613800138000'],
    ['+1264 235 1234', '+12642351234'], ['+376 312345', '+376312345'], ['+290 22222', '+29022222'], ['+998 90 123 45 67', '+998901234567'],
    ['010-1234-5678', '01012345678'], ['', '']];
  for (const [i, o] of good) { let v; try { v = P(i); } catch (e) { v = 'ERR ' + e.code; } ok(v === o, `phone ${JSON.stringify(i)} → ${o} (got ${v})`); }
  const bad = ['+0 1234567', '+999 1234567', '+82 12', '+1 23', '+82 1234567890123456', '12', 'abc', '+82 10 1234 5678 ext 9', '++821012345678', '+82+1012345678', '+ 1'];
  for (const i of bad) { let c = null; try { P(i); } catch (e) { c = e.code; } ok(c === 'bad_phone', 'phone rejected: ' + JSON.stringify(i)); }
  const tok = await user('ph1');
  let r = await call('profile-update', { phone: '+82 10-9876-5432' }, { token: tok });
  ok(r.status === 200 && r.j.profile.phone === '+821098765432', 'profile-update stores E.164');
  r = await call('profile-update', { phone: '+1 412 555 0199' }, { token: tok });
  ok(r.status === 200 && r.j.profile.phone === '+14125550199', 'phone can be changed (not locked)');
  r = await call('profile-update', { phone: '+999 1234567' }, { token: tok });
  ok(r.status === 400 && r.j.error === 'bad_phone', 'profile-update: unknown country code → bad_phone');
  r = await call('profile-update', { phone: '' }, { token: tok });
  ok(r.status === 200 && r.j.profile.phone === '', 'phone can be removed');
}

/* ---------- name / birthday / contact e-mail: saved once ---------- */
{
  const tok = await user('lk1');
  let r = await call('profile-get', {}, { token: tok });
  ok(r.status === 200 && r.j.profile.locked && !r.j.profile.locked.name && !r.j.profile.locked.birthday && !r.j.profile.locked.contactEmail, 'new profile: nothing locked');
  ok(!('bio' in r.j.profile), 'profile view has no bio');
  r = await call('profile-update', { name: '', birthday: '', contactEmail: '' }, { token: tok });
  ok(r.status === 200 && r.j.profile.name === '' && !r.j.profile.locked.name, 'empty values save nothing and lock nothing');
  r = await call('profile-update', { name: '  호연 ', contactEmail: 'me@example.com', bio: '소개' }, { token: tok });
  ok(r.status === 200 && r.j.profile.name === '호연' && r.j.profile.contactEmail === 'me@example.com' && r.j.profile.locked.name && r.j.profile.locked.contactEmail && !r.j.profile.locked.birthday, 'first save of name + e-mail locks them');
  ok(DB.raw.prepare("SELECT bio FROM profiles WHERE uid = 'lk1'").get().bio === '', 'a sent bio is ignored');
  r = await call('profile-update', { name: '다른 이름' }, { token: tok });
  ok(r.status === 409 && r.j.error === 'locked' && JSON.stringify(r.j.fields) === '["name"]', 'changing a saved name → 409 locked');
  r = await call('profile-update', { name: '' }, { token: tok });
  ok(r.status === 409 && r.j.error === 'locked', 'clearing a saved name → 409 locked');
  r = await call('profile-update', { contactEmail: 'other@example.com', phone: '+82 10 1111 2222' }, { token: tok });
  ok(r.status === 409 && r.j.error === 'locked' && JSON.stringify(r.j.fields) === '["contactEmail"]', 'changing a saved e-mail → 409 locked');
  ok(DB.raw.prepare("SELECT phone FROM profiles WHERE uid = 'lk1'").get().phone === '', 'a refused update changes nothing else');
  r = await call('profile-update', { name: '호연', contactEmail: 'me@example.com', phone: '+82 10 1111 2222' }, { token: tok });
  ok(r.status === 200 && r.j.profile.phone === '+821011112222' && r.j.profile.name === '호연', 'sending the same locked values again is fine');
  const t0 = Date.now();
  r = await call('profile-update', { birthday: '2000-01-02' }, { token: tok });
  const row = DB.raw.prepare("SELECT birthday, birthday_set_at FROM profiles WHERE uid = 'lk1'").get();
  ok(r.status === 200 && r.j.profile.birthday === '2000-01-02' && r.j.profile.locked.birthday && row.birthday_set_at >= t0, 'first birthday save records birthday_set_at');
  r = await call('profile-update', { birthday: '2000-01-03' }, { token: tok });
  ok(r.status === 409 && r.j.error === 'locked' && JSON.stringify(r.j.fields) === '["birthday"]', 'changing a saved birthday → 409 locked');
  r = await call('profile-update', { birthday: '' }, { token: tok });
  ok(r.status === 409, 'clearing a saved birthday → 409 locked');
  r = await call('profile-update', { birthday: '2000-01-02' }, { token: tok });
  ok(r.status === 200 && DB.raw.prepare("SELECT birthday_set_at FROM profiles WHERE uid = 'lk1'").get().birthday_set_at === row.birthday_set_at, 'same birthday again keeps birthday_set_at');
  r = await call('profile-update', { sellerName: '판매자 하나', sellerAgree: true }, { token: tok });
  ok(r.status === 200 && r.j.profile.sellerName === '판매자 하나' && r.j.profile.name === '호연', 'seller name is separate and still saves');
  r = await call('profile-update', { sellerName: '판매자 둘' }, { token: tok });
  ok(r.status === 200 && r.j.profile.sellerName === '판매자 둘', 'seller name can still be changed');
  // an old bio is cleared on the next save
  DB.raw.prepare("UPDATE profiles SET bio = '옛 소개' WHERE uid = 'lk1'").run();
  await call('profile-update', { marketing: true }, { token: tok });
  ok(DB.raw.prepare("SELECT bio FROM profiles WHERE uid = 'lk1'").get().bio === '', 'an old bio is cleared on the next save');
}

/* ---------- 생일 Moments: dates ---------- */
{
  const { mdsFor, isBirthdayOn, birthdayNear } = bday._test;
  ok(JSON.stringify(mdsFor({ y: 2027, m: 2, d: 28 })) === '["02-28","02-29"]', 'Feb 28 of a common year also celebrates Feb 29');
  ok(JSON.stringify(mdsFor({ y: 2028, m: 2, d: 28 })) === '["02-28"]', 'Feb 28 of a leap year: only Feb 28');
  ok(isBirthdayOn('2000-02-29', { y: 2028, m: 2, d: 29 }) && !isBirthdayOn('2000-02-29', { y: 2028, m: 2, d: 28 }), 'leap year: Feb 29 birthday on Feb 29');
  ok(isBirthdayOn('2000-02-29', { y: 2100, m: 2, d: 28 }), '2100 is not a leap year: Feb 29 birthday on Feb 28');
  ok(!isBirthdayOn('2027-03-01', { y: 2027, m: 3, d: 1 }), 'no gift on the day of birth itself');
  const D = birthdayNear('1999-12-31', iso(2027, 1, 1));
  ok(D && D.y === 2026 && D.m === 12 && D.d === 31, 'Dec 31 birthday seen on Jan 1 (UTC) counts for the old year');
  ok(birthdayNear('1999-06-10', iso(2027, 6, 9)) && birthdayNear('1999-06-10', iso(2027, 6, 11)) && !birthdayNear('1999-06-10', iso(2027, 6, 12)), '±1 day around the birthday, not more');
}

/* ---------- 생일 Moments: grant on open, once a year, 30-day rule ---------- */
{
  const NOWT = Date.now();
  const today = md(NOWT);
  const tok = await user('bd1');
  setBday('bd1', '1995-' + today, NOWT - 40 * DAY);
  let r = await call('birthday-check', {}, { token: tok });
  ok(r.status === 200 && r.j.birthday.on && r.j.birthday.eligible && r.j.birthday.justGranted && r.j.birthday.credits === 5, 'birthday today → 5 Moments on open');
  ok(bal('bd1') === 5, 'wallet balance +5');
  const L = ledger('bd1');
  ok(L.length === 1 && L[0].kind === 'adjust' && L[0].amount === 5 && L[0].balance_after === 5 && L[0].idem.startsWith('birthday:') && L[0].test === 1, 'one ledger row (adjust, memo birthday, balance_after, test mode)');
  ok(r.j.birthday.granted && r.j.birthday.granted.credits === 5 && r.j.birthday.granted.seen === false, 'grant reported, not seen yet');
  r = await call('birthday-check', {}, { token: tok });
  ok(r.status === 200 && !r.j.birthday.justGranted && bal('bd1') === 5 && ledger('bd1').length === 1, 'second open the same day: nothing more');
  r = await call('profile-get', {}, { token: tok });
  ok(r.status === 200 && r.j.birthday && !r.j.birthday.justGranted && bal('bd1') === 5, 'profile-get: same status, no second grant');
  const y = r.j.birthday.granted.year;
  r = await call('birthday-check', { seen: y }, { token: tok });
  ok(r.status === 200 && r.j.birthday.granted.seen === true, 'seen marks the toast as shown');
  r = await call('birthday-check', { seen: 'x' }, { token: tok });
  ok(r.status === 400, 'seen must be a year');
  r = await call('wallet-get', {}, { token: tok });
  ok(r.status === 200 && r.j.history.some((x) => x.memo === 'birthday' && x.amount === 5), 'wallet-get history shows the birthday row');
  ok(await bday.cron(env, NOWT) === 0 && bal('bd1') === 5, 'cron the same day: no second grant');
  // a different time later the same year (lazy, ±1 day) — still once a year
  await bday.check(env, 'bd1', undefined, NOWT + DAY);
  ok(bal('bd1') === 5 && grants('bd1').length === 1, 'not twice in a year');
  // next year: again
  const nextYear = NOWT + 365 * DAY + (bday._test.isLeap(new Date(NOWT).getUTCFullYear() + 1) ? DAY : 0);
  const D2 = bday._test.birthdayNear('1995-' + today, nextYear);
  if (D2) { await bday.check(env, 'bd1', undefined, nextYear); ok(bal('bd1') === 10 && grants('bd1').length === 2, 'next year: 5 more'); }

  // 30-day rule
  const tok2 = await user('bd2');
  setBday('bd2', '1995-' + today, NOWT - 29 * DAY);
  r = await call('birthday-check', {}, { token: tok2 });
  ok(r.status === 200 && r.j.birthday.on && !r.j.birthday.eligible && !r.j.birthday.justGranted && bal('bd2') === 0, 'birthday saved 29 days ago: no gift yet');
  ok(r.j.birthday.eligibleFrom === NOWT - 29 * DAY + 30 * DAY, 'eligibleFrom = saved + 30 days');
  setBday('bd2', '1995-' + today, null);
  r = await call('birthday-check', {}, { token: tok2 });
  ok(!r.j.birthday.eligible && bal('bd2') === 0, 'no birthday_set_at: no gift');
  // through the real profile-update: the birthday just saved can't earn a gift today
  const tok3 = await user('bd3');
  r = await call('profile-update', { birthday: '1995-' + today }, { token: tok3 });
  ok(r.status === 200, 'saving today as birthday');
  r = await call('profile-get', {}, { token: tok3 });
  ok(r.j.birthday.on && !r.j.birthday.eligible && bal('bd3') === 0, 'birthday saved today: no gift (30-day rule)');
  // not the birthday
  const tok4 = await user('bd4');
  setBday('bd4', '1995-' + md(NOWT + 10 * DAY), NOWT - 400 * DAY);
  r = await call('birthday-check', {}, { token: tok4 });
  ok(!r.j.birthday.on && !r.j.birthday.justGranted && bal('bd4') === 0, 'not the birthday: nothing');
  r = await call('birthday-check', {}, { token: await user('bd5') });
  ok(r.status === 200 && !r.j.birthday.on && r.j.birthday.granted === null, 'no profile: plain status');
  r = await call('birthday-check', {}, { token: await user('bdanon', { provider: 'anonymous' }) });
  ok(r.status === 403, 'anonymous session: 403');
}

/* ---------- 생일 Moments: daily cron ---------- */
{
  const T1 = iso(2027, 3, 15);
  const set = T1 - 60 * DAY;
  for (let i = 0; i < 7; i++) setBday('cr' + i, '1990-03-15', set);
  setBday('cr-new', '1990-03-15', T1 - 5 * DAY);         // saved 5 days ago
  setBday('cr-other', '1990-03-16', set);                 // tomorrow
  setBday('cr-born', '2027-03-15', set);                  // born that day
  DB.raw.prepare("INSERT INTO wallets (uid, balance, earned, updated_at) VALUES ('cr0', 7, 0, 1)").run();
  const n = await bday.cron(env, T1);
  ok(n === 7, 'cron grants the 7 eligible birthdays (got ' + n + ')');
  ok([0, 1, 2, 3, 4, 5, 6].every((i) => grants('cr' + i).length === 1 && ledger('cr' + i).length === 1), 'one grant + one ledger row each');
  ok(bal('cr0') === 12 && bal('cr1') === 5 && ledger('cr0')[0].balance_after === 12 && ledger('cr1')[0].balance_after === 5, 'balances and balance_after right (existing wallet + new wallet)');
  ok(bal('cr-new') === 0 && bal('cr-other') === 0 && bal('cr-born') === 0, 'cron skips: saved < 30 days, other day, day of birth');
  ok(await bday.cron(env, T1 + 3600000) === 0 && bal('cr1') === 5, 'cron twice the same day: nothing more');
  await bday.check(env, 'cr1', undefined, T1 + 2 * 3600000);
  ok(bal('cr1') === 5 && grants('cr1').length === 1, 'open after the cron: nothing more');
  // pages: more accounts than one page
  const many = bday.PAGE + 3;
  const ins = DB.raw.prepare("INSERT INTO profiles (uid, birthday, birthday_set_at, created_at, updated_at) VALUES (?, '1991-07-04', ?, 1, 1)");
  for (let i = 0; i < many; i++) ins.run('pg' + String(i).padStart(4, '0'), set);
  const T2 = iso(2027, 7, 4);
  ok(await bday.cron(env, T2) === many, 'cron pages through ' + many + ' birthdays');
  ok(DB.raw.prepare("SELECT COUNT(*) AS n FROM ledger WHERE memo = 'birthday' AND idem = 'birthday:2027' AND uid LIKE 'pg%'").get().n === many &&
    DB.raw.prepare("SELECT COUNT(*) AS n FROM wallets WHERE uid LIKE 'pg%' AND balance = 5").get().n === many, 'every paged account credited once');
  // Feb 29
  setBday('lp1', '2000-02-29', set);
  ok(await bday.cron(env, iso(2027, 2, 27)) === 0 && bal('lp1') === 0, 'Feb 29 birthday: nothing on Feb 27');
  ok(await bday.cron(env, iso(2027, 2, 28)) >= 1 && bal('lp1') === 5, 'Feb 29 birthday: granted on Feb 28 in a common year');
  ok(await bday.cron(env, iso(2027, 3, 1)) === 0 && bal('lp1') === 5, '…and not again on Mar 1');
  setBday('lp2', '2000-02-29', iso(2027, 1, 1));
  ok((await bday.cron(env, iso(2028, 2, 28))) === 0 && bal('lp2') === 0, 'leap year: not on Feb 28');
  await bday.cron(env, iso(2028, 2, 29));
  ok(bal('lp2') === 5, 'leap year: on Feb 29');
  // the scheduled handler runs it (housekeeping first)
  let waited = null;
  setBday('sch1', '1990-' + md(Date.now()), Date.now() - 90 * DAY);
  await worker.scheduled({ cron: '0 4 * * *' }, env, { waitUntil: (p) => { waited = p; } });
  await waited;
  ok(bal('sch1') === 5, 'scheduled() → daily(): birthday cron ran');
  ok(typeof daily === 'function', 'daily exported');
}

/* ---------- account deletion ---------- */
{
  const tok = users.bd1;
  const r = await call('delete-account', { confirm: 'DELETE' }, { token: tok });
  ok(r.status === 200, 'delete-account works with the birthday module');
  ok(!DB.raw.prepare("SELECT 1 FROM profiles WHERE uid = 'bd1'").get() && grants('bd1').length === 0 && ledger('bd1').length === 0, 'profile + birthday markers removed, ledger rows under a pseudonym');
  ok(DB.raw.prepare("SELECT COUNT(*) AS n FROM ledger WHERE uid LIKE 'del_%' AND memo = 'birthday'").get().n >= 1, 'birthday ledger rows kept (pseudonym)');
  const h = await worker.fetch(new Request('https://api.example.workers.dev/health'), env);
  ok((await h.json()).birthday === true, '/health lists birthday');
}

console.log(fails ? `${fails} FAILED, ${passes} passed` : `all ${passes} account tests passed`);
process.exit(fails ? 1 : 0);
