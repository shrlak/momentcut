/* Moment Cut · 내 계정 (개인 페이지) — load after js/wallet.js and js/shell.js.
 *
 * Lives inside 설정 > 계정 (MC.shell.addSettingsSection('계정', …) adds this card under the login box), so it needs no
 * screen of its own and the tab bar keeps 설정 highlighted. Five views, one at a time (little scrolling):
 *   프로필   내 요금제 (지금 플랜 · 요금제 보기 · 구독 관리) · Moments 잔액 · 이름 · 프로필 사진 · 연락용 이메일 ·
 *            전화번호 (선택, 인증 없음) · 생일 (선택) · 소개 · 광고성 정보 수신 동의 (문자 · 이메일 따로, 바로 저장)
 *   Moments  MC.wallet.renderPanel (잔액 · 내역; 충전 is hidden while MC_CONFIG.CREDITS.TOPUP is false)
 *   혜택     프로모 코드 (server/src/promo.js promo-redeem) · 친구 초대 (invite-get: my link, n/5명, Moments earned).
 *            Web only: the iOS/Android app shows no codes (App Store 3.1.1 / Google Play payments policy).
 *   구매     MC.market.renderOwned (받은/산 프레임 → 내 프레임에 넣기)
 *   판매     판매자 정보 (판매자 이름, 판매자 약관 동의, 정산 정보 — 준비 중) + MC.market.renderSales
 * Also: ?invite=<code> on load is kept (localStorage) and claimed after the first real sign-in (invite-claim; the server
 * decides whether the account is new and counts it), and once after the first sign-in a small skippable sheet asks for the
 * two optional 광고성 정보 수신 동의 (문자 · 이메일), both unticked (consent-get / consent-set).
 * Data: server/src/account.js (profile-get / profile-update / profile-photo). The login e-mail belongs to Apple / Google /
 * Kakao and is shown read-only; "연락용 이메일" is a separate field we store. Hidden unless the backend is configured and
 * the user is signed in with a real account (anonymous sessions have no profile).
 *
 * API: MC.account = { open(view?: 'profile'|'wallet'|'perks'|'owned'|'sales'), view(), refresh(), available(),
 *                     pendingInvite() → code|null, inviteLink() → Promise<url|null>, askConsent() }
 */
(() => {
'use strict';
const MC = window.MC;
if (!MC) return;

function h(tag, attrs, ...kids) {
  const e = document.createElement(tag);
  for (const k in attrs || {}) {
    const v = attrs[k];
    if (v == null || v === false) continue;
    if (k === 'class') e.className = v;
    else if (k === 'text') e.textContent = v;
    else if (k.startsWith('on') && typeof v === 'function') e.addEventListener(k.slice(2), v);
    else if (k === 'checked' || k === 'disabled') e[k] = !!v;
    else if (k === 'value') e.value = v;
    else e.setAttribute(k, v === true ? '' : String(v));
  }
  for (const c of kids.flat()) if (c != null && c !== false) e.append(c);
  return e;
}
const B = () => (MC.backend && MC.backend.configured ? MC.backend : null);
const CFG = window.MC_CONFIG || {};
const NAME = CFG.CREDIT_NAME || 'Moments';
const INV = CFG.INVITES || { ENABLED: true, CREDITS_PER_FRIEND: 500, MAX_FRIENDS: 5, PARAM: 'invite' };
const Cap = () => window.Capacitor;
const isNative = () => { try { return !!(Cap() && Cap().isNativePlatform && Cap().isNativePlatform()); } catch (e) { return false; } };
const fmtM = (n) => (MC.wallet && MC.wallet.fmt ? MC.wallet.fmt(n) : (Number(n) || 0).toLocaleString('ko-KR') + ' ' + NAME);
const ymd = (t) => { const d = new Date(t); return `${d.getFullYear()}. ${d.getMonth() + 1}. ${d.getDate()}.`; };
const lsGet = (k) => { try { return localStorage.getItem(k); } catch (e) { return null; } };
const lsSet = (k, v) => { try { if (v == null) localStorage.removeItem(k); else localStorage.setItem(k, v); } catch (e) { /* private mode */ } };
const signedIn = () => { try { return !!(MC.auth && MC.auth.signedIn && MC.auth.signedIn()); } catch (e) { return false; } };
const toast = (t) => { try { MC.toast(t); } catch (e) { /* ignore */ } };
const pageURL = (name) => { let b = ''; try { b = MC.appBase(); } catch (e) { b = ''; } return b.replace(/[^/]*$/, '') + name; };
function errText(e) {
  if (MC.wallet && MC.wallet.errText && !/^bad_/.test((e && e.code) || '')) return MC.wallet.errText(e);
  const c = e && e.code;
  return { bad_email: '이메일 주소를 확인해 주세요.', bad_phone: '전화번호를 확인해 주세요.', bad_birthday: '생일을 확인해 주세요.', bad_seller_name: '판매자 이름은 2글자 이상이에요.',
    bad_image: 'JPEG 사진만 올릴 수 있어요.', too_large: '사진이 너무 커요.' }[c] || '저장하지 못했어요. 잠시 뒤 다시 해 주세요.';
}
function promoErr(e) {
  const c = e && e.code;
  return { invalid_code: '코드를 찾지 못했어요. 철자를 확인해 주세요.', code_used: '이미 다른 계정에서 사용한 코드예요.', already_lifetime: '이미 프로를 평생 쓰고 있어요.',
    rate_limited: '시도가 너무 많아요. 잠시 뒤 다시 해 주세요.', login_required: '로그인이 필요해요.', auth: '로그인이 필요해요.', not_found: '프로모 코드는 준비 중이에요.',
    network: '인터넷 연결을 확인해 주세요.', timeout: '인터넷 연결을 확인해 주세요.' }[c] || '코드를 적용하지 못했어요. 잠시 뒤 다시 해 주세요.';
}
// Raw-body Worker call (profile photo); MC.backend.invoke sends JSON only.
async function rawCall(name, body, type) {
  const s = await B().session();
  const r = await fetch(B().apiBase + '/v1/' + name, { method: 'POST', headers: { Authorization: 'Bearer ' + s.access_token, 'Content-Type': type }, body });
  let j = null; try { j = await r.json(); } catch (e) { j = null; }
  if (!r.ok) throw Object.assign(new Error((j && j.message) || 'HTTP ' + r.status), { code: (j && j.error) || 'server', status: r.status });
  return j || {};
}
// Square crop, ≤ 256 px, JPEG ≤ 60 KB.
async function photoJpeg(file) {
  const url = URL.createObjectURL(file);
  try {
    const img = await new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = url; });
    const s = Math.min(img.naturalWidth, img.naturalHeight), side = Math.min(256, s);
    const c = document.createElement('canvas'); c.width = side; c.height = side;
    const x = c.getContext('2d');
    x.drawImage(img, (img.naturalWidth - s) / 2, (img.naturalHeight - s) / 2, s, s, 0, 0, side, side);
    for (const q of [0.86, 0.75, 0.6, 0.45]) {
      const b = await new Promise((res) => c.toBlob(res, 'image/jpeg', q));
      if (b && b.size <= 60 * 1024) return b;
    }
    return null;
  } finally { URL.revokeObjectURL(url); }
}

