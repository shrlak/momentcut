// Moment Cut · 내 계정 (profile). Main D1 database (table profiles, migration 0003_market.sql).
//
//   POST /v1/profile-get     {}                          signed in (real account)  → { profile, login, wallet, seller }
//   POST /v1/profile-update  { name?, phone?, contactEmail?, birthday?, marketing?, sellerName?, sellerAgree? }
//                                                         signed in (real account)  → { profile }
//                            409 'locked' when name / birthday / contactEmail already hold a value and a different one is sent
//   POST /v1/profile-photo   body = image/jpeg ≤ 64 KB or empty (= remove)           → { ok, photo }
//
// What is stored, and why (see server/MARKET.md and privacy.html):
//   name, profile photo (a small JPEG, private to the user), phone (only if typed in — no SMS check on the free plan),
//   contact e-mail (separate from the login e-mail, which belongs to Apple/Google/Kakao), birthday (optional),
//   marketing consent + the time it was given/withdrawn, seller name (shown on 프레임 마켓 listings),
//   the time the seller terms were accepted. The short bio (소개) is no longer collected (2026-12-28): a sent bio is ignored
//   and an old one is cleared on the next save.
// 한 번만 등록 (Spencer, 2026-12-28): name, birthday and contact e-mail can be saved once. Once one holds a value it can't be
//   changed or cleared here (409 'locked'; to change it the user writes to support). Sending the same value again is a no-op.
//   The time the birthday was first saved (birthday_set_at, migration 0009) is kept for the 생일 Moments (birthday.js). 정산 정보 (bank account, ID, tax) is NOT collected: payouts are off.
// Anonymous (silent) sessions can't have a profile: market, wallet and profile all need a real login.
import { HttpError, b64urlEncode, isSet, log, now, sha256Hex } from './util.js';
import { limitBy } from './limits.js';
import { jpegInfo } from './album.js';

export const LIMITS = {
  profileGet: { user: [120, 600] },
  profileUpdate: { user: [30, 600] },
  profilePhoto: { user: [20, 3600] }
};
const PHOTO_MAX = 64 * 1024;

export function realUser(who) {
  if (!who) throw new HttpError(401, 'auth', 'sign-in required');
  if (who.provider === 'anonymous') throw new HttpError(403, 'login_required', 'a real account is required');
  return who;
}

// Stable pseudonym for records that must outlive an account (전자상거래법 시행령 제6조: 대금결제·공급 기록 5년).
// Keyed with a server secret, so it can't be computed from a uid without the secret.
export async function anonId(env, uid) {
  const salt = isSet(env.LEDGER_ANON_SALT) ? env.LEDGER_ANON_SALT : isSet(env.RATE_LIMIT_SALT) ? env.RATE_LIMIT_SALT : 'moment-cut';
  return 'del_' + (await sha256Hex(salt + '|anon|' + uid)).slice(0, 24);
}

