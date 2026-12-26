// Offline tests for 웹 결제 (billing.js): 베이직 / 프로 월 구독, the 행사 7일 이용권 and 내 프레임 through Stripe Checkout,
// in KRW / USD / EUR; old products (7-day 베이직/프로 passes, 플러스) still read,
// via the real Worker (src/index.js). D1 = node:sqlite with the real migrations, Stripe = a fake fetch.
// Run: node --no-warnings test/billing.test.mjs
import { DatabaseSync } from 'node:sqlite';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, readdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';
import worker from '../src/index.js';
import { b64urlEncode, hex, hmac } from '../src/util.js';
import * as billing from '../src/billing.js';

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
const DB = makeD1(join(here, '..', 'migrations'));

/* ---------- Firebase ID tokens ---------- */
const tmp = mkdtempSync(join(tmpdir(), 'mc-billing-test-'));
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

/* ---------- fake Stripe ---------- */
const calls = [];
const sessions = new Map(), subs = new Map(), customers = new Map();
let seq = 0, liveObjects = false, portalCfgFail = false;
const json = (status, body) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });
const form = (b) => new URLSearchParams(b || '');
globalThis.fetch = async (url, init = {}) => {
  const u = String(url);
  calls.push({ url: u, init });
  if (u.startsWith('https://www.googleapis.com/robot/v1/metadata/x509/')) return json(200, { k1: pem('st.crt') });
  if (u === 'https://oauth2.googleapis.com/token') return json(200, { access_token: 'ya29.test', expires_in: 3599 });
  if (u === 'https://identitytoolkit.googleapis.com/v1/accounts:delete') return json(200, {});
  if (!u.startsWith('https://api.stripe.com/v1/')) throw new Error('unexpected fetch ' + u);
  const path = u.slice('https://api.stripe.com/v1/'.length), f = form(init.body), M = init.method || 'GET';
  if (path === 'customers' && M === 'POST') {
    const id = 'cus_' + (++seq); const c = { id, object: 'customer', livemode: liveObjects, metadata: { uid: f.get('metadata[uid]') } };
    customers.set(id, c); return json(200, c);
  }
  if (path === 'checkout/sessions' && M === 'POST') {
    const id = 'cs_test_' + (++seq);
    const s = { id, object: 'checkout.session', livemode: liveObjects, url: 'https://checkout.stripe.com/c/pay/' + id, mode: f.get('mode'), customer: f.get('customer'),
      client_reference_id: f.get('client_reference_id'), amount_total: Number(f.get('line_items[0][price_data][unit_amount]')), currency: f.get('line_items[0][price_data][currency]'),
      payment_status: 'unpaid', status: 'open', subscription: null, payment_intent: null,
      metadata: { order_id: f.get('metadata[order_id]'), uid: f.get('metadata[uid]'), product_id: f.get('metadata[product_id]'), source: f.get('metadata[source]') }, _form: f };
    sessions.set(id, s); return json(200, s);
  }
  let m = path.match(/^checkout\/sessions\/(cs_test_\d+)$/);
  if (m) { const s = sessions.get(m[1]); return s ? json(200, s) : json(404, { error: { type: 'invalid_request_error' } }); }
  m = path.match(/^subscriptions\/(sub_\w+)$/);
  if (m) {
    const s = subs.get(m[1]);
    if (!s) return json(404, { error: { type: 'invalid_request_error' } });
    if (M === 'DELETE') { s.status = 'canceled'; s.canceled_at = T(); }
    return json(200, s);
  }
  if (path === 'billing_portal/configurations' && M === 'POST') return portalCfgFail ? json(400, { error: { type: 'invalid_request_error' } }) : json(200, { id: 'bpc_test_1', object: 'billing_portal.configuration', livemode: false, _form: f });
  if (path === 'billing_portal/sessions' && M === 'POST') return json(200, { id: 'bps_1', object: 'billing_portal.session', livemode: false, url: 'https://billing.stripe.com/p/session/test_1', customer: f.get('customer') });
  throw new Error('unexpected stripe call ' + M + ' ' + path);
};
// what Stripe does when the buyer pays: session complete, and for subscription mode a subscription with its period
function pay(sessionId, { periodEnd = T() + 30 * 86400, newShape = true } = {}) {
  const s = sessions.get(sessionId);
  s.payment_status = 'paid'; s.status = 'complete';
  if (s.mode === 'subscription') {
    const id = 'sub_' + (++seq);
    const sub = { id, object: 'subscription', livemode: liveObjects, customer: s.customer, status: 'active', cancel_at_period_end: false,
      metadata: { uid: s._form.get('subscription_data[metadata][uid]'), product_id: s._form.get('subscription_data[metadata][product_id]') },
      items: { object: 'list', data: [{ id: 'si_1', current_period_end: periodEnd }] } };
    if (!newShape) { sub.current_period_end = periodEnd; delete sub.items; }
    subs.set(id, sub); s.subscription = id;
  } else s.payment_intent = 'pi_' + (++seq);
  return s;
}

