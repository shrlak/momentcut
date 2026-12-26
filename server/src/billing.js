// Moment Cut 웹 결제 — Stripe Checkout (hosted page) for 베이직 월 구독 · 프로 월 구독 (subscriptions), the 행사 7일 이용권
// and 내 프레임 (one payment each). Old products (7-day 베이직/프로 passes, 플러스 월 구독) are no longer sold, still read.
// TEST MODE by default (wrangler.toml PAYMENT_MODE = "test": only sk_test_/rk_test_ keys, livemode objects refused).
//
//   POST /v1/billing-checkout { productId, currency:'krw'|'usd'|'eur' } → { orderId, url }   (url = https://checkout.stripe.com/…)
//     The client sends the currency it showed (from where the visitor is: KRW / EUR / USD); the amount comes from PRODUCTS.
//   POST /v1/billing-confirm  { orderId }                         → { status, …entitlements }   (after the redirect back)
//   POST /v1/entitlements     {}                                  → { tiers{basic,event,pro,plus}, frames, subscription, … }
//   POST /v1/billing-portal   {}                                  → { url }   (Stripe Customer Portal: 구독 관리 · 해지)
//   Stripe webhook events arrive through wallet.js POST /hooks/stripe (same STRIPE_WEBHOOK_SECRET) → onStripeEvent below:
//     checkout.session.completed / async_payment_succeeded / expired, customer.subscription.created / updated / deleted,
//     invoice.paid / payment_failed, charge.refunded / refund.created / charge.dispute.created.
//
// Money rules (same as wallet.js, see server/MARKET.md):
//   - The client sends a product id and a currency (checked against CURRENCIES), never an amount. Prices come from PRODUCTS below.
//   - An order is fulfilled only after the server itself has seen it paid: the signed webhook, or a server-side GET of the
//     Checkout Session that matches the order (id, uid, amount, currency, mode, livemode).
//   - The subscription is always re-read from Stripe (GET /v1/subscriptions/<id>), so events arriving out of order can't
//     leave a wrong state; entitlement = subscription active/trialing/past_due and current period not over.
//     basic_monthly opens tier 'basic', pro_monthly tier 'pro' (an old plus_monthly row still opens 'plus').
//   - One running web subscription per account: a second one (also basic → pro) is refused with 409 already_subscribed;
//     the buyer cancels the running one in the Customer Portal first (it stays on until the end of the paid month).
//   - In the iOS/Android app, purchases go through Apple / Google (RevenueCat, revenuecat.js); those entitlements are merged
//     into /v1/entitlements too, so one account sees the same plan everywhere.
import { HttpError, isSet, log, now, randomToken } from './util.js';
import { limitBy } from './limits.js';
import { anonId, realUser } from './account.js';
import { UID_RE } from './revenuecat.js';
import { isTest, mode, onStripeEvent, returnUrl, stripeApi, stripeKeyOk } from './wallet.js';

const DAY = 86400000;
export const LIMITS = {
  checkout: { user: [20, 3600] },
  confirm: { user: [60, 600] },
  entitlements: { user: [240, 600] },
  portal: { user: [20, 3600] }
};

