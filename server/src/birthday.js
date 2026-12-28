// Moment Cut · 생일 Moments (Spencer, 2026-12-28: "생일이 되면, 자동으로 생일 기념 5 모먼트가 지급되도록 해줘").
// Main D1 database (migration 0009_birthday_once.sql).
//
//   POST /v1/birthday-check  { seen?: year }   real account → { birthday: { credits, on, eligible, eligibleFrom, granted, justGranted } }
//   profile-get answers carry the same { birthday } object (account.js profileGetHooks).
//   cron(env) runs from the Worker's daily trigger (index.js scheduled, wrangler.toml crons "0 4 * * *").
//
// Rules:
//   - Each year on the user's birthday, BIRTHDAY_CREDITS (5) Moments are added to their balance, once: one row per
//     (uid, year) in birthday_grants (PRIMARY KEY), written in the same D1 batch (one transaction) as the wallet update and
//     the ledger row (kind 'adjust', memo 'birthday', idem 'birthday:<year>'), the same way as the invite credit (promo.js).
//   - 29 February birthdays get them on 28 February in common years.
//   - The daily cron grants everyone whose birthday is today (UTC), in pages of PAGE accounts. An app open (profile-get,
//     birthday-check) also grants when today is the birthday in UTC or one day either side (time zones), so the gift shows
//     on the day even before the cron. The year of a grant is the year of that birthday date.
//   - The birthday must have been saved at least MIN_DAYS (30) days earlier (birthday_set_at). It can't be changed once
//     saved (account.js), so the gift can't be moved around the calendar.
//   - Like every Moment: no cash value, not refundable, not transferable (terms.html). Amount is a code constant (no
//     wrangler.toml var: the free plan's var budget is nearly used up).
import { HttpError, log, now } from './util.js';
import { limitBy } from './limits.js';
import { getProfile, profileGetHooks, realUser } from './account.js';
import { ensureWallet, isConstraint, isTest, ledgerRow } from './wallet.js';

const DAY = 86400000;
export const BIRTHDAY_CREDITS = 5;            // 5 Moments = $5 (1 Moment = $1)
export const MIN_DAYS = 30;
export const PAGE = 500;
const MAX_PAGES = 20;
export const LIMITS = { birthdayCheck: { user: [60, 600] } };

/* ---------- dates (UTC) ---------- */
const pad = (n) => String(n).padStart(2, '0');
export const isLeap = (y) => (y % 4 === 0 && y % 100 !== 0) || y % 400 === 0;
export function ymdUTC(t) { const d = new Date(t); return { y: d.getUTCFullYear(), m: d.getUTCMonth() + 1, d: d.getUTCDate() }; }
// The month-days celebrated on date D: its own, and 02-29 on 28 February of a common year.
export function mdsFor(D) {
  const md = pad(D.m) + '-' + pad(D.d);
  return D.m === 2 && D.d === 28 && !isLeap(D.y) ? [md, '02-29'] : [md];
}
export function isBirthdayOn(birthday, D) {
  if (typeof birthday !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(birthday)) return false;
  return +birthday.slice(0, 4) < D.y && mdsFor(D).includes(birthday.slice(5));
}
// The birthday date that time t falls on, in UTC or a day either side (the user's own time zone); null otherwise.
export function birthdayNear(birthday, t) {
  for (const off of [0, -1, 1]) { const D = ymdUTC(t + off * DAY); if (isBirthdayOn(birthday, D)) return D; }
  return null;
}
const eligibleFrom = (p) => (p && p.birthday && p.birthday_set_at != null ? p.birthday_set_at + MIN_DAYS * DAY : null);

/* ---------- grants ---------- */
// One account, one birthday: true when this call gave the Moments, false when that year was already given.
export async function grantOne(env, uid, D, t, run) {
  const credits = BIRTHDAY_CREDITS;
  try {
    await env.DB.batch([
      env.DB.prepare('INSERT INTO birthday_grants (uid, year, credits, granted_at, run) VALUES (?, ?, ?, ?, ?)').bind(uid, D.y, credits, t, run),
      ensureWallet(env, uid, t),
      env.DB.prepare('UPDATE wallets SET balance = balance + ?, updated_at = ? WHERE uid = ?').bind(credits, t, uid),
      ledgerRow(env, { uid, kind: 'adjust', bucket: 'balance', amount: credits, ref: 'bday:' + D.y, idem: 'birthday:' + D.y, memo: 'birthday', t })
    ]);
  } catch (e) {
    if (isConstraint(e)) return false;
    throw e;
  }
  log('birthday', 'granted', { credits, via: run.split(':')[0], test: isTest(env) });
  return true;
}