const CSS = `
.mcac{display:flex;flex-direction:column;gap:12px;text-align:left}
.mcac-seg{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:4px;padding:4px;border-radius:var(--mc-r-pill,999px);background:var(--mc-sunken,rgba(0,0,0,.2))}
.mcac-seg button{min-height:44px;border:0;border-radius:var(--mc-r-pill,999px);background:none;color:var(--mc-muted,#bbb);font:inherit;font-size:var(--mc-fs-sm,13px);cursor:pointer}
.mcac-seg button[aria-selected="true"]{background:var(--mc-surface-2,rgba(255,255,255,.12));color:var(--mc-text,#fff);box-shadow:inset 0 0 0 1px var(--mc-gold,#f2c14e)}
.mcac-seg button:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:1px}
.mcac-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:10px 12px}
.mcac-grid .wide{grid-column:1/-1}
.mcac label.f{display:flex;flex-direction:column;gap:4px;font-size:var(--mc-fs-xs,12px);color:var(--mc-muted,#bbb)}
.mcac label.f input,.mcac label.f textarea{min-height:44px;padding:9px 12px;border-radius:var(--mc-r-sm,10px);border:1px solid var(--mc-border-strong,rgba(255,255,255,.25));background:var(--mc-sunken,rgba(0,0,0,.25));color:var(--mc-text,#fff);font:inherit;font-size:var(--mc-fs-sm,14px)}
.mcac label.f textarea{min-height:64px;resize:vertical}
.mcac label.f input:focus-visible,.mcac label.f textarea:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:1px}
.mcac .hint{font-size:var(--mc-fs-xs,12px);color:var(--mc-faint,var(--mc-muted,#999))}
.mcac-photo{display:flex;align-items:center;gap:12px}
.mcac-av{width:64px;height:64px;flex:none;border-radius:50%;background:var(--mc-surface-2,rgba(255,255,255,.1)) center/cover no-repeat;border:1px solid var(--mc-border,rgba(255,255,255,.15));display:flex;align-items:center;justify-content:center;font-size:26px}
.mcac-row{display:flex;gap:8px;flex-wrap:wrap;align-items:center}
.mcac-row .secondary,.mcac-row .primary{min-height:44px}
.mcac-calm{margin:0;color:var(--mc-muted,#bbb);font-size:var(--mc-fs-sm,13px)}
.mcac-msg{margin:0;min-height:1.2em;font-size:var(--mc-fs-sm,13px);color:var(--mc-gold,#f2c14e)}
.mcac-box{padding:12px 14px;border-radius:var(--mc-r-md,12px);border:1px solid var(--mc-border,rgba(255,255,255,.12));background:var(--mc-surface-2,rgba(255,255,255,.05))}
.mcac-box h4{margin:0 0 6px;font-size:var(--mc-fs-sm,14px)}
.mcac .check{display:flex;gap:8px;align-items:flex-start;min-height:44px;font-size:var(--mc-fs-sm,13px);color:var(--mc-text,#fff)}
.mcac .check input{width:20px;height:20px;margin-top:2px;flex:none}
.mcac a{color:var(--mc-gold,#f2c14e)}
.mcac-sum{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:10px}
.mcac-sum .mcac-box{display:flex;flex-direction:column;gap:6px}
.mcac-sum .mcac-box b{font-size:var(--mc-fs-md,15px);font-weight:600}
.mcac-sum .mcac-box .mcac-row{margin-top:auto}
.mcac-link{background:none;border:0;padding:0 2px;min-height:44px;color:var(--mc-gold,#f2c14e);font:inherit;font-size:var(--mc-fs-sm,13px);text-decoration:underline;cursor:pointer}
.mcac-link:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:2px}
.mcac-code{display:flex;gap:8px;align-items:stretch}
.mcac-code input{flex:1;min-width:0;min-height:44px;padding:9px 12px;border-radius:var(--mc-r-sm,10px);border:1px solid var(--mc-border-strong,rgba(255,255,255,.25));background:var(--mc-sunken,rgba(0,0,0,.25));color:var(--mc-text,#fff);font:inherit;font-size:var(--mc-fs-sm,14px);letter-spacing:.06em;text-transform:uppercase}
.mcac-code input:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:1px}
.mcac-code input[readonly]{text-transform:none;letter-spacing:0;font-size:var(--mc-fs-xs,12px)}
.mcac-code button{min-height:44px;flex:none}
.mcac-perk{display:flex;flex-direction:column;gap:8px}
.mcac-perk .mcac-count{display:flex;align-items:baseline;gap:8px;font-variant-numeric:tabular-nums}
.mcac-perk .mcac-count b{font-size:var(--mc-fs-lg,18px)}
.mcac-dots{display:flex;gap:6px}
.mcac-dots i{width:12px;height:12px;border-radius:50%;border:1px solid var(--mc-gold,#f2c14e)}
.mcac-dots i.on{background:var(--mc-gold,#f2c14e)}
.mcac-ok{color:var(--mc-gold,#f2c14e);font-size:var(--mc-fs-sm,14px);margin:0}
.mcac-cons{display:flex;flex-direction:column;gap:2px}
.modal.mcac-cs{z-index:215}
.mcac-cs .modal-card{text-align:left;max-width:420px}
.mcac-cs h2{margin:2px 0 6px}
.mcac-cs .mcac-row{justify-content:flex-end;margin-top:10px}
.mcac-cs .mcac-row button{min-width:96px}
@media (max-width:520px){.mcac-grid,.mcac-sum{grid-template-columns:1fr}.mcac-seg button{font-size:12px}}
@media (max-width:360px){.mcac-seg button{font-size:11px;padding:0 2px}}
`;