/* ---------- validation ---------- */
const CTRL = /[\x00-\x1f\x7f\u2028\u2029]/g;
export function cleanText(v, max) {
  if (v == null) return '';
  if (typeof v !== 'string') throw new HttpError(400, 'bad_request', 'text');
  return v.replace(CTRL, ' ').replace(/\s+/g, ' ').trim().slice(0, max);
}
export function cleanMultiline(v, max) {
  if (v == null) return '';
  if (typeof v !== 'string') throw new HttpError(400, 'bad_request', 'text');
  return v.replace(/\r\n?/g, '\n').replace(/[\x00-\x09\x0b-\x1f\x7f]/g, ' ').replace(/\n{3,}/g, '\n\n').trim().slice(0, max);
}
const EMAIL_RE = /^[^\s@<>()[\]\\,;:"]{1,64}@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$/;
export function cleanEmail(v) {
  const s = cleanText(v, 120).replace(/\s/g, '');
  if (!s) return '';
  if (!EMAIL_RE.test(s)) throw new HttpError(400, 'bad_email', 'email');
  return s;
}
// Phone numbers (Spencer, 2026-12-28 "모든 국가의 번호"): the app sends E.164, "+<country code><national number>", from its
// country selector. Accepted: a + and an assigned country calling code (1–3 digits, ITU list below; +1 covers the whole
// North American Numbering Plan), 7–15 digits in all, at least 4 after the code. A national trunk 0 typed after the code is
// dropped (+82 010-… → +8210…), except where it is part of the number (Italy, San Marino, Vatican). Older app versions sent
// a bare national number (010-…): still accepted and stored as digits, as before. No SMS check (owner's decision).
export const COUNTRY_CODES = new Set('1 7 20 27 30 31 32 33 34 36 39 40 41 43 44 45 46 47 48 49 51 52 53 54 55 56 57 58 60 61 62 63 64 65 66 81 82 84 86 90 91 92 93 94 95 98 211 212 213 216 218 220 221 222 223 224 225 226 227 228 229 230 231 232 233 234 235 236 237 238 239 240 241 242 243 244 245 246 247 248 249 250 251 252 253 254 255 256 257 258 260 261 262 263 264 265 266 267 268 269 290 291 297 298 299 350 351 352 353 354 355 356 357 358 359 370 371 372 373 374 375 376 377 378 380 381 382 383 385 386 387 389 420 421 423 500 501 502 503 504 505 506 507 508 509 590 591 592 593 594 595 596 597 598 599 670 672 673 674 675 676 677 678 679 680 681 682 683 685 686 687 688 689 690 691 692 850 852 853 855 856 880 886 960 961 962 963 964 965 966 967 968 970 971 972 973 974 975 976 977 992 993 994 995 996 998'.split(' '));
const KEEP_TRUNK_ZERO = new Set(['39', '378', '379']);
export function splitE164(digits) {
  for (const n of [1, 2, 3]) { const c = digits.slice(0, n); if (COUNTRY_CODES.has(c)) return { cc: c, nsn: digits.slice(n) }; }
  return null;
}
export function cleanPhone(v) {
  const s = cleanText(v, 30);
  if (!s) return '';
  if (!/^\+?[0-9 ().-]{6,28}$/.test(s) || s.indexOf('+', 1) > 0) throw new HttpError(400, 'bad_phone', 'phone');
  const digits = s.replace(/[^0-9]/g, '');
  if (s.startsWith('+')) {
    const sp = splitE164(digits);
    if (!sp) throw new HttpError(400, 'bad_phone', 'phone');
    let nsn = sp.nsn;
    if (!KEEP_TRUNK_ZERO.has(sp.cc)) nsn = nsn.replace(/^0+/, '');
    const all = sp.cc + nsn;
    if (nsn.length < 4 || all.length < 7 || all.length > 15) throw new HttpError(400, 'bad_phone', 'phone');
    return '+' + all;
  }
  // legacy: a national number without a country code (older app versions)
  if (digits.length < 8 || digits.length > 15) throw new HttpError(400, 'bad_phone', 'phone');
  return digits;
}
export function cleanBirthday(v) {
  const s = cleanText(v, 10);
  if (!s) return '';
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
  if (!m) throw new HttpError(400, 'bad_birthday', 'birthday');
  const y = +m[1], mo = +m[2], d = +m[3];
  const dt = new Date(Date.UTC(y, mo - 1, d));
  if (dt.getUTCFullYear() !== y || dt.getUTCMonth() !== mo - 1 || dt.getUTCDate() !== d) throw new HttpError(400, 'bad_birthday', 'birthday');
  if (y < 1900 || dt.getTime() > now()) throw new HttpError(400, 'bad_birthday', 'birthday');
  return s;
}
export function ageOn(birthday, t = now()) {
  if (!birthday) return null;
  const [y, m, d] = birthday.split('-').map(Number);
  const n = new Date(t);
  let a = n.getUTCFullYear() - y;
  if (n.getUTCMonth() + 1 < m || (n.getUTCMonth() + 1 === m && n.getUTCDate() < d)) a--;
  return a;
}

/* ---------- rows ---------- */
export async function getProfile(env, uid) {
  return env.DB.prepare('SELECT * FROM profiles WHERE uid = ?').bind(uid).first();
}
function view(p) {
  if (!p) return { name: '', photo: '', phone: '', contactEmail: '', birthday: '', marketing: false, marketingAt: null, sellerName: '', sellerAgreedAt: null, updatedAt: null,
    locked: { name: false, birthday: false, contactEmail: false } };
  return {
    name: p.display_name, photo: p.photo ? 'data:image/jpeg;base64,' + p.photo : '', phone: p.phone, contactEmail: p.contact_email,
    birthday: p.birthday, marketing: !!p.marketing_opt_in, marketingAt: p.marketing_opt_at, sellerName: p.seller_name,
    sellerAgreedAt: p.seller_agreed_at, updatedAt: p.updated_at,
    locked: { name: !!p.display_name, birthday: !!p.birthday, contactEmail: !!p.contact_email }
  };
}
async function ensureRow(env, uid) {
  const t = now();
  await env.DB.prepare('INSERT INTO profiles (uid, created_at, updated_at) VALUES (?, ?, ?) ON CONFLICT (uid) DO NOTHING').bind(uid, t, t).run();
}

// Fields that can be saved once (column, body key). A different value later → 409 'locked'.
export const LOCKED_FIELDS = Object.freeze([['display_name', 'name'], ['birthday', 'birthday'], ['contact_email', 'contactEmail']]);
// Other modules add to profile-get: fn(env, who, profileRow) → object merged into the answer (e.g. birthday.js).
export const profileGetHooks = [];

/* ---------- routes ---------- */
async function profileGet(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'profileGet', who, LIMITS.profileGet);
  const p = await getProfile(env, who.uid);
  const extra = {};
  for (const fn of profileGetHooks) { try { Object.assign(extra, await fn(env, who, p)); } catch (e) { log('profile', 'hook failed', { error: String(e && e.message || e) }); } }
  const w = await env.DB.prepare('SELECT balance, earned FROM wallets WHERE uid = ?').bind(who.uid).first();
  const sales = await env.DB.prepare("SELECT COUNT(*) AS n FROM market_items WHERE seller_id = ? AND status != 'deleted'").bind(who.uid).first();
  return {
    profile: view(p),
    login: { provider: who.provider, email: (who.claims && typeof who.claims.email === 'string' && who.claims.email_verified !== false) ? who.claims.email : '' },
    wallet: { balance: w ? w.balance : 0, earned: w ? w.earned : 0 },
    seller: { items: sales ? sales.n : 0, payouts: false },
    ...extra
  };
}

