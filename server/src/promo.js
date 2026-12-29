// Moment Cut · 프로모 코드 · 친구 초대 · 광고성 정보 수신 동의. Main D1 database (migration 0007_promo_invite.sql).
//
//   POST /v1/promo-redeem   { code }       real account → { ok, grant:'pro_lifetime', tier:'pro', lifetime:true }
//   POST /v1/promo-status   {}             any session  → { signedIn, lifetimePro }
//   POST /v1/invite-get     {}             real account → { enabled, code, invited, max, perInvite, earned, mode }
//   POST /v1/invite-claim   { code }       real account → { ok, credited, inviterCredited }
//   POST /v1/consent-get    {}             real account → { sms:{on, at}, email:{on, at} }
//   POST /v1/consent-set    { sms?, email? } (booleans)  → { sms:{on, at}, email:{on, at} }
//
// Promo codes grant 프로 for life (the codes live only in the database; the owner adds them with
// scripts/add-promo-code.mjs, and neither a code nor its hash is in the repository). Each one can be redeemed exactly once in
// total, by one account (the first account keeps it). Codes are stored as sha256('mc-promo|' + CODE) and are checked only
// here; the app just sends what was typed (trimmed, case-insensitive). Attempts are rate-limited per account and per IP.
// The grant is kept in promo_redemptions (the source of truth) and mirrored into entitlements ('pro', no expiry) so
// /v1/entitlements (billing.js entitlementsFor) and paid rooms see it today; promo-status re-adds the mirror if a
// RevenueCat re-sync removed it (see /tmp/money-patches for the billing.js change that reads promo_redemptions directly).
//
// 친구 초대: every real account has one invite code (link ?invite=<code>). A NEW real account (Firebase account created
// within INVITE_NEW_DAYS, default 7; not anonymous; not the inviter) that signs in after opening the link claims it once:
// the inviter and the friend each get INVITE_CREDITS Moments (default 5: 1 Moment = $1, Spencer 2026-12-27). An inviter is credited for
// at most INVITE_MAX friends (default 5); after that the link gives nothing. Each account can be counted once, ever.
// Credits go through the wallet ledger (wallet.js ensureWallet / ledgerRow; kind 'adjust', memo 'invite' / 'invite_welcome').
//
// 광고성 정보 수신 동의 (정보통신망법 제50조): SMS and e-mail separately, both off until ticked, with the time of each change.
// The old single profiles.marketing_opt_in flag is kept in step (= SMS or e-mail) for older code. Nothing here sends marketing.
import { HttpError, isSet, log, now, randomBytes, sha256Hex } from './util.js';
import { limitBy } from './limits.js';
import { anonId, realUser } from './account.js';
import { ensureWallet, isConstraint, isTest, ledgerRow, mode } from './wallet.js';
import { googleAccessToken } from './jwt.js';

const DAY = 86400000;
export const LIMITS = {
  promoRedeem: { user: [8, 3600], ip: [30, 3600] },
  promoStatus: { user: [240, 600], ip: [600, 600] },
  inviteGet: { user: [120, 600] },
  inviteClaim: { user: [10, 86400], ip: [40, 3600] },
  consentGet: { user: [120, 600] },
  consentSet: { user: [60, 600] }
};

/* ---------- settings ---------- */
const num = (v, d, lo, hi) => { const n = Number(v); return v != null && String(v).trim() !== '' && Number.isFinite(n) ? Math.min(hi, Math.max(lo, Math.floor(n))) : d; };
export const inviteCredits = (env) => num(env.INVITE_CREDITS, 5, 0, 100000);     // 5 Moments = $5 (1 Moment = $1)
export const inviteMax = (env) => num(env.INVITE_MAX, 5, 0, 100);
const inviteNewDays = (env) => num(env.INVITE_NEW_DAYS, 7, 1, 365);
const invitesOn = (env) => String(env.INVITES_ENABLED || 'true').trim().toLowerCase() !== 'false';

/* ---------- promo codes ---------- */
export const normCode = (v) => (typeof v === 'string' ? v.normalize('NFKC').replace(/\s+/g, '').toUpperCase() : '');
export const codeHash = (code) => sha256Hex('mc-promo|' + code);
const GRANT = { pro_lifetime: { tier: 'pro', lifetime: true } };