let card = null, root = null, body = null, view = 'profile', data = null, loadP = null;
const VIEWS = [['profile', '프로필'], ['wallet', NAME], ['perks', '혜택'], ['owned', '구매'], ['sales', '판매']];

function build() {
  if (card || !MC.shell || typeof MC.shell.addSettingsSection !== 'function') return;
  const st = document.createElement('style'); st.textContent = CSS; (document.head || document.body).appendChild(st);
  root = h('div', { class: 'mcac' });
  const seg = h('div', { class: 'mcac-seg', role: 'tablist', 'aria-label': '내 계정' });
  VIEWS.forEach(([id, t]) => seg.appendChild(h('button', { type: 'button', role: 'tab', id: 'mcacT-' + id, 'data-v': id, 'aria-controls': 'mcacBody', text: t, onclick: () => setView(id) })));
  seg.addEventListener('keydown', (e) => {
    const i = VIEWS.findIndex((v) => v[0] === view);
    const d = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0;
    if (!d) return;
    e.preventDefault();
    const n = VIEWS[(i + d + VIEWS.length) % VIEWS.length][0];
    setView(n); const b = seg.querySelector(`[data-v="${n}"]`); try { b && b.focus(); } catch (x) { /* ignore */ }
  });
  body = h('div', { id: 'mcacBody', role: 'tabpanel' });
  root.append(h('h3', { text: '내 정보' }), seg, body);
  card = MC.shell.addSettingsSection('계정', root);
  sync();
}
function sync() {
  if (!card) return;
  const on = !!B() && signedIn();
  card.hidden = !on;
  if (!on) { data = null; return; }
  draw();
}
function setView(v) {
  if (!VIEWS.some((x) => x[0] === v)) v = 'profile';
  view = v;
  if (!root) return;
  root.querySelectorAll('.mcac-seg button').forEach((b) => { const on = b.dataset.v === v; b.setAttribute('aria-selected', on ? 'true' : 'false'); b.tabIndex = on ? 0 : -1; });
  body.setAttribute('aria-labelledby', 'mcacT-' + v);
  draw();
}
function draw() {
  if (!body || card.hidden) return;
  body.innerHTML = '';
  if (view === 'wallet') { if (MC.wallet && MC.wallet.renderPanel) MC.wallet.renderPanel(body); else body.appendChild(h('p', { class: 'mcac-calm', text: `${NAME}는 준비 중이에요.` })); return; }
  if (view === 'perks') { drawPerks(); return; }
  if (view === 'owned') { if (MC.market && MC.market.renderOwned) MC.market.renderOwned(body); else body.appendChild(h('p', { class: 'mcac-calm', text: '프레임 마켓은 준비 중이에요.' })); return; }
  body.appendChild(h('p', { class: 'mcac-calm', text: '불러오는 중이에요…' }));
  load().then(() => { if (view === 'profile') drawProfile(); else if (view === 'sales') drawSales(); })
    .catch((e) => { body.innerHTML = ''; body.appendChild(h('p', { class: 'mcac-calm', text: errText(e) })); });
}
function load(force) {
  if (data && !force) return Promise.resolve(data);
  if (!loadP) loadP = B().invoke('profile-get', {}).then((r) => { data = r; return r; }).finally(() => { loadP = null; });
  return loadP;
}
async function save(patch, msg) {
  msg.textContent = '저장하는 중이에요…';
  try {
    const r = await B().invoke('profile-update', patch);
    data.profile = r.profile;
    msg.textContent = '저장했어요.';
    return true;
  } catch (e) { msg.textContent = errText(e); return false; }
}
function field(label, input, hint, wide) {
  return h('label', { class: 'f' + (wide ? ' wide' : '') }, label, input, hint ? h('span', { class: 'hint', text: hint }) : null);
}