async function profileUpdate(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'profileUpdate', who, LIMITS.profileUpdate);
  const set = [], args = [];
  const put = (col, v) => { set.push(col + ' = ?'); args.push(v); };
  // a first save writes only into an empty column (two saves racing can't both win)
  const putOnce = (col, v, guard) => { set.push(`${col} = CASE WHEN ${guard || col} = '' THEN ? ELSE ${col} END`); args.push(v); };
  const old = await getProfile(env, who.uid);
  const fresh = {
    display_name: 'name' in body ? cleanText(body.name, 30) : undefined,
    birthday: 'birthday' in body ? cleanBirthday(body.birthday) : undefined,
    contact_email: 'contactEmail' in body ? cleanEmail(body.contactEmail) : undefined
  };
  const locked = [];
  for (const [col, key] of LOCKED_FIELDS) {
    const v = fresh[col];
    if (v === undefined) continue;
    const was = old ? String(old[col] || '') : '';
    if (was) { if (v !== was) locked.push(key); continue; }   // same value again: nothing to do
    if (v) putOnce(col, v);                                    // first save (an empty value saves nothing)
  }
  if (locked.length) throw new HttpError(409, 'locked', 'saved once; can not be changed', { fields: locked });
  if (fresh.birthday && !(old && old.birthday)) putOnce('birthday_set_at', now(), 'birthday');
  if ('phone' in body) put('phone', cleanPhone(body.phone));
  if (old && old.bio) put('bio', '');                          // 소개 is no longer collected
  if ('sellerName' in body) {
    const s = cleanText(body.sellerName, 20);
    if (s && s.length < 2) throw new HttpError(400, 'bad_seller_name', 'seller name too short');
    put('seller_name', s);
  }
  if ('marketing' in body) {
    if (typeof body.marketing !== 'boolean') throw new HttpError(400, 'bad_request', 'marketing');
    if (!old || !!old.marketing_opt_in !== body.marketing) { put('marketing_opt_in', body.marketing ? 1 : 0); put('marketing_opt_at', now()); }
  }
  if ('sellerAgree' in body) {
    if (body.sellerAgree !== true) throw new HttpError(400, 'bad_request', 'sellerAgree');
    if (!old || !old.seller_agreed_at) put('seller_agreed_at', now());
  }
  if (!set.length) return { profile: view(old) };
  await ensureRow(env, who.uid);
  put('updated_at', now());
  await env.DB.prepare('UPDATE profiles SET ' + set.join(', ') + ' WHERE uid = ?').bind(...args, who.uid).run();
  // the seller name is copied onto listings, so a rename shows there too
  if ('sellerName' in body) {
    const p = await getProfile(env, who.uid);
    if (p.seller_name) await env.DB.prepare("UPDATE market_items SET seller_name = ? WHERE seller_id = ? AND status != 'deleted'").bind(p.seller_name, who.uid).run();
  }
  return { profile: view(await getProfile(env, who.uid)) };
}