// What is sold. Prices in minor units (KRW: won, USD and EUR: cents) — keep equal to js/config.js PRICES
// (server/test/billing.test.mjs checks it). EUR amounts are PLACEHOLDERS (Spencer gave KRW and USD prices only).
export const PRODUCTS = Object.freeze({
  basic_monthly: { kind: 'sub', tier: 'basic', name: 'Moment Cut 베이직 (월 구독)', krw: 9900, usd: 999, eur: 999, interval: 'month' },
  pass_event_7d: { kind: 'pass', tier: 'event', name: 'Moment Cut 행사 7일 이용권', krw: 12900, usd: 1299, eur: 1299 },
  pro_monthly: { kind: 'sub', tier: 'pro', name: 'Moment Cut 프로 (월 구독)', krw: 15000, usd: 1499, eur: 1499, interval: 'month' },
  custom_frame: { kind: 'frame', name: 'Moment Cut 내 프레임 1개', krw: 4900, usd: 499, eur: 499 }
});
// No longer sold, still read: orders and subscriptions bought earlier keep their tier until they end.
export const LEGACY = Object.freeze({
  pass_basic_7d: { kind: 'pass', tier: 'basic', name: 'Moment Cut 베이직 이용권 (7일)' },
  pass_pro_7d: { kind: 'pass', tier: 'pro', name: 'Moment Cut 프로 이용권 (7일)' },
  plus_monthly: { kind: 'sub', tier: 'plus', name: 'Moment Cut 플러스 (월 구독)', interval: 'month' }
});
export const CURRENCIES = Object.freeze(['krw', 'usd', 'eur']);
const own = (o, k) => Object.prototype.hasOwnProperty.call(o, k);
const productInfo = (id) => (own(PRODUCTS, id) ? PRODUCTS[id] : own(LEGACY, id) ? LEGACY[id] : null);
const subTier = (id) => { const p = productInfo(id); return p && p.kind === 'sub' ? p.tier : null; };
const passDays = (env) => Number(env.PASS_DAYS || env.EVENT_PASS_DAYS) || 7;
const ACTIVE = new Set(['active', 'trialing', 'past_due']);       // past_due: Stripe is still retrying the card
const liveFlag = (env) => (isTest(env) ? 0 : 1);
const backUrl = (env) => (isSet(env.BILLING_RETURN_URL) ? String(env.BILLING_RETURN_URL).trim() : returnUrl(env));
const withQuery = (u, q) => u + (u.includes('?') ? '&' : '?') + q;
const idOf = (v) => (typeof v === 'string' ? v : v && typeof v.id === 'string' ? v.id : null);

/* ---------- Stripe customers (one per uid and mode) ---------- */
async function customerRow(env, uid) {
  const c = await env.DB.prepare('SELECT customer_id, livemode FROM stripe_customers WHERE uid = ?').bind(uid).first();
  return c && c.livemode === liveFlag(env) ? c.customer_id : null;
}
async function customerFor(env, uid) {
  const have = await customerRow(env, uid);
  if (have) return have;
  const c = await stripeApi(env, 'POST', 'customers', { metadata: { uid }, description: 'Moment Cut' + (isTest(env) ? ' (test)' : '') }, 'mc_cus_' + mode(env) + '_' + uid);
  if (!c || c.object !== 'customer' || !/^cus_/.test(String(c.id))) throw new HttpError(502, 'payment_provider', 'no customer');
  await env.DB.prepare(`INSERT INTO stripe_customers (uid, customer_id, livemode, created_at) VALUES (?, ?, ?, ?)
    ON CONFLICT (uid) DO UPDATE SET customer_id = excluded.customer_id, livemode = excluded.livemode, created_at = excluded.created_at`)
    .bind(uid, c.id, liveFlag(env), now()).run();
  return c.id;
}
async function uidForCustomer(env, customerId) {
  if (!customerId) return null;
  const r = await env.DB.prepare('SELECT uid FROM stripe_customers WHERE customer_id = ?').bind(customerId).first();
  return r ? r.uid : null;
}