function drawProfile() {
  body.innerHTML = '';
  const p = data.profile, login = data.login || {};
  const msg = h('p', { class: 'mcac-msg mcac-main', role: 'status', 'aria-live': 'polite' });
  const av = h('span', { class: 'mcac-av', 'aria-hidden': 'true', text: p.photo ? '' : '🙂' });
  if (p.photo) av.style.backgroundImage = `url("${p.photo}")`;
  const fileIn = h('input', { type: 'file', accept: 'image/*', hidden: true });
  fileIn.addEventListener('change', async () => {
    const f = fileIn.files && fileIn.files[0]; fileIn.value = '';
    if (!f) return;
    msg.textContent = '사진을 올리는 중이에요…';
    try {
      const jpg = await photoJpeg(f);
      if (!jpg) { msg.textContent = '사진을 줄이지 못했어요. 다른 사진으로 해 주세요.'; return; }
      const r = await rawCall('profile-photo', jpg, 'image/jpeg');
      data.profile.photo = r.photo; av.textContent = ''; av.style.backgroundImage = `url("${r.photo}")`;
      msg.textContent = '프로필 사진을 바꿨어요.';
    } catch (e) { msg.textContent = errText(e); }
  });
  const name = h('input', { type: 'text', maxlength: '30', autocomplete: 'name', value: p.name || (MC.auth && MC.auth.nameOf ? MC.auth.nameOf(MC.auth.user()) : '').replace(/^내 계정$/, '') });
  const email = h('input', { type: 'email', maxlength: '120', autocomplete: 'email', inputmode: 'email', value: p.contactEmail, placeholder: login.email || 'me@example.com' });
  const phone = h('input', { type: 'tel', maxlength: '24', autocomplete: 'tel', inputmode: 'tel', value: p.phone, placeholder: '010-0000-0000' });
  const bday = h('input', { type: 'date', value: p.birthday, max: new Date().toISOString().slice(0, 10) });
  const bio = h('textarea', { maxlength: '160', rows: '2' }); bio.value = p.bio || '';
  const cons = consentBox(p);
  body.append(
    planSummary(),
    h('div', { class: 'mcac-photo' }, av, h('div', { class: 'mcac-row' },
      h('button', { type: 'button', class: 'secondary', text: '사진 바꾸기', onclick: () => fileIn.click() }),
      h('button', { type: 'button', class: 'secondary', text: '사진 지우기', onclick: async () => {
        try { await rawCall('profile-photo', new Uint8Array(0), 'image/jpeg'); data.profile.photo = ''; av.style.backgroundImage = ''; av.textContent = '🙂'; msg.textContent = '사진을 지웠어요.'; } catch (e) { msg.textContent = errText(e); }
      } })), fileIn),
    h('div', { class: 'mcac-grid' },
      field('이름', name),
      field('생일 (선택)', bday),
      field('연락용 이메일 (선택)', email, login.email ? `로그인 이메일 ${login.email}은 Apple·Google·카카오 계정에서 바꿔요.` : '로그인 계정과 따로, 연락받을 주소를 적어요.', true),
      field('전화번호 (선택)', phone, '적은 경우에만 저장해요. 문자 인증은 하지 않아요.', true),
      field('소개 (선택)', bio, null, true)),
    cons.node,
    h('div', { class: 'mcac-row' }, h('button', { type: 'button', class: 'primary', text: '저장', onclick: async () => {
      const patch = {};
      if (name.value.trim() !== (p.name || '')) patch.name = name.value;
      if (email.value.trim() !== (p.contactEmail || '')) patch.contactEmail = email.value;
      if (phone.value.trim() !== (p.phone || '')) patch.phone = phone.value;
      if (bday.value !== (p.birthday || '')) patch.birthday = bday.value;
      if (bio.value.trim() !== (p.bio || '')) patch.bio = bio.value;
      if (cons.legacy && cons.legacy.checked !== !!p.marketing) patch.marketing = cons.legacy.checked;
      if (!Object.keys(patch).length) { msg.textContent = '바뀐 내용이 없어요.'; return; }
      if (await save(patch, msg)) drawProfileSoon(msg.textContent);
    } }), h('a', { href: pageURL('privacy.html#profile'), target: '_blank', rel: 'noopener', text: '어떤 정보를 왜 저장하나요?' })),
    msg);
}
// 내 요금제 + Moments: what runs now, with 요금제 보기 · 구독 관리 and Moments 내역 (one tap to each)
function planSummary() {
  const b = MC.billing;
  const plan = h('div', { class: 'mcac-box' }, h('h4', { text: '내 요금제' }));
  let name = '무료', note = '워터마크가 작게 들어가요.';
  try {
    const st = b && b.state ? b.state() : null;
    if (window.MC_CONFIG && window.MC_CONFIG.ALL_FREE) { name = '모든 기능 무료'; note = '지금은 모든 기능을 무료로 써요.'; }
    else if (st && st.tier === 'pro' && st.lifetime) { name = '프로 평생 이용'; note = '프로모 코드로 열었어요. 끝나는 날이 없어요.'; }
    else if (st && st.active) {
      name = st.tier === 'free' && st.plus ? '이전 플러스 구독' : (b.PLAN_NAME && b.PLAN_NAME[st.tier]) || st.tier;
      const sub = st.sub && st.sub.active ? st.sub : null;
      const end = sub && sub.until ? sub.until : st.until || st.plusUntil;
      const d = end ? new Date(end) : null;
      note = d ? `${d.getMonth() + 1}월 ${d.getDate()}일${sub && sub.renews ? '에 자동 갱신돼요.' : '까지 쓸 수 있어요.'}` : '';
    }
  } catch (e) { /* billing not loaded */ }
  const manageOK = !!(b && b.manageAvailable && b.manageAvailable());
  plan.append(h('b', { text: name }), note ? h('span', { class: 'hint', text: note }) : null,
    h('div', { class: 'mcac-row' },
      MC.pricing && MC.pricing.open ? h('button', { type: 'button', class: 'mcac-link', text: '요금제 보기', onclick: () => MC.pricing.open() }) : null,
      manageOK ? h('button', { type: 'button', class: 'mcac-link', text: '구독 관리', onclick: () => { try { b.manage(); } catch (e) { /* ignore */ } } }) : null));
  const W = MC.wallet;
  const ws = W && W.state ? W.state() : null;
  const topup = !!(W && W.topupOn && W.topupOn());
  const credit = W && W.available && W.available() ? h('div', { class: 'mcac-box' }, h('h4', { text: NAME }),
    h('b', { text: ws && ws.balance != null ? fmtM(ws.balance) : '불러오는 중이에요…' }),
    h('div', { class: 'mcac-row' }, h('button', { type: 'button', class: 'mcac-link', text: topup ? '충전 · 내역' : `${NAME} 내역`, onclick: () => setView('wallet') }),
      perksOn() ? h('button', { type: 'button', class: 'mcac-link', text: '친구 초대', onclick: () => setView('perks') }) : null)) : null;
  return h('div', { class: 'mcac-sum' }, plan, credit);
}
function drawProfileSoon(note) { drawProfile(); const m = body.querySelector('.mcac-main'); if (m) m.textContent = note || ''; }

