// Moment Cut 요금제 (plan table). One builder for two places:
//  - in the app: MC.pricing — a 설정 page "요금제" (MC.shell.addSettingsSection, group 계정) with buy buttons wired to
//    MC.billing.buy, also opened from the paywall ("요금제 자세히 보기") and the header chip; without the shell, a sheet.
//  - pricing.html: window.MCPricing.mountPage(el) — the same table, read-only, prices from js/config.js.
// Plans (owner's model, 2026-12-26): 무료 · 베이직 월 구독 · 행사 7일 이용권 (one payment) · 프로 월 구독, plus 내 프레임
// sold one by one. One currency, from where the visitor is (js/config.js MC_REGION: KRW / EUR / USD); no toggle.
// Prices and the feature → plan table come from window.MC_CONFIG (js/config.js). Nothing here charges anything.
(() => {
  'use strict';
  const CFG = window.MC_CONFIG || {};
  const PRICES = CFG.PRICES || {};
  const DAYS = CFG.PASS_DAYS || 7;
  const DEV = CFG.DEVICES || { free: 1, basic: 1, event: 3, pro: 5 };
  const P = CFG.PRODUCTS || {};
  const ID = { basic: P.BASIC_MONTHLY || 'basic_monthly', event: P.PASS_EVENT || 'pass_event_7d', pro: P.PRO_MONTHLY || 'pro_monthly', frame: P.CUSTOM_FRAME || 'custom_frame' };
  const TIERS = ['free', 'basic', 'event', 'pro'];
  const SUB = { basic: true, event: false, pro: true };       // monthly subscription (true) or one payment (false)
  const FEATS = CFG.FEATURES || {};
  const rank = (t) => Math.max(0, TIERS.indexOf(t));

  const T = {
    ko: {
      title: '요금제', lead: '촬영과 꾸미기는 언제나 무료예요. 매일 쓰면 월 구독을, 행사 하루에는 7일 이용권을 골라요.',
      cols: { free: '무료', basic: '베이직 월', event: '행사 7일', pro: '프로 월' },
      names: { free: '무료', basic: '베이직 월 구독', event: '행사 7일 이용권', pro: '프로 월 구독' },
      subs: { free: '언제나', basic: '월 구독', event: `${DAYS}일 이용권`, pro: '월 구독' },
      best: '추천', feature: '기능',
      shoot: '촬영·꾸미기·QR로 받기', mark: '워터마크', markFree: '작게 들어가요', none: '없음',
      frames: '기본 프레임·스티커', half: '절반', all: '모두',
      devices: '기기 수', deviceN: (n) => `${n}대`, period: '결제', always: '계속 무료', monthly: '매달 자동 갱신', once: `한 번 · ${DAYS}일`, price: '가격', free: '무료',
      perMonth: (p) => `월 ${p}`,
      subRenew: '베이직·프로 월 구독은 해지할 때까지 매달 자동으로 갱신되고 결제돼요. 구독 관리에서 언제든 해지할 수 있고, 해지해도 결제한 달 끝까지 쓸 수 있어요.',
      passOnce: `행사 이용권은 한 번만 결제하고 ${DAYS}일 동안 써요. 자동으로 갱신되지 않아요.`,
      frameTitle: '내 프레임 (직접 만든 프레임)', frameLine: (p) => `기본 프레임은 무료, 직접 만든 프레임은 하나에 ${p}이에요.`,
      frameMore: '한 번 결제하면 그 프레임을 계속 쓰고 고칠 수 있어요. 구독·이용권과 따로예요.',
      refund: '사용하지 않았다면 결제 후 7일 안에 전액 환불돼요.',
      curNote: (c) => ({ KRW: '가격은 원(₩)으로 보여요.', USD: '가격은 미국 달러($)로 보여요.', EUR: '가격은 유로(€)로 보여요.' }[c] || ''),
      store: 'iPhone·iPad 앱에서는 Apple App Store로 결제하고, 환불도 App Store에서 요청해요. 앱에는 App Store 가격(세금 포함)이 표시돼요.',
      buy: '구매', subscribe: '구독하기', test: '테스트 결제', own: '이용 중', incl: '포함돼 있어요', soon: '준비 중', buyFrame: '프레임 1개 구매', frameLeft: (n) => `저장할 수 있는 새 프레임 ${n}개`,
      otherSub: '지금 구독을 해지한 뒤 바꿀 수 있어요', manage: '구독 관리', restore: '구매 복원', restoring: '구매 내역을 확인하는 중이에요…',
      restored: '구매를 복원했어요.', nothing: '복원할 구매 내역이 없어요.',
      redirect: 'Stripe 결제 창으로 이동하고 있어요…', subState: (name, d, renews) => `${name} 이용 중 · ${d}${renews ? '에 갱신' : '까지'}`,
      testNote: '테스트 결제 모드예요 · 실제로 청구되지 않아요', done: '결제가 끝났어요', doneTest: '테스트 결제가 끝났어요. 실제로 청구되지 않았어요.',
      fail: '결제를 마치지 못했어요. 잠시 뒤 다시 시도해 주세요.', web: '실제 결제는 App Store의 iPhone·iPad 앱에서 할 수 있어요.',
      soonMsg: '이 상품은 아직 준비 중이에요.', yes: '있어요', no: '없어요'
    }
  };
  const L = T.ko;

  /* ---------- prices: one currency per visitor ---------- */
  function currency() {
    try { if (window.MC && window.MC.billing && window.MC.billing.currency) return window.MC.billing.currency(); } catch (e) { /* ignore */ }
    try { if (window.MC_REGION && window.MC_REGION.currency) return window.MC_REGION.currency(); } catch (e) { /* ignore */ }
    return 'USD';
  }
  // tests only (never shown in the UI)
  function setCurrency(c) {
    try { if (window.MC && window.MC.billing && window.MC.billing.setCurrency) { window.MC.billing.setCurrency(c); return; } } catch (e) { /* ignore */ }
    try { if (c === 'KRW' || c === 'USD' || c === 'EUR') localStorage.setItem('mc_test_currency', c); else localStorage.removeItem('mc_test_currency'); } catch (e) { /* ignore */ }
  }
  function price(id, cur) {
    const p = PRICES[id];
    if (!p) return '';
    cur = cur || currency();
    if (cur === 'EUR' && p.EUR != null) return '€' + (p.EUR / 100).toFixed(2);
    if (cur === 'USD' || cur === 'EUR') return '$' + (p.USD / 100).toFixed(2);
    return '₩' + String(Math.round(p.KRW)).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  }
  const planPrice = (t, cur) => (t === 'free' ? L.free : SUB[t] ? L.perMonth(price(ID[t], cur)) : price(ID[t], cur));

  /* ---------- rows ---------- */
  const has = (feat, tier) => !!FEATS[feat] && rank(tier) >= rank(FEATS[feat].tier);
  // [label, free, basic, event, pro]; true/false → ✓ / –
  function rows(cur) {
    const r = [];
    r.push([L.shoot, true, true, true, true]);
    r.push([L.mark, L.markFree, L.none, L.none, L.none]);
    r.push([L.frames, L.half, L.all, L.all, L.all]);
    for (const k of ['studio', 'event', 'gallery', 'duo', 'relay', 'remote', 'album']) if (FEATS[k]) r.push([FEATS[k].name, ...TIERS.map((t) => t !== 'free' && has(k, t))]);
    r.push([L.devices, ...TIERS.map((t) => L.deviceN(DEV[t] || 1))]);
    r.push([L.period, L.always, L.monthly, L.once, L.monthly]);
    r.push([L.price, ...TIERS.map((t) => planPrice(t, cur))]);
    return r;
  }

  /* ---------- DOM ---------- */
  function h(tag, attrs, ...kids) {
    const e = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs || {})) {
      if (v == null || v === false) continue;
      if (k === 'text') e.textContent = v;
      else if (k === 'class') e.className = v;
      else if (k.startsWith('on') && typeof v === 'function') e.addEventListener(k.slice(2), v);
      else e.setAttribute(k, v === true ? '' : String(v));
    }
    for (const c of kids.flat()) if (c != null && c !== false) e.appendChild(typeof c === 'string' ? document.createTextNode(c) : c);
    return e;
  }
  const cell = (v) => (v === true ? h('span', { class: 'mcpr-yes', text: '✓', 'aria-label': L.yes, role: 'img' })
    : v === false ? h('span', { class: 'mcpr-no', text: '–', 'aria-label': L.no, role: 'img' }) : document.createTextNode(String(v)));

  const CSS = `
  .mcpr{--pr-gold:var(--mc-gold,var(--gold,#f2c14e));--pr-line:var(--mc-border,var(--line,rgba(255,255,255,.14)));--pr-panel:var(--mc-surface,var(--panel,rgba(255,255,255,.07)));
    --pr-muted:var(--mc-muted,var(--muted,#b9c3d6));color:inherit;font-size:15px;line-height:1.55}
  .mcpr-head{display:flex;flex-wrap:wrap;align-items:flex-end;justify-content:space-between;gap:10px;margin:0 0 12px}
  .mcpr-head p{margin:0;color:var(--pr-muted);font-size:14px;max-width:46ch}
  .mcpr-test{margin:0 0 12px;padding:8px 12px;border:1px dashed var(--pr-gold);border-radius:12px;color:var(--pr-gold);font-size:13px;text-align:center}
  .mcpr-scroll{overflow-x:auto;-webkit-overflow-scrolling:touch;border:1px solid var(--pr-line);border-radius:16px}
  .mcpr table{width:100%;min-width:560px;border-collapse:collapse;font-size:14px}
  .mcpr th,.mcpr td{padding:10px 10px;border-bottom:1px solid var(--pr-line);text-align:center;vertical-align:middle}
  .mcpr tbody tr:last-child th,.mcpr tbody tr:last-child td{border-bottom:none}
  .mcpr th[scope="row"]{text-align:left;font-weight:normal;color:inherit;position:sticky;left:0;background:var(--mc-ink-2,var(--bg1,#0d1b33))}
  .mcpr thead th{font-weight:600;vertical-align:bottom}
  .mcpr thead th small{display:block;font-weight:normal;color:var(--pr-muted);font-size:12px}
  .mcpr .mcpr-best{display:inline-block;margin-left:4px;font-size:11px;background:var(--pr-gold);color:#2a1d00;border-radius:999px;padding:1px 7px;vertical-align:2px;font-weight:600}
  .mcpr col.best,.mcpr td.best,.mcpr th.best{background:rgba(242,193,78,.08)}
  .mcpr-yes{color:var(--pr-gold);font-weight:700}
  .mcpr-no{color:var(--pr-muted)}
  .mcpr tr.price td{color:var(--pr-gold);font-size:16px;font-weight:600;white-space:nowrap}
  .mcpr-buy{min-height:44px;min-width:84px;border-radius:12px;border:1px solid var(--pr-gold);background:var(--pr-gold);color:#2a1d00;font:inherit;font-size:14px;font-weight:600;cursor:pointer;padding:0 12px}
  .mcpr-buy:disabled{background:none;color:var(--pr-muted);border-color:var(--pr-line);cursor:default;font-weight:normal}
  .mcpr-buy:focus-visible{outline:2px solid var(--pr-gold);outline-offset:2px}
  .mcpr-cards{display:none;list-style:none;margin:0;padding:0;gap:10px;flex-direction:column}
  .mcpr-card{border:1px solid var(--pr-line);border-radius:16px;padding:14px;background:var(--pr-panel)}
  .mcpr-card.best{border-color:var(--pr-gold)}
  .mcpr-card h3{margin:0;font-size:17px;display:flex;align-items:baseline;justify-content:space-between;gap:8px}
  .mcpr-card h3 b{color:var(--pr-gold);font-size:17px;white-space:nowrap}
  .mcpr-card ul{list-style:none;margin:8px 0 10px;padding:0;font-size:14px}
  .mcpr-card li{display:flex;justify-content:space-between;gap:8px;padding:3px 0;border-bottom:1px dashed var(--pr-line)}
  .mcpr-card li:last-child{border-bottom:none}
  .mcpr-card .mcpr-buy{width:100%}
  .mcpr-substate{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:10px;margin:0 0 12px;padding:12px 14px;border:1px solid var(--pr-gold);border-radius:14px;background:rgba(242,193,78,.08)}
  .mcpr-substate p{margin:0;font-size:14px}
  .mcpr-acts{display:flex;flex-wrap:wrap;gap:8px}
  .mcpr-manage{min-height:44px;border-radius:12px;border:1px solid var(--pr-line);background:none;color:inherit;font:inherit;font-size:14px;cursor:pointer;padding:0 12px}
  .mcpr-manage:focus-visible{outline:2px solid var(--pr-gold);outline-offset:2px}
  .mcpr-frame{margin:14px 0 0;padding:14px;border:1px solid var(--pr-line);border-radius:16px;background:var(--pr-panel);display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:10px}
  .mcpr-frame b{display:block;font-weight:600}
  .mcpr-frame p{margin:2px 0 0;color:var(--pr-muted);font-size:13px}
  .mcpr-notes{margin:14px 0 0;padding-left:20px;color:var(--pr-muted);font-size:13px}
  .mcpr-notes li{margin:3px 0}
  .mcpr-msg{min-height:20px;margin:10px 0 0;text-align:center;color:var(--pr-gold);font-size:14px}
  @media (max-width:420px){.mcpr-scroll{display:none}.mcpr-cards{display:flex}}
  `;
  let cssDone = false;
  function css() { if (cssDone || typeof document === 'undefined') return; cssDone = true; const st = document.createElement('style'); st.textContent = CSS; document.head.appendChild(st); }

  // opts: {buy: async (productId) => boolean|undefined (null = read-only), tier: () => tier, testMode, left: () => n, storePrice,
  //        subscription: () => {productId, active, until, renews} | null, webSub: () => bool, manage, canManage, errText, redirecting}
  function render(box, opts) {
    opts = opts || {};
    css();
    box.textContent = '';
    const root = h('div', { class: 'mcpr' });
    const cur = currency();
    const tierNow = typeof opts.tier === 'function' ? opts.tier() : 'free';
    const own = (t) => t !== 'free' && rank(tierNow) >= rank(t);
    const sub = typeof opts.subscription === 'function' ? opts.subscription() : null;
    const webSub = typeof opts.webSub === 'function' ? !!opts.webSub() : false;
    const msg = h('p', { class: 'mcpr-msg', 'aria-live': 'polite' });
    const rerender = () => render(box, opts);
    root.appendChild(h('div', { class: 'mcpr-head' }, h('p', { text: L.lead })));
    if (opts.testMode) root.appendChild(h('p', { class: 'mcpr-test', text: L.testNote }));

    // the running subscription, with 구독 관리
    const dd = (ms) => { const d = new Date(ms); return `${d.getMonth() + 1}월 ${d.getDate()}일`; };
    const subTier = sub && sub.active ? ({ [ID.basic]: 'basic', [ID.pro]: 'pro' }[sub.productId] || null) : null;
    const manageBtn = opts.buy && typeof opts.manage === 'function' && (typeof opts.canManage !== 'function' || opts.canManage())
      ? h('button', { type: 'button', class: 'mcpr-manage', text: L.manage, onclick: () => opts.manage() }) : null;
    // app: 구매 복원 (App Store 3.1.1 asks for it next to the purchases)
    const restoreBtn = opts.buy && typeof opts.restore === 'function' ? h('button', { type: 'button', class: 'mcpr-manage', text: L.restore, onclick: async () => {
      msg.textContent = L.restoring;
      let ok = false; try { ok = await opts.restore(); } catch (e) { ok = false; }
      if (ok) { rerender(); const m = box.querySelector('.mcpr-msg'); if (m) m.textContent = L.restored; } else msg.textContent = L.nothing;
    } }) : null;
    if ((subTier && sub.until) || manageBtn || restoreBtn) {
      root.appendChild(h('div', { class: 'mcpr-substate' },
        subTier && sub.until ? h('p', { class: 'mcpr-plusstate', text: L.subState(L.names[subTier], dd(sub.until), !!sub.renews) }) : h('p', null),
        manageBtn || restoreBtn ? h('div', { class: 'mcpr-acts' }, manageBtn, restoreBtn) : null));
    }

    async function doBuy(id, btn) {
      if (!opts.buy) return;
      const all = root.querySelectorAll('.mcpr-buy');
      all.forEach((b) => { b.dataset.was = b.disabled ? '1' : ''; b.disabled = true; });
      msg.textContent = '';
      let ok = false;
      try { ok = await opts.buy(id); } catch (e) { if (!(e && (e.userCancelled || String(e.code) === '1'))) msg.textContent = (opts.errText && e && e.code && !opts.native ? opts.errText(e) : '') || L.fail; }
      if (!ok && opts.redirecting && opts.redirecting()) { msg.textContent = L.redirect; return; }
      if (ok) { rerender(); const m = box.querySelector('.mcpr-msg'); if (m) m.textContent = opts.testMode ? L.doneTest : L.done; return; }
      all.forEach((b) => { b.disabled = b.dataset.was === '1'; });
      if (!msg.textContent && opts.native) msg.textContent = L.soonMsg;
      void btn;
    }
    const buyBtn = (t, id) => {
      if (!opts.buy || t === 'free') return null;
      const mine = own(t);
      // the web keeps one subscription per account: switching waits until the running one is cancelled (구독 관리)
      const blocked = !mine && SUB[t] && webSub;
      const verb = SUB[t] ? L.subscribe : L.buy;
      const text = mine ? (tierNow === t ? L.own : L.incl) : blocked ? L.otherSub : opts.testMode ? `${verb} · ${L.test}` : verb;
      const b = h('button', { type: 'button', class: 'mcpr-buy' + (SUB[t] ? ' mcpr-subbuy' : ''), 'data-id': id, text,
        'aria-label': `${L.names[t]} ${text}`, onclick: () => doBuy(id, b) });
      if (mine || blocked || opts.canBuy === false) b.disabled = true;
      return b;
    };
    const pid = (t) => ID[t];
    const R = rows(cur);
    // native: the store's own localized price replaces ours once it arrives
    const priceCells = {};

    // table (wide)
    const thead = h('thead', null, h('tr', null, h('th', { scope: 'col', text: L.feature }),
      TIERS.map((t) => h('th', { scope: 'col', class: t === 'event' ? 'best' : null }, L.cols[t], t === 'event' ? h('span', { class: 'mcpr-best', text: L.best }) : null, h('small', { text: L.subs[t] })))));
    const tbody = h('tbody');
    R.forEach((r, i) => {
      const last = i === R.length - 1;
      const tr = h('tr', { class: last ? 'price' : null }, h('th', { scope: 'row', text: r[0] }),
        r.slice(1).map((v, j) => { const td = h('td', { class: TIERS[j] === 'event' ? 'best' : null }, cell(v)); if (last) priceCells[TIERS[j]] = (priceCells[TIERS[j]] || []).concat(td); return td; }));
      tbody.appendChild(tr);
    });
    if (opts.buy) tbody.appendChild(h('tr', null, h('th', { scope: 'row', text: '' }), TIERS.map((t) => h('td', { class: t === 'event' ? 'best' : null }, buyBtn(t, pid(t))))));
    root.appendChild(h('div', { class: 'mcpr-scroll', role: 'region', 'aria-label': L.title, tabindex: '0' }, h('table', null, h('caption', { class: 'mc-sr', style: 'position:absolute;left:-9999px', text: L.title }), thead, tbody)));

    // cards (narrow)
    const cards = h('ul', { class: 'mcpr-cards', 'aria-label': L.title });
    TIERS.forEach((t, j) => {
      const pc = h('b', { text: R[R.length - 1][j + 1] });
      priceCells[t] = (priceCells[t] || []).concat(pc);
      cards.appendChild(h('li', { class: 'mcpr-card' + (t === 'event' ? ' best' : '') },
        h('h3', null, h('span', null, L.cols[t] + ' ', h('small', { text: L.subs[t] }), t === 'event' ? h('span', { class: 'mcpr-best', text: L.best }) : null), pc),
        h('ul', null, R.slice(0, -1).map((r) => h('li', null, h('span', { text: r[0] }), cell(r[j + 1])))),
        buyBtn(t, pid(t))));
    });
    root.appendChild(cards);

    // custom frame line
    const left = typeof opts.left === 'function' ? opts.left() : null;
    const fPrice = h('span', { text: price(ID.frame, cur) });
    const fBtn = opts.buy ? h('button', { type: 'button', class: 'mcpr-buy', 'data-id': ID.frame, text: opts.testMode ? `${L.buyFrame} · ${L.test}` : L.buyFrame, onclick: () => doBuy(ID.frame, fBtn) }) : null;
    if (fBtn && opts.canBuy === false) fBtn.disabled = true;
    root.appendChild(h('div', { class: 'mcpr-frame' },
      h('div', null, h('b', null, L.frameTitle + ' · ', fPrice), h('p', { text: L.frameLine(price(ID.frame, cur)) + ' ' + L.frameMore }),
        left != null && left !== Infinity ? h('p', { text: L.frameLeft(left) }) : null),
      fBtn));

    root.appendChild(h('ul', { class: 'mcpr-notes' },
      h('li', { text: L.subRenew }), h('li', { text: L.passOnce }), h('li', { text: L.refund }),
      opts.native ? null : h('li', { text: L.curNote(cur) }), h('li', { text: L.store }), opts.testMode ? h('li', { text: L.web }) : null));
    root.appendChild(msg);
    box.appendChild(root);

    if (opts.native && typeof opts.storePrice === 'function') {
      TIERS.slice(1).forEach((t) => Promise.resolve(opts.storePrice(ID[t])).then((s) => { (priceCells[t] || []).forEach((c) => { c.textContent = s ? (SUB[t] ? L.perMonth(s) : s) : L.soon; }); }).catch(() => {}));
      Promise.resolve(opts.storePrice(ID.frame)).then((s) => { fPrice.textContent = s || L.soon; }).catch(() => {});
    }
    return root;
  }

  // pricing.html
  function mountPage(el) { if (el) render(el, { buy: null }); }

  window.MCPricing = { render, rows, price, planPrice, currency, setCurrency, mountPage, IDS: ID };

  /* ---------- in the app ---------- */
  const MC = window.MC;
  if (!MC || typeof MC.onReady !== 'function') return;
  const B = () => MC.billing || null;
  let pageBox = null, sheet = null;
  function optsNow() {
    const b = B();
    if (!b) return { buy: null };
    const native = !!(b.native && b.native());
    return {
      buy: (id) => b.buy(id), tier: () => b.tier(), testMode: !!(b.testMode && b.testMode()), native,
      left: () => (b.frames && b.frames.left ? b.frames.left() : null),
      subscription: () => { const st = b.state ? b.state() : null; return (st && st.sub) || null; },
      webSub: () => { if (native) return false; const st = b.state ? b.state() : null; return !!(st && st.sub && st.sub.active && !st.sub.test); },
      errText: b.errText, redirecting: b.redirecting,
      manage: () => b.manage(), canManage: () => !!(b.manageAvailable && b.manageAvailable()),
      restore: native && b.restore ? () => b.restore() : null,
      storePrice: native ? (id) => b.storePrice(id) : null
    };
  }
  function draw() { if (pageBox) render(pageBox, optsNow()); if (sheet && !sheet.hidden) render(sheet.querySelector('.mcpr-sheetbody'), optsNow()); }
  // the 요금제 row's value in 설정: "무료" / "베이직 월 구독" / "행사 7일 이용권 · 1/2까지"
  function value() {
    const b = B();
    if (!b || !b.state) return '';
    const s = b.state();
    if (!s || !s.active) return '무료';
    if (s.tier === 'free' && s.plus) return '이전 플러스';
    if (s.tier === 'pro' && s.lifetime) return '프로 평생 이용';
    const name = (b.PLAN_NAME && b.PLAN_NAME[s.tier]) || s.tier;
    const subOn = s.sub && s.sub.active && b.SUB_TIER && b.SUB_TIER[s.sub.productId] === s.tier;
    const d = !subOn && s.until ? new Date(s.until) : null;
    return `${name}${d ? ' · ' + (d.getMonth() + 1) + '/' + d.getDate() + '까지' : ''}`;
  }
  function openSheet() {
    css();
    if (!sheet) {
      sheet = h('div', { class: 'mcpw', role: 'dialog', 'aria-modal': 'true', 'aria-label': L.title, hidden: true },
        h('div', { class: 'mcpw-card', style: 'width:min(760px,100%)' },
          h('button', { class: 'mcpw-x', type: 'button', 'aria-label': '닫기', text: '×', onclick: () => { sheet.hidden = true; } }),
          h('h2', { text: L.title }), h('div', { class: 'mcpr-sheetbody' })));
      sheet.addEventListener('keydown', (e) => { if (e.key === 'Escape') sheet.hidden = true; });
      sheet.addEventListener('click', (e) => { if (e.target === sheet) sheet.hidden = true; });
      document.body.appendChild(sheet);
    }
    sheet.hidden = false;
    draw();
    try { sheet.querySelector('.mcpw-x').focus(); } catch (e) { /* ignore */ }
  }
  function open() {
    if (MC.shell && typeof MC.shell.openSettings === 'function' && pageBox) { try { MC.shell.openSettings('pricing'); draw(); return; } catch (e) { /* fall back */ } }
    openSheet();
  }
  MC.pricing = { open, render: (el) => render(el, optsNow()), refresh: draw };
  MC.onReady(() => {
    if (!B()) return;
    if (MC.shell && typeof MC.shell.addSettingsSection === 'function') {
      pageBox = h('div', { class: 'mcpr-page' });
      MC.shell.addSettingsSection('요금제', pageBox, { id: 'pricing', group: 'account', icon: 'pricing', order: 20, value });
      draw();
    }
    if (typeof B().onChange === 'function') B().onChange(draw);
    if (MC.hooks && Array.isArray(MC.hooks.onShow)) MC.hooks.onShow.push((id) => { if (id === 's-settings') draw(); });
  });
})();