async function profilePhoto(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'profilePhoto', who, LIMITS.profilePhoto);
  const len = Number(req.headers.get('content-length') || 0);
  if (len > PHOTO_MAX) throw new HttpError(413, 'too_large', 'photo too large', { maxBytes: PHOTO_MAX });
  const buf = new Uint8Array(await req.arrayBuffer());
  if (buf.length > PHOTO_MAX) throw new HttpError(413, 'too_large', 'photo too large', { maxBytes: PHOTO_MAX });
  await ensureRow(env, who.uid);
  if (!buf.length) {
    await env.DB.prepare('UPDATE profiles SET photo = NULL, updated_at = ? WHERE uid = ?').bind(now(), who.uid).run();
    return { ok: true, photo: '' };
  }
  const info = jpegInfo(buf);
  if (!info || info.w > 1024 || info.h > 1024) throw new HttpError(400, 'bad_image', 'JPEG up to 1024 px expected');
  let bin = '';
  for (let i = 0; i < buf.length; i += 0x8000) bin += String.fromCharCode.apply(null, buf.subarray(i, i + 0x8000));
  const b64 = btoa(bin);
  await env.DB.prepare('UPDATE profiles SET photo = ?, updated_at = ? WHERE uid = ?').bind(b64, now(), who.uid).run();
  return { ok: true, photo: 'data:image/jpeg;base64,' + b64 };
}

export const routes = {
  'profile-get': { fn: profileGet, auth: 'required' },
  'profile-update': { fn: profileUpdate, auth: 'required' },
  'profile-photo': { fn: profilePhoto, auth: 'required', raw: true }
};
export function health(env) { return { profile: true }; }
// The profile is personal data with no retention duty: removed outright.
export async function deleteUser(env, uid) {
  await env.DB.prepare('DELETE FROM profiles WHERE uid = ?').bind(uid).run();
  log('profile', 'deleted');
}
export const _test = { cleanPhone, cleanEmail, cleanBirthday, ageOn, view, b64urlEncode };
