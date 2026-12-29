// 내 계정 — the server calls of js/account.js (profile, photo, consent, birthday Moments, promo codes, invites) without its DOM.
// Server: server/src/account.js, birthday.js, promo.js. Same request names and bodies as the live app.
import { MCx } from './services';
import { t } from './i18n';

const MC = () => MCx();
const B = () => (MC().backend && MC().backend.configured ? MC().backend : null);
export const CREDIT = () => ((window as any).MC_CONFIG && (window as any).MC_CONFIG.CREDIT_NAME) || 'Moments';
export const fmtM = (n: number) => (MC().wallet && MC().wallet.fmt ? MC().wallet.fmt(n) : (Number(n) || 0).toLocaleString('ko-KR') + ' ' + CREDIT());
export const pageURL = (name: string) => { let b = ''; try { b = MC().appBase(); } catch (e) { b = ''; } return b.replace(/next\/[^/]*$/, '').replace(/[^/]*$/, '') + name; };
export const configured = () => !!B();
export const isReal = (u: any) => !!(u && !u.is_anonymous);
export const signedIn = () => !!(MC().auth && MC().auth.signedIn && MC().auth.signedIn());

export interface Profile { name: string; birthday: string; contactEmail: string; phone: string; photo: string; marketing?: boolean; marketingAt?: number; sellerName?: string; sellerAgreedAt?: number; locked?: { name: boolean; birthday: boolean; contactEmail: boolean } }
export interface ProfileData { profile: Profile; login?: { email?: string; provider?: string }; birthday?: { credits?: number; granted?: { year: number; credits: number; seen?: boolean }; justGranted?: boolean } }

export function errText(e: any): string {
  const W = MC().wallet;
  if (W && W.errText && !/^bad_/.test((e && e.code) || '')) return W.errText(e);
  const c = e && e.code;
  if (c === 'locked') return t('한 번 저장한 이름·생일·이메일은 바꿀 수 없어요. 바꾸려면 고객센터에 문의해 주세요.');
  const m: Record<string, string> = { bad_email: '이메일 주소를 확인해 주세요.', bad_phone: '전화번호를 확인해 주세요.', bad_birthday: '생일을 확인해 주세요.', bad_seller_name: '판매자 이름은 2글자 이상이에요.', bad_image: 'JPEG 사진만 올릴 수 있어요.', too_large: '사진이 너무 커요.' };
  return t(m[c] || '저장하지 못했어요. 잠시 뒤 다시 해 주세요.');
}
export function promoErr(e: any): string {
  const c = e && e.code;
  const m: Record<string, string> = { invalid_code: '코드를 찾지 못했어요. 철자를 확인해 주세요.', code_used: '이미 다른 계정에서 사용한 코드예요.', already_lifetime: '이미 프로를 평생 쓰고 있어요.', rate_limited: '시도가 너무 많아요. 잠시 뒤 다시 해 주세요.', login_required: '로그인이 필요해요.', auth: '로그인이 필요해요.', not_found: '프로모 코드는 준비 중이에요.', network: '인터넷 연결을 확인해 주세요.', timeout: '인터넷 연결을 확인해 주세요.' };
  return t(m[c] || '코드를 적용하지 못했어요. 잠시 뒤 다시 해 주세요.');
}

