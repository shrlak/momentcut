// Paywall + web checkout, the React side of js/billing.js (openPaywall, webCheckout, askWaiver, the header chip text).
// MC.billing (loaded verbatim) keeps the plans, prices, entitlements, locks and server calls; this file only replaces its
// DOM sheets: the paywall (MC.requirePro / MC.billing.open → <Paywall/>) and the EU/EEA/UK withdrawal-waiver box
// (→ <WaiverDialog/>, shown before web checkout). Same server call as the live app:
//   billing-checkout { productId, currency, withdrawalWaiverAt? } → { url (https://checkout.stripe.com/…), orderId }.
import { MCx } from '../services';
import { openDialog, closeDialog, dialogs } from './ui';
import { navigate } from '../../router';

const B = () => MCx().billing;
const BE = () => (MCx().backend && MCx().backend.configured ? MCx().backend : null);
const CFG = () => (window as any).MC_CONFIG || {};
const signedIn = () => { try { return !!(MCx().auth && MCx().auth.signedIn && MCx().auth.signedIn()); } catch (e) { return false; } };
const native = () => { try { return !!(B() && B().native && B().native()); } catch (e) { return false; } };
const serverMode = () => { try { return !!(B() && B().server && B().server.on && B().server.on()); } catch (e) { return false; } };
const testPay = () => String(CFG().PAYMENT_MODE || 'test') === 'test';

let resolver: ((v: boolean) => void) | null = null;
/** The paywall for a feature ('nomark', 'duo' …), 'frame' (buy a custom frame) or null. Resolves true once unlocked. */
export function openPaywall(feature: string | null = null): Promise<boolean> {
  if (resolver) { const r = resolver; resolver = null; r(false); }
  openDialog('paywall', { feature });
  return new Promise((res) => { resolver = res; });
}
export function doneFor(feature: string | null): boolean {
  const b = B(); if (!b) return false;
  try {
    if (feature === 'frame') return b.frames.left() > 0;
    if (feature && b.FEATURES && b.FEATURES[feature]) return !!b.has(feature);
    const s = b.state(); return !!(s && s.active);
  } catch (e) { return false; }
}
export function closePaywall() {
  const d = dialogs().paywall; closeDialog('paywall');
  if (resolver) { const r = resolver; resolver = null; r(doneFor(d ? d.feature : null)); }
}
/** live finish(ok): close a moment after an unlock, resolving true */
export function finishPaywall() { setTimeout(() => { if (resolver) { const r = resolver; resolver = null; r(true); } closeDialog('paywall'); }, 700); }

/** MC.requirePro(feature) as the live billing.js: true at once when entitled, else the paywall. */
export async function requirePro(feature: string): Promise<boolean> {
  if (CFG().ALL_FREE) return true;
  const b = B(); if (!b) return true;
  try { if (await MCx().entitled(feature)) return true; } catch (e) { if (b.has && b.has(feature)) return true; }
  await openPaywall(feature);
  try { return !!(await MCx().entitled(feature)); } catch (e) { return !!(b.has && b.has(feature)); }
}

/* ---------- EU/EEA/UK: consent before the service starts (14-day right of withdrawal) ---------- */
export const needsWaiver = () => { try { return !!(B() && B().needsWaiver && B().needsWaiver()); } catch (e) { return false; } };
/** The waiver box (one unticked box; 결제하기 only once ticked). Resolves the time it was ticked, or null. */
export function askWaiver(productId: string): Promise<number | null> {
  return new Promise((resolve) => openDialog('waiver', { productId, resolve: (v) => { closeDialog('waiver'); resolve(v); } }));
}