function drawSales() {
  body.innerHTML = '';
  const p = data.profile;
  const msg = h('p', { class: 'mcac-msg', role: 'status', 'aria-live': 'polite' });
  const sname = h('input', { type: 'text', maxlength: '20', value: p.sellerName, placeholder: '예: 겨울빛 스튜디오' });
  const agree = h('input', { type: 'checkbox', checked: !!p.sellerAgreedAt, disabled: !!p.sellerAgreedAt });
  const seller = h('div', { class: 'mcac-box' }, h('h4', { text: '판매자 정보' }),
    h('div', { class: 'mcac-grid' }, field('판매자 이름 (마켓에 보여요)', sname, '2~20글자. 프로필 이름은 공개되지 않아요.', true)),
    h('label', { class: 'check' }, agree, h('span', null, '프레임 마켓 판매자 약관에 동의해요 · ', h('a', { href: pageURL('terms.html#market'), target: '_blank', rel: 'noopener', text: '약관 보기' }))),
    h('div', { class: 'mcac-row' }, h('button', { type: 'button', class: 'primary', text: '판매자 정보 저장', onclick: async () => {
      const patch = {};
      if (sname.value.trim() !== (p.sellerName || '')) patch.sellerName = sname.value;
      if (agree.checked && !p.sellerAgreedAt) patch.sellerAgree = true;
      if (!Object.keys(patch).length) { msg.textContent = '바뀐 내용이 없어요.'; return; }
      if (await save(patch, msg)) { const note = msg.textContent; drawSales(); body.querySelector('.mcac-msg').textContent = note; }
    } })), msg);
  const payout = h('div', { class: 'mcac-box' }, h('h4', { text: '정산 정보' }),
    h('p', { class: 'mcac-calm', text: `판매 수익 출금(정산)은 아직 준비 중이에요. 판매 수익은 ${NAME} 단위로 안전하게 쌓이고, 정산이 열리면 본인 확인과 계좌 정보를 받아요. 지금은 계좌·신분증 정보를 받지 않아요.` }));
  body.append(seller, payout);
  const sales = h('div');
  body.appendChild(sales);
  if (MC.market && MC.market.renderSales) MC.market.renderSales(sales);
}