// Status for the app; grants first when today (±1 day) is the birthday. p = the profile row (or null to read it).
export async function check(env, uid, p, t = now()) {
  if (p === undefined) p = await getProfile(env, uid);
  const out = { credits: BIRTHDAY_CREDITS, on: false, eligible: false, eligibleFrom: eligibleFrom(p), granted: null, justGranted: false };
  if (!p || !p.birthday) return out;
  const D = birthdayNear(p.birthday, t);
  out.on = !!D;
  out.eligible = out.eligibleFrom != null && t >= out.eligibleFrom;
  if (D && out.eligible) out.justGranted = await grantOne(env, uid, D, t, 'open:' + D.y);
  const g = await env.DB.prepare('SELECT year, credits, granted_at, seen_at FROM birthday_grants WHERE uid = ? ORDER BY year DESC LIMIT 1').bind(uid).first();
  // the latest grant, while it is recent (the toast "생일 축하 Moments" is for the days around the birthday)
  if (g && t - g.granted_at < 7 * DAY) out.granted = { year: g.year, credits: g.credits, at: g.granted_at, seen: g.seen_at != null };
  return out;
}

// Daily cron: everyone whose birthday is today (UTC), set-based, PAGE accounts per D1 batch (one transaction each).
export async function cron(env, t = now()) {
  const D = ymdUTC(t), mds = mdsFor(D), credits = BIRTHDAY_CREDITS, test = isTest(env) ? 1 : 0;
  const base = 'cron:' + D.y + pad(D.m) + pad(D.d) + ':' + t;
  const inList = mds.map(() => '?').join(', ');
  let total = 0;
  for (let page = 0; page < MAX_PAGES; page++) {
    const run = base + ':' + page;
    const res = await env.DB.batch([
      env.DB.prepare(`INSERT INTO birthday_grants (uid, year, credits, granted_at, run)
        SELECT p.uid, ?, ?, ?, ? FROM profiles p
        WHERE p.birthday != '' AND substr(p.birthday, 6, 5) IN (${inList})
          AND CAST(substr(p.birthday, 1, 4) AS INTEGER) < ?
          AND p.birthday_set_at IS NOT NULL AND p.birthday_set_at <= ?
          AND NOT EXISTS (SELECT 1 FROM birthday_grants g WHERE g.uid = p.uid AND g.year = ?)
          AND NOT EXISTS (SELECT 1 FROM ledger l WHERE l.uid = p.uid AND l.idem = ?)
        ORDER BY p.uid LIMIT ?`)
        .bind(D.y, credits, t, run, ...mds, D.y, t - MIN_DAYS * DAY, D.y, 'birthday:' + D.y, PAGE),
      env.DB.prepare('INSERT INTO wallets (uid, balance, earned, updated_at) SELECT uid, 0, 0, ? FROM birthday_grants WHERE run = ? ON CONFLICT (uid) DO NOTHING').bind(t, run),
      env.DB.prepare('UPDATE wallets SET balance = balance + ?, updated_at = ? WHERE uid IN (SELECT uid FROM birthday_grants WHERE run = ?)').bind(credits, t, run),
      // the same row ledgerRow (wallet.js) writes: balance_after read after the wallet UPDATE, in the same transaction
      env.DB.prepare(`INSERT INTO ledger (id, uid, kind, bucket, amount, balance_after, ref, idem, test, memo, created_at)
        SELECT 'l_' || lower(hex(randomblob(12))), g.uid, 'adjust', 'balance', g.credits, (SELECT balance FROM wallets w WHERE w.uid = g.uid),
          'bday:' || g.year, 'birthday:' || g.year, ?, 'birthday', ? FROM birthday_grants g WHERE g.run = ?`).bind(test, t, run)
    ]);
    const n = Number(res && res[0] && res[0].meta && res[0].meta.changes) || 0;
    total += n;
    if (n < PAGE) break;
  }
  if (total) log('birthday', 'cron', { granted: total, credits, test: !!test });
  return total;
}

/* ---------- routes ---------- */
async function birthdayCheck(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'birthdayCheck', who, LIMITS.birthdayCheck);
  if (body && body.seen != null) {
    const y = Number(body.seen);
    if (!Number.isInteger(y) || y < 2000 || y > 9999) throw new HttpError(400, 'bad_request', 'seen');
    await env.DB.prepare('UPDATE birthday_grants SET seen_at = ? WHERE uid = ? AND year = ? AND seen_at IS NULL').bind(now(), who.uid, y).run();
  }
  return { birthday: await check(env, who.uid) };
}
profileGetHooks.push(async (env, who, p) => ({ birthday: await check(env, who.uid, p || null) }));

export const routes = { 'birthday-check': { fn: birthdayCheck, auth: 'required' } };
export function health(env) { return { birthday: true }; }
// The ledger rows stay (wallet.js deleteUser gives them a pseudonym); the yearly markers go with the account.
export async function deleteUser(env, uid) {
  await env.DB.prepare('DELETE FROM birthday_grants WHERE uid = ?').bind(uid).run();
}
export const _test = { mdsFor, isBirthdayOn, birthdayNear, ymdUTC, isLeap };