let redirecting = false;
export const isRedirecting = () => redirecting || !!(B() && B().redirecting && B().redirecting());
/** live webCheckout(productId): 'redirect' (leaving for Stripe), 'cancelled' (waiver closed) or 'fallback' (test mode, no Stripe key). */
export async function webCheckout(productId: string): Promise<'redirect' | 'cancelled' | 'fallback'> {
  if (!signedIn()) { try { const A = MCx().auth; if (A && A.open) A.open(); else navigate('/login'); } catch (e) { /* */ } throw Object.assign(new Error('login'), { code: 'login_required' }); }
  let waiverAt: number | null = null;
  if (needsWaiver()) { waiverAt = await askWaiver(productId); if (!waiverAt) return 'cancelled'; }
  let r: any;
  try { r = await BE().invoke('billing-checkout', Object.assign({ productId, currency: String(B().currency()).toLowerCase() }, waiverAt ? { withdrawalWaiverAt: waiverAt } : {})); }
  catch (e: any) {
    if (e && testPay() && (e.code === 'not_configured' || (e.code === 'bad_request' && e.status === 400))) return 'fallback';
    throw e;
  }
  if (!r || typeof r.url !== 'string' || !/^https:\/\/checkout\.stripe\.com\//.test(r.url)) throw Object.assign(new Error('bad url'), { code: 'payment_provider' });
  try { sessionStorage.setItem('momentcut:billing:order', r.orderId || ''); } catch (e) { /* */ }
  redirecting = true;
  location.assign(r.url);
  return 'redirect';
}
/** Every buy button (paywall, 요금제 page): true when the plan / frame is there; false while the page goes to Stripe. */
export async function buy(productId: string): Promise<boolean> {
  const b = B(); if (!b) return false;
  if (!native() && serverMode()) {
    const r = await webCheckout(productId);
    if (r === 'redirect' || r === 'cancelled') return false;
  }
  return !!(await b.buy(productId));       // app: the store; web without the Worker: the local test purchase
}

/* ---------- header chip (live updateChip) ---------- */
export function chipText(): { text: string; title: string } | null {
  const b = B(); if (!b || CFG().ALL_FREE || !b.state) return null;
  const s = b.state(); if (!s) return null;
  const tier = s.tier, plus = !!s.plus;
  if (tier === 'free' && !plus) return null;
  const text = tier === 'pro' ? 'PRO' : tier === 'event' ? '행사' : tier === 'basic' ? '베이직' : 'PLUS';
  return { text, title: statusText() || (tier === 'free' ? '이전 플러스 구독 중' : (b.PLAN_NAME[tier] || tier) + ' 이용 중') };
}
const fmtDate = (ms: number) => { const d = new Date(ms); return `${d.getMonth() + 1}월 ${d.getDate()}일`; };
/** "베이직 월 구독 이용 중 · 1월 26일에 갱신" / "행사 7일 이용권 이용 중 · 1월 2일까지" (live statusText) */
export function statusText(): string {
  const b = B(); if (!b || !b.state || CFG().ALL_FREE) return '';
  const s = b.state(); if (!s) return '';
  const parts: string[] = [];
  if (s.tier !== 'free') {
    const sub = s.sub && s.sub.active && b.SUB_TIER && b.SUB_TIER[s.sub.productId] === s.tier ? s.sub : null;
    const end = sub && sub.until ? sub.until : s.until;
    const when = end ? ` · ${fmtDate(end)}${sub && sub.renews ? '에 갱신' : '까지'}` : '';
    if (s.tier === 'pro' && s.lifetime) parts.push('프로 평생 이용 중 · 프로모 코드');
    else parts.push(`${s.code ? '테스트 코드' : b.PLAN_NAME[s.tier]} 이용 중${when}`);
  }
  if (s.plusUntil && s.tier !== 'pro') parts.push(`이전 플러스 구독 · ${fmtDate(s.plusUntil)}까지`);
  return parts.join(' · ');
}
export const webErr = (e: any) => (B() && B().errText ? B().errText(e) : '결제 창을 열지 못했어요. 잠시 뒤 다시 시도해 주세요.');
export const hasManage = () => { try { return !!(B() && B().manageAvailable && B().manageAvailable()); } catch (e) { return false; } };
export const webSubOn = () => { try { const s = B().state(); return !native() && !!(s && s.sub && s.sub.active && !s.sub.test); } catch (e) { return false; } };
export { serverMode, testPay, native, signedIn };