/* ---------- env / helpers ---------- */
const env = {
  DB, FIREBASE_PROJECT_ID: PROJECT, FIREBASE_SA_EMAIL: 'firebase-adminsdk-x@' + PROJECT + '.iam.gserviceaccount.com', FIREBASE_SA_PRIVATE_KEY: pem('sa.key'),
  RATE_LIMIT_SALT: 'salt', ALLOWED_ORIGINS: 'https://shrlak.github.io', WEB_RETURN_URLS: 'https://shrlak.github.io/momentcut/', WALLET_RETURN_URL: 'https://shrlak.github.io/momentcut/',
  PAYMENT_MODE: 'test', STRIPE_SECRET_KEY: 'sk_test_123', STRIPE_WEBHOOK_SECRET: 'whsec_test_secret_123', ENFORCE_ENTITLEMENTS: 'true', PASS_DAYS: '7'
};
let ipN = 1;
async function call(name, body, { token, e = env } = {}) {
  const headers = { 'content-type': 'application/json', 'cf-connecting-ip': '203.0.113.' + (ipN++ % 250), Origin: 'https://shrlak.github.io' };
  if (token) headers.Authorization = 'Bearer ' + token;
  const res = await worker.fetch(new Request('https://api.example.workers.dev/v1/' + name, { method: 'POST', headers, body: JSON.stringify(body || {}) }), e);
  let j = null; try { j = await res.json(); } catch (err) { j = null; }
  return { status: res.status, j };
}
async function hook(ev, { secret = env.STRIPE_WEBHOOK_SECRET, e = env } = {}) {
  const payload = JSON.stringify(Object.assign({ id: 'evt_' + (++seq), object: 'event', livemode: false, created: T() }, ev));
  const t = T();
  const sig = 't=' + t + ',v1=' + hex(await hmac(secret, t + '.' + payload));
  const res = await worker.fetch(new Request('https://api.example.workers.dev/hooks/stripe', { method: 'POST', headers: { 'Stripe-Signature': sig, 'cf-connecting-ip': '192.0.2.1' }, body: payload }), e);
  let j = null; try { j = await res.json(); } catch (err) { j = null; }
  return { status: res.status, j };
}
const q1 = (sql, ...a) => DB.raw.prepare(sql).get(...a);
const lastCall = (p) => calls.filter((c) => c.url === 'https://api.stripe.com/v1/' + p).pop();

const tokA = await idToken('userA1', 'google.com');
const tokB = await idToken('userB1', 'apple.com');
const tokAnon = await idToken('anonU1', 'anonymous');