/* ---------- 광고성 정보 수신 동의 (문자 · 이메일, both optional and off until ticked) ---------- */
// Each box saves the moment it changes, so withdrawing is exactly as easy as giving. Server: promo.js consent-get/-set.
let consent = null;           // {sms:{on,at}, email:{on,at}, asked} | 'legacy' (older Worker without consent-get)
const consentText = { sms: '광고성 정보 문자(SMS) 수신 동의 (선택)', email: '광고성 정보 이메일 수신 동의 (선택)' };
function loadConsent(force) {
  if (consent && !force) return Promise.resolve(consent);
  return B().invoke('consent-get', {}).then((r) => { consent = r && r.sms && r.email ? r : 'legacy'; return consent; })
    .catch((e) => { if (e && (e.code === 'not_found' || e.status === 404)) { consent = 'legacy'; return consent; } throw e; });
}
// "2026. 12. 27. 문자 수신 동의 · 이메일 수신 거부로 저장했어요." (the result is shown with its date, 정보통신망법 제50조)
function consentResult(c) {
  const at = Math.max(Number(c.sms && c.sms.at) || 0, Number(c.email && c.email.at) || 0) || Date.now();
  return `${ymd(at)} 문자 수신 ${c.sms.on ? '동의' : '거부'} · 이메일 수신 ${c.email.on ? '동의' : '거부'}로 저장했어요.`;
}
async function saveConsent(patch) {
  const r = await B().invoke('consent-set', patch);
  consent = r;
  return r;
}
function consentBox(p) {
  const node = h('div', { class: 'mcac-box mcac-cons' }, h('h4', { text: '소식 받기' }));
  const msg = h('p', { class: 'mcac-msg', role: 'status', 'aria-live': 'polite' });
  const out = { node, legacy: null };
  const draw = (c) => {
    node.querySelectorAll('label.check,.mcac-calm,.mcac-msg').forEach((x) => x.remove());
    if (c === 'legacy') {
      // older Worker: the single flag, saved with 저장 as before
      out.legacy = h('input', { type: 'checkbox', checked: !!p.marketing });
      node.append(h('label', { class: 'check' }, out.legacy, h('span', null, '이벤트·새 기능 소식 받기 (선택)', h('br'),
        h('span', { class: 'hint', text: p.marketingAt ? '마지막 변경 ' + new Date(p.marketingAt).toLocaleDateString('ko-KR') : '언제든 끌 수 있어요.' }))));
      return;
    }
    for (const ch of ['sms', 'email']) {
      const box = h('input', { type: 'checkbox', checked: !!c[ch].on });
      box.addEventListener('change', async () => {
        box.disabled = true;
        msg.textContent = '저장하는 중이에요…';
        try { const r = await saveConsent({ [ch]: box.checked }); draw(r); node.querySelector('.mcac-msg').textContent = consentResult(r); }
        catch (e) { box.checked = !box.checked; box.disabled = false; msg.textContent = errText(e); }
      });
      const hint = c[ch].at ? `${c[ch].on ? '동의' : '거부'} · ${ymd(c[ch].at)}` : '언제든 여기서 끌 수 있어요.';
      node.append(h('label', { class: 'check' }, box, h('span', null, consentText[ch], h('br'), h('span', { class: 'hint', text: hint }))));
    }
    node.append(h('p', { class: 'mcac-calm', text: '문자는 프로필의 전화번호로, 이메일은 연락용 이메일(없으면 로그인 이메일)로 보내요. 체크를 풀면 바로 그만 받아요.' }), msg);
  };
  node.append(h('p', { class: 'mcac-calm', text: '불러오는 중이에요…' }));
  loadConsent().then(draw).catch((e) => { node.querySelectorAll('.mcac-calm').forEach((x) => x.remove()); node.append(h('p', { class: 'mcac-calm', text: errText(e) })); });
  return out;
}

// once after the first sign-in on this device: a small sheet, both boxes unticked, 건너뛰기 always there
const LS_ASKED = 'momentcut:consent-asked:';
function busyScreen() {
  try { const c = document.body.classList; return ['mc-shooting', 'mc-event', 'mcs-guest', 'mcek-guest', 'mcr-guest', 'mcr-remote'].some((x) => c.contains(x)); } catch (e) { return true; }
}
let asking = false;
async function maybeAskConsent(uid) {
  if (asking || !uid || lsGet(LS_ASKED + uid)) return;
  let c;
  try { c = await loadConsent(true); } catch (e) { return; }
  if (c === 'legacy' || c.asked) { lsSet(LS_ASKED + uid, '1'); return; }
  if (busyScreen() || document.querySelector('.modal.mca:not([hidden]),.mcpw:not([hidden])')) { setTimeout(() => maybeAskConsent(uid), 8000); return; }
  askConsent(uid);
}
function askConsent(uid) {
  if (asking) return Promise.resolve(false);
  asking = true;
  return new Promise((resolve) => {
    const last = document.activeElement;
    const sms = h('input', { type: 'checkbox' }), email = h('input', { type: 'checkbox' });
    const msg = h('p', { class: 'mcac-msg', role: 'status', 'aria-live': 'polite' });
    const card = h('div', { class: 'modal-card mcac' });
    const sheet = h('div', { class: 'modal mcac-cs', role: 'dialog', 'aria-modal': 'true', 'aria-labelledby': 'mcacCsT' }, card);
    const close = (v) => { if (uid) lsSet(LS_ASKED + uid, '1'); sheet.remove(); asking = false; try { last && last.focus && last.focus(); } catch (e) { /* ignore */ } resolve(v); };
    const saveBtn = h('button', { type: 'button', class: 'primary', text: '저장', onclick: async () => {
      saveBtn.disabled = true; msg.textContent = '저장하는 중이에요…';
      try { const r = await saveConsent({ sms: sms.checked, email: email.checked }); toast(consentResult(r)); close(true); }
      catch (e) { saveBtn.disabled = false; msg.textContent = errText(e); }
    } });
    card.append(h('h2', { id: 'mcacCsT', text: '소식 받기 (선택)' }),
      h('p', { class: 'mcac-calm', text: 'Moment Cut의 새 에디션·이벤트·혜택 소식을 받을지 골라 주세요. 고르지 않아도 모든 기능을 그대로 써요.' }),
      h('label', { class: 'check' }, sms, h('span', { text: consentText.sms })),
      h('label', { class: 'check' }, email, h('span', { text: consentText.email })),
      h('p', { class: 'hint', text: '언제든 설정 > 계정 > 프로필에서 바꿀 수 있어요.' }),
      msg,
      h('div', { class: 'mcac-row' }, h('button', { type: 'button', class: 'secondary', text: '건너뛰기', onclick: () => close(false) }), saveBtn));
    sheet.addEventListener('keydown', (e) => { if (e.key === 'Escape') { e.stopPropagation(); close(false); } });
    document.body.appendChild(sheet);
    try { sms.focus(); } catch (e) { /* ignore */ }
  });
}