async function mirrorEntitlement(env, uid, t) {
  // no expiry; product 'promo_lifetime', store 'promo'. Overwrites a store row for 'pro' (lifetime is never less).
  await env.DB.prepare(`INSERT INTO entitlements (user_id, entitlement, expires_at, product_id, store, environment, updated_at)
    VALUES (?, 'pro', NULL, 'promo_lifetime', 'promo', NULL, ?)
    ON CONFLICT (user_id, entitlement) DO UPDATE SET expires_at = NULL, product_id = 'promo_lifetime', store = 'promo', updated_at = excluded.updated_at`).bind(uid, t).run();
}
export async function lifetimePro(env, uid) {
  if (!uid) return false;
  return !!(await env.DB.prepare("SELECT 1 AS x FROM promo_redemptions WHERE uid = ? AND grant_kind = 'pro_lifetime' LIMIT 1").bind(uid).first());
}

async function promoRedeem(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'promoRedeem', who, LIMITS.promoRedeem);
  const code = normCode(body && body.code);
  if (!/^[A-Z0-9-]{3,32}$/.test(code)) throw new HttpError(404, 'invalid_code', 'no such code');
  const h = await codeHash(code);
  const row = await env.DB.prepare('SELECT * FROM promo_codes WHERE code_hash = ?').bind(h).first();
  if (!row || !row.active || !GRANT[row.grant_kind]) throw new HttpError(404, 'invalid_code', 'no such code');
  const g = GRANT[row.grant_kind];
  const t = now();
  const mine = await env.DB.prepare('SELECT 1 AS x FROM promo_redemptions WHERE code_hash = ? AND uid = ?').bind(h, who.uid).first();
  if (mine) { await mirrorEntitlement(env, who.uid, t); return { ok: true, grant: row.grant_kind, tier: g.tier, lifetime: true, already: true }; }
  if (row.uses >= row.max_uses) throw new HttpError(409, 'code_used', 'code already used');
  // one lifetime code per account: a second one would only be wasted
  if (row.grant_kind === 'pro_lifetime' && await lifetimePro(env, who.uid)) throw new HttpError(409, 'already_lifetime', 'already has lifetime pro');
  try {
    // one transaction: the use count can't pass max_uses (CHECK) and a code has one account (UNIQUE code_hash)
    await env.DB.batch([
      env.DB.prepare('UPDATE promo_codes SET uses = uses + 1 WHERE code_hash = ? AND active = 1').bind(h),
      env.DB.prepare('INSERT INTO promo_redemptions (code_hash, uid, grant_kind, redeemed_at) VALUES (?, ?, ?, ?)').bind(h, who.uid, row.grant_kind, t)
    ]);
  } catch (e) {
    if (isConstraint(e)) throw new HttpError(409, 'code_used', 'code already used');
    throw e;
  }
  await mirrorEntitlement(env, who.uid, t);
  log('promo', 'redeemed', { grant: row.grant_kind });
  return { ok: true, grant: row.grant_kind, tier: g.tier, lifetime: true };
}

async function promoStatus(req, env, body, who) {
  await limitBy(req, env, 'promoStatus', who, LIMITS.promoStatus);
  if (!who || who.provider === 'anonymous') return { signedIn: false, lifetimePro: false };
  const on = await lifetimePro(env, who.uid);
  if (on) {
    const e = await env.DB.prepare("SELECT expires_at FROM entitlements WHERE user_id = ? AND entitlement = 'pro'").bind(who.uid).first();
    if (!e || e.expires_at != null) await mirrorEntitlement(env, who.uid, now());
  }
  return { signedIn: true, lifetimePro: on };
}

/* ---------- invites ---------- */
const ALPHA = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';     // no 0/O/1/I
function newInviteCode() { const b = randomBytes(8); let s = ''; for (const x of b) s += ALPHA[x % ALPHA.length]; return s; }
export const normInvite = (v) => (typeof v === 'string' ? v.trim().toUpperCase() : '');
const INVITE_RE = /^[A-Z0-9]{6,16}$/;

async function inviteCodeFor(env, uid) {
  const r = await env.DB.prepare('SELECT code FROM invite_codes WHERE uid = ?').bind(uid).first();
  if (r) return r.code;
  for (let i = 0; i < 5; i++) {
    const code = newInviteCode();
    try {
      await env.DB.prepare('INSERT INTO invite_codes (uid, code, created_at) VALUES (?, ?, ?)').bind(uid, code, now()).run();
      return code;
    } catch (e) {
      if (!isConstraint(e)) throw e;
      const again = await env.DB.prepare('SELECT code FROM invite_codes WHERE uid = ?').bind(uid).first();
      if (again) return again.code;            // made concurrently
    }
  }
  throw new HttpError(500, 'server', 'invite code');
}
async function inviteStats(env, uid) {
  const r = await env.DB.prepare('SELECT COUNT(*) AS n, COALESCE(SUM(inviter_credits), 0) AS c FROM invite_claims WHERE inviter_uid = ?').bind(uid).first();
  return { invited: r ? r.n : 0, earned: r ? r.c : 0 };
}