let data: ProfileData | null = null;
export async function loadProfile(force = false): Promise<ProfileData> {
  if (data && !force) return data;
  data = await B().invoke('profile-get', {});
  return data!;
}
export async function updateProfile(patch: Record<string, unknown>): Promise<Profile> {
  const r = await B().invoke('profile-update', patch);
  if (data) data.profile = r.profile;
  return r.profile;
}
async function rawCall(name: string, body: BodyInit, type: string) {
  const s = await B().session();
  const r = await fetch(B().apiBase + '/v1/' + name, { method: 'POST', headers: { Authorization: 'Bearer ' + s.access_token, 'Content-Type': type }, body });
  let j: any = null; try { j = await r.json(); } catch (e) { j = null; }
  if (!r.ok) throw Object.assign(new Error((j && j.message) || 'HTTP ' + r.status), { code: (j && j.error) || 'server', status: r.status });
  return j || {};
}
/** Square crop, ≤ 256 px, JPEG ≤ 60 KB (as js/account.js). */
async function photoJpeg(file: File): Promise<Blob | null> {
  const url = URL.createObjectURL(file);
  try {
    const img = await new Promise<HTMLImageElement>((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = url; });
    const s = Math.min(img.naturalWidth, img.naturalHeight), side = Math.min(256, s);
    const c = document.createElement('canvas'); c.width = side; c.height = side;
    c.getContext('2d')!.drawImage(img, (img.naturalWidth - s) / 2, (img.naturalHeight - s) / 2, s, s, 0, 0, side, side);
    for (const q of [0.86, 0.75, 0.6, 0.45]) { const b = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', q)); if (b && b.size <= 60 * 1024) return b; }
    return null;
  } finally { URL.revokeObjectURL(url); }
}
export async function setPhoto(file: File | null): Promise<string> {
  if (!file) { await rawCall('profile-photo', new Uint8Array(0), 'image/jpeg'); if (data) data.profile.photo = ''; return ''; }
  const jpg = await photoJpeg(file); if (!jpg) throw Object.assign(new Error('too big'), { code: 'too_large' });
  const r = await rawCall('profile-photo', jpg, 'image/jpeg'); if (data) data.profile.photo = r.photo; return r.photo;
}

/* ---------- 광고성 정보 수신 동의 ---------- */
export type Consent = { sms: { on: boolean; at: number }; email: { on: boolean; at: number }; asked?: boolean } | 'legacy';
export async function loadConsent(): Promise<Consent> {
  try { const r = await B().invoke('consent-get', {}); return r && r.sms && r.email ? r : 'legacy'; }
  catch (e: any) { if (e && (e.code === 'not_found' || e.status === 404)) return 'legacy'; throw e; }
}
export const saveConsent = (patch: { sms?: boolean; email?: boolean }) => B().invoke('consent-set', patch);

/* ---------- 생일 Moments (server/src/birthday.js): needs a birthday saved 30+ days before ---------- */
let bdayShown: number | null = null;
export async function birthdayCheck(toast: (s: string) => void) {
  if (!B() || !signedIn()) return null;
  try {
    const r = await B().invoke('birthday-check', {}); const b = r && r.birthday;
    if (b && data) data.birthday = b;
    if (b && b.justGranted) { try { MC().wallet && MC().wallet.refresh && MC().wallet.refresh().catch(() => {}); } catch (e) { /* */ } }
    const g = b && b.granted;
    if (g && !g.seen && bdayShown !== g.year) {
      bdayShown = g.year; toast(t('생일 축하해요! 🎂 {0}를 선물로 드렸어요', { 0: fmtM(g.credits) }));
      B().invoke('birthday-check', { seen: g.year }).catch(() => { bdayShown = null; });
    }
    return b;
  } catch (e) { return null; }
}

/* ---------- 혜택 ---------- */
export const redeemPromo = async (code: string) => { const r = await B().invoke('promo-redeem', { code }); try { await MC().billing?.refresh?.(); } catch (e) { /* */ } return r; };
export const loadInvite = () => B().invoke('invite-get', {});
export function inviteURL(code: string) {
  let base = ''; try { base = MC().appBase(); } catch (e) { base = MC().PUBLIC_URL || ''; }
  if (!/^https:\/\//.test(base)) base = MC().PUBLIC_URL || base;
  const P = ((window as any).MC_CONFIG && (window as any).MC_CONFIG.INVITE && (window as any).MC_CONFIG.INVITE.PARAM) || 'invite';
  return String(base).split(/[?#]/)[0] + '?' + P + '=' + encodeURIComponent(code);
}

/* ---------- 전화번호: 국가 번호 + 번호 → E.164 (every country; same table as js/account.js) ---------- */
export const DIAL: [string, string][] = 'AF93 AX358 AL355 DZ213 AS1684 AD376 AO244 AI1264 AG1268 AR54 AM374 AW297 AU61 AT43 AZ994 BS1242 BH973 BD880 BB1246 BY375 BE32 BZ501 BJ229 BM1441 BT975 BO591 BQ599 BA387 BW267 BR55 IO246 VG1284 BN673 BG359 BF226 BI257 KH855 CM237 CA1 CV238 KY1345 CF236 TD235 CL56 CN86 CX61 CC61 CO57 KM269 CG242 CD243 CK682 CR506 CI225 HR385 CU53 CW599 CY357 CZ420 DK45 DJ253 DM1767 DO1 EC593 EG20 SV503 GQ240 ER291 EE372 SZ268 ET251 FK500 FO298 FJ679 FI358 FR33 GF594 PF689 GA241 GM220 GE995 DE49 GH233 GI350 GR30 GL299 GD1473 GP590 GU1671 GT502 GG44 GN224 GW245 GY592 HT509 HN504 HK852 HU36 IS354 IN91 ID62 IR98 IQ964 IE353 IM44 IL972 IT39 JM1876 JP81 JE44 JO962 KZ7 KE254 KI686 XK383 KW965 KG996 LA856 LV371 LB961 LS266 LR231 LY218 LI423 LT370 LU352 MO853 MG261 MW265 MY60 MV960 ML223 MT356 MH692 MQ596 MR222 MU230 YT262 MX52 FM691 MD373 MC377 MN976 ME382 MS1664 MA212 MZ258 MM95 NA264 NR674 NP977 NL31 NC687 NZ64 NI505 NE227 NG234 NU683 NF672 KP850 MK389 MP1670 NO47 OM968 PK92 PW680 PS970 PA507 PG675 PY595 PE51 PH63 PN64 PL48 PT351 PR1 QA974 RE262 RO40 RU7 RW250 BL590 SH290 KN1869 LC1758 MF590 PM508 VC1784 WS685 SM378 ST239 SA966 SN221 RS381 SC248 SL232 SG65 SX1721 SK421 SI386 SB677 SO252 ZA27 KR82 SS211 ES34 LK94 SD249 SR597 SJ47 SE46 CH41 SY963 TW886 TJ992 TZ255 TH66 TL670 TG228 TK690 TO676 TT1868 TN216 TR90 TM993 TC1649 TV688 UG256 UA380 AE971 GB44 US1 UY598 VI1340 UZ998 VU678 VA39 VE58 VN84 WF681 EH212 YE967 ZM260 ZW263 AC247 AQ672'.split(' ').map((x) => [x.slice(0, 2), x.slice(2)] as [string, string]);
const KEEP0 = new Set(['IT', 'SM', 'VA']);
const MAIN: Record<string, string> = { 1: 'US', 7: 'RU', 39: 'IT', 44: 'GB', 47: 'NO', 61: 'AU', 64: 'NZ', 212: 'MA', 262: 'RE', 290: 'SH', 358: 'FI', 590: 'GP', 599: 'CW', 672: 'NF' };
const uiLang = () => { try { return MC().lang && MC().lang() === 'en' ? 'en' : 'ko'; } catch (e) { return 'ko'; } };
export const flag = (iso: string) => String.fromCodePoint(...[...iso].map((c) => 0x1f1e6 + c.charCodeAt(0) - 65));
export const dialOf = (iso: string) => { const d = DIAL.find((x) => x[0] === iso); return d ? d[1] : ''; };
export function countries() {
  let dn: any = null; try { dn = new (Intl as any).DisplayNames([uiLang()], { type: 'region' }); } catch (e) { dn = null; }
  const nm = (iso: string) => { try { return (dn && dn.of(iso)) || iso; } catch (e) { return iso; } };
  return DIAL.map(([iso, dial]) => ({ iso, dial, name: nm(iso) })).sort((a, b) => a.name.localeCompare(b.name, uiLang()));
}
export function defaultCountry() {
  const has = (iso: string) => DIAL.some((d) => d[0] === iso);
  let r = ''; try { r = (window as any).MC_REGION && (window as any).MC_REGION.region ? (window as any).MC_REGION.region() : ''; } catch (e) { r = ''; }
  if (r === 'KR' || r === 'US') return r;
  try {
    for (const tag of (navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language])) {
      const m = String(tag || '').match(/^[a-z]{2,3}[-_](?:[A-Za-z]{4}[-_])?([A-Za-z]{2})\b/);
      if (m && has(m[1].toUpperCase())) return m[1].toUpperCase();
    }
  } catch (e) { /* */ }
  return uiLang() === 'ko' ? 'KR' : 'US';
}
export function splitPhone(v: string, def: string) {
  v = String(v || ''); if (!v.startsWith('+')) return { iso: def, nat: v };
  const d = v.slice(1); let len = 0, cands: string[] = [];
  for (const [iso, dial] of DIAL) { if (!d.startsWith(dial)) continue; if (dial.length > len) { len = dial.length; cands = [iso]; } else if (dial.length === len) cands.push(iso); }
  if (!cands.length) return { iso: def, nat: v };
  const dial = d.slice(0, len); const iso = cands.includes(def) ? def : cands.includes(MAIN[dial]) ? MAIN[dial] : cands[0];
  return { iso, nat: d.slice(len) };
}
export function composePhone(iso: string, nat: string) {
  const raw = String(nat || '').trim(); let digits = raw.replace(/\D/g, ''); if (!digits) return '';
  if (raw.startsWith('+')) return '+' + digits;
  if (!KEEP0.has(iso)) digits = digits.replace(/^0+/, '');
  return '+' + dialOf(iso) + digits;
}
export const PHONE_HINT: Record<string, string> = { KR: '10-1234-5678', US: '412-555-0123', CA: '416-555-0123' };
export const bdayText = (v: string) => { const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(v || ''); if (!m) return v || ''; return uiLang() === 'en' ? new Date(Date.UTC(+m[1], +m[2] - 1, +m[3])).toLocaleDateString('en-US', { year: 'numeric', month: 'long', day: 'numeric', timeZone: 'UTC' }) : `${+m[1]}년 ${+m[2]}월 ${+m[3]}일`; };

/* ---------- 내역 labels (js/wallet.js KIND / MEMO) ---------- */
const KIND: Record<string, string> = { topup: '충전', purchase: '프레임 구매', sale: '판매 수익', commission: '수수료', refund: '환불', clawback: '환불 회수', adjust: '조정' };
// ledger memos written by the server that have a name of their own (server/src/promo.js, server/src/birthday.js)
const MEMO = (): Record<string, string> => ({ invite: '친구 초대', invite_welcome: '초대 선물', birthday: '생일 축하 ' + CREDIT() + ' 🎂' });
export const kindOf = (x: any) => (x.kind === 'adjust' && MEMO()[x.memo]) || KIND[x.kind] || x.kind;
export const memoShown = (x: any) => (x.memo && x.kind !== 'topup' && !MEMO()[x.memo] ? x.memo : '');
export const ledgerDay = (t: number) => { try { const d = new Date(t); return `${d.getFullYear()}.${String(d.getMonth() + 1).padStart(2, '0')}.${String(d.getDate()).padStart(2, '0')}`; } catch (e) { return ''; } };
/** Refundable top-ups (wallet.js ordersList): paid, not from the App Store, within refundDays. */
export function refundable(s: any): any[] {
  const native = !!(MC().wallet && MC().wallet.native && MC().wallet.native());
  if (native || !s) return [];
  return (s.orders || []).filter((o: any) => o.status === 'paid' && o.provider !== 'revenuecat' && Date.now() - (o.paidAt || 0) < (s.refundDays || 7) * 86400000);
}
export const ymdDots = (t: number) => { const d = new Date(t); return `${d.getFullYear()}. ${d.getMonth() + 1}. ${d.getDate()}.`; };
/** "2026. 12. 27. 문자 수신 동의 · 이메일 수신 거부로 저장했어요." (정보통신망법 제50조: the result with its date) */
export function consentResult(c: any) {
  const at = Math.max(Number(c.sms && c.sms.at) || 0, Number(c.email && c.email.at) || 0) || Date.now();
  return t('{0} 문자 수신 {1} · 이메일 수신 {2}로 저장했어요.', { 0: ymdDots(at), 1: t(c.sms.on ? '동의' : '거부'), 2: t(c.email.on ? '동의' : '거부') });
}
export const consentHint = (c: { on: boolean; at: number }) => (c.at ? `${t(c.on ? '동의' : '거부')} · ${ymdDots(c.at)}` : '');
export const perksOn = () => { let nat = false; try { nat = !!((window as any).Capacitor && (window as any).Capacitor.isNativePlatform && (window as any).Capacitor.isNativePlatform()); } catch (e) { /* */ } return !nat && !!B(); };

/* ---------- ?invite=<code>: keep it, claim after the first real sign-in (js/account.js) ---------- */
const INV = () => ((window as any).MC_CONFIG && (window as any).MC_CONFIG.INVITES) || { ENABLED: true, CREDITS_PER_FRIEND: 500, MAX_FRIENDS: 5, PARAM: 'invite' };
const LS_INV = 'momentcut:invite';
const INVITE_TTL = 30 * 86400000;
const lsGet = (k: string) => { try { return localStorage.getItem(k); } catch (e) { return null; } };
const lsSet = (k: string, v: string | null) => { try { if (v == null) localStorage.removeItem(k); else localStorage.setItem(k, v); } catch (e) { /* */ } };
export function pendingInvite(): string | null {
  try { const v = JSON.parse(lsGet(LS_INV) || 'null'); if (v && typeof v.code === 'string' && Date.now() - (v.at || 0) < INVITE_TTL) return v.code; } catch (e) { /* */ }
  return null;
}
/** The live route hook: keeps ?invite=<code> and removes it from the address; the normal start screen still shows. */
export function inviteRoute(q: URLSearchParams): boolean {
  if (INV().ENABLED === false) return false;
  const k = INV().PARAM || 'invite'; const raw = q.get(k);
  if (raw == null) return false;
  const code = String(raw).trim().toUpperCase();
  if (/^[A-Z0-9]{6,16}$/.test(code) && perksOn()) lsSet(LS_INV, JSON.stringify({ code, at: Date.now() }));
  try { q.delete(k); const qs = q.toString(); history.replaceState(history.state, '', location.pathname + (qs ? '?' + qs : '') + location.hash); } catch (e) { /* */ }
  return false;
}
let claiming = false;
export async function claimInvite(toast: (s: string) => void) {
  const code = pendingInvite();
  if (!code || claiming || !B() || !signedIn()) return;
  claiming = true;
  try {
    const r = await B().invoke('invite-claim', { code });
    lsSet(LS_INV, null);
    if (r && r.ok) { toast(t('친구 초대 선물로 {0}를 받았어요 ✨', { 0: fmtM(r.credited) })); try { MC().wallet && MC().wallet.refresh && MC().wallet.refresh().catch(() => {}); } catch (e) { /* */ } }
  } catch (e: any) {
    const c = e && e.code;
    // a final answer: forget the link (network trouble or a rate limit keep it for the next sign-in / visit)
    if (['self_invite', 'already_claimed', 'not_new', 'invite_full', 'invalid_invite', 'invites_off', 'not_found', 'login_required', 'bad_request'].includes(c)) lsSet(LS_INV, null);
    if (c === 'not_new') toast(t('초대 선물은 새로 가입한 계정에만 드려요.'));
    else if (c === 'invite_full') toast(t('이 초대 링크는 이미 다 썼어요.'));
  } finally { claiming = false; }
}
/** A visitor who opened an invite link and isn't signed in yet: one quiet line. */
export function inviteHint(toast: (s: string) => void) {
  if (!pendingInvite() || !B() || signedIn() || !perksOn()) return;
  setTimeout(() => { if (!signedIn() && pendingInvite()) toast(t('친구가 초대했어요. 로그인하면 {0}를 받아요.', { 0: fmtM(INV().CREDITS_PER_FRIEND) })); }, 1500);
}

/* ---------- once after the first sign-in on this device: the 소식 받기 sheet (both unticked, 건너뛰기 always there) ---------- */
export const LS_ASKED = 'momentcut:consent-asked:';
export const consentAsked = (uid: string) => !!lsGet(LS_ASKED + uid);
export const markConsentAsked = (uid: string) => lsSet(LS_ASKED + uid, '1');
function busyScreen() {
  try { const c = document.body.classList; return ['mc-shooting', 'mc-event', 'mcs-guest', 'mcek-guest', 'mcr-guest', 'mcr-remote'].some((x) => c.contains(x)); } catch (e) { return true; }
}
let asking = false;
/** open(uid) shows the React sheet and resolves when it closes; busy() says another dialog is up. */
export async function maybeAskConsent(uid: string, open: (uid: string) => Promise<boolean>, busy: () => boolean) {
  if (asking || !uid || consentAsked(uid)) return;
  let c: Consent;
  try { c = await loadConsent(); } catch (e) { return; }
  if (c === 'legacy' || c.asked) { markConsentAsked(uid); return; }
  if (busyScreen() || busy() || location.hash.startsWith('#/shoot')) { setTimeout(() => maybeAskConsent(uid, open, busy), 8000); return; }
  asking = true;
  try { await open(uid); } finally { markConsentAsked(uid); asking = false; }
}