/* ---------- 혜택: 프로모 코드 · 친구 초대 (web only) ---------- */
const perksOn = () => !isNative() && !!B();
let invite = null;            // last invite-get answer
function inviteURL(code) {
  let base = '';
  try { base = MC.appBase(); } catch (e) { base = MC.PUBLIC_URL || ''; }
  if (!/^https:\/\//.test(base)) base = MC.PUBLIC_URL || base;
  return String(base).split(/[?#]/)[0] + '?' + (INV.PARAM || 'invite') + '=' + encodeURIComponent(code);
}
function loadInvite(force) {
  if (invite && !force) return Promise.resolve(invite);
  return B().invoke('invite-get', {}).then((r) => { invite = r; return r; });
}
function promoBox() {
  const msg = h('p', { class: 'mcac-msg', role: 'status', 'aria-live': 'polite' });
  const life = !!(MC.billing && MC.billing.lifetime && MC.billing.lifetime());
  const box = h('div', { class: 'mcac-box mcac-perk' }, h('h4', { text: '프로모 코드' }));
  if (life) { box.append(h('p', { class: 'mcac-ok', text: '✨ 프로를 평생 쓰고 있어요. 끝나는 날이 없어요.' })); return box; }
  const input = h('input', { type: 'text', maxlength: '32', autocomplete: 'off', autocapitalize: 'characters', spellcheck: 'false', 'aria-label': '프로모 코드', placeholder: '코드 입력' });
  const go = h('button', { type: 'button', class: 'primary', text: '적용', onclick: () => apply() });
  async function apply() {
    const code = input.value.trim();
    if (!code) { msg.textContent = '코드를 입력해 주세요.'; input.focus(); return; }
    go.disabled = true; msg.textContent = '확인하는 중이에요…';
    try {
      const r = await B().invoke('promo-redeem', { code });
      input.value = '';
      try { if (MC.billing && MC.billing.refresh) await MC.billing.refresh(); } catch (e) { /* ignore */ }
      toast(r && r.lifetime ? '프로를 평생 쓸 수 있게 됐어요 ✨' : '코드를 적용했어요');
      if (view === 'perks') drawPerks();
    } catch (e) { msg.textContent = promoErr(e); go.disabled = false; }
  }
  input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); apply(); } });
  box.append(h('p', { class: 'mcac-calm', text: '받은 코드를 적으면 바로 적용돼요. 코드 하나는 한 계정에서 한 번만 쓸 수 있어요.' }), h('div', { class: 'mcac-code' }, input, go), msg);
  return box;
}
function inviteBox() {
  const box = h('div', { class: 'mcac-box mcac-perk' }, h('h4', { text: '친구 초대' }));
  const msg = h('p', { class: 'mcac-msg', role: 'status', 'aria-live': 'polite' });
  box.append(h('p', { class: 'mcac-calm', text: '불러오는 중이에요…' }));
  loadInvite(true).then((r) => {
    box.querySelectorAll('.mcac-calm').forEach((x) => x.remove());
    if (!r || !r.enabled || !r.code) { box.append(h('p', { class: 'mcac-calm', text: '친구 초대는 준비 중이에요.' })); return; }
    const max = r.max || INV.MAX_FRIENDS || 5, per = r.perInvite != null ? r.perInvite : INV.CREDITS_PER_FRIEND, n = Math.min(r.invited || 0, max);
    const url = inviteURL(r.code);
    const link = h('input', { type: 'text', readonly: true, value: url, 'aria-label': '내 초대 링크' });
    link.addEventListener('focus', () => { try { link.select(); } catch (e) { /* ignore */ } });
    const copy = async () => {
      try { await navigator.clipboard.writeText(url); msg.textContent = '링크를 복사했어요.'; }
      catch (e) { try { link.focus(); link.select(); } catch (x) { /* ignore */ } msg.textContent = '복사하지 못했어요. 링크를 길게 눌러 복사해 주세요.'; }
    };
    const share = typeof navigator !== 'undefined' && navigator.share ? h('button', { type: 'button', class: 'secondary', text: '공유하기', onclick: async () => {
      const text = `Moment Cut으로 같이 네컷 찍어요! 이 링크로 가입하면 ${fmtM(per)}를 받아요.`;
      try { await navigator.share({ title: 'Moment Cut', text: typeof MC.t === 'function' ? MC.t(text) : text, url }); }
      catch (e) { if (!(e && e.name === 'AbortError')) copy(); }
    } }) : null;
    const dots = h('span', { class: 'mcac-dots', 'aria-hidden': 'true' });
    for (let i = 0; i < max; i++) dots.appendChild(h('i', { class: i < n ? 'on' : null }));
    box.append(
      h('p', { class: 'mcac-calm', text: `친구가 내 링크로 처음 가입하면 친구와 나 모두 ${fmtM(per)}를 받아요. 최대 ${max}명까지예요.` }),
      h('div', { class: 'mcac-count' }, dots, h('b', { text: `${n}/${max}명 초대함` }), h('span', { class: 'hint', text: `받은 ${fmtM(r.earned || 0)}` })),
      n >= max ? h('p', { class: 'mcac-ok', text: `${max}명을 모두 초대했어요. 고마워요!` })
        : h('div', { class: 'mcac-code' }, link, h('button', { type: 'button', class: 'secondary', text: '링크 복사', onclick: copy }), share),
      h('p', { class: 'hint', text: `새로 가입한 계정만, 한 계정은 한 번만 세요. ${NAME}는 프레임 마켓에서 프레임을 살 때 써요.` }),
      msg);
  }).catch((e) => { box.querySelectorAll('.mcac-calm').forEach((x) => x.remove()); box.append(h('p', { class: 'mcac-calm', text: e && (e.code === 'not_found' || e.status === 404) ? '친구 초대는 준비 중이에요.' : errText(e) })); });
  return box;
}
function drawPerks() {
  body.innerHTML = '';
  if (!perksOn()) { body.appendChild(h('p', { class: 'mcac-calm', text: '프로모 코드와 친구 초대는 웹사이트에서 쓸 수 있어요.' })); return; }
  body.append(promoBox(), inviteBox());
}