/* ================= prices stay in step with js/config.js ================= */
{
  const src = readFileSync(join(here, '..', '..', 'js', 'config.js'), 'utf8');
  const ctx = { window: {} }; vm.runInNewContext(src, ctx);
  const P = ctx.window.MC_CONFIG.PRICES;
  ok(Object.entries(billing.PRODUCTS).every(([id, p]) => P[id] && P[id].KRW === p.krw && P[id].USD === p.usd && P[id].EUR === p.eur), 'billing.js PRODUCTS prices = js/config.js PRICES (KRW, USD, EUR)');
  ok(Object.keys(P).sort().join() === Object.keys(billing.PRODUCTS).sort().join(), 'the same products are sold on both sides');
  ok(['basic_monthly', 'pro_monthly'].every((id) => billing.PRODUCTS[id].kind === 'sub' && billing.PRODUCTS[id].interval === 'month'), 'basic_monthly / pro_monthly are monthly subscriptions');
  ok(billing.PRODUCTS.pass_event_7d.kind === 'pass' && billing.PRODUCTS.custom_frame.kind === 'frame', '행사 이용권 and 내 프레임 are one payment');
  ok(billing.PRODUCTS.basic_monthly.krw === 9900 && billing.PRODUCTS.basic_monthly.usd === 999 && billing.PRODUCTS.pro_monthly.krw === 15000 && billing.PRODUCTS.pro_monthly.usd === 1499 &&
    billing.PRODUCTS.pass_event_7d.krw === 12900 && billing.PRODUCTS.pass_event_7d.usd === 1299, "Spencer's prices: 베이직 ₩9,900/$9.99, 행사 ₩12,900/$12.99, 프로 ₩15,000/$14.99");
  ok(!billing.PRODUCTS.plus_monthly && !billing.PRODUCTS.pass_basic_7d && !billing.PRODUCTS.pass_pro_7d && billing._test.subTier('plus_monthly') === 'plus' && billing._test.subTier('pro_monthly') === 'pro',
    'old products are not sold, but still read');
}

/* ================= not configured / auth ================= */
{
  let r = await call('billing-checkout', { productId: 'basic_monthly', currency: 'usd' }, { token: tokA, e: Object.assign({}, env, { STRIPE_SECRET_KEY: '' }) });
  ok(r.status === 503 && r.j.error === 'not_configured', 'no Stripe key → 503 not_configured (client falls back to the local test purchase)');
  r = await call('billing-checkout', { productId: 'basic_monthly', currency: 'usd' }, { token: tokA, e: Object.assign({}, env, { STRIPE_SECRET_KEY: 'sk_live_123' }) });
  ok(r.status === 503, 'live key refused while PAYMENT_MODE=test');
  r = await call('billing-checkout', { productId: 'basic_monthly', currency: 'usd' }, { token: tokAnon });
  ok(r.status === 403 && r.j.error === 'login_required', 'anonymous session cannot buy');
  r = await call('billing-checkout', { productId: 'basic_monthly', currency: 'usd' });
  ok(r.status === 401, 'no token → 401');
  r = await call('billing-checkout', { productId: 'free_money', currency: 'usd' }, { token: tokA });
  ok(r.status === 400, 'unknown product → 400');
  for (const old of ['pass_basic_7d', 'pass_pro_7d', 'plus_monthly']) {
    r = await call('billing-checkout', { productId: old, currency: 'usd' }, { token: tokA });
    ok(r.status === 400, 'old product ' + old + ' is not sold → 400');
  }
  r = await call('billing-checkout', { productId: 'basic_monthly', currency: 'jpy' }, { token: tokA });
  ok(r.status === 400, 'unknown currency → 400');
  r = await call('billing-checkout', { productId: 'basic_monthly', currency: 'usd;eur' }, { token: tokA });
  ok(r.status === 400, 'odd currency → 400');
  r = await call('billing-checkout', { productId: '__proto__', currency: 'usd' }, { token: tokA });
  ok(r.status === 400, '__proto__ product → 400');
  r = await call('entitlements', {}, { token: tokAnon });
  ok(r.status === 200 && r.j.signedIn === false && r.j.tiers.plus === 0 && r.j.tiers.basic === 0 && r.j.tiers.pro === 0, 'entitlements for an anonymous session: empty');
}