/* ---------- subscriptions ---------- */
// current_period_end moved from the subscription to its items in Stripe API 2025-03-31; read both shapes.
function periodEnd(s) {
  const top = Number(s && s.current_period_end) || 0;
  const items = (s && s.items && Array.isArray(s.items.data) ? s.items.data : []).map((i) => Number(i && i.current_period_end) || 0);
  const sec = Math.max(top, 0, ...items);
  return sec ? sec * 1000 : null;
}
// invoice.subscription (old API) or invoice.parent.subscription_details.subscription (2025-03-31+)
function invoiceSubscription(inv) {
  return idOf(inv && inv.subscription) ||
    idOf(inv && inv.parent && inv.parent.subscription_details && inv.parent.subscription_details.subscription) ||
    idOf(inv && inv.lines && Array.isArray(inv.lines.data) && inv.lines.data[0] && inv.lines.data[0].parent &&
      inv.lines.data[0].parent.subscription_item_details && inv.lines.data[0].parent.subscription_item_details.subscription);
}
// Re-read one subscription from Stripe and store it. Only subscriptions of our customers (or that we created) count.
async function syncSubscription(env, subId, uidHint) {
  if (!/^sub_[A-Za-z0-9]+$/.test(String(subId || ''))) return null;
  const s = await stripeApi(env, 'GET', 'subscriptions/' + encodeURIComponent(subId));
  if (!s || s.object !== 'subscription' || s.id !== subId) throw new HttpError(502, 'payment_provider', 'subscription mismatch');
  const customer = idOf(s.customer);
  const meta = s.metadata || {};
  let uid = await uidForCustomer(env, customer);
  if (!uid && uidHint && meta.uid === uidHint) uid = uidHint;
  if (!uid || !UID_RE.test(uid)) { log('billing', 'subscription of an unknown customer ignored', { sub: subId }); return null; }
  // the product the subscription was bought as (our metadata); one we can't tell is read as the old 플러스
  const pid = subTier(String(meta.product_id || '')) ? String(meta.product_id) : 'plus_monthly';
  const t = now();
  await env.DB.prepare(`INSERT INTO web_subscriptions (id, uid, product_id, customer_id, status, current_period_end, cancel_at_period_end, livemode, updated_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT (id) DO UPDATE SET status = excluded.status, current_period_end = excluded.current_period_end,
      cancel_at_period_end = excluded.cancel_at_period_end, updated_at = excluded.updated_at`)
    .bind(s.id, uid, pid, customer || '', String(s.status || 'unknown').slice(0, 24), periodEnd(s), s.cancel_at_period_end || s.cancel_at ? 1 : 0, s.livemode ? 1 : 0, t).run();
  log('billing', 'subscription synced', { status: s.status });
  return s;
}
async function activeSubscription(env, uid) {
  return env.DB.prepare(`SELECT id FROM web_subscriptions WHERE uid = ? AND livemode = ? AND status IN ('active', 'trialing', 'past_due')
    AND current_period_end > ? LIMIT 1`).bind(uid, liveFlag(env), now()).first();
}

/* ---------- orders ---------- */
function sessionMatches(env, s, o) {
  const m = s && s.metadata;
  return !!(s && s.object === 'checkout.session' && s.client_reference_id === o.id && m && m.order_id === o.id && m.uid === o.uid &&
    m.product_id === o.product_id && s.livemode === !isTest(env) && Number(s.amount_total) === o.price &&
    String(s.currency).toLowerCase() === o.currency && s.mode === (o.kind === 'sub' ? 'subscription' : 'payment') &&
    s.payment_status === 'paid' && s.status === 'complete');
}
async function fulfill(env, o, sessionObj) {
  if (o.status === 'paid' || o.status === 'refunded') return o.status;
  if (!o.session_id) return o.status;
  const s = sessionObj && sessionObj.id === o.session_id ? sessionObj : await stripeApi(env, 'GET', 'checkout/sessions/' + encodeURIComponent(o.session_id));
  if (!s || s.id !== o.session_id) throw new HttpError(502, 'payment_provider', 'session mismatch');
  if (sessionMatches(env, s, o)) {
    let subId = null;
    if (o.kind === 'sub') {
      subId = idOf(s.subscription);
      if (!subId) return 'pending';
      await syncSubscription(env, subId, o.uid);
    }
    await env.DB.prepare(`UPDATE web_orders SET status = 'paid', paid_at = ?, payment_ref = COALESCE(?, payment_ref), subscription_id = COALESCE(?, subscription_id)
      WHERE id = ? AND status IN ('pending', 'expired', 'failed')`).bind(now(), idOf(s.payment_intent), subId, o.id).run();
    log('billing', 'paid', { order: o.id, product: o.product_id });
    return 'paid';
  }
  if (s.status === 'expired') { await env.DB.prepare("UPDATE web_orders SET status = 'expired' WHERE id = ? AND status = 'pending'").bind(o.id).run(); return 'expired'; }
  if (s.payment_status === 'paid') log('billing', 'paid session does not match order', { order: o.id });
  return 'pending';
}