async function inviteGet(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'inviteGet', who, LIMITS.inviteGet);
  const base = { enabled: invitesOn(env), max: inviteMax(env), perInvite: inviteCredits(env), mode: mode(env) };
  if (!base.enabled) return Object.assign(base, { code: null, invited: 0, earned: 0 });
  const code = await inviteCodeFor(env, who.uid);
  const mine = await env.DB.prepare('SELECT friend_credits FROM invite_claims WHERE friend_uid = ?').bind(who.uid).first();
  return Object.assign(base, { code, welcomed: !!mine }, await inviteStats(env, who.uid));
}

// When was this Firebase account created? Identity Toolkit accounts:lookup with the service account (the same one
// delete-account uses). null = can't tell (no service account): then only accounts with no history here count as new.
async function accountCreatedAt(env, uid) {
  if (!(isSet(env.FIREBASE_SA_EMAIL) && isSet(env.FIREBASE_SA_PRIVATE_KEY) && isSet(env.FIREBASE_PROJECT_ID))) return null;
  const token = await googleAccessToken(env);
  const res = await fetch('https://identitytoolkit.googleapis.com/v1/projects/' + encodeURIComponent(env.FIREBASE_PROJECT_ID) + '/accounts:lookup', {
    method: 'POST', headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' }, body: JSON.stringify({ localId: [uid] })
  });
  if (!res.ok) throw new HttpError(502, 'server', 'account lookup ' + res.status);
  const j = await res.json().catch(() => ({}));
  const u = j && Array.isArray(j.users) ? j.users[0] : null;
  const c = u ? Number(u.createdAt) : NaN;
  return Number.isFinite(c) ? c : null;
}
async function hasHistory(env, uid) {
  const q = (sql) => env.DB.prepare(sql).bind(uid).first();
  return !!((await q('SELECT 1 AS x FROM ledger WHERE uid = ? LIMIT 1')) || (await q('SELECT 1 AS x FROM web_orders WHERE uid = ? LIMIT 1')) ||
    (await q('SELECT 1 AS x FROM invite_claims WHERE inviter_uid = ? LIMIT 1')));
}

async function inviteClaim(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'inviteClaim', who, LIMITS.inviteClaim);
  if (!invitesOn(env)) throw new HttpError(403, 'invites_off', 'invites are off');
  const code = normInvite(body && body.code);
  if (!INVITE_RE.test(code)) throw new HttpError(404, 'invalid_invite', 'no such invite');
  const inv = await env.DB.prepare('SELECT uid FROM invite_codes WHERE code = ?').bind(code).first();
  if (!inv) throw new HttpError(404, 'invalid_invite', 'no such invite');
  if (inv.uid === who.uid) throw new HttpError(409, 'self_invite', 'own invite');
  if (await env.DB.prepare('SELECT 1 AS x FROM invite_claims WHERE friend_uid = ?').bind(who.uid).first()) throw new HttpError(409, 'already_claimed', 'already counted');
  // only a new account: created recently (Firebase), and nothing done here yet
  const t = now();
  const created = await accountCreatedAt(env, who.uid);
  if (created != null && t - created > inviteNewDays(env) * DAY) throw new HttpError(409, 'not_new', 'account is not new');
  if (await hasHistory(env, who.uid)) throw new HttpError(409, 'not_new', 'account is not new');
  const amt = inviteCredits(env), max = inviteMax(env);
  const claimId = 'i_' + (await sha256Hex(who.uid + '|' + t)).slice(0, 16);
  try {
    await env.DB.batch([
      // NULL credits (NOT NULL) once the inviter has max friends: the whole batch rolls back
      env.DB.prepare(`INSERT INTO invite_claims (friend_uid, inviter_uid, inviter_credits, friend_credits, claimed_at)
        VALUES (?1, ?2, CASE WHEN (SELECT COUNT(*) FROM invite_claims WHERE inviter_uid = ?2) < ?3 THEN ?4 ELSE NULL END, ?4, ?5)`)
        .bind(who.uid, inv.uid, max, amt, t),
      ensureWallet(env, inv.uid, t),
      ensureWallet(env, who.uid, t),
      env.DB.prepare('UPDATE wallets SET balance = balance + ?, updated_at = ? WHERE uid = ?').bind(amt, t, inv.uid),
      ledgerRow(env, { uid: inv.uid, kind: 'adjust', bucket: 'balance', amount: amt, ref: claimId, idem: 'invite:' + claimId, memo: 'invite', t }),
      env.DB.prepare('UPDATE wallets SET balance = balance + ?, updated_at = ? WHERE uid = ?').bind(amt, t, who.uid),
      ledgerRow(env, { uid: who.uid, kind: 'adjust', bucket: 'balance', amount: amt, ref: claimId, idem: 'invite_welcome', memo: 'invite_welcome', t })
    ]);
  } catch (e) {
    if (!isConstraint(e)) throw e;
    if (await env.DB.prepare('SELECT 1 AS x FROM invite_claims WHERE friend_uid = ?').bind(who.uid).first()) throw new HttpError(409, 'already_claimed', 'already counted');
    const s = await inviteStats(env, inv.uid);
    if (s.invited >= max) throw new HttpError(409, 'invite_full', 'inviter reached the limit', { limit: max });
    throw new HttpError(409, 'not_new', 'account is not new');      // e.g. a welcome credit already in the ledger
  }
  log('invite', 'claimed', { credits: amt, test: isTest(env) });
  return { ok: true, credited: amt, inviterCredited: amt, mode: mode(env) };
}