/* ================= a pass (payment mode, USD) ================= */
let passOrder, passSession;
{
  const r = await call('billing-checkout', { productId: 'pass_event_7d', currency: 'usd', amount: 1 }, { token: tokA });
  ok(r.status === 200 && /^https:\/\/checkout\.stripe\.com\//.test(r.j.url) && /^w_/.test(r.j.orderId), 'pass: Checkout Session created, hosted URL');
  passOrder = r.j.orderId;
  const c = lastCall('checkout/sessions'), f = form(c.init.body);
  passSession = [...sessions.values()].pop().id;
  ok(c.init.headers.Authorization === 'Bearer sk_test_123' && c.init.headers['Idempotency-Key'] === 'mc_' + passOrder, 'pass: test key and idempotency key');
  ok(f.get('mode') === 'payment' && f.get('line_items[0][price_data][unit_amount]') === '1299' && f.get('line_items[0][price_data][currency]') === 'usd' && !f.has('line_items[0][price_data][recurring][interval]'),
    'pass: mode=payment, server price $12.99 (client amount ignored), no recurring');
  ok(/테스트/.test(f.get('line_items[0][price_data][product_data][name]')) && f.get('metadata[uid]') === 'userA1' && f.get('metadata[product_id]') === 'pass_event_7d' && f.get('payment_intent_data[metadata][order_id]') === passOrder, 'pass: 테스트 label and metadata');
  ok(f.get('success_url') === 'https://shrlak.github.io/momentcut/?mc_bill=done&order=' + passOrder && f.get('cancel_url').includes('mc_bill=cancel'), 'pass: return URLs');
  ok(/^cus_/.test(f.get('customer')) && q1('SELECT customer_id FROM stripe_customers WHERE uid = ?', 'userA1').customer_id === f.get('customer'), 'pass: Stripe customer created and remembered');
  let e = await call('billing-confirm', { orderId: passOrder }, { token: tokA });
  ok(e.status === 200 && e.j.status === 'pending' && e.j.tiers.event === 0, 'pass: unpaid → nothing');
  e = await call('billing-confirm', { orderId: passOrder }, { token: tokB });
  ok(e.status === 404, 'pass: someone else cannot confirm the order');
  const s = pay(passSession);
  s.amount_total = 1; e = await call('billing-confirm', { orderId: passOrder }, { token: tokA });
  ok(e.j.status === 'pending' && e.j.tiers.event === 0, 'pass: amount mismatch → nothing');
  s.amount_total = 1299; s.currency = 'krw'; e = await call('billing-confirm', { orderId: passOrder }, { token: tokA });
  ok(e.j.tiers.event === 0, 'pass: currency mismatch → nothing');
  s.currency = 'usd';
  // webhook delivers it
  let h = await hook({ type: 'checkout.session.completed', data: { object: s } }, { secret: 'whsec_wrong' });
  ok(h.status === 400 && h.j.error === 'bad_signature', 'webhook: wrong secret → 400');
  h = await hook({ type: 'checkout.session.completed', livemode: true, data: { object: Object.assign({}, s, { livemode: true }) } });
  ok(h.status === 200 && h.j.ignored === true && q1('SELECT status FROM web_orders WHERE id = ?', passOrder).status === 'pending', 'webhook: livemode event ignored in test mode');
  h = await hook({ type: 'checkout.session.completed', data: { object: s } });
  ok(h.status === 200 && q1('SELECT status, payment_ref FROM web_orders WHERE id = ?', passOrder).status === 'paid', 'webhook checkout.session.completed → order paid');
  e = await call('entitlements', {}, { token: tokA });
  ok(e.j.signedIn && Math.abs(e.j.tiers.event - (Date.now() + 7 * 86400000)) < 5000 && e.j.tiers.basic === 0 && e.j.tiers.plus === 0, 'entitlements: 행사 for 7 days');
  e = await call('billing-confirm', { orderId: passOrder }, { token: tokA });
  ok(e.j.status === 'paid', 'confirm after webhook: still paid once');
  // refund ends it
  h = await hook({ type: 'charge.refunded', data: { object: { object: 'charge', payment_intent: s.payment_intent, refunded: true, amount: 1299, amount_refunded: 1299 } } });
  e = await call('entitlements', {}, { token: tokA });
  ok(h.status === 200 && e.j.tiers.event === 0 && q1('SELECT status FROM web_orders WHERE id = ?', passOrder).status === 'refunded', 'charge.refunded → pass ends');
}

/* ================= custom frame (KRW) ================= */
{
  const r = await call('billing-checkout', { productId: 'custom_frame', currency: 'krw' }, { token: tokA });
  const f = form(lastCall('checkout/sessions').init.body);
  ok(r.status === 200 && f.get('mode') === 'payment' && f.get('line_items[0][price_data][unit_amount]') === '4900' && f.get('line_items[0][price_data][currency]') === 'krw' && f.get('locale') === 'ko', 'frame: ₩4,900, mode=payment, Korean page');
  const s = pay([...sessions.values()].pop().id);
  const e = await call('billing-confirm', { orderId: r.j.orderId }, { token: tokA });
  ok(e.j.status === 'paid' && e.j.frames === 1, 'frame: confirm (redirect path) → 1 frame');
  void s;
}

/* ================= EUR (Europe) ================= */
{
  const tokEu = await idToken('userEU1', 'google.com');
  let r = await call('billing-checkout', { productId: 'pass_event_7d', currency: 'EUR' }, { token: tokEu });
  let f = form(lastCall('checkout/sessions').init.body);
  ok(r.status === 200 && f.get('mode') === 'payment' && f.get('line_items[0][price_data][currency]') === 'eur' && f.get('line_items[0][price_data][unit_amount]') === '1299' && f.get('locale') === 'auto',
    'EUR: 행사 이용권 €12.99 (server price), mode=payment');
  ok(q1('SELECT currency, price FROM web_orders WHERE id = ?', r.j.orderId).currency === 'eur', 'EUR: order stored in eur (migration 0006)');
  const s = pay([...sessions.values()].pop().id);
  let e = await call('billing-confirm', { orderId: r.j.orderId }, { token: tokEu });
  ok(e.j.status === 'paid' && e.j.tiers.event > Date.now(), 'EUR: paid → 행사 for 7 days');
  r = await call('billing-checkout', { productId: 'basic_monthly', currency: 'eur' }, { token: tokEu });
  f = form(lastCall('checkout/sessions').init.body);
  ok(r.status === 200 && f.get('mode') === 'subscription' && f.get('line_items[0][price_data][unit_amount]') === '999' && f.get('line_items[0][price_data][currency]') === 'eur' &&
    f.get('line_items[0][price_data][recurring][interval]') === 'month', 'EUR: 베이직 €9.99 a month, subscription');
  void s;
}

/* ================= 프로 월 구독 ================= */
let subId;
{
  const r = await call('billing-checkout', { productId: 'pro_monthly', currency: 'usd' }, { token: tokB });
  const f = form(lastCall('checkout/sessions').init.body);
  ok(r.status === 200 && f.get('mode') === 'subscription' && f.get('line_items[0][price_data][recurring][interval]') === 'month' && f.get('line_items[0][price_data][unit_amount]') === '1499',
    'pro: mode=subscription, inline price_data with recurring month, $14.99');
  ok(f.get('subscription_data[metadata][uid]') === 'userB1' && f.get('subscription_data[metadata][product_id]') === 'pro_monthly' && !f.has('payment_intent_data[metadata][order_id]'), 'pro: subscription metadata, no payment_intent_data');
  const s = pay([...sessions.values()].pop().id);
  subId = s.subscription;
  const h = await hook({ type: 'checkout.session.completed', data: { object: s } });
  let e = await call('entitlements', {}, { token: tokB });
  ok(h.status === 200 && e.j.tiers.pro > Date.now() + 29 * 86400000 && e.j.tiers.plus === 0 && e.j.tiers.basic === 0 && e.j.subscription && e.j.subscription.active && e.j.subscription.renews &&
    e.j.subscription.productId === 'pro_monthly' && e.j.subscription.tier === 'pro' && e.j.portal === true, 'pro: tier pro for the period, renews, portal available');
  ok(q1('SELECT status, subscription_id FROM web_orders WHERE id = ?', r.j.orderId).subscription_id === subId, 'pro: order linked to the subscription');
  let again = await call('billing-checkout', { productId: 'pro_monthly', currency: 'usd' }, { token: tokB });
  ok(again.status === 409 && again.j.error === 'already_subscribed', 'pro: a second subscription is refused');
  again = await call('billing-checkout', { productId: 'basic_monthly', currency: 'usd' }, { token: tokB });
  ok(again.status === 409 && again.j.error === 'already_subscribed', 'pro → basic: refused while pro runs (one web subscription per account)');
  again = await call('billing-checkout', { productId: 'pass_event_7d', currency: 'usd' }, { token: tokB });
  ok(again.status === 200, 'a 행사 이용권 can still be bought next to a subscription');
  // renewal: invoice.paid (new API shape: parent.subscription_details) → period moves on
  subs.get(subId).items.data[0].current_period_end = T() + 60 * 86400;
  await hook({ type: 'invoice.paid', data: { object: { object: 'invoice', customer: s.customer, parent: { subscription_details: { subscription: subId } } } } });
  e = await call('entitlements', {}, { token: tokB });
  ok(e.j.tiers.pro > Date.now() + 59 * 86400000, 'invoice.paid → renewed period');
  // cancel at period end (portal): still on until the end
  subs.get(subId).cancel_at_period_end = true;
  await hook({ type: 'customer.subscription.updated', data: { object: { id: subId, object: 'subscription', customer: s.customer, metadata: {} } } });
  e = await call('entitlements', {}, { token: tokB });
  ok(e.j.tiers.pro > Date.now() && e.j.subscription.cancelAtPeriodEnd && !e.j.subscription.renews, 'cancel at period end → still on, no renewal');
  // ended
  subs.get(subId).status = 'canceled';
  await hook({ type: 'customer.subscription.deleted', data: { object: { id: subId, object: 'subscription', customer: s.customer, status: 'active', metadata: {} } } });
  e = await call('entitlements', {}, { token: tokB });
  ok(e.j.tiers.pro === 0 && e.j.subscription && !e.j.subscription.active, 'customer.subscription.deleted → pro ends (state re-read from Stripe, not the event body)');
  // a forged-looking event for a stranger's subscription is ignored
  subs.set('sub_foreign', { id: 'sub_foreign', object: 'subscription', livemode: false, customer: 'cus_stranger', status: 'active', metadata: {}, current_period_end: T() + 1e6 });
  const before = calls.length;
  await hook({ type: 'customer.subscription.updated', data: { object: { id: 'sub_foreign', object: 'subscription', customer: 'cus_stranger', metadata: {} } } });
  ok(!q1('SELECT 1 AS x FROM web_subscriptions WHERE id = ?', 'sub_foreign') && calls.length === before, 'subscription of an unknown customer: not stored, no Stripe call');
  // old API shape: current_period_end on the subscription
  ok(billing._test.periodEnd({ current_period_end: 100 }) === 100000 && billing._test.periodEnd({ items: { data: [{ current_period_end: 50 }, { current_period_end: 70 }] } }) === 70000, 'period end read from both API shapes');
  ok(billing._test.invoiceSubscription({ subscription: 'sub_x' }) === 'sub_x' && billing._test.invoiceSubscription({ parent: { subscription_details: { subscription: 'sub_y' } } }) === 'sub_y', 'invoice subscription read from both API shapes');
}

/* ================= room enforcement uses web entitlements ================= */
{
  const tokC = await idToken('userC1', 'google.com');
  let r = await call('room-create', { action: 'create', kind: 'duo' }, { token: tokC });
  ok(r.status === 402, 'duo room without a plan → 402 (ENFORCE_ENTITLEMENTS on)');
  let c = await call('billing-checkout', { productId: 'basic_monthly', currency: 'krw' }, { token: tokC });
  let f = form(lastCall('checkout/sessions').init.body);
  ok(f.get('line_items[0][price_data][unit_amount]') === '9900' && f.get('line_items[0][price_data][currency]') === 'krw', 'basic: ₩9,900 a month');
  let s = pay([...sessions.values()].pop().id, { newShape: false });
  let e = await call('billing-confirm', { orderId: c.j.orderId }, { token: tokC });
  ok(e.j.status === 'paid' && e.j.tiers.basic > Date.now() + 29 * 86400000 && e.j.tiers.pro === 0, 'basic subscription → tier basic (old API shape)');
  r = await call('room-create', { action: 'create', kind: 'duo' }, { token: tokC });
  ok(r.status === 402, 'duo (친구와) is not part of 베이직 → 402');
  r = await call('room-create', { action: 'create', kind: 'gallery' }, { token: tokC });
  ok(r.status === 402, 'gallery (행사) is not part of 베이직 → 402');
  // 베이직 ends, then 프로
  subs.get(s.subscription).status = 'canceled';
  await hook({ type: 'customer.subscription.deleted', data: { object: { id: s.subscription, object: 'subscription', customer: s.customer, metadata: {} } } });
  c = await call('billing-checkout', { productId: 'pro_monthly', currency: 'krw' }, { token: tokC });
  ok(c.status === 200, 'after 베이직 ended, 프로 can be bought');
  s = pay([...sessions.values()].pop().id);
  await call('billing-confirm', { orderId: c.j.orderId }, { token: tokC });
  r = await call('room-create', { action: 'create', kind: 'duo' }, { token: tokC });
  ok(r.status === 200 && r.j.code, 'duo room with 프로 (bought on the web) → allowed');
  r = await call('room-create', { action: 'create', kind: 'gallery' }, { token: tokC });
  ok(r.status === 200, 'gallery with 프로 (프로 has every 행사 feature) → allowed');
}

/* ================= old products are still read ================= */
{
  const t = Date.now();
  DB.raw.prepare("INSERT INTO web_orders (id, uid, product_id, kind, price, currency, status, livemode, created_at, paid_at) VALUES ('w_oldpassbasic00001', 'userL1', 'pass_basic_7d', 'pass', 999, 'usd', 'paid', 0, ?, ?)").run(t, t);
  DB.raw.prepare("INSERT INTO web_subscriptions (id, uid, product_id, customer_id, status, current_period_end, cancel_at_period_end, livemode, updated_at) VALUES ('sub_oldplus', 'userL1', 'plus_monthly', 'cus_old', 'active', ?, 0, 0, ?)").run(t + 20 * 86400000, t);
  const e = await call('entitlements', {}, { token: await idToken('userL1') });
  ok(e.j.tiers.basic > t + 6 * 86400000 && e.j.tiers.plus > t + 19 * 86400000 && e.j.tiers.pro === 0, 'an old 7-day 베이직 pass and an old 플러스 subscription keep working');
  const r = await call('room-create', { action: 'create', kind: 'duo' }, { token: await idToken('userL1') });
  ok(r.status === 200, 'old 플러스 still opens duo rooms');
}

/* ================= portal ================= */
{
  let r = await call('billing-portal', {}, { token: tokB });
  const sc = lastCall('billing_portal/sessions'), f = form(sc.init.body);
  const cf = form(lastCall('billing_portal/configurations').init.body);
  ok(r.status === 200 && r.j.url.startsWith('https://billing.stripe.com/') && f.get('configuration') === 'bpc_test_1' && f.get('return_url').includes('mc_bill=portal'), 'portal: session with our configuration, returns to the app');
  ok(cf.get('features[subscription_cancel][enabled]') === 'true' && cf.get('features[subscription_cancel][mode]') === 'at_period_end' && /terms\.html$/.test(cf.get('business_profile[terms_of_service_url]')), 'portal configuration: cancel at period end, terms link');
  const nCfg = calls.filter((c) => c.url.endsWith('billing_portal/configurations')).length;
  await call('billing-portal', {}, { token: tokB });
  ok(calls.filter((c) => c.url.endsWith('billing_portal/configurations')).length === nCfg, 'portal configuration created once, then reused');
  r = await call('billing-portal', {}, { token: await idToken('nobody1') });
  ok(r.status === 404, 'portal without any web purchase → 404');
}

/* ================= livemode refusal on API answers ================= */
{
  liveObjects = true;
  const r = await call('billing-checkout', { productId: 'basic_monthly', currency: 'usd' }, { token: await idToken('userD1') });
  ok(r.status === 503 && r.j.error === 'not_configured', 'a livemode Stripe answer in test mode → refused');
  liveObjects = false;
}

/* ================= account deletion cancels the subscription ================= */
{
  const tokE = await idToken('userE1', 'google.com');
  const c = await call('billing-checkout', { productId: 'basic_monthly', currency: 'usd' }, { token: tokE });
  const s = pay([...sessions.values()].pop().id);
  await call('billing-confirm', { orderId: c.j.orderId }, { token: tokE });
  const r = await call('delete-account', { confirm: 'DELETE' }, { token: tokE });
  ok(r.status === 200 && subs.get(s.subscription).status === 'canceled', 'delete-account cancels the running monthly subscription at Stripe');
  ok(!q1('SELECT 1 AS x FROM web_orders WHERE uid = ?', 'userE1') && q1("SELECT COUNT(*) AS n FROM web_orders WHERE uid LIKE 'del_%'").n >= 1, 'payment records kept with a pseudonym');
}

/* ================= health / cleanup ================= */
{
  const res = await worker.fetch(new Request('https://api.example.workers.dev/health'), env);
  const j = await res.json();
  ok(j.webBilling === true && j.webStripe === true, '/health reports webBilling + webStripe');
}

console.log(fails ? `${fails} FAILED, ${passes} passed` : `all ${passes} billing tests passed`);
process.exit(fails ? 1 : 0);