/* ---------- entitlements ---------- */
export async function entitlementsFor(env, uid) {
  const t = now();
  const live = liveFlag(env);
  const tiers = { basic: 0, event: 0, pro: 0, plus: 0 };
  let frames = 0;
  if (uid) {
    const orders = (await env.DB.prepare("SELECT product_id, kind, paid_at FROM web_orders WHERE uid = ? AND status = 'paid' AND livemode = ?").bind(uid, live).all()).results;
    for (const o of orders) {
      const P = productInfo(o.product_id);
      if (!P) continue;
      if (P.kind === 'frame') frames++;
      else if (P.kind === 'pass') tiers[P.tier] = Math.max(tiers[P.tier], o.paid_at + passDays(env) * DAY);
    }
    // in-app purchases (RevenueCat webhook → entitlements: 'basic' / 'pro' subscriptions, 'event' pass, old 'plus')
    const inApp = (await env.DB.prepare('SELECT entitlement, expires_at FROM entitlements WHERE user_id = ?').bind(uid).all()).results;
    for (const r of inApp) {
      if (!(r.entitlement in tiers)) continue;
      const until = r.expires_at == null ? t + DAY : r.expires_at;      // no expiry (lifetime): re-read every time
      if (until > t) tiers[r.entitlement] = Math.max(tiers[r.entitlement], until);
    }
  }
  const subs = uid ? (await env.DB.prepare('SELECT * FROM web_subscriptions WHERE uid = ? AND livemode = ? ORDER BY updated_at DESC').bind(uid, live).all()).results : [];
  let subscription = null;
  for (const s of subs) {
    const on = ACTIVE.has(s.status) && s.current_period_end > t;
    const tier = subTier(s.product_id) || 'plus';
    if (on) tiers[tier] = Math.max(tiers[tier], s.current_period_end);
    if (!subscription || (on && !subscription.active)) {
      subscription = { productId: s.product_id, tier, status: s.status, active: on, until: s.current_period_end, cancelAtPeriodEnd: !!s.cancel_at_period_end, renews: on && !s.cancel_at_period_end };
    }
  }
  for (const k of Object.keys(tiers)) if (tiers[k] <= t) tiers[k] = 0;
  return { tiers, frames, subscription, portal: !!(uid && await customerRow(env, uid)), mode: mode(env), stripe: stripeKeyOk(env), passDays: passDays(env), checkedAt: t };
}
// Paid rooms (index.js roomCreate with ENFORCE_ENTITLEMENTS): duo = 프로 (or an old 플러스), gallery = 행사 or 프로.
export async function roomAllowed(env, uid, kind, resync) {
  const okFor = (e) => (kind === 'duo' ? e.tiers.plus > 0 || e.tiers.pro > 0 : e.tiers.event > 0 || e.tiers.pro > 0);
  if (okFor(await entitlementsFor(env, uid))) return true;
  if (typeof resync === 'function' && isSet(env.REVENUECAT_SECRET_API_KEY)) {
    try { await resync(env, uid); } catch (e) { return false; }
    return okFor(await entitlementsFor(env, uid));
  }
  return false;
}