/* ---------- ?invite=<code>: keep it, claim after the first real sign-in ---------- */
const LS_INV = 'momentcut:invite';
const INVITE_TTL = 30 * 86400000;
function pendingInvite() {
  try { const v = JSON.parse(lsGet(LS_INV) || 'null'); if (v && typeof v.code === 'string' && Date.now() - (v.at || 0) < INVITE_TTL) return v.code; } catch (e) { /* ignore */ }
  return null;
}
if (MC.hooks && Array.isArray(MC.hooks.route) && INV.ENABLED !== false) {
  MC.hooks.route.push((q) => {
    const k = INV.PARAM || 'invite';
    const raw = q.get(k);
    if (raw == null) return false;
    const code = String(raw).trim().toUpperCase();
    if (/^[A-Z0-9]{6,16}$/.test(code) && !isNative()) lsSet(LS_INV, JSON.stringify({ code, at: Date.now() }));
    try {
      q.delete(k);
      const qs = q.toString();
      history.replaceState(history.state, '', location.pathname + (qs ? '?' + qs : '') + location.hash);
    } catch (e) { /* ignore */ }
    return false;               // the normal start screen still shows
  });
}
let claiming = false;
async function claimInvite() {
  const code = pendingInvite();
  if (!code || claiming || !B() || !signedIn()) return;
  claiming = true;
  try {
    const r = await B().invoke('invite-claim', { code });
    lsSet(LS_INV, null);
    if (r && r.ok) {
      toast(`친구 초대 선물로 ${fmtM(r.credited)}를 받았어요 ✨`);
      try { if (MC.wallet && MC.wallet.refresh) MC.wallet.refresh().catch(() => {}); } catch (e) { /* ignore */ }
    }
  } catch (e) {
    const c = e && e.code;
    // a final answer: forget the link (network trouble or a rate limit keep it for the next sign-in / visit)
    if (['self_invite', 'already_claimed', 'not_new', 'invite_full', 'invalid_invite', 'invites_off', 'not_found', 'login_required', 'bad_request'].includes(c)) lsSet(LS_INV, null);
    if (c === 'not_new') toast('초대 선물은 새로 가입한 계정에만 드려요.');
    else if (c === 'invite_full') toast('이 초대 링크는 이미 다 썼어요.');
  } finally { claiming = false; }
}
// a visitor who opened an invite link and isn't signed in yet: one quiet line
function inviteHint() {
  if (!pendingInvite() || !B() || signedIn() || isNative()) return;
  setTimeout(() => { if (!signedIn() && pendingInvite()) toast(`친구가 초대했어요. 로그인하면 ${fmtM(INV.CREDITS_PER_FRIEND)}를 받아요.`); }, 1500);
}

function open(v) {
  if (!B()) { toast('계정 기능은 준비 중이에요'); return; }
  if (!signedIn()) { try { MC.auth.open(); } catch (e) { /* ignore */ } return; }
  if (v) view = v;
  try { if (MC.shell && MC.shell.openSettings) MC.shell.openSettings('account'); } catch (e) { /* ignore */ }
  build(); sync(); setView(view);
  setTimeout(() => { try { if (card && card.scrollIntoView) card.scrollIntoView({ block: 'start', behavior: 'auto' }); } catch (e) { /* ignore */ } }, 30);
}

MC.account = { open, view: () => view, refresh: () => { data = null; consent = null; invite = null; draw(); }, available: () => !!B() && signedIn(),
  pendingInvite, inviteLink: () => (B() && signedIn() ? loadInvite().then((r) => (r && r.code ? inviteURL(r.code) : null)).catch(() => null) : Promise.resolve(null)),
  askConsent: () => (B() && signedIn() ? askConsent(MC.backend.user() && MC.backend.user().id) : Promise.resolve(false)),
  _t: { consentResult, inviteURL, claimInvite, maybeAskConsent, promoErr } };
MC.onReady(() => {
  build();
  setView(view);
  inviteHint();
  let lastUid = null;
  if (B() && MC.backend.onUser) MC.backend.onUser((u) => {
    data = null; consent = null; invite = null; sync(); if (card && !card.hidden) setView(view);
    const real = u && !u.is_anonymous ? u.id : null;
    if (real && real !== lastUid) {
      // after a real sign-in: the invite first (it must come before anything else is recorded), then the consent sheet
      setTimeout(() => { claimInvite().finally(() => setTimeout(() => maybeAskConsent(real), 1200)); }, 600);
    }
    lastUid = real;
  });
  // plan / credit changes redraw the summary when the profile view is showing
  const again = () => { if (card && !card.hidden && view === 'profile' && data && body && body.querySelector('.mcac-sum')) { const old = body.querySelector('.mcac-sum'); old.replaceWith(planSummary()); } };
  try { if (MC.billing && MC.billing.onChange) MC.billing.onChange(again); } catch (e) { /* ignore */ }
  try { if (MC.wallet && MC.wallet.onChange) MC.wallet.onChange(again); } catch (e) { /* ignore */ }
});
})();