/* ---------- 광고성 정보 수신 동의 ---------- */
async function consents(env, uid) {
  const rows = (await env.DB.prepare('SELECT channel, opt_in, changed_at FROM marketing_consents WHERE uid = ?').bind(uid).all()).results;
  const out = { sms: { on: false, at: null }, email: { on: false, at: null } };
  for (const r of rows) if (out[r.channel]) out[r.channel] = { on: !!r.opt_in, at: r.changed_at };
  out.asked = rows.length > 0;
  return out;
}
async function consentGet(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'consentGet', who, LIMITS.consentGet);
  return consents(env, who.uid);
}
async function consentSet(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'consentSet', who, LIMITS.consentSet);
  const t = now();
  const old = await consents(env, who.uid);
  const st = [];
  let any = false;
  for (const ch of ['sms', 'email']) {
    if (!(ch in body)) continue;
    if (typeof body[ch] !== 'boolean') throw new HttpError(400, 'bad_request', ch);
    any = true;
    // the time changes only with the choice (an unchanged answer keeps its date); a first answer is always recorded
    if (old[ch].at != null && old[ch].on === body[ch]) continue;
    st.push(env.DB.prepare(`INSERT INTO marketing_consents (uid, channel, opt_in, changed_at) VALUES (?, ?, ?, ?)
      ON CONFLICT (uid, channel) DO UPDATE SET opt_in = excluded.opt_in, changed_at = excluded.changed_at`).bind(who.uid, ch, body[ch] ? 1 : 0, t));
  }
  if (!any) throw new HttpError(400, 'bad_request', 'sms or email');
  if (st.length) {
    const sms = 'sms' in body ? body.sms : old.sms.on, email = 'email' in body ? body.email : old.email.on;
    // keep the old single flag (= any marketing consent) in step for code that still reads it
    st.push(env.DB.prepare('INSERT INTO profiles (uid, created_at, updated_at) VALUES (?, ?, ?) ON CONFLICT (uid) DO NOTHING').bind(who.uid, t, t));
    st.push(env.DB.prepare('UPDATE profiles SET marketing_opt_in = ?, marketing_opt_at = ?, updated_at = ? WHERE uid = ?').bind(sms || email ? 1 : 0, t, t, who.uid));
    await env.DB.batch(st);
  }
  return consents(env, who.uid);
}

export const routes = {
  'promo-redeem': { fn: promoRedeem, auth: 'required' },
  'promo-status': { fn: promoStatus, auth: 'optional' },
  'invite-get': { fn: inviteGet, auth: 'required' },
  'invite-claim': { fn: inviteClaim, auth: 'required' },
  'consent-get': { fn: consentGet, auth: 'required' },
  'consent-set': { fn: consentSet, auth: 'required' }
};
export function health(env) { return { promo: true, invites: invitesOn(env) }; }
// Promo codes stay used and an invited account stays counted (under a pseudonym); invite codes and consents go.
export async function deleteUser(env, uid) {
  const a = await anonId(env, uid);
  await env.DB.batch([
    env.DB.prepare('UPDATE promo_redemptions SET uid = ? WHERE uid = ?').bind(a, uid),
    env.DB.prepare('DELETE FROM invite_codes WHERE uid = ?').bind(uid),
    env.DB.prepare('UPDATE invite_claims SET friend_uid = ? WHERE friend_uid = ?').bind(a, uid),
    env.DB.prepare('UPDATE invite_claims SET inviter_uid = ? WHERE inviter_uid = ?').bind(a, uid),
    env.DB.prepare('DELETE FROM marketing_consents WHERE uid = ?').bind(uid)
  ]);
  log('promo', 'deleted');
}
export const _test = { normCode, codeHash, normInvite, newInviteCode };
