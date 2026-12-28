/* Moment Cut · 내 계정 (개인 페이지) — load after js/wallet.js and js/shell.js.
 *
 * Lives inside 설정 > 계정 (MC.shell.addSettingsSection('계정', …) adds this card under the login box), so it needs no
 * screen of its own and the tab bar keeps 설정 highlighted. Five views, one at a time (little scrolling):
 *   프로필   내 요금제 (지금 플랜 · 요금제 보기 · 구독 관리) · Moments 잔액 · 프로필 사진 + 이름 (one row) · 생일 (선택) ·
 *            연락용 이메일 · 전화번호 (선택, 국가 번호 + 번호 → E.164, 인증 없음) · 광고성 정보 수신 동의 (문자 · 이메일 따로, 바로 저장).
 *            이름 · 생일 · 연락용 이메일 are saved once (Spencer, 2026-12-28): after that they show read-only (server: 409
 *            'locked'); the first save asks first, listing the values that will be locked. 소개 (bio) is gone.
 * 생일 Moments (server/src/birthday.js): after a real sign-in and when Moments open, birthday-check (grants on the birthday);
 * a grant not yet shown gets one toast, then { seen: year } so it isn't shown again on any device.
 *   Moments  MC.wallet.renderPanel (잔액 · 내역; 충전 is hidden while MC_CONFIG.CREDITS.TOPUP is false)
 *   혜택     프로모 코드 (server/src/promo.js promo-redeem) · 친구 초대 (invite-get: my link, n/5명, Moments earned).
 *            Web only: the iOS app shows no codes (App Store 3.1.1).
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
  if (c === 'locked') return '한 번 저장한 이름·생일·이메일은 바꿀 수 없어요. 바꾸려면 고객센터에 문의해 주세요.';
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
.mcac-top{display:grid;grid-template-columns:auto minmax(0,1fr);gap:12px;align-items:start}
.mcac-top .mcac-avwrap{padding-top:4px}
.mcac-avwrap{display:flex;flex-direction:column;align-items:center;gap:0}
.mcac-avbtn{position:relative;width:56px;height:56px;padding:0;border:0;border-radius:50%;background:none;cursor:pointer}
.mcac-avbtn .mcac-av{width:56px;height:56px;font-size:24px}
.mcac-avbtn::after{content:"";position:absolute;right:-2px;bottom:-2px;width:20px;height:20px;border-radius:50%;background:var(--mc-surface,#fff) center/12px 12px no-repeat;border:1px solid var(--mc-border-strong,rgba(0,0,0,.2));
  background-image:url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%23555' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M4 8h3l2-3h6l2 3h3v11H4z'/%3E%3Ccircle cx='12' cy='13' r='3.5'/%3E%3C/svg%3E")}
.mcac-avbtn:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:2px}
.mcac-avdel{min-height:28px;font-size:var(--mc-fs-xs,12px)}
.mcac .ro{display:flex;align-items:center;gap:6px;min-height:40px;padding:6px 2px;color:var(--mc-text,#fff);font-size:var(--mc-fs-sm,14px);overflow-wrap:anywhere}
.mcac .ro::before{content:"🔒";font-size:11px;opacity:.6}
.mcac-ph{display:grid;grid-template-columns:minmax(0,11em) minmax(0,1fr);gap:6px}
.mcac-ph select{min-height:44px;min-width:0;padding:6px 8px;border-radius:var(--mc-r-sm,10px);border:1px solid var(--mc-border-strong,rgba(255,255,255,.25));background:var(--mc-sunken,rgba(0,0,0,.25));color:var(--mc-text,#fff);font:inherit;font-size:var(--mc-fs-sm,14px);text-overflow:ellipsis}
.mcac-ph select:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:1px}
.mcac-ph input{min-width:0;min-height:44px;padding:9px 12px;border-radius:var(--mc-r-sm,10px);border:1px solid var(--mc-border-strong,rgba(255,255,255,.25));background:var(--mc-sunken,rgba(0,0,0,.25));color:var(--mc-text,#fff);font:inherit;font-size:var(--mc-fs-sm,14px)}
.mcac-ph input:focus-visible{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:1px}
.mcac > h3{margin:0}
.mcac-sum .mcac-box .mcac-row{gap:0 12px;margin-top:2px}
.mcac-sum .mcac-box b{line-height:1.3}
.mcac-pl{display:flex;flex-wrap:wrap;align-items:baseline;gap:0 8px}
.mcac-grid.tight{gap:8px 12px}
.mcac-grid.tight label.f,.mcac-grid.tight .f.fx{gap:3px}
.mcac label.f .hint,.mcac .f .hint{line-height:1.35}
.mcac .f.fx{display:flex;flex-direction:column;gap:4px;font-size:var(--mc-fs-xs,12px);color:var(--mc-muted,#bbb)}
.mcac-sum .mcac-box{padding:10px 12px;gap:2px}
.mcac-sum .mcac-box h4{margin:0;font-size:var(--mc-fs-xs,12px);font-weight:500;color:var(--mc-muted,#bbb)}
.mcac-sum .mcac-box .mcac-link{min-height:32px}
.mcac-cons.mini{padding:10px 12px}
.mcac-cons.mini h4{margin:0 0 2px}
.mcac-cons.mini .chk2{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:0 12px}
.mcac-cons.mini .check{min-height:40px}
.mcac-cons.mini .mcac-calm{font-size:var(--mc-fs-xs,12px);margin:2px 0 0;line-height:1.45}
.mcac-cons.mini .mcac-msg{margin:2px 0 0}
.mcac-cons.mini .mcac-msg:empty{min-height:0;margin:0}
.mcac-main:empty{min-height:0;margin:0}
.mcac-save{display:flex;gap:4px 12px;flex-wrap:wrap;align-items:center}
.mcac-save .mcac-msg{flex:1 1 12em}
.mcac-lk{margin:0}
.mcac-lk li{display:flex;gap:8px;padding:6px 0;border-bottom:1px solid var(--mc-border,rgba(255,255,255,.12));font-size:var(--mc-fs-sm,14px)}
.mcac-lk li span{min-width:6em;color:var(--mc-muted,#bbb)}
.mcac-lk li b{font-weight:600;overflow-wrap:anywhere}
@media (max-width:520px){.mcac-grid{grid-template-columns:1fr}.mcac-grid .mcac-phf{order:5}.mcac-sum .mcac-box .mcac-link{font-size:var(--mc-fs-xs,12px)}.mcac-sum .mcac-box .mcac-row{gap:0 8px}.mcac-seg button{font-size:12px}.mcac-cons.mini .chk2{grid-template-columns:1fr}.mcac-sum .mcac-box .note{display:none}}
@media (max-width:360px){.mcac-ph{grid-template-columns:1fr}}
@media (max-width:360px){.mcac-seg button{font-size:11px;padding:0 2px}}
/* profile spacing (Spencer 2026-12-28): room between groups, hints sit right under their box, narrow country box, normal-size 저장 */
.mcac-sum + .mcac-grid.tight{margin-top:20px}
.mcac-grid.tight{gap:18px 16px;align-items:start}
.mcac-grid.tight label.f,.mcac-grid.tight .f.fx{gap:6px;justify-content:flex-start}
.mcac-grid.tight .f > .hint{margin-top:-1px}
.mcac-top{align-items:start}
.mcac-grid.tight + .mcac-cons{margin-top:22px}
.mcac-cons.mini{padding:14px 16px}
.mcac-cons.mini h4{margin:0 0 6px}
.mcac-cons.mini .chk2{gap:4px 16px}
.mcac-cons.mini .mcac-calm{margin-top:6px}
.mcac-cons.mini .chk2 .check{min-height:0;margin:0;padding:4px 0;align-items:flex-start}
.mcac-cons + .mcac-save{margin-top:18px}
.mcac-save .primary{min-height:40px;padding:0 22px;font-size:var(--mc-fs-sm,14px);border-radius:var(--mc-r-pill,999px)}
.mcac-ph{grid-template-columns:auto minmax(0,1fr);gap:8px}
.mcac-cc{position:relative;display:flex;align-items:center;min-height:44px;padding:0 26px 0 12px;border-radius:var(--mc-r-sm,10px);border:1px solid var(--mc-border-strong,rgba(255,255,255,.25));background:var(--mc-sunken,rgba(0,0,0,.25));color:var(--mc-text,#fff);font-size:var(--mc-fs-sm,14px);white-space:nowrap;font-variant-numeric:tabular-nums}
.mcac-cc::after{content:"";position:absolute;right:11px;top:50%;width:6px;height:6px;margin-top:-5px;border-right:1.5px solid currentColor;border-bottom:1.5px solid currentColor;transform:rotate(45deg);opacity:.6;pointer-events:none}
.mcac-ph .mcac-cc select{position:absolute;inset:0;width:100%;height:100%;min-height:0;opacity:0;cursor:pointer;padding:0;border:0}
.mcac-cc:focus-within{outline:2px solid var(--mc-focus,#f2c14e);outline-offset:1px}
.mcac-sum .mcac-box{padding:12px 14px}
@media (max-width:520px){.mcac-sum .mcac-box .mcac-row{row-gap:0}.mcac-sum .mcac-box .mcac-link{min-height:30px}.mcac-grid.tight{gap:16px}.mcac-sum + .mcac-grid.tight{margin-top:18px}.mcac-grid.tight + .mcac-cons{margin-top:20px}}
@media (max-width:360px){.mcac-ph{grid-template-columns:auto minmax(0,1fr)}}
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
  if (view === 'wallet') {
    if (!(MC.wallet && MC.wallet.renderPanel)) { body.appendChild(h('p', { class: 'mcac-calm', text: `${NAME}는 준비 중이에요.` })); return; }
    MC.wallet.renderPanel(body);
    // on the birthday the gift shows in the history at once (birthday-check grants it, then the panel redraws)
    birthdayCheck().then((b) => { if (b && b.justGranted && view === 'wallet' && body) MC.wallet.renderPanel(body); });
    return;
  }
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
    save.lastCode = null;
    return true;
  } catch (e) { save.lastCode = (e && e.code) || 'server'; msg.textContent = errText(e); return false; }
}
function field(label, input, hint, wide) {
  return h('label', { class: 'f' + (wide ? ' wide' : '') }, label, input, hint ? h('span', { class: 'hint', text: hint }) : null);
}

/* ---------- 전화번호: 국가 번호 + 번호 → E.164 ---------- */
// ISO 3166 code + calling code (+1 countries with their own area code list it: 1264 = Anguilla). Names come from
// Intl.DisplayNames in the UI language; sorted by that name.
const DIAL = 'AF93 AX358 AL355 DZ213 AS1684 AD376 AO244 AI1264 AG1268 AR54 AM374 AW297 AU61 AT43 AZ994 BS1242 BH973 BD880 BB1246 BY375 BE32 BZ501 BJ229 BM1441 BT975 BO591 BQ599 BA387 BW267 BR55 IO246 VG1284 BN673 BG359 BF226 BI257 KH855 CM237 CA1 CV238 KY1345 CF236 TD235 CL56 CN86 CX61 CC61 CO57 KM269 CG242 CD243 CK682 CR506 CI225 HR385 CU53 CW599 CY357 CZ420 DK45 DJ253 DM1767 DO1 EC593 EG20 SV503 GQ240 ER291 EE372 SZ268 ET251 FK500 FO298 FJ679 FI358 FR33 GF594 PF689 GA241 GM220 GE995 DE49 GH233 GI350 GR30 GL299 GD1473 GP590 GU1671 GT502 GG44 GN224 GW245 GY592 HT509 HN504 HK852 HU36 IS354 IN91 ID62 IR98 IQ964 IE353 IM44 IL972 IT39 JM1876 JP81 JE44 JO962 KZ7 KE254 KI686 XK383 KW965 KG996 LA856 LV371 LB961 LS266 LR231 LY218 LI423 LT370 LU352 MO853 MG261 MW265 MY60 MV960 ML223 MT356 MH692 MQ596 MR222 MU230 YT262 MX52 FM691 MD373 MC377 MN976 ME382 MS1664 MA212 MZ258 MM95 NA264 NR674 NP977 NL31 NC687 NZ64 NI505 NE227 NG234 NU683 NF672 KP850 MK389 MP1670 NO47 OM968 PK92 PW680 PS970 PA507 PG675 PY595 PE51 PH63 PN64 PL48 PT351 PR1 QA974 RE262 RO40 RU7 RW250 BL590 SH290 KN1869 LC1758 MF590 PM508 VC1784 WS685 SM378 ST239 SA966 SN221 RS381 SC248 SL232 SG65 SX1721 SK421 SI386 SB677 SO252 ZA27 KR82 SS211 ES34 LK94 SD249 SR597 SJ47 SE46 CH41 SY963 TW886 TJ992 TZ255 TH66 TL670 TG228 TK690 TO676 TT1868 TN216 TR90 TM993 TC1649 TV688 UG256 UA380 AE971 GB44 US1 UY598 VI1340 UZ998 VU678 VA39 VE58 VN84 WF681 EH212 YE967 ZM260 ZW263 AC247 AQ672'.split(' ').map((x) => [x.slice(0, 2), x.slice(2)]);
const KEEP0 = new Set(['IT', 'SM', 'VA']);       // the leading 0 is part of the number there
const MAIN = { 1: 'US', 7: 'RU', 39: 'IT', 44: 'GB', 47: 'NO', 61: 'AU', 64: 'NZ', 212: 'MA', 262: 'RE', 290: 'SH', 358: 'FI', 590: 'GP', 599: 'CW', 672: 'NF' };
const uiLang = () => { try { return MC.lang && MC.lang() === 'en' ? 'en' : 'ko'; } catch (e) { return 'ko'; } };
const flag = (iso) => String.fromCodePoint(...[...iso].map((c) => 0x1f1e6 + c.charCodeAt(0) - 65));
function regionNames() {
  let dn = null;
  try { dn = new Intl.DisplayNames([uiLang()], { type: 'region' }); } catch (e) { dn = null; }
  return (iso) => { try { return (dn && dn.of(iso)) || iso; } catch (e) { return iso; } };
}
function defaultCountry() {
  const has = (iso) => DIAL.some((d) => d[0] === iso);
  let r = '';
  try { r = window.MC_REGION && window.MC_REGION.region ? window.MC_REGION.region() : ''; } catch (e) { r = ''; }
  if (r === 'KR' || r === 'US') return r;
  try {
    for (const t of (navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language])) {
      const m = String(t || '').match(/^[a-z]{2,3}[-_](?:[A-Za-z]{4}[-_])?([A-Za-z]{2})\b/);
      if (m && has(m[1].toUpperCase())) return m[1].toUpperCase();
    }
  } catch (e) { /* ignore */ }
  return uiLang() === 'ko' ? 'KR' : 'US';
}
const dialOf = (iso) => { const d = DIAL.find((x) => x[0] === iso); return d ? d[1] : ''; };
// '+821012345678' → { iso:'KR', nat:'1012345678' }; an old number without + stays as typed, under the default country
function splitPhone(v, def) {
  v = String(v || '');
  if (!v.startsWith('+')) return { iso: def, nat: v };
  const d = v.slice(1);
  let len = 0, cands = [];
  for (const [iso, dial] of DIAL) {
    if (!d.startsWith(dial)) continue;
    if (dial.length > len) { len = dial.length; cands = [iso]; } else if (dial.length === len) cands.push(iso);
  }
  if (!cands.length) return { iso: def, nat: v };
  const dial = d.slice(0, len);
  const iso = cands.includes(def) ? def : cands.includes(MAIN[dial]) ? MAIN[dial] : cands[0];
  return { iso, nat: d.slice(len) };
}
function composePhone(iso, nat) {
  const raw = String(nat || '').trim();
  let digits = raw.replace(/\D/g, '');
  if (!digits) return '';
  if (raw.startsWith('+')) return '+' + digits;            // typed with its own country code
  if (!KEEP0.has(iso)) digits = digits.replace(/^0+/, '');
  return '+' + dialOf(iso) + digits;
}
function phoneField(value) {
  const def = defaultCountry();
  const cur = splitPhone(value, def);
  const nm = regionNames();
  const sel = h('select', { 'aria-label': '국가 번호', autocomplete: 'tel-country-code', 'data-no-i18n': '' });
  const lang = uiLang();
  DIAL.map(([iso, dial]) => ({ iso, dial, name: nm(iso) })).sort((a, b) => a.name.localeCompare(b.name, lang))
    .forEach((c) => { const o = document.createElement('option'); o.value = c.iso; o.textContent = `${flag(c.iso)} ${c.name} +${c.dial}`; sel.appendChild(o); });
  sel.value = cur.iso;
  const ph = { KR: '10-1234-5678', US: '412-555-0123', CA: '416-555-0123' };
  const num = h('input', { type: 'tel', maxlength: '24', autocomplete: 'tel-national', inputmode: 'tel', value: cur.nat, 'aria-label': '전화번호', placeholder: ph[cur.iso] || '' });
  // The closed select shows only the flag and +code (the full country names are in the list), so the box stays narrow.
  const face = h('span', { class: 'mcac-ccf', 'aria-hidden': 'true', 'data-no-i18n': '' });
  const showFace = () => { face.textContent = flag(sel.value) + ' +' + dialOf(sel.value); };
  showFace();
  sel.addEventListener('change', () => { num.placeholder = ph[sel.value] || ''; showFace(); });
  return { node: h('div', { class: 'mcac-ph' }, h('span', { class: 'mcac-cc' }, face, sel), num), value: () => composePhone(sel.value, num.value), sel, num };
}

/* ---------- 한 번만 등록: confirm before the first save ---------- */
function confirmLock(items) {
  return new Promise((resolve) => {
    const last = document.activeElement;
    const card = h('div', { class: 'modal-card mcac' });
    const sheet = h('div', { class: 'modal mcac-cs', role: 'dialog', 'aria-modal': 'true', 'aria-labelledby': 'mcacLkT' }, card);
    const close = (v) => { sheet.remove(); try { last && last.focus && last.focus(); } catch (e) { /* ignore */ } resolve(v); };
    const ok = h('button', { type: 'button', class: 'primary', text: '저장하기', onclick: () => close(true) });
    card.append(h('h2', { id: 'mcacLkT', text: '이대로 저장할까요?' }),
      h('p', { class: 'mcac-calm', text: '아래 정보는 한 번 저장하면 바꾸거나 지울 수 없어요. 바꾸려면 고객센터에 문의해야 해요.' }),
      h('ul', { class: 'mcac-lk', role: 'list', style: 'list-style:none;padding:0' }, items.map(([k, v]) => h('li', null, h('span', { text: k }), h('b', { 'data-no-i18n': '', text: v })))),
      h('div', { class: 'mcac-row' }, h('button', { type: 'button', class: 'secondary', text: '취소', onclick: () => close(false) }), ok));
    sheet.addEventListener('keydown', (e) => { if (e.key === 'Escape') { e.stopPropagation(); close(false); } });
    sheet.addEventListener('click', (e) => { if (e.target === sheet) close(false); });
    document.body.appendChild(sheet);
    try { ok.focus(); } catch (e) { /* ignore */ }
  });
}
const bdayText = (v) => { const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(v || ''); if (!m) return v || ''; return uiLang() === 'en' ? new Date(Date.UTC(+m[1], +m[2] - 1, +m[3])).toLocaleDateString('en-US', { year: 'numeric', month: 'long', day: 'numeric', timeZone: 'UTC' }) : `${+m[1]}년 ${+m[2]}월 ${+m[3]}일`; };

function drawProfile() {
  body.innerHTML = '';
  const p = data.profile, login = data.login || {};
  const lk = p.locked || { name: !!p.name, birthday: !!p.birthday, contactEmail: !!p.contactEmail };
  const gift = (data.birthday && data.birthday.credits) || 5;
  const msg = h('p', { class: 'mcac-msg mcac-main', role: 'status', 'aria-live': 'polite' });
  const av = h('span', { class: 'mcac-av', 'aria-hidden': 'true', text: p.photo ? '' : '🙂' });
  if (p.photo) av.style.backgroundImage = `url("${p.photo}")`;
  const fileIn = h('input', { type: 'file', accept: 'image/*', hidden: true });
  const del = h('button', { type: 'button', class: 'mcac-link mcac-avdel', text: '사진 지우기', hidden: !p.photo, onclick: async () => {
    try { await rawCall('profile-photo', new Uint8Array(0), 'image/jpeg'); data.profile.photo = ''; av.style.backgroundImage = ''; av.textContent = '🙂'; del.hidden = true; msg.textContent = '사진을 지웠어요.'; } catch (e) { msg.textContent = errText(e); }
  } });
  fileIn.addEventListener('change', async () => {
    const f = fileIn.files && fileIn.files[0]; fileIn.value = '';
    if (!f) return;
    msg.textContent = '사진을 올리는 중이에요…';
    try {
      const jpg = await photoJpeg(f);
      if (!jpg) { msg.textContent = '사진을 줄이지 못했어요. 다른 사진으로 해 주세요.'; return; }
      const r = await rawCall('profile-photo', jpg, 'image/jpeg');
      data.profile.photo = r.photo; av.textContent = ''; av.style.backgroundImage = `url("${r.photo}")`; del.hidden = false;
      msg.textContent = '프로필 사진을 바꿨어요.';
    } catch (e) { msg.textContent = errText(e); }
  });
  const ONCE = '한 번 저장하면 바꿀 수 없어요.';
  const ro = (v) => h('div', { class: 'ro', 'data-no-i18n': '', text: v });
  // a saved value: read-only; an empty one: an input with the "only once" hint
  const once = (label, locked, shown, input, hint) => locked
    ? h('div', { class: 'f fx', role: 'group', 'aria-label': label }, label, ro(shown))
    : h('label', { class: 'f' }, label, input, h('span', { class: 'hint', text: hint || ONCE }));
  const provName = (MC.auth && MC.auth.nameOf ? MC.auth.nameOf(MC.auth.user()) : '').replace(/^내 계정$/, '');
  const name = lk.name ? null : h('input', { type: 'text', maxlength: '30', autocomplete: 'name', value: '', placeholder: provName || '이름' });
  const bday = lk.birthday ? null : h('input', { type: 'date', value: '', max: new Date().toISOString().slice(0, 10) });
  const email = lk.contactEmail ? null : h('input', { type: 'email', maxlength: '120', autocomplete: 'email', inputmode: 'email', value: '', placeholder: login.email || 'me@example.com' });
  const phone = phoneField(p.phone);
  const cons = consentBox(p);
  const anyLocked = lk.name || lk.birthday || lk.contactEmail;
  body.append(
    planSummary(),
    // phones: photo + name, 생일, 이메일, 전화번호 in one column; wider: (photo + name | 전화번호) and (생일 | 이메일)
    h('div', { class: 'mcac-grid tight' },
      h('div', { class: 'mcac-top' },
        h('div', { class: 'mcac-avwrap' }, h('button', { type: 'button', class: 'mcac-avbtn', 'aria-label': '사진 바꾸기', title: '사진 바꾸기', onclick: () => fileIn.click() }, av), del, fileIn),
        once('이름', lk.name, p.name, name)),
      h('div', { class: 'f fx mcac-phf', role: 'group', 'aria-label': '전화번호 (선택)' }, '전화번호 (선택)', phone.node, h('span', { class: 'hint', text: '적은 경우에만 저장해요. 문자 인증은 하지 않아요.' })),
      once('생일 (선택)', lk.birthday, bdayText(p.birthday), bday, `${ONCE} 생일마다 ${fmtM(gift)}를 선물로 드려요.`),
      once('연락용 이메일 (선택)', lk.contactEmail, p.contactEmail, email)),
    cons.node,
    h('div', { class: 'mcac-save' }, h('button', { type: 'button', class: 'primary', text: '저장', onclick: async (ev) => {
      const patch = {}, locking = [];
      if (name && name.value.trim()) { patch.name = name.value; locking.push(['이름', name.value.trim()]); }
      if (bday && bday.value) { patch.birthday = bday.value; locking.push(['생일', bdayText(bday.value)]); }
      if (email && email.value.trim()) { patch.contactEmail = email.value; locking.push(['연락용 이메일', email.value.trim()]); }
      const ph = phone.value();
      if (ph !== (p.phone || '')) patch.phone = ph;
      if (cons.legacy && cons.legacy.checked !== !!p.marketing) patch.marketing = cons.legacy.checked;
      if (!Object.keys(patch).length) { msg.textContent = '바뀐 내용이 없어요.'; return; }
      if (locking.length && !(await confirmLock(locking))) { msg.textContent = ''; return; }
      const btn = ev && ev.currentTarget; if (btn) btn.disabled = true;
      const okSave = await save(patch, msg);
      if (btn) btn.disabled = false;
      if (okSave) drawProfileSoon(msg.textContent);
      else if (save.lastCode === 'locked') { data = null; load(true).then(() => drawProfileSoon(errText({ code: 'locked' }))).catch(() => {}); }
    } }), h('a', { href: pageURL('privacy.html#profile'), target: '_blank', rel: 'noopener', text: '어떤 정보를 왜 저장하나요?' }),
    anyLocked ? h('a', { href: pageURL('support.html'), target: '_blank', rel: 'noopener', text: '저장한 정보 바꾸기 문의' }) : null),
    msg);
  maybeBirthdayToast(data.birthday);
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
  plan.append(h('div', { class: 'mcac-pl' }, h('b', { text: name }), note ? h('span', { class: 'hint note', text: note }) : null),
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
  const node = h('div', { class: 'mcac-box mcac-cons mini' }, h('h4', { text: '소식 받기' }));
  const msg = h('p', { class: 'mcac-msg', role: 'status', 'aria-live': 'polite' });
  const out = { node, legacy: null };
  const draw = (c) => {
    node.querySelectorAll('label.check,.mcac-calm,.mcac-msg,.chk2').forEach((x) => x.remove());
    if (c === 'legacy') {
      // older Worker: the single flag, saved with 저장 as before
      out.legacy = h('input', { type: 'checkbox', checked: !!p.marketing });
      node.append(h('label', { class: 'check' }, out.legacy, h('span', null, '이벤트·새 기능 소식 받기 (선택)', h('br'),
        h('span', { class: 'hint', text: p.marketingAt ? '마지막 변경 ' + new Date(p.marketingAt).toLocaleDateString('ko-KR') : '언제든 끌 수 있어요.' }))));
      return;
    }
    const two = h('div', { class: 'chk2' });
    node.append(two);
    for (const ch of ['sms', 'email']) {
      const box = h('input', { type: 'checkbox', checked: !!c[ch].on });
      box.addEventListener('change', async () => {
        box.disabled = true;
        msg.textContent = '저장하는 중이에요…';
        try { const r = await saveConsent({ [ch]: box.checked }); draw(r); node.querySelector('.mcac-msg').textContent = consentResult(r); }
        catch (e) { box.checked = !box.checked; box.disabled = false; msg.textContent = errText(e); }
      });
      const hint = c[ch].at ? `${c[ch].on ? '동의' : '거부'} · ${ymd(c[ch].at)}` : '';
      two.append(h('label', { class: 'check' }, box, h('span', null, consentText[ch], hint ? [h('br'), h('span', { class: 'hint', text: hint })] : null)));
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

/* ---------- 생일 Moments (server/src/birthday.js) ---------- */
// The server grants on the birthday (cron, or here on open). A grant the app hasn't shown yet: one toast, then seen.
let bdayShown = null;
function maybeBirthdayToast(b) {
  const g = b && b.granted;
  if (!g || g.seen || bdayShown === g.year) return;
  bdayShown = g.year;
  toast(`생일 축하해요! 🎂 ${fmtM(g.credits)}를 선물로 드렸어요`);
  B().invoke('birthday-check', { seen: g.year }).catch(() => { bdayShown = null; });
  if (b.justGranted) { try { if (MC.wallet && MC.wallet.refresh) MC.wallet.refresh().catch(() => {}); } catch (e) { /* ignore */ } }
}
function birthdayCheck() {
  if (!B() || !signedIn()) return Promise.resolve(null);
  return B().invoke('birthday-check', {}).then((r) => {
    const b = r && r.birthday;
    if (b && data) data.birthday = b;
    if (b && b.justGranted) { try { if (MC.wallet && MC.wallet.refresh) MC.wallet.refresh().catch(() => {}); } catch (e) { /* ignore */ } }
    maybeBirthdayToast(b);
    return b;
  }).catch(() => null);      // an older Worker without birthday-check: nothing to do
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
  _t: { consentResult, inviteURL, claimInvite, maybeAskConsent, promoErr, splitPhone, composePhone, defaultCountry, birthdayCheck, DIAL } };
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
      setTimeout(() => { claimInvite().finally(() => birthdayCheck().finally(() => setTimeout(() => maybeAskConsent(real), 1200))); }, 600);
    }
    lastUid = real;
  });
  try { if (MC.onLang) MC.onLang(() => { if (card && !card.hidden && view === 'profile' && data && body) drawProfile(); }); } catch (e) { /* ignore */ }
  // plan / credit changes redraw the summary when the profile view is showing
  const again = () => { if (card && !card.hidden && view === 'profile' && data && body && body.querySelector('.mcac-sum')) { const old = body.querySelector('.mcac-sum'); old.replaceWith(planSummary()); } };
  try { if (MC.billing && MC.billing.onChange) MC.billing.onChange(again); } catch (e) { /* ignore */ }
  try { if (MC.wallet && MC.wallet.onChange) MC.wallet.onChange(again); } catch (e) { /* ignore */ }
});
})();