/* ---------- routes ---------- */
async function checkout(req, env, body, who) {
  realUser(who);
  const pid = String(body.productId || '');
  const P = own(PRODUCTS, pid) ? PRODUCTS[pid] : null;          // only what is sold now (LEGACY ids → 400)
  if (!P) throw new HttpError(400, 'bad_request', 'productId');
  const cur = String(body.currency || 'krw').toLowerCase();
  if (!CURRENCIES.includes(cur) || !Number.isInteger(P[cur]) || P[cur] <= 0) throw new HttpError(400, 'bad_request', 'currency');
  await limitBy(req, env, 'billingCheckout', who, LIMITS.checkout);
  if (!stripeKeyOk(env)) throw new HttpError(503, 'not_configured', 'web payments are not set up');
  if (P.kind === 'sub' && await activeSubscription(env, who.uid)) throw new HttpError(409, 'already_subscribed', 'already subscribed');
  const back = backUrl(env);
  const customer = await customerFor(env, who.uid);
  const id = 'w_' + randomToken(12), t = now(), price = P[cur];
  await env.DB.prepare(`INSERT INTO web_orders (id, uid, product_id, kind, price, currency, status, livemode, created_at)
    VALUES (?, ?, ?, ?, ?, ?, 'pending', ?, ?)`).bind(id, who.uid, pid, P.kind, price, cur, liveFlag(env), t).run();
  const sub = P.kind === 'sub';
  const params = {
    mode: sub ? 'subscription' : 'payment',
    customer,
    client_reference_id: id,
    line_items: { 0: { quantity: 1, price_data: Object.assign({ currency: cur, unit_amount: price, product_data: { name: P.name + (isTest(env) ? ' (테스트)' : '') } }, sub ? { recurring: { interval: P.interval || 'month' } } : {}) } },
    metadata: { order_id: id, uid: who.uid, product_id: pid, source: 'mc_billing' },
    locale: cur === 'krw' ? 'ko' : 'auto',
    expires_at: Math.floor(t / 1000) + 3600,
    success_url: withQuery(back, 'mc_bill=done&order=' + id),
    cancel_url: withQuery(back, 'mc_bill=cancel&order=' + id)
  };
  if (sub) params.subscription_data = { metadata: { uid: who.uid, product_id: pid, order_id: id } };
  else params.payment_intent_data = { metadata: { order_id: id, uid: who.uid, product_id: pid } };
  let s;
  try { s = await stripeApi(env, 'POST', 'checkout/sessions', params, 'mc_' + id); }
  catch (e) { await env.DB.prepare("UPDATE web_orders SET status = 'failed' WHERE id = ?").bind(id).run(); throw e; }
  if (!s || !s.id || typeof s.url !== 'string' || !/^https:\/\/checkout\.stripe\.com\//.test(s.url)) {
    await env.DB.prepare("UPDATE web_orders SET status = 'failed' WHERE id = ?").bind(id).run();
    throw new HttpError(502, 'payment_provider', 'no checkout url');
  }
  await env.DB.prepare('UPDATE web_orders SET session_id = ? WHERE id = ?').bind(s.id, id).run();
  return { orderId: id, url: s.url, test: isTest(env) };
}
async function confirm(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'billingConfirm', who, LIMITS.confirm);
  const o = await env.DB.prepare('SELECT * FROM web_orders WHERE id = ? AND uid = ?').bind(String(body.orderId || ''), who.uid).first();
  if (!o) throw new HttpError(404, 'not_found', 'order');
  const status = await fulfill(env, o);
  return Object.assign({ status, productId: o.product_id }, await entitlementsFor(env, who.uid));
}
async function entitlements(req, env, body, who) {
  await limitBy(req, env, 'entitlements', who, LIMITS.entitlements);
  if (!who || who.provider === 'anonymous') return Object.assign(await entitlementsFor(env, null), { signedIn: false });
  return Object.assign(await entitlementsFor(env, who.uid), { signedIn: true });
}
// The Customer Portal needs a configuration. Created once through the API (so nothing has to be set up in the Stripe
// dashboard) and remembered in billing_settings; STRIPE_PORTAL_CONFIG overrides it.
async function portalConfig(env, back) {
  if (isSet(env.STRIPE_PORTAL_CONFIG)) return String(env.STRIPE_PORTAL_CONFIG).trim();
  const key = 'portal_config_' + mode(env);
  const row = await env.DB.prepare('SELECT v FROM billing_settings WHERE k = ?').bind(key).first();
  if (row) return row.v;
  const site = back.replace(/[?#].*$/, '').replace(/[^/]*$/, '');
  try {
    const c = await stripeApi(env, 'POST', 'billing_portal/configurations', {
      business_profile: { headline: 'Moment Cut 구독 관리', privacy_policy_url: site + 'privacy.html', terms_of_service_url: site + 'terms.html' },
      features: {
        subscription_cancel: { enabled: true, mode: 'at_period_end' },
        payment_method_update: { enabled: true },
        invoice_history: { enabled: true },
        customer_update: { enabled: false }
      },
      default_return_url: back
    }, 'mc_portal_cfg_' + mode(env));
    if (c && /^bpc_/.test(String(c.id))) {
      await env.DB.prepare('INSERT INTO billing_settings (k, v) VALUES (?, ?) ON CONFLICT (k) DO NOTHING').bind(key, c.id).run();
      return c.id;
    }
  } catch (e) { log('billing', 'portal configuration not created; using the dashboard default', { error: String(e && e.message) }); }
  return null;
}
async function portal(req, env, body, who) {
  realUser(who);
  await limitBy(req, env, 'billingPortal', who, LIMITS.portal);
  if (!stripeKeyOk(env)) throw new HttpError(503, 'not_configured', 'web payments are not set up');
  const customer = await customerRow(env, who.uid);
  if (!customer) throw new HttpError(404, 'not_found', 'no web purchases');
  const back = withQuery(backUrl(env), 'mc_bill=portal');
  const configuration = await portalConfig(env, backUrl(env));
  const s = await stripeApi(env, 'POST', 'billing_portal/sessions', Object.assign({ customer, return_url: back, locale: 'auto' }, configuration ? { configuration } : {}));
  if (!s || typeof s.url !== 'string' || !/^https:\/\/billing\.stripe\.com\//.test(s.url)) throw new HttpError(502, 'payment_provider', 'no portal url');
  return { url: s.url };
}

/* ---------- webhook (via wallet.js /hooks/stripe) ---------- */
export async function onEvent(env, ev, obj) {
  const type = ev.type;
  if (/^checkout\.session\.(completed|async_payment_succeeded)$/.test(type)) {
    const ref = String(obj.client_reference_id || '');
    if (!ref.startsWith('w_')) return;
    const o = await env.DB.prepare('SELECT * FROM web_orders WHERE id = ?').bind(ref).first();
    if (o && o.session_id === obj.id) await fulfill(env, o, obj);
  } else if (type === 'checkout.session.expired') {
    const ref = String(obj.client_reference_id || '');
    if (ref.startsWith('w_')) await env.DB.prepare("UPDATE web_orders SET status = 'expired' WHERE id = ? AND session_id = ? AND status = 'pending'").bind(ref, String(obj.id)).run();
  } else if (/^customer\.subscription\.(created|updated|deleted|paused|resumed)$/.test(type)) {
    const mine = (obj.metadata && !!productInfo(String(obj.metadata.product_id))) ||
      await uidForCustomer(env, idOf(obj.customer)) || await env.DB.prepare('SELECT 1 AS x FROM web_subscriptions WHERE id = ?').bind(String(obj.id)).first();
    if (mine) await syncSubscription(env, obj.id);
  } else if (/^invoice\.(paid|payment_succeeded|payment_failed)$/.test(type)) {
    const sid = invoiceSubscription(obj);
    if (sid && (await uidForCustomer(env, idOf(obj.customer)))) await syncSubscription(env, sid);
  } else if (type === 'charge.refunded' || type === 'refund.created' || type === 'charge.dispute.created') {
    const pi = idOf(obj.payment_intent);
    const full = type !== 'charge.refunded' || obj.refunded === true || Number(obj.amount_refunded) >= Number(obj.amount);
    if (pi && full) {
      const r = await env.DB.prepare("UPDATE web_orders SET status = 'refunded', refunded_at = ? WHERE payment_ref = ? AND status = 'paid' AND kind != 'sub'").bind(now(), pi).run();
      if (r && r.meta && r.meta.changes) log('billing', 'order refunded', { type });
    }
  }
}
onStripeEvent(onEvent);

export const routes = {
  'billing-checkout': { fn: checkout, auth: 'required' },
  'billing-confirm': { fn: confirm, auth: 'required' },
  'entitlements': { fn: entitlements, auth: 'required' },
  'billing-portal': { fn: portal, auth: 'required' }
};
export function health(env) { return { webBilling: true, webStripe: stripeKeyOk(env) }; }
export async function cleanup(env) {
  await env.DB.prepare("UPDATE web_orders SET status = 'expired' WHERE status = 'pending' AND created_at < ?").bind(now() - DAY).run();
}
// A deleted account must not go on being charged: running subscriptions are cancelled at Stripe first (best effort,
// logged). Payment records stay 5 years with a pseudonym (전자상거래법 시행령 제6조), like wallet.js.
export async function deleteUser(env, uid) {
  const subs = (await env.DB.prepare("SELECT id FROM web_subscriptions WHERE uid = ? AND status NOT IN ('canceled', 'incomplete_expired')").bind(uid).all()).results;
  for (const s of subs) {
    try { await stripeApi(env, 'DELETE', 'subscriptions/' + encodeURIComponent(s.id)); await env.DB.prepare("UPDATE web_subscriptions SET status = 'canceled', updated_at = ? WHERE id = ?").bind(now(), s.id).run(); }
    catch (e) { log('billing', 'could not cancel a subscription on account deletion', { error: String(e && e.message) }); }
  }
  const a = await anonId(env, uid);
  await env.DB.batch([
    env.DB.prepare('UPDATE web_orders SET uid = ? WHERE uid = ?').bind(a, uid),
    env.DB.prepare('UPDATE web_subscriptions SET uid = ? WHERE uid = ?').bind(a, uid),
    env.DB.prepare('DELETE FROM stripe_customers WHERE uid = ?').bind(uid)
  ]);
}
export const _test = { sessionMatches, periodEnd, invoiceSubscription, syncSubscription, PRODUCTS, LEGACY, subTier };
