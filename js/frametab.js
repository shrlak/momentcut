/* Moment Cut · 프레임 탭 (frame studio) — load right after js/studio.js
 *
 * One screen, two modes:
 *   내 프레임  grid of saved frames (thumbnails drawn with sample photos). Per frame: 고치기, 이 프레임으로 찍기,
 *             ⋯ menu (이름 바꾸기 · 복제 · 파일로 내보내기 · 공유 코드 복사 · 지우기). New frame from the current theme or blank.
 *             파일 / 공유 코드 불러오기.
 *   만들기·고치기  big live preview (sample photos, or the 4 shots you picked) + a compact tool panel:
 *             테마 · 배경·색 · 사진 칸 · 글자 · 스티커 · 로고 · 그림. Each group fits a 1280×800 laptop / iPad without
 *             scrolling; on phones the tools are a bottom sheet under a shorter preview. Texts and stickers drag on the preview.
 *             저장 (overwrite) · 새 프레임으로 저장 · 취소, 되돌리기, and a guard for unsaved changes.
 * The editor works on its own draft cfg (studio.js edit ops with a draft target), so the cfg used for the next shoot changes
 * only on 저장 of the frame that is in use, or on 이 프레임으로 찍기. The draft is kept in localStorage, so a reload or a tab
 * switch never loses it.
 *
 * API: MC.frameTab = { mount(container), unmount(), open(frameId? | 'new' | 'blank'), mode() → 'grid'|'edit', dirty(),
 *                      onShoot: null | (frame) => void   (default: apply, then the frame-pick screen) }
 * Without mount(), open() shows its own screen <section id="s-frames">.
 */
(() => {
'use strict';
const MC = window.MC;
if (!MC || !MC.hooks) return;

const DRAFT_KEY = 'momentcut:frametab:draft';
const PREF_KEY = 'momentcut:frametab:v1';
// [id, shape name, photos]; 단체 모드 in the core adds 6컷 (세로 · 가로) and 9컷 (사각형)
const LAYS = (Array.isArray(MC.LAYOUTS) && MC.LAYOUTS.length) ? MC.LAYOUTS.map(l => [l.id, l.name, l.n]) : [['strip', '세로', 4], ['wide', '가로', 4], ['square', '사각형', 4]];
const layN = v => (LAYS.find(x => x[0] === v) || LAYS[0])[2];
const COUNTS = [...new Set(LAYS.map(x => x[2]))];
const layLabel = v => { try { if (typeof MC.layoutName === 'function') return MC.layoutName(v); } catch (e) {} return (LAYS.find(x => x[0] === v) || LAYS[0])[1]; };
// same shape in another photo count (세로 → 세로); 6컷 has no 사각형 (→ 세로)
const layForCount = (n, from) => { const nm = (LAYS.find(x => x[0] === from) || LAYS[0])[1], list = LAYS.filter(x => x[2] === n);
  return (list.find(x => x[1] === nm) || (nm === '사각형' && list.find(x => x[1] === '세로')) || list[0] || LAYS[0])[0]; };
// 사진 수 + 모양 segments for a preview layout (frame editor stage bar, 내 프레임 grid)
function layControls(get, set, label) {
  const shape = h('div', {class:'seg ft-seg ft-lay', role:'group', 'aria-label':label + ' 모양'},
    LAYS.map(([v, t]) => h('button', {type:'button', 'data-v':v, text:t, 'aria-label':layLabel(v), onclick:() => set(v)})));
  const count = COUNTS.length > 1 ? h('div', {class:'seg ft-seg ft-cnt', role:'group', 'aria-label':label + ' 사진 수'},
    COUNTS.map(n => h('button', {type:'button', 'data-v':String(n), text:n + '컷', onclick:() => { if (layN(get()) !== n) set(layForCount(n, get())); }}))) : null;
  const sync = () => {
    const cur = get(), n = layN(cur);
    for (const b of shape.children) { const on = b.dataset.v === cur; b.hidden = layN(b.dataset.v) !== n; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); }
    if (count) for (const b of count.children) { const on = +b.dataset.v === n; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); }
  };
  sync();
  return {els:[count, shape].filter(Boolean), sync};
}
const SVG = {
  theme:'<path d="M12 3a9 9 0 1 0 0 18c1.1 0 1.6-.8 1.6-1.6 0-.5-.2-.9-.5-1.2-.3-.3-.5-.7-.5-1.2 0-.9.7-1.6 1.6-1.6H16a5 5 0 0 0 5-5C21 6.6 17 3 12 3z"/><circle cx="7.5" cy="11" r="1.2"/><circle cx="10" cy="7" r="1.2"/><circle cx="15" cy="7.5" r="1.2"/>',
  bg:'<rect x="3.5" y="3.5" width="17" height="17" rx="3"/><path d="M3.5 15l5-5 4 4 3-3 5 5"/>',
  slot:'<rect x="4" y="3" width="16" height="7.5" rx="1.5"/><rect x="4" y="13.5" width="16" height="7.5" rx="1.5"/>',
  text:'<path d="M5 6V4.5h14V6M12 4.5v15M9 19.5h6"/>',
  sticker:'<path d="M12 3.5l2.5 5.2 5.7.8-4.1 4 1 5.6L12 16.4l-5.1 2.7 1-5.6-4.1-4 5.7-.8z"/>',
  logo:'<circle cx="12" cy="12" r="8.5"/><path d="M8.5 15.5V8.5l3.5 4 3.5-4v7"/>',
  art:'<rect x="3.5" y="3.5" width="17" height="17" rx="2"/><rect x="7" y="7" width="10" height="10" rx="1" stroke-dasharray="2 2"/>'
};
const GROUPS = [['theme', '테마'], ['bg', '배경·색'], ['slot', '사진 칸'], ['text', '글자'], ['sticker', '스티커'], ['logo', '로고'], ['art', '그림']];
const PALETTE = ['#ffffff', '#f7f1e6', '#ffd6e0', '#f6e2b6', '#cfe8d4', '#c9dcef', '#b9a6e8', '#f2c14e', '#e8456b', '#c0283a', '#1f7048', '#2257b0', '#5a2558', '#3b4a66', '#1a1a1a', '#000000'];

let S = null;                 // MC._studio (ready time)
let host = null, root = null, ownSec = null;
let mode = 'grid';
let E = null;                 // editing session
let gridLay = null;           // thumbnail layout in the grid (default: the live layout)
let unsub = [], menuEl = null, popEl = null, dlgEl = null;
let drawT = 0, saveT = 0, fitT = 0, gridT = 0;
const prefs = (() => { try { return JSON.parse(localStorage.getItem(PREF_KEY) || '{}') || {}; } catch (e) { return {}; } })();
function savePrefs() { try { localStorage.setItem(PREF_KEY, JSON.stringify(prefs)); } catch (e) {} }

/* ---------------- helpers ---------------- */
function h(tag, attrs, ...kids) {
  const e = document.createElement(tag);
  for (const k in attrs || {}) {
    const v = attrs[k];
    if (v == null || v === false) continue;
    if (k === 'class') e.className = v;
    else if (k === 'text') e.textContent = v;
    else if (k === 'html') e.innerHTML = v;          // only our own static SVG strings
    else if (k.startsWith('on') && typeof v === 'function') e.addEventListener(k.slice(2), v);
    else e.setAttribute(k, v === true ? '' : String(v));
  }
  for (const c of kids.flat()) if (c != null && c !== false) e.appendChild(typeof c === 'string' ? document.createTextNode(c) : c);
  return e;
}
const icon = id => h('span', {class:'ft-ico', 'aria-hidden':'true', html:`<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${SVG[id] || ''}</svg>`});
const toast = t => { try { MC.toast(t); } catch (e) {} };
const tt = s => { try { return typeof MC.t === 'function' ? MC.t(s) : s; } catch (e) { return s; } };
const clone = o => JSON.parse(JSON.stringify(o));
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const X = () => window.__merrycut || {};
const forEd = (arr, ed) => (arr || []).filter(x => !x.ed || x.ed === ed);
const edOk = ed => (typeof MC.edOk === 'function' ? MC.edOk(ed) : (MC.ED && MC.ED[ed] ? ed : 'xmas'));
const EDS = () => (Array.isArray(MC.EDS) ? MC.EDS : Object.keys(MC.ED || {xmas:1}));
const edInfo = ed => (MC.ED && MC.ED[edOk(ed)]) || {name:ed, emoji:''};
const lum = hex => { const n = parseInt(String(hex).slice(1), 16) || 0; return (0.299 * (n >> 16 & 255) + 0.587 * (n >> 8 & 255) + 0.114 * (n & 255)) / 255; };
const HEX = /^#[0-9a-f]{6}$/i;
const reduceMotion = () => { try { return matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (e) { return false; } };
const isPhone = () => { try { return matchMedia('(max-width: 699px)').matches; } catch (e) { return false; } };
function rng(seed) { let a = seed | 0; return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
function layoutOf(cfg) { try { return MC.getLayout(cfg.layout, cfg); } catch (e) { return MC.getLayout('strip'); } }
function liveLayout() { const l = MC.state && MC.state.cfg && MC.state.cfg.layout; return LAYS.some(x => x[0] === l) ? l : 'strip'; }
function fontFamily(tpl) { return String(tpl || '').replace(/^.*\{s\}px\s*/, '') || 'inherit'; }
function plural(n, w) { return `${w} ${n}개`; }

/* ---------------- sample photos (original drawings: soft backdrop, bokeh, people silhouettes) ---------------- */
let samples = null;
function sampleImages() {
  if (samples) return samples;
  const looks = [['#f3c6cf', '#e9a2b4', 1], ['#c7dcf2', '#9ab9e3', 2], ['#cfe8d4', '#9fcfae', 3], ['#f6e2b6', '#eec37e', 2],
    ['#e2d4f3', '#c3aee6', 3], ['#f6d3c2', '#eeb196', 2], ['#cde9ec', '#9fd0d6', 3], ['#f1e7c9', '#e0cf98', 1], ['#d9e6c6', '#b8d39a', 3]];   // 9: enough for 9컷
  samples = looks.map(([a, b, n], i) => {
    const c = document.createElement('canvas'); c.width = 400; c.height = 300;
    const x = c.getContext('2d');
    if (!x) return c;
    try {
      const g = x.createLinearGradient(0, 0, 400, 300); g.addColorStop(0, a); g.addColorStop(1, b);
      x.fillStyle = g; x.fillRect(0, 0, 400, 300);
      const R = rng(7 + i * 13);
      for (let j = 0; j < 9; j++) { x.globalAlpha = 0.12 + R() * 0.16; x.fillStyle = '#ffffff'; x.beginPath(); x.arc(R() * 400, R() * 170, 10 + R() * 26, 0, 7); x.fill(); }
      x.globalAlpha = 1;
      const xs = n === 1 ? [200] : n === 2 ? [150, 255] : [110, 200, 292];
      xs.forEach((cx, k) => {
        const s = n === 3 ? 0.8 : n === 2 ? 0.92 : 1.05, tilt = (k - (n - 1) / 2) * 0.08, hy = 132 + (k % 2) * 10;
        x.save(); x.translate(cx, hy); x.rotate(tilt); x.scale(s, s);
        x.fillStyle = 'rgba(255,255,255,.72)';
        x.beginPath(); x.ellipse(0, 150, 86, 84, 0, 0, 7); x.fill();
        x.beginPath(); x.arc(0, 0, 44, 0, 7); x.fill();
        x.fillStyle = 'rgba(0,0,0,.07)'; x.beginPath(); x.arc(-14, -4, 4, 0, 7); x.arc(14, -4, 4, 0, 7); x.fill();
        x.strokeStyle = 'rgba(0,0,0,.08)'; x.lineWidth = 3; x.lineCap = 'round'; x.beginPath(); x.arc(0, 8, 12, 0.2, Math.PI - 0.2); x.stroke();
        x.restore();
      });
    } catch (e) {}
    return c;
  });
  return samples;
}
function mineAvailable() { const st = MC.state, n = typeof MC.photoCount === 'function' ? MC.photoCount() : 4; return !!(st && Array.isArray(st.selected) && st.selected.length === n && st.selected.every(i => st.shots && st.shots[i])); }
function previewImages() {
  if (E && E.photos === 'mine' && mineAvailable()) { try { return MC.images(); } catch (e) {} }
  return sampleImages();
}

/* ---------------- draft target for studio.js ops ---------------- */
const T = {
  get cfg() { return E ? E.cfg : {}; },
  get sel() { return E && E.sel && E.sel.kind === 'text' ? E.sel.id : ''; },
  set sel(v) { if (E) E.sel = v ? {kind:'text', id:v} : null; },
  render() { changed(); drawNow(); },
  soon() { changed(); drawSoon(); },
  mark() {},
  sync() { syncPanel(); },
  lists() {}
};
// Undo / redo: one step per action; sliders and colour pickers are grouped (≥ 0.6 s apart). force: always a new step (layer ops).
function hist(force) {
  if (!E) return;
  const now = Date.now();
  if (!force && now - (E.histAt || 0) < 600) { E.histAt = now; return; }
  E.histAt = now;
  E.undo.push(JSON.stringify(E.cfg));
  if (E.undo.length > 60) E.undo.shift();
  E.redo = [];
  for (const id of S.overlayIds(E.cfg)) E.hold.add(id);
  syncTop();
}
function restore(json) {
  const k = selKey();
  E.cfg = JSON.parse(json);
  E.sel = null; E.histAt = 0;
  if (k && (S.layers.find(E.cfg, k) || !/^[tp]_/.test(k))) selectKey(k, {quiet:true});
  changed(); drawNow(); buildPanel(); syncTop();
}
function undo() {
  if (!E || !E.undo.length) { toast('되돌릴 것이 없어요'); return; }
  E.redo.push(JSON.stringify(E.cfg));
  restore(E.undo.pop());
}
function redo() {
  if (!E || !E.redo || !E.redo.length) { toast('다시 할 것이 없어요'); return; }
  E.undo.push(JSON.stringify(E.cfg));
  restore(E.redo.pop());
}
// op(fn) — snapshot for undo, then run a studio.js op or a local edit.
function op(fn) { return (...a) => { if (!E) return; hist(); return fn(...a); }; }
function changed() {
  if (!E) return;
  let fresh = false;
  for (const id of S.overlayIds(E.cfg)) if (!E.hold.has(id)) { E.hold.add(id); fresh = true; }
  clearTimeout(saveT);
  if (fresh) storeDraft();               // a new frame picture is recorded at once, so studio.js's clean-up keeps it
  else saveT = setTimeout(storeDraft, 350);
  syncTop();
  layersSoon();
}

/* ---------------- sessions ---------------- */
function storeDraft() {
  clearTimeout(saveT);
  if (!E) return;
  try { localStorage.setItem(DRAFT_KEY, JSON.stringify({id:E.id, name:E.name, cfg:E.cfg, baseSig:E.baseSig, baseName:E.baseName, baseOv:E.baseOv, hold:[...E.hold], at:Date.now()})); } catch (e) {}
}
function readDraft() {
  try {
    const d = JSON.parse(localStorage.getItem(DRAFT_KEY) || 'null');
    if (!d || typeof d !== 'object' || !d.cfg) return null;
    const cfg = S.sanitizeCfg(d.cfg);
    if (!cfg) return null;
    cfg.layout = LAYS.some(x => x[0] === d.cfg.layout) ? d.cfg.layout : cfg.layout;
    return {id:typeof d.id === 'string' ? d.id : null, name:String(d.name || '').slice(0, 30), cfg, baseSig:String(d.baseSig || ''), baseName:String(d.baseName || ''),
      baseOv:Array.isArray(d.baseOv) ? d.baseOv.filter(x => typeof x === 'string') : [], hold:Array.isArray(d.hold) ? d.hold.filter(x => typeof x === 'string') : []};
  } catch (e) { return null; }
}
function dropDraftRecord() { try { localStorage.removeItem(DRAFT_KEY); } catch (e) {} }
function startSession(o) {
  const cfg = o.cfg;
  E = {id:o.id || null, name:o.name || '', cfg, baseSig:o.baseSig != null ? o.baseSig : S.sig(cfg), baseName:o.baseName != null ? o.baseName : (o.name || ''),
    baseOv:o.baseOv || S.overlayIds(cfg), hold:new Set([...(o.hold || []), ...S.overlayIds(cfg)]), undo:[], redo:[], histAt:0, sel:null, zoom:1,
    group:prefs.group && GROUPS.some(g => g[0] === prefs.group) ? prefs.group : 'theme', sub:{text:'main', sticker:'top'}, photos:'sample', fresh:!o.id};
  if (!LAYS.some(x => x[0] === E.cfg.layout)) E.cfg.layout = liveLayout();
  storeDraft();
}
function blankCfg(ed) {
  ed = edOk(ed);
  const base = MC.cfgFromPreset(MC.ED[ed].first, ed);   // ed: the 일반 start frame (기본 · 아이보리) has no edition of its own
  return S.sanitizeCfg({...base, bg:'studio', bgFx:{mode:'solid', c1:'#f7f1e6', c2:'#e8d9c4', angle:180, size:28}, top:[], corner:'none', bottom:'none',
    border:'white', borderColor:'#ffffff', titleText:'', message:'', dateOn:false, brandOn:false, titleColor:'#3b2a1a', textColor:'#5a4a3a', edition:ed});
}
// kind: 'blank' | 'new' (the current shooting theme) | 'preset' (preset id: a theme as a template)
function newFrame(kind, presetId) {
  const live = MC.state.cfg, ed = edOk((E && E.cfg && E.cfg.edition) || MC.state.edition || live.edition);
  let cfg;
  if (kind === 'blank') cfg = blankCfg(ed);
  else if (kind === 'preset' && (MC.PRESETS || []).some(p => p.id === presetId)) cfg = S.sanitizeCfg({...MC.cfgFromPreset(presetId), preset:presetId});
  else { const c = clone(live); if (c.bg === 'image') c.bg = 'custom'; cfg = S.sanitizeCfg(c); }
  if (!cfg) cfg = blankCfg(ed);
  cfg.layout = liveLayout();
  const n = S.count() + 1;
  startSession({id:null, name:'', cfg, baseSig:'', baseName:''});
  const P = kind === 'preset' ? (MC.PRESETS || []).find(p => p.id === presetId) : null;
  E.defName = (kind === 'blank' ? '새 프레임 ' : ((P && P.name) || String(cfg.titleText || '').trim().slice(0, 20) || '새 프레임') + ' ') + n;
  E.defName = E.defName.trim();
  mode = 'edit'; render();
}
function editFrame(id) {
  const fr = S.getFrame(id);
  if (!fr) { toast('프레임을 찾을 수 없어요'); return false; }
  const cfg = clone(fr.cfg);
  cfg.layout = gridLay || liveLayout();
  startSession({id:fr.id, name:fr.name, cfg});
  mode = 'edit'; render();
  return true;
}
function isDirty() {
  if (!E) return false;
  if (!E.id) return true;   // a new frame isn't saved yet
  return S.sig(E.cfg) !== E.baseSig || E.name.trim() !== E.baseName.trim();
}
// ids this session added and the result no longer needs (the studio keeps any id a stored frame or cfg still names)
function endSession(keepIds) {
  if (!E) return;
  const keep = new Set([...(keepIds || []), ...E.baseOv]);
  const gone = [...E.hold].filter(id => !keep.has(id));
  E = null;
  dropDraftRecord();
  if (gone.length) S.dropImages(gone);
}
function resolvedName() { return (E.name.trim() || E.defName || '내 프레임').slice(0, 30); }
// js/billing.js: a new frame uses one purchased frame (editing a saved one is free). Without billing: always free.
const frameBill = () => (MC.billing && MC.billing.frames) || null;
function frameFree() { const f = frameBill(); if (!f || typeof f.left !== 'function') return true; try { return f.left() > 0; } catch (e) { return true; } }
async function frameGate() { const f = frameBill(); if (!f || typeof f.need !== 'function') return true; try { return !!(await f.need()); } catch (e) { return false; } }
function frameClaim(id) { const f = frameBill(); if (f && typeof f.claim === 'function') { try { f.claim(id); } catch (e) {} } }
function frameHint() {
  const f = frameBill();
  if (!f || typeof f.left !== 'function') return '';
  const left = f.left();
  if (left === Infinity) return '';
  return left > 0 ? `저장할 수 있는 새 프레임 ${left}개` : `${f.note()}`;
}
async function save(asNew) {
  if (!E) return false;
  const creating = !(E.id && !asNew && S.getFrame(E.id));
  if (creating && !frameFree()) {
    if (!(await frameGate())) { toast('프레임을 구매하면 저장할 수 있어요. 만든 내용은 그대로 있어요.'); return false; }
    if (!E) return false;
  }
  const cfg = S.sanitizeCfg(clone(E.cfg));
  if (!cfg) { toast('저장하지 못했어요'); return false; }
  cfg.layout = E.cfg.layout;
  let name = resolvedName();
  if (asNew && E.id && name === E.baseName.trim()) name = (name.slice(0, 26) + ' 사본').trim();
  let fr = null, applied = '';
  if (E.id && !asNew) {
    const old = S.getFrame(E.id);
    if (!old) { asNew = true; }
    else {
      const inUse = S.sig(old.cfg) === S.sig(MC.state.cfg);
      fr = S.updateFrame(E.id, {cfg, name});
      if (!fr) return false;
      if (inUse) {
        if (fr.cfg.edition === MC.state.edition) { await S.applyFrame(fr, {quiet:true}); applied = ' · 다음 촬영에 바로 쓰여요'; }
        else applied = ' · 에디션이 바뀌어서 다음 촬영 프레임은 그대로예요';
      }
    }
  }
  if (!fr) {
    fr = {id:S.uid(), name, at:Date.now(), cfg};
    if (!S.addFrame(fr)) return false;
    frameClaim(fr.id);
  }
  const savedId = fr.id;
  endSession(S.overlayIds(cfg));
  mode = 'grid'; E = null;
  render();
  flashCard(savedId);
  toast(`"${name}" 프레임을 저장했어요${applied}`);
  return fr;
}
// Leave the editor; asks first when something isn't saved. Resolves true when it left.
async function leave() {
  if (!E) { mode = 'grid'; render(); return true; }
  if (isDirty()) {
    const a = await ask(E.id ? '바꾼 내용을 저장할까요?' : '만든 프레임을 저장할까요?', '저장하지 않으면 지금 고친 내용이 사라져요.',
      [['save', '저장', 'primary'], ['drop', '저장 안 함', 'secondary'], ['stay', '계속 고치기', 'secondary']]);
    if (a === 'save') return !!(await save(false));
    if (a !== 'drop') return false;
  }
  endSession();
  mode = 'grid'; render();
  return true;
}

/* ---------------- dialogs, menus, colour popover ---------------- */
function closeFloat() {
  if (menuEl) { const b = menuEl._btn; menuEl.remove(); menuEl = null; if (b) b.setAttribute('aria-expanded', 'false'); if (gridStale) renderGridSoon(); }
  if (popEl) { const b = popEl._btn; popEl.remove(); popEl = null; if (b) { b.setAttribute('aria-expanded', 'false'); try { b.focus(); } catch (e) {} } }
}
function ask(title, body, buttons) {
  return new Promise(res => {
    closeFloat();
    if (dlgEl) dlgEl.remove();
    const prev = document.activeElement;
    const done = v => { if (!dlgEl) return; dlgEl.remove(); dlgEl = null; try { prev && prev.focus && prev.focus(); } catch (e) {} if (gridStale) renderGridSoon(); res(v); };
    const box = h('div', {class:'ft-dlg', role:'dialog', 'aria-modal':'true', 'aria-labelledby':'ftDlgT'},
      h('h3', {id:'ftDlgT', text:title}), body ? h('p', {text:body}) : null,
      h('div', {class:'ft-dlgbtns'}, buttons.map(([v, t, cls]) => h('button', {type:'button', class:cls || 'secondary', 'data-v':v, text:t, onclick:() => done(v)}))));
    dlgEl = h('div', {class:'ft-scrim', onclick:e => { if (e.target === dlgEl) done(null); }}, box);
    dlgEl.addEventListener('keydown', e => {
      if (e.key === 'Escape') { e.preventDefault(); done(null); }
      if (e.key === 'Tab') {   // keep focus inside
        const f = [...box.querySelectorAll('button,input')];
        if (!f.length) return;
        const i = f.indexOf(document.activeElement);
        if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); }
      }
    });
    document.body.appendChild(dlgEl);
    dlgEl._done = done;
    const first = box.querySelector('input') || box.querySelector('button');
    try { first && first.focus(); } catch (e) {}
  });
}
function askText(title, value, label, max) {
  return new Promise(res => {
    const inp = h('input', {type:'text', class:'ft-dlgin', maxlength:String(max || 30), value:value || '', 'aria-label':label || title, autocomplete:'off', spellcheck:'false'});
    let typed = value || '';
    inp.addEventListener('input', () => { typed = inp.value; });
    inp.addEventListener('keydown', e => { if (e.key === 'Enter') { e.preventDefault(); typed = inp.value; dlgEl && dlgEl._done && dlgEl._done('ok'); } });
    ask(title, '', [['ok', '확인', 'primary'], ['no', '취소', 'secondary']]).then(v => res(v === 'ok' ? typed : null));
    const p = dlgEl && dlgEl.querySelector('.ft-dlg');
    if (p) { p.insertBefore(inp, p.querySelector('.ft-dlgbtns')); try { inp.focus(); inp.select && inp.select(); } catch (e) {} }
  });
}
function openMenu(btn, items) {
  const same = menuEl && menuEl._btn === btn;
  closeFloat();
  if (same) return;
  const m = h('div', {class:'ft-menu', role:'menu'}, items.map(([t, fn, danger]) => h('button', {type:'button', role:'menuitem', class:danger ? 'danger' : '', text:t,
    onclick:() => { closeFloat(); fn(); }})));
  m._btn = btn;
  m.addEventListener('keydown', e => {
    const b = [...m.querySelectorAll('button')], i = b.indexOf(document.activeElement);
    if (e.key === 'Escape') { e.preventDefault(); closeFloat(); try { btn.focus(); } catch (x) {} }
    else if (e.key === 'ArrowDown') { e.preventDefault(); b[(i + 1) % b.length].focus(); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); b[(i - 1 + b.length) % b.length].focus(); }
  });
  btn.setAttribute('aria-expanded', 'true');
  (btn.parentNode || root).appendChild(m);
  menuEl = m;
  const f = m.querySelector('button'); try { f && f.focus(); } catch (e) {}
}
function onDocDown(e) {
  if (menuEl && !menuEl.contains(e.target) && e.target !== menuEl._btn) closeFloat();
  if (popEl && !popEl.contains(e.target) && e.target !== popEl._btn && !(popEl._btn && popEl._btn.contains(e.target))) closeFloat();
}

/* ---------------- small controls (each keeps a sync() for in-place updates) ---------------- */
let syncers = [];
function reg(fn) { syncers.push(fn); return fn; }
function seg(label, items, get, set, cls) {
  const box = h('div', {class:'seg ft-seg' + (cls ? ' ' + cls : ''), role:'group', 'aria-label':label});
  items.forEach(([v, t]) => box.appendChild(h('button', {type:'button', 'data-v':v, text:t, onclick:() => { set(v); syncPanel(); }})));
  reg(() => { const cur = get(); for (const b of box.children) { const on = b.dataset.v === String(cur); b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); } });
  return box;
}
function slider(label, min, max, step, get, set, unit) {
  const val = h('output', {class:'ft-val'});
  const inp = h('input', {type:'range', min:String(min), max:String(max), step:String(step), 'aria-label':label});
  let started = false;
  inp.addEventListener('pointerdown', () => { started = false; });
  inp.addEventListener('input', () => { if (!started) { hist(); started = true; } set(+inp.value); val.textContent = inp.value + (unit || ''); });
  inp.addEventListener('change', () => { started = false; });
  reg(() => { const v = get(); if (document.activeElement !== inp) inp.value = String(v); val.textContent = String(Math.round(+inp.value * 100) / 100) + (unit || ''); });
  return h('label', {class:'ft-range'}, h('span', {text:label}), inp, val);
}
function colorBtn(label, get, set) {
  const sw = h('span', {class:'ft-sw'});
  const btn = h('button', {type:'button', class:'ft-color', 'aria-haspopup':'dialog', 'aria-expanded':'false', 'aria-label':label + ' 색 고르기'}, sw, h('span', {text:label}));
  btn.addEventListener('click', () => {
    const same = popEl && popEl._btn === btn;
    closeFloat();
    if (same) return;
    const pick = v => { if (!HEX.test(v)) return; hist(); set(v.toLowerCase()); sw.style.background = v; mark(); };
    const nat = h('input', {type:'color', value:get(), 'aria-label':label + ' 직접 고르기'});
    nat.addEventListener('input', () => pick(nat.value));
    const mark = () => { const cur = String(get()).toLowerCase(); for (const b of grid.children) b.setAttribute('aria-pressed', b.dataset.v === cur ? 'true' : 'false'); };
    const grid = h('div', {class:'ft-pal'}, PALETTE.map(c => h('button', {type:'button', 'data-v':c, style:`background:${c}`, 'aria-label':c, onclick:() => pick(c)})));
    const pop = h('div', {class:'ft-pop', role:'dialog', 'aria-label':label + ' 색'}, h('div', {class:'ft-popt', text:label}), grid,
      h('label', {class:'ft-native'}, nat, h('span', {text:'직접 고르기'})),
      h('button', {type:'button', class:'secondary ft-sm', text:'닫기', onclick:() => closeFloat()}));
    pop._btn = btn;
    pop.addEventListener('keydown', e => { if (e.key === 'Escape') { e.preventDefault(); closeFloat(); } });
    btn.setAttribute('aria-expanded', 'true');
    (btn.closest && btn.closest('.ft-tools') || root).appendChild(pop);
    popEl = pop;
    mark();
    const f = grid.querySelector('[aria-pressed="true"]') || grid.firstChild; try { f.focus(); } catch (e) {}
  });
  reg(() => { sw.style.background = get(); });
  return btn;
}
function check(label, get, set) {
  const inp = h('input', {type:'checkbox'});
  inp.addEventListener('change', () => { hist(); set(inp.checked); syncPanel(); });
  reg(() => { inp.checked = !!get(); });
  return h('label', {class:'check ft-check'}, inp, h('span', {text:label}));
}
function textIn(label, get, set, max, ph) {
  const inp = h('input', {type:'text', maxlength:String(max || 30), placeholder:ph || '', 'aria-label':label});
  let started = false;
  inp.addEventListener('focus', () => { started = false; });
  inp.addEventListener('input', () => { if (!started) { hist(); started = true; } set(inp.value); });
  reg(() => { if (document.activeElement !== inp) inp.value = get() || ''; });
  return inp;
}
function chips(label, items, isOn, onPick, opts) {
  opts = opts || {};
  const box = h('div', {class:'ft-chips' + (opts.cls ? ' ' + opts.cls : ''), role:'group', 'aria-label':label});
  items.forEach(it => {
    const b = h('button', {type:'button', 'data-v':it.id, text:it.name, title:it.title || null, onclick:() => { hist(); onPick(it.id); syncPanel(); }});
    if (it.font) b.style.fontFamily = it.font;
    box.appendChild(b);
  });
  reg(() => { for (const b of box.children) { const on = !!isOn(b.dataset.v); b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); } });
  return box;
}
function fileBtn(label, accept, onFile, cls) {
  const inp = h('input', {type:'file', accept, 'aria-label':label});
  inp.addEventListener('change', () => { const f = inp.files && inp.files[0]; inp.value = ''; if (f) onFile(f); });
  return h('label', {class:'secondary ft-sm ft-file' + (cls ? ' ' + cls : '')}, h('span', {text:label}), inp);
}
const btn = (text, onclick, cls, attrs) => h('button', {type:'button', class:cls || 'secondary ft-sm', text, onclick, ...(attrs || {})});
const sub = t => h('div', {class:'ft-sub', text:t});
const note = (t, cls) => h('div', {class:'small ft-note' + (cls ? ' ' + cls : ''), text:t});
const row = (...k) => h('div', {class:'ft-row'}, ...k);

/* ---------------- draft edits (core fields) ---------------- */
const C = () => E.cfg;
function heldStudio(c) { const o = {}; for (const k of S.consts.STUDIO_KEYS) if (c[k] !== undefined) o[k] = c[k]; return o; }
function applyTheme(id) {
  const o = C(), keep = {layout:o.layout, titleText:o.titleText, message:o.message, dateOn:o.dateOn, dateFmt:o.dateFmt, brandOn:o.brandOn, brandText:o.brandText,
    filter:o.filter, bgColor:o.bgColor, bdayName:o.bdayName, bdayAge:o.bdayAge};
  for (const k in keep) if (keep[k] === undefined) delete keep[k];
  E.cfg = {...MC.cfgFromPreset(id), ...keep, ...heldStudio(o)};
  T.render();
}
function setEdition(ed) {
  ed = edOk(ed);
  const o = C();
  if (o.edition === ed) return;
  E.cfg = {...MC.cfgFromPreset(MC.ED[ed].first, ed), layout:o.layout, ...heldStudio(o)};
  E.sel = null;
  T.render(); buildPanel();
}
function setBg(id) {
  const c = C();
  if (id === 'studio') { S.ops.setFx({}, T); return; }
  const B = (MC.BGS || []).find(b => b.id === id);
  if (!B) return;
  c.bg = id; c.preset = '';
  if (B.title) { c.titleColor = B.title; c.textColor = B.text; }
  else { const d = lum(c.bgColor) < 0.55; c.titleColor = d ? '#ffffff' : '#b3263a'; c.textColor = d ? '#e8eefc' : '#3b4a66'; }
  T.render();
}
function setKey(k, v) { C()[k] = v; C().preset = ''; T.soon(); }
function toggleTop(id) { const t = Array.isArray(C().top) ? C().top : (C().top = []); const i = t.indexOf(id); if (i >= 0) t.splice(i, 1); else t.push(id); C().preset = ''; T.render(); }

/* ---------------- pinned stickers on the draft ---------------- */
function pins() { return Array.isArray(C().frameStickers) ? C().frameStickers : []; }
function selPin() { return E && E.sel && E.sel.kind === 'pin' ? pins()[E.sel.i] || null : null; }
function addPin(p) {
  const arr = Array.isArray(C().frameStickers) ? C().frameStickers : (C().frameStickers = []);
  if (arr.length >= S.consts.MAX_PINS) { toast(`프레임 스티커는 ${S.consts.MAX_PINS}개까지 붙일 수 있어요`); return null; }
  const L = layoutOf(C()), k = clamp(L.k, 0.5, 3), R = Math.random;
  p = {...p}; delete p.id;   // a copy gets its own id
  const pin = p.s ? S.sanitizePin({...p, x:clamp((+p.x || 0.5) + 0.04, 0, 1), y:clamp((+p.y || 0.5) + 0.03, 0, 1)})
    : S.sanitizePin({...p, x:0.35 + R() * 0.3, y:0.3 + R() * 0.4, s:(p.a ? 110 : 70) * k, r:0, k});
  if (!pin) return null;
  arr.push(pin);
  E.sel = {kind:'pin', i:arr.length - 1};
  T.render(); buildPanel();
  return pin;
}
function delPin() {
  if (!selPin()) return;
  const arr = pins(); arr.splice(E.sel.i, 1);
  if (!arr.length) delete C().frameStickers;
  E.sel = null; T.render(); buildPanel();
}
function pinSize(p) { const L = layoutOf(C()); return clamp(+p.s, 8, 400) * L.k / clamp(+p.k || 1, 0.5, 3); }
function hitPin(pt) {
  const L = layoutOf(C()), arr = pins();
  for (let i = arr.length - 1; i >= 0; i--) {
    const p = arr[i], s = pinSize(p), a = -(+p.r || 0);
    if (S.layers.hidden(C(), 'p_' + p.id) || S.layers.locked(C(), 'p_' + p.id)) continue;
    const dx = (pt.x - p.x) * L.W, dy = (pt.y - p.y) * L.H, lx = dx * Math.cos(a) - dy * Math.sin(a), ly = dx * Math.sin(a) + dy * Math.cos(a);
    if (Math.abs(lx) < s * 0.62 && Math.abs(ly) < s * 0.62) return i;
  }
  return -1;
}

/* ---------------- selection ↔ layers ---------------- */
// The selected layer's key: t_<id> / p_<id> for texts and stickers, or a whole part (logo, overlay, deco, title…)
function selKey() {
  if (!E || !E.sel) return '';
  if (E.sel.kind === 'text') return 't_' + E.sel.id;
  if (E.sel.kind === 'pin') { const p = pins()[E.sel.i]; return p && p.id ? 'p_' + p.id : ''; }
  return E.sel.kind === 'layer' ? E.sel.key : '';
}
// which tool group shows a layer's properties
const GROUP_OF = {logo:['logo'], overlay:['art'], deco:['sticker', 'top'], title:['text', 'main'], msg:['text', 'main'], date:['text', 'main'], brand:['text', 'main'], photos:['slot'], bg:['bg']};
function selectKey(key, opts) {
  opts = opts || {};
  if (!E) return;
  if (!key) { E.sel = null; }
  else if (key.startsWith('t_')) { E.sel = {kind:'text', id:key.slice(2)}; if (!opts.quiet) { E.group = 'text'; E.sub.text = 'more'; } }
  else if (key.startsWith('p_')) {
    const i = pins().findIndex(p => 'p_' + p.id === key);
    E.sel = i >= 0 ? {kind:'pin', i} : null;
    if (!opts.quiet) { E.group = 'sticker'; E.sub.sticker = 'pins'; }
  } else {
    E.sel = {kind:'layer', key};
    const g = GROUP_OF[key];
    if (g && !opts.quiet) { E.group = g[0]; if (g[1]) E.sub[g[0]] = g[1]; }
  }
  if (opts.quiet) return;
  buildPanel(); drawNow();
}

/* ---------------- tool panels ---------------- */
let panelEl = null;
function syncPanel() { for (const f of syncers) { try { f(); } catch (e) { console.warn(e); } } }
function buildPanel() {
  if (!panelEl || !E) return;
  closeFloat();
  syncers = [];
  panelEl.innerHTML = '';
  const g = E.group;
  panelEl.setAttribute('aria-labelledby', 'ftG-' + g);
  const fn = {theme:pTheme, bg:pBg, slot:pSlot, text:pText, sticker:pSticker, logo:pLogo, art:pArt}[g] || pTheme;
  panelEl.appendChild(fn());
  for (const b of (root.querySelectorAll('.ft-groups button') || [])) {
    const on = b.dataset.g === g;
    b.setAttribute('aria-selected', on ? 'true' : 'false'); b.tabIndex = on ? 0 : -1; b.classList.toggle('on', on);
  }
  syncPanel();
  buildLayers();
}
function setGroup(g) { if (!E || !GROUPS.some(x => x[0] === g)) return; E.group = g; prefs.group = g; savePrefs(); buildPanel(); drawSoon(); }
const tileCache = new Map();
function presetTile(P) {
  const key = P.id;
  let src = tileCache.get(key);
  if (!src) {
    src = document.createElement('canvas');
    try { MC.compose(src, {...MC.cfgFromPreset(P.id), layout:'square', message:'', dateOn:false, brandOn:false}, sampleImages(), {scale:0.06}); } catch (e) {}
    tileCache.set(key, src);
  }
  const c = document.createElement('canvas'); c.width = src.width || 72; c.height = src.height || 72;
  try { const x = c.getContext('2d'); x && src.width && x.drawImage(src, 0, 0); } catch (e) {}
  return c;
}
function pTheme() {
  const c = C(), ed = edOk(c.edition);
  const eds = EDS().map(e => [e, (edInfo(e).emoji ? edInfo(e).emoji + ' ' : '') + (edInfo(e).name || e)]);
  const tiles = h('div', {class:'ft-tiles', role:'group', 'aria-label':'테마'});
  forEd(MC.PRESETS, ed).forEach(P => {
    const b = h('button', {type:'button', 'data-v':P.id, 'aria-label':'테마 ' + P.name, title:P.name, onclick:() => { hist(); applyTheme(P.id); syncPanel(); }},
      presetTile(P), h('span', {text:P.name}));
    tiles.appendChild(b);
  });
  reg(() => { for (const b of tiles.children) { const on = b.dataset.v === C().preset; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); } });
  return h('div', {class:'ft-pg'},
    sub('에디션'), seg('에디션', eds, () => C().edition, v => { hist(); setEdition(v); }, 'ft-eds'),
    sub('테마'), tiles,
    row(btn('기본 장식·글자 끄기', op(() => S.ops.plainFrame(T)))),
    note('글자·로고·그림·스티커는 테마를 바꿔도 그대로예요.'));
}
function bgTile(B) {
  const c = document.createElement('canvas'); c.width = 64; c.height = 64;
  try { const x = c.getContext('2d'); if (x) { x.save(); x.scale(0.32, 0.32); B.draw(x, {W:200, H:200, k:1}, rng(3), C(), null); x.restore(); } } catch (e) {}
  return c;
}
function pBg() {
  const c = C(), ed = edOk(c.edition);
  const list = forEd(MC.BGS, ed).filter(B => !B.hidden && B.listed !== false);
  const tiles = h('div', {class:'ft-bgs', role:'group', 'aria-label':'배경'});
  list.forEach(B => tiles.appendChild(h('button', {type:'button', 'data-v':B.id, title:B.name, 'aria-label':'배경 ' + B.name, onclick:() => { hist(); setBg(B.id); buildPanel(); }}, bgTile(B))));
  reg(() => { for (const b of tiles.children) { const on = b.dataset.v === C().bg; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); } });
  const fx = () => S.fxOf(C());
  const fxBox = h('div', {class:'ft-fx'});
  const studioOn = c.bg === 'studio';
  fxBox.appendChild(seg('직접 만든 배경 무늬', S.consts.FX_MODES.map(m => [m.id, m.name]), () => (C().bg === 'studio' ? fx().mode : ''), v => { hist(); S.ops.setFx({mode:v}, T); buildPanel(); }));
  const fxRow = row(colorBtn('색 1', () => fx().c1, v => S.ops.setFx({c1:v}, T)), colorBtn('색 2', () => fx().c2, v => S.ops.setFx({c2:v}, T)));
  fxBox.appendChild(fxRow);
  const m = fx().mode;
  if (studioOn && (m === 'grad' || m === 'stripes')) fxBox.appendChild(slider('방향', 0, 360, 5, () => fx().angle, v => S.ops.setFx({angle:v}, T), '°'));
  if (studioOn && ['dots', 'stripes', 'check'].includes(m)) fxBox.appendChild(slider('무늬 크기', 8, 80, 1, () => fx().size, v => S.ops.setFx({size:v}, T)));
  const out = h('div', {class:'ft-pg'}, sub('배경'), tiles, sub('직접 만들기'), fxBox);
  out.appendChild(sub(c.bg === 'custom' ? '단색 배경과 글자 색' : '글자와 사진 테두리 색'));
  out.appendChild(row(c.bg === 'custom' ? colorBtn('배경', () => C().bgColor, v => { C().bgColor = v; setBg('custom'); }) : null,
    colorBtn('제목', () => C().titleColor, v => S.ops.setCore('titleColor', v, T)), colorBtn('문구', () => C().textColor, v => S.ops.setCore('textColor', v, T)),
    colorBtn('테두리', () => C().borderColor, v => S.ops.setCore('borderColor', v, T))));
  return out;
}
function pSlot() {
  const caps = S.caps(), out = h('div', {class:'ft-pg'});
  out.appendChild(h('div', {class:'ft-subrow'}, sub('사진 테두리'), colorBtn('테두리 색', () => C().borderColor, v => S.ops.setCore('borderColor', v, T))));
  out.appendChild(chips('사진 테두리', X().BORDERS || [], v => C().border === v, v => setKey('border', v)));
  if (caps.slots) {
    const c = () => C();
    out.appendChild(h('div', {class:'ft-subrow'}, sub('사진 칸 다듬기'), btn('처음대로', op(() => S.ops.resetSlots(T)), 'secondary ft-sm ft-mini')));
    out.appendChild(slider('모서리', 0, 60, 1, () => (Number.isFinite(c().slotRadius) ? c().slotRadius : (c().border === 'round' ? 11 : 0)), v => S.ops.setSlot('slotRadius', v, T)));
    out.appendChild(slider('사진 간격', 0, 60, 1, () => (Number.isFinite(c().slotGap) ? c().slotGap : S.baseGap(c().layout)), v => S.ops.setSlot('slotGap', v, T)));
    out.appendChild(slider('바깥 여백', -50, 60, 1, () => (Number.isFinite(c().slotMargin) ? c().slotMargin : 0), v => S.ops.setSlot('slotMargin', v, T)));
    out.appendChild(slider('그림자', 0, 100, 5, () => Math.round((Number.isFinite(c().slotShadow) ? c().slotShadow : 0) * 100), v => S.ops.setSlot('slotShadow', v / 100, T), '%'));
    out.appendChild(h('div', {class:'ft-row'}, h('div', {class:'ft-grow'}, slider('사진 선', 0, 12, 1, () => (c().slotBorder ? c().slotBorder.w : 0), v => S.ops.setSlotBorder({w:v}, T))),
      colorBtn('선 색', () => (c().slotBorder ? c().slotBorder.c : '#ffffff'), v => S.ops.setSlotBorder({c:v}, T))));
  }
  return out;
}
function pText() {
  const out = h('div', {class:'ft-pg'});
  out.appendChild(seg('글자 종류', [['main', '제목·문구'], ['more', '글자 더 넣기']], () => E.sub.text, v => { E.sub.text = v; buildPanel(); }, 'ft-subseg'));
  const F = MC.TITLE_FONTS || [];
  if (E.sub.text === 'main') {
    out.appendChild(h('div', {class:'ft-row'}, h('div', {class:'ft-grow'}, textIn('제목', () => C().titleText, v => setKey('titleText', v), 22, '제목 (비우면 없어요)')),
      colorBtn('색', () => C().titleColor, v => S.ops.setCore('titleColor', v, T))));
    out.appendChild(chips('제목 글꼴', F.map(f => ({id:f.id, name:f.name, font:fontFamily(f.f)})), v => C().titleFont === v, v => setKey('titleFont', v), {cls:'ft-fonts'}));
    out.appendChild(h('div', {class:'ft-row'}, h('div', {class:'ft-grow'}, textIn('문구', () => C().message, v => setKey('message', v), 28, '문구 (비우면 없어요)')),
      colorBtn('색', () => C().textColor, v => S.ops.setCore('textColor', v, T))));
    const dates = forEd(X().DATE_FMTS || [], edOk(C().edition));
    const dsel = h('select', {'aria-label':'날짜 모양'}, dates.map(d => h('option', {value:d.id, text:d.name})));
    dsel.addEventListener('change', () => { hist(); C().dateFmt = dsel.value; C().dateOn = true; T.soon(); syncPanel(); });
    reg(() => { dsel.value = C().dateFmt; dsel.disabled = !C().dateOn; });
    out.appendChild(h('div', {class:'ft-row'}, check('날짜', () => C().dateOn, v => setKey('dateOn', v)), h('div', {class:'ft-grow'}, dsel)));
    out.appendChild(h('div', {class:'ft-row'}, check('작은 글씨', () => C().brandOn, v => setKey('brandOn', v)),
      h('div', {class:'ft-grow'}, textIn('작은 글씨', () => C().brandText, v => setKey('brandText', v), 30, 'MOMENT CUT'))));
    return out;
  }
  // extra texts (studio.js texts)
  const arr = Array.isArray(C().texts) ? C().texts : [];
  const list = h('div', {class:'ft-chips ft-txlist', role:'group', 'aria-label':'넣은 글자'});
  arr.forEach((t, i) => list.appendChild(h('button', {type:'button', 'data-v':t.id, text:(t.t.trim() || `글자 ${i + 1}`), onclick:() => { E.sel = {kind:'text', id:t.id}; buildPanel(); drawSoon(); }})));
  const add = btn('+ 글자 추가', op(() => { S.ops.addText(T); buildPanel(); focusIn('.ft-txin'); }), 'secondary ft-sm');
  add.disabled = arr.length >= S.consts.MAX_TEXTS;
  list.appendChild(add);
  reg(() => { for (const b of list.querySelectorAll('[data-v]')) { const on = E.sel && E.sel.kind === 'text' && E.sel.id === b.dataset.v; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); } });
  out.appendChild(list);
  const id = T.sel, t = arr.find(x => x.id === id);
  if (!t) { out.appendChild(note(arr.length ? '고칠 글자를 고르거나 미리보기에서 글자를 눌러요.' : `원하는 곳에 글자를 넣어요. 최대 ${S.consts.MAX_TEXTS}개까지예요.`)); return out; }
  const cur = () => (Array.isArray(C().texts) ? C().texts.find(x => x.id === id) : null) || {};
  const set = p => S.ops.setTxt(p, true, T, id);
  const inp = textIn('넣을 글자', () => cur().t, v => { set({t:v}); const b = list.querySelector(`[data-v="${id}"]`); if (b) b.textContent = v.trim() || '글자'; }, 40, '넣을 글자');
  inp.classList.add('ft-txin');
  out.appendChild(inp);
  const fsel = h('select', {'aria-label':'글꼴'}, F.map(f => h('option', {value:f.id, text:f.name})));
  fsel.addEventListener('change', () => { hist(); set({font:fsel.value}); });
  reg(() => { fsel.value = cur().font; });
  out.appendChild(h('div', {class:'ft-row'}, h('div', {class:'ft-grow'}, fsel), colorBtn('글자', () => cur().c || '#ffffff', v => set({c:v})),
    colorBtn('외곽선', () => cur().o || '#000000', v => set({o:v, ow:cur().ow ? undefined : 2}))));
  out.appendChild(slider('크기', 8, 120, 1, () => Math.round(cur().size || 24), v => set({size:v})));
  out.appendChild(slider('외곽선', 0, 12, 1, () => cur().ow || 0, v => set({ow:v})));
  out.appendChild(slider('기울기', -90, 90, 1, () => Math.round(cur().r || 0), v => set({r:v}), '°'));
  out.appendChild(row(btn('복제', op(() => { S.ops.dupText(T, id); buildPanel(); })), btn('지우기', op(() => { S.ops.delText(T, id); buildPanel(); }), 'secondary ft-sm ft-danger'),
    btn('다 했어요', () => { E.sel = null; buildPanel(); drawNow(); }, 'primary ft-sm')));
  return out;
}
function focusIn(sel) { const e = root && root.querySelector(sel); if (e) { try { e.focus(); e.select && e.select(); } catch (x) {} } }
function artBtn(a) {
  const c = document.createElement('canvas'); c.width = 64; c.height = 64;
  try { const x = c.getContext('2d'); if (x && MC.ART && MC.ART[a]) { x.translate(32, 34); MC.ART[a](x, 52); } } catch (e) {}
  const nm = (MC.ART_NAMES && MC.ART_NAMES[a]) || a;
  return h('button', {type:'button', class:'ft-stk art', 'aria-label':'스티커 ' + nm, title:nm, onclick:op(() => addPin({a}))}, c);
}
function pSticker() {
  const c = C(), ed = edOk(c.edition), out = h('div', {class:'ft-pg'});
  out.appendChild(seg('장식 종류', [['top', '위 장식'], ['corner', '모서리'], ['bottom', '아래 장식'], ['pins', '스티커']], () => E.sub.sticker, v => { E.sub.sticker = v; buildPanel(); }, 'ft-subseg'));
  const part = E.sub.sticker;
  if (part === 'top') {
    out.appendChild(chips('위 장식 (여러 개)', forEd(X().TOPS, ed), v => (C().top || []).includes(v), v => toggleTop(v)));
    out.appendChild(note('여러 개를 함께 켤 수 있어요.'));
  } else if (part === 'corner') {
    out.appendChild(chips('모서리 장식', forEd(X().CORNERS, ed), v => C().corner === v, v => setKey('corner', v)));
  } else if (part === 'bottom') {
    out.appendChild(chips('아래 장식', forEd(X().BOTTOMS, ed), v => C().bottom === v, v => setKey('bottom', v)));
  } else if (selPin()) {
    // a selected sticker: its controls take the palette's place, so the panel stays short
    const cur = () => selPin() || {};
    out.appendChild(h('div', {class:'ft-selbox'},
      h('div', {class:'ft-sub', text:'고른 스티커'}),
      slider('크기', 20, 320, 2, () => Math.round(cur().s || 70), v => { const q = selPin(); if (q) { q.s = v; T.soon(); } }),
      slider('기울기', -45, 45, 1, () => Math.round((cur().r || 0) * 180 / Math.PI), v => { const q = selPin(); if (q) { q.r = v * Math.PI / 180; T.soon(); } }, '°'),
      row(btn('복제', op(() => { const q = selPin(); if (q) addPin({...q}); })),
        btn('지우기', op(delPin), 'secondary ft-sm ft-danger'),
        btn('다 했어요', () => { E.sel = null; buildPanel(); drawNow(); }, 'primary ft-sm'))));
    out.appendChild(note('미리보기에서 끌어 옮기고, 방향키로 조금씩 움직여요.'));
  } else {
    const arts = Object.keys(MC.ART || {}).filter(a => (MC.ART_ED || {})[a] === ed);
    if (!arts.length) E.sub.pal = 'emoji';
    if (arts.length) out.appendChild(seg('스티커 종류', [['art', '그림 스티커'], ['emoji', '이모지']], () => E.sub.pal || 'art', v => { E.sub.pal = v; buildPanel(); }, 'ft-subseg'));
    const pal = h('div', {class:'ft-stks', role:'group', 'aria-label':'붙일 스티커'});
    if ((E.sub.pal || 'art') === 'art' && arts.length) arts.forEach(a => pal.appendChild(artBtn(a)));
    else (edInfo(ed).stickers || []).forEach(e => pal.appendChild(h('button', {type:'button', class:'ft-stk', 'aria-label':'스티커 ' + e, text:e, onclick:op(() => addPin({e}))})));
    out.appendChild(pal);
    const info = h('div', {class:'small ft-note'});
    reg(() => { info.textContent = `프레임 스티커 ${pins().length}/${S.consts.MAX_PINS} · 누르면 붙고, 미리보기에서 눌러 고쳐요.`; });
    out.appendChild(info);
    if (pins().length) out.appendChild(row(btn('스티커 모두 지우기', async () => {
      if (await ask('프레임 스티커를 모두 지울까요?', '', [['yes', '모두 지우기', 'primary'], ['no', '취소', 'secondary']]) !== 'yes') return;
      hist(); delete C().frameStickers; E.sel = null; T.render(); buildPanel();
    }, 'secondary ft-sm ft-danger')));
  }
  return out;
}
function pLogo() {
  const out = h('div', {class:'ft-pg'}), lg = C().logo;
  out.appendChild(row(fileBtn(lg ? '로고 바꾸기' : '로고 파일 고르기', 'image/png,image/jpeg', f => { hist(); S.ops.logoFromFile(f, T).then(() => buildPanel()); }),
    lg ? btn('로고 빼기', op(() => { S.ops.removeLogo(T); buildPanel(); }), 'secondary ft-sm ft-danger') : null));
  out.appendChild(note('PNG나 JPG를 올려 주세요. 배경이 투명한 PNG가 가장 깔끔해요.'));
  if (!lg) return out;
  out.appendChild(sub('위치'));
  out.appendChild(seg('로고 위치', S.consts.POS.map(p => [p.id, p.name]), () => (C().logo || {}).pos, v => { hist(); S.ops.setPos(v, T); }));
  out.appendChild(slider('크기', 30, 100, 5, () => Math.round(((C().logo || {}).size || 0.7) * 100), v => S.ops.setLogo({size:v / 100}, T), '%'));
  out.appendChild(slider('투명도', 20, 100, 5, () => Math.round(((C().logo || {}).opacity || 1) * 100), v => S.ops.setLogo({opacity:v / 100}, T), '%'));
  const pn = h('div', {class:'small ft-note'});
  reg(() => { const p = (C().logo || {}).pos; pn.textContent = p === 'bc' ? '제목과 문구 아래, 맨 아래 작은 글씨 자리에 들어가요.' : p === 'tc' ? '맨 위 여백에 들어가요. 크게 하면 첫 사진에 살짝 겹쳐요.' : '제목 옆 빈 자리에 들어가서 글자를 가리지 않아요.'; });
  out.appendChild(pn);
  return out;
}
function pArt() {
  const caps = S.caps(), c = C(), ov = c.overlay || {}, lay = c.layout, LN = S.consts.LAY_NAME;
  const out = h('div', {class:'ft-pg'});
  out.appendChild(note(`${LN[lay]} 모양에 쓸 프레임 그림이에요. 미리보기 모양을 바꾸면 모양마다 따로 넣을 수 있어요.`));
  out.appendChild(row(btn(`템플릿 받기 (${LN[lay]})`, () => S.ops.downloadTemplate(T)),
    fileBtn(ov[lay] ? '그림 바꾸기' : '그림 고르기', 'image/png,image/webp,image/jpeg', f => { hist(); S.ops.overlayFromFile(f, T).then(() => buildPanel()); }),
    ov[lay] ? btn('그림 빼기', op(() => { S.ops.removeOverlay(T); buildPanel(); }), 'secondary ft-sm ft-danger') : null));
  out.appendChild(h('div', {class:'ft-have'}, S.consts.LAYOUTS.map(l => h('span', {class:ov[l] ? 'on' : '', text:`${LN[l]} ${ov[l] ? '있음' : '없음'}`}))));
  if (caps.layer) {
    out.appendChild(sub('그림 위치'));
    out.appendChild(seg('그림 위치', [['over', '사진 위에'], ['under', '사진 아래에']], () => (C().overlay && C().overlay.pos === 'under' ? 'under' : 'over'), v => { hist(); S.ops.setOverlayPos(v, T); }));
  }
  out.appendChild(row(btn('기본 장식·글자 끄기', op(() => S.ops.plainFrame(T)))));
  out.appendChild(note('템플릿을 받아 사진 칸을 투명하게 비운 PNG를 만들어 올려 주세요.'));
  return out;
}

/* ---------------- preview ---------------- */
let cv = null, wrapEl = null, drag = null, pan = null, pinch = null;
function drawSoon() { if (drawT) return; drawT = setTimeout(() => { drawT = 0; drawNow(); }, 16); }
function drawNow() {
  clearTimeout(drawT); drawT = 0;
  if (!E || !cv || mode !== 'edit') return;
  const cfg = E.cfg, L = layoutOf(cfg);
  const pad = 8, bw = Math.max(0, ((wrapEl && wrapEl.clientWidth) || 0) - pad), bh = Math.max(0, ((wrapEl && wrapEl.clientHeight) || 0) - pad);
  let fit = bw && bh ? Math.min(bw / L.W, bh / L.H) : 0.4;
  if (!isFinite(fit) || fit <= 0) fit = 0.4;
  E.fit = fit;
  const z = clamp(+E.zoom || 1, ZMIN, ZMAX), css = fit * z;
  const dpr = clamp(window.devicePixelRatio || 1, 1, 2.5);
  const scale = clamp(css * dpr, 0.15, 3);
  S.renderPreview(cv, cfg, {scale, images:previewImages()});
  cv.style.width = Math.round(L.W * css) + 'px'; cv.style.height = Math.round(L.H * css) + 'px';
  if (wrapEl) wrapEl.classList.toggle('ft-zoomed', z > 1.01);
  drawSel(L, scale);
  syncZoom();
  cv.setAttribute('aria-label', `프레임 미리보기 (${S.consts.LAY_NAME[cfg.layout]}). 글자 ${(cfg.texts || []).length}개, 스티커 ${pins().length}개`);
}
function drawSel(L, scale) {
  if (!E.sel) return;
  const x = cv.getContext && cv.getContext('2d');
  if (!x) return;
  let cx, cy, w, hh, r;
  if (E.sel.kind === 'text') {
    const t = (C().texts || []).find(q => q.id === E.sel.id);
    if (!t) return;
    const m = S.textMetrics(t, L, x);
    cx = t.x * L.W; cy = t.y * L.H; w = m.w + 12 * L.k; hh = m.px * 1.24; r = (t.r || 0) * Math.PI / 180;
  } else {
    const p = selPin();
    if (!p) return;
    const s = pinSize(p);
    cx = p.x * L.W; cy = p.y * L.H; w = s * 1.24; hh = s * 1.24; r = +p.r || 0;
  }
  x.save(); x.setTransform(scale, 0, 0, scale, 0, 0); x.translate(cx, cy); x.rotate(r);
  x.setLineDash([6 / scale * 1.5, 4 / scale * 1.5]); x.lineWidth = 2 / scale * 1.2; x.strokeStyle = '#f2c14e';
  x.strokeRect(-w / 2, -hh / 2, w, hh);
  x.restore();
}
function ptOf(e) { const r = cv.getBoundingClientRect(); return {x:clamp((e.clientX - r.left) / (r.width || 1), 0, 1), y:clamp((e.clientY - r.top) / (r.height || 1), 0, 1)}; }
function onDown(e) {
  if (!E || pinch) return;
  if (e.isPrimary === false) return;
  const p = ptOf(e), key = S.layers.hit(p, C());
  let target = null;
  if (key && key[0] === 't') { const t = S.layers.find(C(), key); if (t) target = {kind:'text', id:t.id, obj:t}; }
  else if (key) { const i = pins().findIndex(q => 'p_' + q.id === key); if (i >= 0) target = {kind:'pin', i, obj:pins()[i]}; }
  if (!target) {
    if (E.zoom > 1.01 && wrapEl) { pan = {x:e.clientX, y:e.clientY, sl:wrapEl.scrollLeft, st:wrapEl.scrollTop}; try { cv.setPointerCapture(e.pointerId); } catch (x) {} }
    if (E.sel) { E.sel = null; drawNow(); if (E.group === 'text' || E.group === 'sticker') buildPanel(); else buildLayers(); }
    return;
  }
  e.preventDefault();
  E.sel = target.kind === 'text' ? {kind:'text', id:target.id} : {kind:'pin', i:target.i};
  drag = {dx:p.x - target.obj.x, dy:p.y - target.obj.y, obj:target.obj, moved:false};
  try { cv.setPointerCapture(e.pointerId); } catch (x) {}
  if (target.kind === 'text') { E.group = 'text'; E.sub.text = 'more'; } else { E.group = 'sticker'; E.sub.sticker = 'pins'; }
  buildPanel(); drawNow();
}
function onMove(e) {
  if (pan && wrapEl && !pinch) { wrapEl.scrollLeft = pan.sl - (e.clientX - pan.x); wrapEl.scrollTop = pan.st - (e.clientY - pan.y); return; }
  if (!drag || !E || pinch) return;
  const p = ptOf(e);
  if (!drag.moved) hist();
  drag.obj.x = clamp(p.x - drag.dx, 0, 1); drag.obj.y = clamp(p.y - drag.dy, 0, 1); drag.moved = true;
  changed(); drawSoon();
}
function onUp() { pan = null; if (!drag) return; drag = null; syncPanel(); }
function onKey(e) {
  if (!E || !E.sel) return;
  const obj = E.sel.kind === 'text' ? (C().texts || []).find(q => q.id === E.sel.id) : selPin();
  if (!obj) return;
  const st = e.shiftKey ? 0.05 : 0.01, mv = {ArrowLeft:[-st, 0], ArrowRight:[st, 0], ArrowUp:[0, -st], ArrowDown:[0, st]}[e.key];
  if (mv) { e.preventDefault(); hist(); obj.x = clamp(obj.x + mv[0], 0, 1); obj.y = clamp(obj.y + mv[1], 0, 1); changed(); drawSoon(); return; }
  if (e.key === 'Delete' || e.key === 'Backspace') {
    e.preventDefault(); hist(true);
    if (E.sel.kind === 'text') { S.ops.delText(T, E.sel.id); } else delPin();
    buildPanel();
  } else if (e.key === 'Escape') { E.sel = null; drawNow(); buildPanel(); }
}

/* ---------------- zoom (buttons, Ctrl+wheel, pinch) ---------------- */
const ZMIN = 0.5, ZMAX = 4;
let zoomEls = null;
function realZoom() {   // zoom at which one canvas pixel is one pixel of the saved PNG
  if (!E || !E.fit) return 1;
  const L = layoutOf(C()), dpr = clamp(window.devicePixelRatio || 1, 1, 2.5);
  return clamp(2 / dpr / E.fit, ZMIN, ZMAX);
}
function setZoom(z, keepCenter) {
  if (!E) return;
  const old = E.zoom || 1;
  E.zoom = clamp(Math.round(z * 100) / 100, ZMIN, ZMAX);
  if (Math.abs(E.zoom - 1) < 0.04) E.zoom = 1;
  if (wrapEl && keepCenter !== false) {   // keep the middle of the view in place
    const cx = (wrapEl.scrollLeft + wrapEl.clientWidth / 2) / (old || 1), cy = (wrapEl.scrollTop + wrapEl.clientHeight / 2) / (old || 1);
    drawNow();
    wrapEl.scrollLeft = cx * E.zoom - wrapEl.clientWidth / 2; wrapEl.scrollTop = cy * E.zoom - wrapEl.clientHeight / 2;
  } else drawNow();
}
function syncZoom() {
  if (!zoomEls || !E) return;
  const L = layoutOf(C()), dpr = clamp(window.devicePixelRatio || 1, 1, 2.5);
  const pct = Math.round((E.fit || 0.4) * (E.zoom || 1) * dpr / 2 * 100);   // of the saved PNG's pixels
  zoomEls.label.textContent = (E.zoom || 1) === 1 ? `맞춤 ${pct}%` : pct + '%';
  zoomEls.label.setAttribute('aria-label', `확대 ${pct}%, 누르면 화면에 맞춰요`);
  zoomEls.out.disabled = E.zoom <= ZMIN; zoomEls.in.disabled = E.zoom >= ZMAX;
}
const ptrs = new Map();
function wrapDown(e) {
  if (e.pointerType === 'mouse') return;
  ptrs.set(e.pointerId, {x:e.clientX, y:e.clientY});
  if (ptrs.size === 2 && E) {
    const [a, b] = [...ptrs.values()];
    if (drag && drag.moved) { /* keep what the first finger did */ }
    drag = null; pan = null;
    pinch = {d:Math.hypot(a.x - b.x, a.y - b.y) || 1, z:E.zoom || 1};
  }
}
function wrapMove(e) {
  if (!ptrs.has(e.pointerId)) return;
  ptrs.set(e.pointerId, {x:e.clientX, y:e.clientY});
  if (pinch && ptrs.size >= 2) {
    e.preventDefault();
    const [a, b] = [...ptrs.values()];
    setZoom(pinch.z * (Math.hypot(a.x - b.x, a.y - b.y) || 1) / pinch.d);
  }
}
function wrapUp(e) { ptrs.delete(e.pointerId); if (ptrs.size < 2) pinch = null; }
function wrapWheel(e) {
  if (!E || !(e.ctrlKey || e.metaKey)) return;
  e.preventDefault();
  setZoom((E.zoom || 1) * Math.exp(-clamp(e.deltaY, -100, 100) * 0.004));
}

/* ---------------- layers panel ---------------- */
const LICON = {
  eye:'<path d="M2.5 12s3.5-6.5 9.5-6.5S21.5 12 21.5 12s-3.5 6.5-9.5 6.5S2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
  eyeoff:'<path d="M4 4l16 16M9.9 5.8A9.7 9.7 0 0 1 12 5.5c6 0 9.5 6.5 9.5 6.5a17 17 0 0 1-3 3.7M6.3 7.4A16 16 0 0 0 2.5 12s3.5 6.5 9.5 6.5c1.4 0 2.7-.3 3.8-.8"/>',
  lock:'<rect x="5.5" y="10.5" width="13" height="9.5" rx="2"/><path d="M8.5 10.5V8a3.5 3.5 0 0 1 7 0v2.5"/>',
  unlock:'<rect x="5.5" y="10.5" width="13" height="9.5" rx="2"/><path d="M8.5 10.5V8a3.5 3.5 0 0 1 6.8-1.2"/>',
  grip:'<circle cx="9" cy="7" r="1.2"/><circle cx="15" cy="7" r="1.2"/><circle cx="9" cy="12" r="1.2"/><circle cx="15" cy="12" r="1.2"/><circle cx="9" cy="17" r="1.2"/><circle cx="15" cy="17" r="1.2"/>',
  up:'<path d="M12 19V5M6 11l6-6 6 6"/>', down:'<path d="M12 5v14M6 13l6 6 6-6"/>',
  copy:'<rect x="8.5" y="8.5" width="11" height="11" rx="2"/><path d="M15.5 8.5V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v7.5a2 2 0 0 0 2 2h2.5"/>',
  rename:'<path d="M4 20h4l10.5-10.5-4-4L4 16v4zM13.5 6.5l4 4"/>', trash:'<path d="M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 13h9l1-13"/>',
  layers:'<path d="M12 3.5l9 4.5-9 4.5-9-4.5z"/><path d="M3 12.5l9 4.5 9-4.5"/><path d="M3 16.5l9 4.5 9-4.5" opacity=".55"/>',
  text:'<path d="M5 6V4.5h14V6M12 4.5v15M9 19.5h6"/>', pin:SVG.sticker, logo:SVG.logo, overlay:SVG.art, photos:SVG.slot, bg:SVG.bg, core:'<path d="M4 7h16M4 12h10M4 17h13"/>',
  undo:'<path d="M9 14L4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/>', redo:'<path d="M15 14l5-5-5-5"/><path d="M20 9H9.5a5.5 5.5 0 0 0 0 11H13"/>',
  zin:'<circle cx="11" cy="11" r="6.5"/><path d="M20 20l-4.3-4.3M8 11h6M11 8v6"/>', zout:'<circle cx="11" cy="11" r="6.5"/><path d="M20 20l-4.3-4.3M8 11h6"/>',
  png:'<path d="M12 4v11M7 10.5l5 5 5-5"/><path d="M5 19.5h14"/>', open:'<path d="M12 20V9M7 13.5l5-5 5 5"/><path d="M5 4.5h14"/>', plus:'<path d="M12 5v14M5 12h14"/>'
};
const lico = (id, cls) => h('span', {class:'ft-ico' + (cls ? ' ' + cls : ''), 'aria-hidden':'true', html:`<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${LICON[id] || ''}</svg>`});
const iconBtn = (id, label, onclick, cls, attrs) => h('button', {type:'button', class:'ft-ibtn' + (cls ? ' ' + cls : ''), 'aria-label':label, title:label, onclick, ...(attrs || {})}, lico(id));
let layersEl = null, layT = 0, ldrag = null;
function layersSoon() { clearTimeout(layT); layT = setTimeout(() => { layT = 0; if (!ldrag) buildLayers(); }, 120); }
// every layer op: one undo step, then refresh the panel (the op itself renders)
function lop(fn) { return (...a) => { if (!E) return; hist(true); const r = fn(...a); buildPanel(); return r; }; }
const layerHide = lop(k => S.ops.layerHide(k, undefined, T));
const layerLock = lop(k => S.ops.layerLock(k, undefined, T));
const layerMove = lop((k, d) => S.ops.layerMove(k, d, T));
const layerDup = lop(k => { const nk = S.ops.layerDup(k, T); if (nk) selectKey(nk, {quiet:true}); return nk; });
const layerDel = lop(k => { const ok = S.ops.layerDelete(k, T); if (ok && selKey() === k) E.sel = null; return ok; });
async function layerRename(k) {
  if (!E) return;
  const row = S.layers.list(C()).find(x => x.key === k);
  if (!row) return;
  const n = await askText('레이어 이름', row.name, '레이어 이름', 30);
  if (n == null || !E) return;
  hist(true); S.ops.layerRename(k, n, T); buildPanel();
}
function buildLayers() {
  if (!layersEl || !E) return;
  const rows = S.layers.list(C()), cur = selKey();
  const list = layersEl.querySelector('.ft-laylist'), acts = layersEl.querySelector('.ft-lacts'), cnt = layersEl.querySelector('.ft-lcount');
  if (!list) return;
  const had = document.activeElement && list.contains(document.activeElement) ? document.activeElement.closest('[data-k]') : null;
  const focusKey = had && had.dataset.k, focusRole = had && document.activeElement.dataset.r;
  list.innerHTML = '';
  if (cnt) cnt.textContent = String(rows.length);
  rows.forEach(r => {
    const on = r.key === cur;
    const li = h('li', {class:'ft-lrow' + (on ? ' on' : '') + (r.hidden ? ' off' : '') + (r.fixed ? ' fixed' : ''), 'data-k':r.key, 'data-kind':r.kind});
    li.appendChild(r.canMove && r.kind !== 'overlay' ? h('span', {class:'ft-lgrip', 'aria-hidden':'true', title:'끌어서 순서 바꾸기', 'data-r':'grip', onpointerdown:e => gripDown(e, r.key)}, lico('grip')) : h('span', {class:'ft-lgrip none', 'aria-hidden':'true'}));
    li.appendChild(r.canHide ? h('button', {type:'button', class:'ft-ibtn ft-leye', 'data-r':'eye', 'aria-pressed':r.hidden ? 'false' : 'true', 'aria-label':(r.hidden ? '보이기: ' : '숨기기: ') + r.name, title:r.hidden ? '보이기' : '숨기기', onclick:() => layerHide(r.key)}, lico(r.hidden ? 'eyeoff' : 'eye'))
      : h('span', {class:'ft-ibtn ft-leye none', 'aria-hidden':'true'}));
    const nameBtn = h('button', {type:'button', class:'ft-lname', 'data-r':'name', 'aria-pressed':on ? 'true' : 'false', 'aria-label':`${r.name} 레이어${r.hidden ? ', 숨김' : ''}${r.locked ? ', 잠김' : ''}`,
      onclick:() => { selectKey(r.key); }, ondblclick:() => { if (!r.fixed) layerRename(r.key); },
      onkeydown:e => {
        if (e.altKey && (e.key === 'ArrowUp' || e.key === 'ArrowDown') && r.canMove) { e.preventDefault(); layerMove(r.key, e.key === 'ArrowUp' ? 1 : -1); focusRow(r.key); }
        else if (e.key === 'ArrowUp' || e.key === 'ArrowDown') { e.preventDefault(); const b = [...list.querySelectorAll('.ft-lname')], i = b.indexOf(e.currentTarget); const n = b[i + (e.key === 'ArrowUp' ? -1 : 1)]; if (n) n.focus(); }
        else if ((e.key === 'Delete' || e.key === 'Backspace') && r.canDel) { e.preventDefault(); layerDel(r.key); focusRow(null); }
        else if (e.key === 'F2' && !r.fixed) { e.preventDefault(); layerRename(r.key); }
      }}, lico(r.kind === 'core' ? 'core' : r.kind), h('span', {class:'ft-lnm', text:r.name, 'data-no-i18n':(S.layers.name(C(), r.key) || r.kind === 'text') ? '' : null}));
    li.appendChild(nameBtn);
    li.appendChild(r.canLock ? h('button', {type:'button', class:'ft-ibtn ft-llock' + (r.locked ? ' on' : ''), 'data-r':'lock', 'aria-pressed':r.locked ? 'true' : 'false', 'aria-label':(r.locked ? '잠금 풀기: ' : '잠그기: ') + r.name, title:r.locked ? '잠금 풀기' : '잠그기', onclick:() => layerLock(r.key)}, lico(r.locked ? 'lock' : 'unlock'))
      : r.fixed ? h('span', {class:'ft-ibtn ft-llock fixed', title:'고정된 레이어', 'aria-hidden':'true'}, lico('lock')) : h('span', {class:'ft-ibtn ft-llock none', 'aria-hidden':'true'}));
    list.appendChild(li);
  });
  // actions for the selected layer
  const r = rows.find(x => x.key === cur);
  if (acts) {
    acts.innerHTML = '';
    const dis = (c) => (r && c ? null : true);
    acts.appendChild(iconBtn('up', '위로', () => layerMove(cur, 1), 'ft-lup', {disabled:dis(r && r.canMove && r.up)}));
    acts.appendChild(iconBtn('down', '아래로', () => layerMove(cur, -1), 'ft-ldown', {disabled:dis(r && r.canMove && r.down)}));
    acts.appendChild(iconBtn('copy', '복제', () => layerDup(cur), 'ft-ldup', {disabled:dis(r && r.canDup)}));
    acts.appendChild(iconBtn('rename', '이름 바꾸기', () => layerRename(cur), 'ft-lren', {disabled:dis(r && !r.fixed)}));
    acts.appendChild(iconBtn('trash', '지우기', () => layerDel(cur), 'ft-ldel ft-danger', {disabled:dis(r && r.canDel)}));
    acts.appendChild(h('button', {type:'button', class:'secondary ft-sm ft-lprops', text:'속성', onclick:() => showLayers(false)}));
  }
  if (focusKey) focusRow(focusKey, focusRole);
}
function focusRow(k, role) {
  const list = layersEl && layersEl.querySelector('.ft-laylist');
  if (!list) return;
  const li = k ? list.querySelector(`[data-k="${k}"]`) : list.querySelector('.ft-lrow.on') || list.querySelector('.ft-lrow');
  const b = li && (li.querySelector(`[data-r="${role || 'name'}"]`) || li.querySelector('.ft-lname'));
  try { b && b.focus(); } catch (e) {}
}
// drag a free layer's grip up/down (pointer events: mouse, pen and touch)
function gripDown(e, key) {
  if (!E || !layersEl) return;
  e.preventDefault();
  const list = layersEl.querySelector('.ft-laylist');
  const free = S.layers.order(C()), rows = [...list.querySelectorAll('.ft-lrow')].filter(li => free.includes(li.dataset.k));
  const src = rows.find(li => li.dataset.k === key);
  if (!src) return;
  ldrag = {key, rows, src, y:e.clientY, to:rows.indexOf(src)};
  src.classList.add('drag');
  try { e.currentTarget.setPointerCapture(e.pointerId); } catch (x) {}
  const move = ev => {
    if (!ldrag) return;
    ev.preventDefault();
    let to = 0;
    ldrag.rows.forEach((li, i) => { const b = li.getBoundingClientRect(); if (ev.clientY > b.top + b.height / 2) to = i + (i >= ldrag.rows.indexOf(ldrag.src) ? 0 : 1); });
    to = clamp(to, 0, ldrag.rows.length - 1);
    ldrag.to = to;
    ldrag.rows.forEach((li, i) => { li.classList.toggle('drop-above', i === to && to < ldrag.rows.indexOf(ldrag.src)); li.classList.toggle('drop-below', i === to && to > ldrag.rows.indexOf(ldrag.src)); });
  };
  const up = () => {
    const g = ldrag; ldrag = null;
    document.removeEventListener('pointermove', move, true); document.removeEventListener('pointerup', up, true); document.removeEventListener('pointercancel', up, true);
    if (!g || !E) return;
    const from = g.rows.indexOf(g.src), n = g.rows.length;
    if (g.to !== from) { hist(true); S.ops.layerMoveTo(g.key, n - 1 - g.to, T); }   // display is top → bottom, the order bottom → top
    buildPanel();
  };
  document.addEventListener('pointermove', move, true); document.addEventListener('pointerup', up, true); document.addEventListener('pointercancel', up, true);
}
function showLayers(on) {
  if (!root) return;
  root.classList.toggle('ft-showlayers', !!on);
  const b = root.querySelector('.ft-laybtn'); if (b) b.setAttribute('aria-pressed', on ? 'true' : 'false');
  if (on) { buildLayers(); focusRow(null); }
}
function renderLayers() {
  layersEl = h('section', {class:'ft-layers', 'aria-labelledby':'ftLayT'},
    h('div', {class:'ft-lhead'}, h('h3', {id:'ftLayT'}, lico('layers'), h('span', {text:'레이어'}), h('small', {class:'ft-lcount'})),
      h('button', {type:'button', class:'ft-ibtn ft-lclose', 'aria-label':'레이어 닫기', onclick:() => showLayers(false)}, h('span', {'aria-hidden':'true', text:'×'}))),
    h('ul', {class:'ft-laylist', 'aria-label':'레이어 (위가 앞)'}),
    h('div', {class:'ft-lacts', role:'group', 'aria-label':'고른 레이어'}));
  return layersEl;
}

/* ---------------- thumbnail rail: my frames + templates ---------------- */
const thumbCache = new Map();
function railThumb(cfg, key) {
  const lay = E ? E.cfg.layout : liveLayout(), k = key + '|' + lay;
  let src = key ? thumbCache.get(k) : null;
  if (!src) {
    src = document.createElement('canvas');
    const sc = lay === 'strip' || lay === 'grid6' ? 0.09 : lay === 'wide' || lay === 'grid6w' ? 0.07 : 0.1;
    try { S.renderPreview(src, cfg, {scale:sc, layout:lay, images:sampleImages()}); } catch (e) {}
    if (thumbCache.size > 80) thumbCache.delete(thumbCache.keys().next().value);
    if (key) thumbCache.set(k, src);
  }
  const c = document.createElement('canvas'); c.width = src.width || 40; c.height = src.height || 60;
  try { const x = c.getContext('2d'); x && src.width && x.drawImage(src, 0, 0); } catch (e) {}
  return c;
}
function renderRail() {
  const list = S.loadFrames(), ed = edOk(C().edition);
  const item = (label, thumb, on, onclick, cls) => h('li', {class:'ft-ritem' + (on ? ' on' : '') + (cls ? ' ' + cls : '')},
    h('button', {type:'button', class:'ft-rbtn', 'aria-label':label, 'aria-current':on ? 'true' : null, title:label, onclick}, thumb, h('span', {text:label})));
  const mine = h('ul', {class:'ft-rlist', 'aria-label':'내 프레임'});
  if (!E.id) mine.appendChild(item(resolvedName() + ' (만드는 중)', railThumb(C(), null), true, () => {}, 'draft'));
  list.forEach(fr => mine.appendChild(item(fr.name, railThumb(fr.cfg, 'fr:' + fr.id + ':' + fr.at), fr.id === E.id, () => open(fr.id))));
  const tpl = h('ul', {class:'ft-rlist', 'aria-label':'템플릿'});
  tpl.appendChild(item('빈 프레임', railThumb(blankCfg(ed), 'blank:' + ed), false, () => startFrom('blank'), 'tpl'));
  forEd(MC.PRESETS, ed).forEach(P => tpl.appendChild(item(P.name, railThumb({...MC.cfgFromPreset(P.id), message:'', dateOn:false}, 'p:' + P.id), false, () => startFrom(P.id), 'tpl')));
  return h('nav', {class:'ft-rail', 'aria-label':'프레임 목록'},
    h('div', {class:'ft-rhead'}, h('b', {text:'내 프레임'}), h('small', {text:`${list.length}/${S.consts.MAX}`})), mine,
    h('div', {class:'ft-rhead'}, h('b', {text:'템플릿'})), tpl,
    h('div', {class:'ft-racts'}, importBtn('PNG 불러오기')));
}
// a new frame from a template (asks first when the open frame isn't saved)
async function startFrom(what) {
  if (E && isDirty() && !(await leave())) return;
  if (what === 'blank' || what === 'new') return newFrame(what);
  newFrame('preset', what);
}

/* ---------------- PNG save / open (file picker + drag and drop) ---------------- */
function importBtn(label) { return fileBtn(label, 'image/png,.png,image/jpeg,image/webp,.json,application/json', f => importAny(f), 'ft-import'); }
async function importAny(file) {
  if (!file || !S.importFile) return;
  if (E && isDirty() && !(await leave())) return;
  const r = await S.importFile(file);
  if (!r) return;
  if (r.frame) { thumbCache.clear(); await open(r.frame.id); return; }
  if (r.image) return openImage(r.image, r.note);
}
// a plain picture → a new blank frame with it as the frame picture, in the layout closest to its shape
async function openImage(file, note) {
  if (!ensure()) return;
  showHost();
  if (E && isDirty() && !(await leave())) return;
  let ar = 0;
  try { const u = URL.createObjectURL(file); const im = new Image(); ar = await new Promise(res => { im.onload = () => res(im.width / im.height); im.onerror = () => res(0); im.src = u; }); URL.revokeObjectURL(u); } catch (e) {}
  newFrame('blank');
  if (ar > 0) {
    const n = layN(E.cfg.layout);
    const best = LAYS.filter(x => x[2] === n).map(x => { const L = MC.getLayout(x[0]); return [x[0], Math.abs(Math.log((L.W / L.H) / ar))]; }).sort((a, b) => a[1] - b[1])[0];
    if (best && best[0] !== E.cfg.layout) { E.cfg.layout = best[0]; render(); }
  }
  hist(true);
  await S.ops.overlayFromFile(file, T);
  if (!E) return;
  E.group = 'art'; buildPanel(); drawNow();
  if (note) toast(note);
}
let dropDepth = 0;
function onDragOver(e) { if (!hasFiles(e)) return; e.preventDefault(); try { e.dataTransfer.dropEffect = 'copy'; } catch (x) {} if (root) root.classList.add('ft-drop'); }
function onDragLeave(e) { if (root && (!e.relatedTarget || !root.contains(e.relatedTarget))) root.classList.remove('ft-drop'); }
function onDrop(e) {
  if (!hasFiles(e)) return;
  e.preventDefault();
  if (root) root.classList.remove('ft-drop');
  const f = e.dataTransfer.files && e.dataTransfer.files[0];
  if (f) importAny(f);
}
function hasFiles(e) { try { return [...(e.dataTransfer && e.dataTransfer.types || [])].includes('Files'); } catch (x) { return false; } }
async function savePng(preview) {
  if (!E) return;
  // a new frame isn't free to keep: it is saved (and paid for, when frames cost) before it leaves as a file
  if (!E.id && !frameFree()) {
    const a = await ask('먼저 프레임을 저장해 주세요', '새 프레임은 내 프레임에 저장한 뒤 PNG로 받을 수 있어요.', [['save', '저장하기', 'primary'], ['no', '취소', 'secondary']]);
    if (a !== 'save') return;
    const fr = await save(false);
    if (fr) await S.exportFrame(fr, {preview, images:sampleImages()});
    return;
  }
  const cfg = S.sanitizeCfg(clone(E.cfg));
  if (!cfg) { toast('저장하지 못했어요'); return; }
  cfg.layout = E.cfg.layout;
  return S.exportFrame({id:E.id, name:resolvedName(), cfg}, {preview, images:previewImages()});
}
function pngMenu(btn) {
  openMenu(btn, [['프레임 PNG (사진 칸 투명)', () => savePng(false)], ['미리보기 PNG (샘플 사진)', () => savePng(true)]]);
}

/* ---------------- screens ---------------- */
let topEls = {};
function syncTop() {
  if (!E || !topEls.dirty) return;
  const d = isDirty();
  const f = frameBill();
  topEls.dirty.textContent = !E.id ? (f && typeof f.left === 'function' && f.left() <= 0 ? `새 프레임 · 저장할 때 ${f.price()}` : '새 프레임') : d ? '저장 안 됨' : '저장됨';
  topEls.dirty.classList.toggle('warn', !!(E.id && d));
  if (topEls.undo) topEls.undo.disabled = !E.undo.length;
  if (topEls.redo) topEls.redo.disabled = !(E.redo && E.redo.length);
}
function renderEdit() {
  const nameIn = h('input', {type:'text', class:'ft-name', maxlength:'30', 'aria-label':'프레임 이름', placeholder:E.defName || '프레임 이름', value:E.name});
  nameIn.addEventListener('input', () => { E.name = nameIn.value; changed(); });
  nameIn.addEventListener('keydown', e => { if (e.key === 'Enter') { e.preventDefault(); nameIn.blur(); } });
  topEls = {dirty:h('span', {class:'ft-dirty', 'aria-live':'polite'})};
  topEls.undo = h('button', {type:'button', class:'secondary ft-sm ft-undo', 'aria-label':'되돌리기', title:'되돌리기 (Ctrl+Z)', onclick:undo}, lico('undo'), h('span', {class:'lg', text:'되돌리기'}));
  topEls.redo = h('button', {type:'button', class:'secondary ft-sm ft-redo', 'aria-label':'다시 하기', title:'다시 하기 (Ctrl+Shift+Z)', onclick:redo}, lico('redo'));
  const saveNew = E.id ? h('button', {type:'button', class:'secondary ft-sm ft-savenew', onclick:() => save(true)}, h('span', {class:'lg', text:'새 프레임으로 저장'}), h('span', {class:'sm', text:'새로 저장'})) : null;
  const png = h('button', {type:'button', class:'secondary ft-sm ft-png', 'aria-haspopup':'menu', 'aria-expanded':'false', title:'PNG로 저장', onclick:e => pngMenu(e.currentTarget)},
    lico('png'), h('span', {class:'lg', text:'PNG로 저장'}));
  const top = h('div', {class:'ft-top'},
    h('button', {type:'button', class:'ft-back', 'aria-label':'내 프레임으로 돌아가기', onclick:() => leave()}, h('span', {'aria-hidden':'true', text:'‹'}), h('span', {class:'lg', text:'내 프레임'})),
    h('div', {class:'ft-namebox'}, nameIn, topEls.dirty),
    h('div', {class:'ft-saves'},
      h('div', {class:'ft-hist'}, topEls.undo, topEls.redo),
      h('div', {class:'ft-pngbox'}, png),
      h('button', {type:'button', class:'secondary ft-sm ft-cancel', text:'취소', onclick:() => leave()}),
      saveNew,
      h('button', {type:'button', class:'primary ft-save', text:'저장', onclick:() => save(false)})));
  // stage: the real frame, zoomed to fit
  cv = h('canvas', {class:'ft-canvas', tabindex:'0', role:'img'});
  cv.addEventListener('pointerdown', onDown);
  cv.addEventListener('pointermove', onMove);
  cv.addEventListener('pointerup', onUp);
  cv.addEventListener('pointercancel', onUp);
  cv.addEventListener('keydown', onKey);
  wrapEl = h('div', {class:'ft-cwrap'}, cv);
  wrapEl.addEventListener('pointerdown', wrapDown, true);
  wrapEl.addEventListener('pointermove', wrapMove, true);
  wrapEl.addEventListener('pointerup', wrapUp, true);
  wrapEl.addEventListener('pointercancel', wrapUp, true);
  wrapEl.addEventListener('wheel', wrapWheel, {passive:false});
  const setLay = v => { E.cfg.layout = v; layCtl.sync(); syncLayBtn(); changed(); thumbRail(); drawNow(); if (E.group === 'art' || E.group === 'slot') buildPanel(); };
  const layCtl = layControls(() => E.cfg.layout, setLay, '미리보기');
  // narrow screens: one button with a menu instead of the two segments
  const layBtnLabel = () => `${tt(layN(E.cfg.layout) + '컷')} · ${tt((LAYS.find(x => x[0] === E.cfg.layout) || LAYS[0])[1])}`;
  const layMenuBtn = h('button', {type:'button', class:'secondary ft-sm ft-laymenu', 'aria-haspopup':'menu', 'aria-expanded':'false', onclick:e => openMenu(e.currentTarget,
    LAYS.map(([v, t, n]) => [(v === E.cfg.layout ? '✓ ' : '') + `${tt(n + '컷')} ${tt(t)}`, () => setLay(v)]))});
  const syncLayBtn = () => { layMenuBtn.textContent = layBtnLabel() + ' ▾'; layMenuBtn.setAttribute('aria-label', '모양: ' + layBtnLabel()); };
  syncLayBtn();
  const photoSeg = mineAvailable() ? h('div', {class:'seg ft-seg ft-photos', role:'group', 'aria-label':'미리보기 사진'},
    [['sample', '샘플'], ['mine', '내 사진']].map(([v, t]) => h('button', {type:'button', 'data-v':v, text:t, class:E.photos === v ? 'on' : '', 'aria-pressed':E.photos === v ? 'true' : 'false',
      onclick:ev => { E.photos = v; for (const b of ev.currentTarget.parentNode.children) { const on = b.dataset.v === v; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); } drawNow(); }}))) : null;
  zoomEls = {out:iconBtn('zout', '축소', () => setZoom((E.zoom || 1) / 1.25), 'ft-zout'), in:iconBtn('zin', '확대', () => setZoom((E.zoom || 1) * 1.25), 'ft-zin'),
    label:h('button', {type:'button', class:'ft-zlab', onclick:() => setZoom(1)}), real:h('button', {type:'button', class:'secondary ft-sm ft-z11', text:'1:1', title:'실제 크기 (저장되는 PNG의 픽셀 그대로)', 'aria-label':'실제 크기로 보기', onclick:() => setZoom(realZoom())})};
  const zoom = h('div', {class:'ft-zoom', role:'group', 'aria-label':'확대'}, zoomEls.out, zoomEls.label, zoomEls.in, zoomEls.real);
  const layBtn = h('button', {type:'button', class:'secondary ft-sm ft-laybtn', 'aria-pressed':'false', 'aria-label':'레이어', onclick:() => showLayers(!root.classList.contains('ft-showlayers'))}, lico('layers'), h('span', {text:'레이어'}));
  const stage = h('div', {class:'ft-stage'},
    h('div', {class:'ft-stagebar'}, ...layCtl.els, h('div', {class:'ft-laywrap'}, layMenuBtn), photoSeg, h('div', {class:'ft-sbr'}, layBtn)), wrapEl,
    h('div', {class:'ft-sfoot'}, h('div', {class:'small ft-hint', text:'글자와 스티커는 끌어서 옮겨요 · 두 손가락이나 Ctrl+휠로 확대해요'}), zoom));
  // tools (properties of the chosen part)
  const tabs = h('div', {class:'ft-groups', role:'tablist', 'aria-label':'꾸미기 도구'},
    GROUPS.map(([g, t]) => h('button', {type:'button', role:'tab', id:'ftG-' + g, 'data-g':g, 'aria-controls':'ftPanel', onclick:() => { showLayers(false); setGroup(g); }}, icon(g), h('span', {text:t}))));
  tabs.addEventListener('keydown', e => {
    const i = GROUPS.findIndex(x => x[0] === E.group);
    const n = e.key === 'ArrowRight' ? i + 1 : e.key === 'ArrowLeft' ? i - 1 : e.key === 'Home' ? 0 : e.key === 'End' ? GROUPS.length - 1 : null;
    if (n == null) return;
    e.preventDefault();
    setGroup(GROUPS[(n + GROUPS.length) % GROUPS.length][0]);
    const b = root.querySelector('#ftG-' + E.group); try { b && b.focus(); } catch (x) {}
  });
  panelEl = h('div', {class:'ft-panel', id:'ftPanel', role:'tabpanel', tabindex:'-1'});
  const handle = h('button', {type:'button', class:'ft-handle', 'aria-label':'도구 접기·펴기', 'aria-expanded':'true', onclick:() => {
    const min = !root.classList.contains('ft-sheetmin'); root.classList.toggle('ft-sheetmin', min); handle.setAttribute('aria-expanded', min ? 'false' : 'true'); fitSoon(); }}, h('span'));
  const tools = h('div', {class:'ft-tools'}, handle, tabs, panelEl);
  railEl = renderRail();
  return h('div', {class:'ft-edit'}, top, h('div', {class:'ft-body'}, railEl, renderLayers(), stage, tools));
}
let railEl = null;
function thumbRail() { if (!railEl || !E) return; const n = renderRail(); railEl.replaceWith(n); railEl = n; }
function cardThumb(fr) {
  const c = document.createElement('canvas');
  const lay = gridLay || liveLayout(), sc = lay === 'strip' || lay === 'wide' || lay === 'grid6w' ? 0.2 : lay === 'grid6' ? 0.24 : 0.3;
  S.renderPreview(c, fr.cfg, {scale:sc, layout:lay, images:sampleImages()});
  return c;
}
function frameTags(fr) {
  const c = fr.cfg, t = [(edInfo(c.edition).name || '')];
  if (c.overlay) t.push('그림'); if (c.logo) t.push('로고');
  if (c.texts) t.push('글자 ' + c.texts.length); if (c.frameStickers) t.push('스티커 ' + c.frameStickers.length);
  return t.filter(Boolean).join(' · ');
}
function renderGrid() {
  const list = S.loadFrames(), live = S.sig(MC.state.cfg);
  const lay = gridLay || liveLayout();
  const draft = !E ? readDraft() : null;
  const imp = importBtn('PNG 불러오기');
  const head = h('div', {class:'ft-ghead'},
    h('div', {class:'ft-gtitle'}, h('h2', {id:'ftTitle', text:'내 프레임'}), h('p', {text:`${list.length}/${S.consts.MAX}개 · 만든 프레임을 고치거나 바로 찍어요 · 저장한 PNG를 끌어 놓으면 다시 고칠 수 있어요`}),
      frameHint() ? h('p', {class:'ft-pricehint', text:frameHint()}) : null),
    h('div', {class:'ft-gact'},
      ...layControls(() => lay, v => { gridLay = v; render(); }, '미리보기').els,
      imp,
      btn('공유 코드', async () => {
        const code = await askText('공유 코드로 불러오기', '', '받은 공유 코드', 40000);
        if (code == null || !code.trim()) return;
        const fr = await S.importShareCode(code); if (fr) { renderGridSoon(); flashCard(fr.id); }
      })));
  const cards = h('ul', {class:'ft-cards', 'aria-labelledby':'ftTitle'});
  cards.appendChild(h('li', {class:'ft-new'},
    h('button', {type:'button', class:'ft-newbtn', onclick:() => open('new')}, h('b', {text:'+ 지금 테마로 만들기'}), h('small', {text:'다음 촬영에 쓰는 프레임에서 시작해요'})),
    h('button', {type:'button', class:'ft-newbtn alt', onclick:() => open('blank')}, h('b', {text:'□ 빈 프레임에서 시작'}), h('small', {text:'장식 없이 처음부터 만들어요'}))));
  list.forEach(fr => {
    const inUse = S.sig(fr.cfg) === live;
    const more = h('button', {type:'button', class:'ft-more', 'aria-haspopup':'menu', 'aria-expanded':'false', 'aria-label':fr.name + ' 더 보기', text:'⋯'});
    more.addEventListener('click', () => openMenu(more, [
      ['이름 바꾸기', async () => { const n = await askText('새 이름을 적어 주세요', fr.name, '프레임 이름'); if (n != null && S.renameFrame(fr.id, n)) renderGridSoon(); }],
      ['복제', () => {
        const go = () => { const c = S.duplicateFrame(fr.id); if (c) { frameClaim(c.id); renderGridSoon(); flashCard(c.id); } };
        if (frameFree()) go(); else frameGate().then(ok => { if (ok) go(); });
      }],
      ['PNG로 저장', () => S.exportFrame(fr)],
      ['공유 코드 복사', () => S.copyShareCode(fr)],
      ['지우기', async () => {
        if (await ask(`"${fr.name}" 프레임을 지울까요?`, '지운 프레임은 되돌릴 수 없어요.', [['yes', '지우기', 'primary'], ['no', '취소', 'secondary']]) !== 'yes') return;
        if (S.deleteFrame(fr.id, {ask:false})) renderGridSoon();
      }, true]]));
    cards.appendChild(h('li', {class:'ft-card' + (inUse ? ' on' : ''), 'data-id':fr.id},
      h('button', {type:'button', class:'ft-thumb', 'aria-label':fr.name + ' 고치기', onclick:() => open(fr.id)}, cardThumb(fr)),
      h('div', {class:'ft-meta'}, h('b', {text:fr.name}), h('small', {text:frameTags(fr)}), inUse ? h('span', {class:'ft-badge', text:'다음 촬영에 쓰는 중'}) : null),
      h('div', {class:'ft-acts'},
        btn('고치기', () => open(fr.id)),
        btn('이 프레임으로 찍기', () => shootWith(fr), 'primary ft-sm ft-shoot'),
        more)));
  });
  const out = h('div', {class:'ft-gridv'}, head);
  if (draft) {
    out.appendChild(h('div', {class:'ft-draft', role:'status'},
      h('span', {text:`저장하지 않은 프레임 "${draft.name || '새 프레임'}"이 있어요.`}),
      btn('이어서 고치기', () => { startSession(draft); mode = 'edit'; render(); }, 'primary ft-sm'),
      btn('버리기', () => { dropDraftRecord(); const gone = draft.hold.filter(x => !draft.baseOv.includes(x)); if (gone.length) S.dropImages(gone); render(); })));
  }
  out.appendChild(cards);
  if (!list.length) out.appendChild(note('아직 저장한 프레임이 없어요. 위에서 새 프레임을 만들어 보세요.', 'ft-empty'));
  return out;
}
// Re-draw the grid soon; never under an open menu or dialog (it re-draws when they close).
let gridStale = false;
function renderGridSoon() {
  clearTimeout(gridT);
  gridT = setTimeout(() => {
    if (mode !== 'grid' || !root) return;
    if (menuEl || dlgEl) { gridStale = true; return; }
    gridStale = false; render();
  }, 30);
}
function flashCard(id) {
  setTimeout(() => {
    const el = root && root.querySelector(`.ft-card[data-id="${id}"]`);
    if (!el) return;
    el.classList.add('ft-flash');
    try { if (el.scrollIntoView) el.scrollIntoView({block:'nearest', behavior:reduceMotion() ? 'auto' : 'smooth'}); } catch (e) {}
    setTimeout(() => el.classList.remove('ft-flash'), 1600);
  }, 60);
}
function render() {
  if (!root) return;
  closeFloat();
  root.innerHTML = '';
  cv = null; wrapEl = null; panelEl = null; layersEl = null; railEl = null; zoomEls = null; topEls = {}; syncers = []; ptrs.clear(); pinch = null; pan = null;
  root.classList.toggle('ft-editing', mode === 'edit' && !!E);
  if (mode === 'edit' && E) {
    root.appendChild(renderEdit());
    root.classList.remove('ft-showlayers');
    buildPanel(); syncTop();
    fit(); drawNow();
  } else {
    mode = 'grid';
    root.style.removeProperty('--ft-h');
    root.appendChild(renderGrid());
  }
}
// Edit mode fills the space between its top and the tab bar, so nothing scrolls on a laptop or an iPad.
function fit() {
  if (!root || mode !== 'edit') return;
  let top = 0;
  try { top = root.getBoundingClientRect().top + (window.scrollY || 0); } catch (e) {}
  let bar = 0;
  try {
    if (document.body.classList.contains('mc-tabs')) bar = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--mc-tabbar-h')) || 64;
  } catch (e) {}
  const hh = Math.max(isPhone() ? 380 : 460, Math.round((window.innerHeight || 800) - top - bar - (bar ? 32 : 14)));
  root.style.setProperty('--ft-h', hh + 'px');
}
function fitSoon() { clearTimeout(fitT); fitT = setTimeout(() => { fit(); drawNow(); }, 60); }
async function shootWith(fr) {
  const ok = await S.applyFrame(fr);
  if (ok === false) return;
  if (typeof api.onShoot === 'function') { try { api.onShoot(fr); } catch (e) { console.warn(e); } return; }
  try { MC.goFrame(); } catch (e) {}
  try { MC.shell && MC.shell.update && MC.shell.update(); } catch (e) {}
}

/* ---------------- mount / open ---------------- */
function onResize() { fitSoon(); }
function onGlobalKey(e) {
  if (!root || mode !== 'edit' || !E || !visible()) return;
  const z = e.key === 'z' || e.key === 'Z', y = e.key === 'y' || e.key === 'Y';
  if ((e.ctrlKey || e.metaKey) && (z || y)) {
    const a = document.activeElement;
    if (a && /^(INPUT|TEXTAREA|SELECT)$/.test(a.tagName) && a.type !== 'range') return;
    e.preventDefault();
    if (y || e.shiftKey) redo(); else undo();
  }
}
function visible() { const s = root && root.closest && root.closest('.screen'); return !s || s.classList.contains('active'); }
function mount(container) {
  if (!container || !container.appendChild) return null;
  if (!ensure()) { MC.onReady(() => { if (!root) mount(container); }); return null; }
  if (root && host === container) { render(); return root; }
  unmount();
  host = container;
  root = h('div', {class:'ft', 'data-drop':tt('여기에 놓으면 프레임 PNG를 불러와요')});
  root.addEventListener('dragover', onDragOver);
  root.addEventListener('dragleave', onDragLeave);
  root.addEventListener('drop', onDrop);
  host.appendChild(root);
  window.addEventListener('resize', onResize);
  window.addEventListener('keydown', onGlobalKey);
  document.addEventListener('pointerdown', onDocDown, true);
  unsub.push(S.onChange(() => { if (mode === 'grid') renderGridSoon(); }));
  if (MC.billing && typeof MC.billing.onChange === 'function') unsub.push(MC.billing.onChange(() => { if (mode === 'grid') renderGridSoon(); else syncTop(); }));
  unsub.push(S.onRedraw(() => { if (mode === 'edit') drawSoon(); else renderGridSoon(); }));
  if (!E) mode = 'grid';
  render();
  return root;
}
function unmount() {
  if (E) storeDraft();
  closeFloat();
  if (dlgEl) { dlgEl.remove(); dlgEl = null; }
  unsub.forEach(f => { try { f(); } catch (e) {} }); unsub = [];
  window.removeEventListener('resize', onResize);
  window.removeEventListener('keydown', onGlobalKey);
  document.removeEventListener('pointerdown', onDocDown, true);
  if (root && root.parentNode) root.parentNode.removeChild(root);
  root = null; host = null; cv = null; wrapEl = null; panelEl = null;
}
function ensure() {
  S = MC._studio;
  if (!S || !S.ops || !MC._ready) return false;
  installCss();
  return true;
}
function showHost() {
  if (!host) {   // standalone screen
    if (!ownSec) {
      ownSec = document.getElementById('s-frames') || h('section', {class:'screen', id:'s-frames', 'aria-label':'프레임'});
      if (!ownSec.parentNode) (document.querySelector('main') || document.body).appendChild(ownSec);
    }
    mount(ownSec);
  }
  const scr = host && host.closest && host.closest('.screen');
  if (scr && !scr.classList.contains('active')) {
    if (scr !== ownSec && MC.shell && typeof MC.shell.go === 'function') { try { MC.shell.go('frame'); } catch (e) {} }
    if (!scr.classList.contains('active')) MC.show(scr.id);
  }
  fitSoon();
}
// Coming back to the tab: re-fit the preview (it may have been drawn while hidden) and refresh the grid
// (the 다음 촬영 badge and the thumbnail shape follow the shooting cfg).
MC.hooks.onShow.push(() => {
  setTimeout(() => {
    if (!root || !visible()) return;
    if (mode === 'edit' && E) fitSoon(); else renderGridSoon();
  }, 0);
});
// open(): 내 프레임 grid · open(id): edit that frame · open('new'): new from the current theme · open('blank'): new blank frame
async function open(what) {
  if (!ensure()) { MC.onReady(() => open(what)); return; }
  showHost();
  if (!what) { if (E) { if (mode !== 'edit') { mode = 'edit'; render(); } return; } mode = 'grid'; render(); return; }
  if (E) {
    if (what === E.id) { if (mode !== 'edit') { mode = 'edit'; render(); } return; }
    if (mode !== 'edit') { mode = 'edit'; render(); }
    if (!(await leave())) return;
  }
  if (what === 'new' || what === 'blank') newFrame(what);
  else if (!editFrame(what)) { mode = 'grid'; render(); }
}

/* ---------------- styles ---------------- */
let cssDone = false;
function installCss() {
  if (cssDone) return;
  cssDone = true;
  const st = document.createElement('style');
  st.id = 'ft-css';
  st.textContent = `
.ft{--ft-h:auto;width:100%;max-width:1320px;margin:0 auto;font-family:var(--mc-font-ui);color:var(--mc-text);text-align:left}
.ft *{box-sizing:border-box}
.ft-ico{display:inline-flex}
.ft-sm{min-height:44px;padding:8px 14px;font-size:var(--mc-fs-sm);border-radius:var(--mc-r-sm)}
.ft .seg.ft-seg{margin:0}
.ft .seg.ft-seg button{min-height:40px}
.ft-file{position:relative;overflow:hidden;cursor:pointer}
.ft-file input{position:absolute;inset:0;opacity:0;width:100%;cursor:pointer}
.ft-danger{color:var(--mc-danger)}
.ft-note{color:var(--mc-muted);font-size:var(--mc-fs-xs);line-height:1.45;margin:6px 0 0}
.ft-sub{font-size:var(--mc-fs-xs);font-weight:600;letter-spacing:.06em;color:var(--mc-gold);margin:10px 0 6px}
.ft-sub:first-child{margin-top:2px}
.ft-subrow{display:flex;align-items:center;justify-content:space-between;gap:8px;margin:6px 0 4px}
.ft-subrow .ft-sub{margin:0}
.ft-mini{min-height:36px !important;padding:4px 12px !important}
.ft-row{display:flex;gap:8px;align-items:center;flex-wrap:wrap;margin-top:6px}
.ft-row-top{align-items:flex-start;flex-wrap:nowrap}
.ft-grow{flex:1 1 140px;min-width:0}
.ft-grow input,.ft-grow select{width:100%}
.ft select{min-height:44px}
/* grid */
.ft-gridv{padding:4px 0 8px}
.ft-ghead{display:flex;flex-wrap:wrap;align-items:flex-end;justify-content:space-between;gap:12px;margin-bottom:16px}
.ft-gtitle h2{font-family:var(--mc-font-display);font-size:var(--mc-fs-2xl);margin:0}
.ft-gtitle p{margin:4px 0 0;color:var(--mc-muted);font-size:var(--mc-fs-sm)}
.ft-gact{display:flex;gap:8px;flex-wrap:wrap;align-items:center}
.ft-gact .ft-lay{min-width:220px}
.ft .seg.ft-seg button[hidden]{display:none}
.ft-gact .ft-cnt,.ft-stagebar .ft-cnt{flex:0 0 auto}
.ft-draft{display:flex;flex-wrap:wrap;gap:8px;align-items:center;padding:10px 14px;margin-bottom:14px;border:1px solid var(--mc-gold);border-radius:var(--mc-r-md);background:var(--mc-sel-bg);font-size:var(--mc-fs-sm)}
.ft-draft span{flex:1 1 220px}
.ft-cards{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(190px,1fr));gap:14px}
.ft-new{display:flex;flex-direction:column;gap:10px}
.ft-newbtn{flex:1;display:flex;flex-direction:column;justify-content:center;gap:4px;min-height:110px;padding:14px;text-align:left;border-radius:var(--mc-r-lg);border:1.5px dashed var(--mc-border-strong);background:var(--mc-surface);color:var(--mc-text);font:inherit;cursor:pointer}
.ft-newbtn b{font-size:var(--mc-fs-md)}
.ft-newbtn small{color:var(--mc-muted);font-size:var(--mc-fs-xs)}
.ft-newbtn:hover{background:var(--mc-surface-hover);border-color:var(--mc-gold)}
.ft-newbtn.alt{border-style:solid}
.ft-card{position:relative;display:flex;flex-direction:column;border:1px solid var(--mc-border);border-radius:var(--mc-r-lg);background:var(--mc-surface);box-shadow:var(--mc-shadow-1);overflow:visible}
.ft-card.on{border-color:var(--mc-gold);box-shadow:0 0 0 1px var(--mc-gold),var(--mc-shadow-1)}
.ft-card.ft-flash{animation:ftFlash 1.4s var(--mc-ease)}
@keyframes ftFlash{0%{box-shadow:0 0 0 4px rgba(242,193,78,.7)}100%{box-shadow:0 0 0 0 rgba(242,193,78,0)}}
.ft-thumb{display:flex;align-items:center;justify-content:center;height:200px;padding:12px;margin:0;border:0;border-radius:var(--mc-r-lg) var(--mc-r-lg) 0 0;background:var(--mc-sunken);cursor:pointer}
.ft-thumb canvas{max-width:100%;max-height:100%;width:auto;height:auto;border-radius:4px;box-shadow:0 6px 18px rgba(0,0,0,.4)}
.ft-meta{padding:10px 12px 0;min-width:0}
.ft-meta b{display:block;font-weight:600;font-size:var(--mc-fs-md);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ft-meta small{display:block;color:var(--mc-muted);font-size:var(--mc-fs-xs);margin-top:2px}
.ft-badge{display:inline-block;margin-top:6px;font-size:11px;padding:2px 8px;border-radius:var(--mc-r-pill);background:var(--mc-gold);color:var(--mc-on-gold)}
.ft-acts{display:grid;grid-template-columns:1fr 44px;gap:6px;padding:10px 12px 12px;position:relative}
.ft-acts .ft-shoot{grid-column:1/-1;grid-row:1}
.ft-acts .ft-more{grid-column:2;grid-row:2;min-height:44px;border-radius:var(--mc-r-sm);border:1px solid var(--mc-border);background:var(--mc-surface-2);color:var(--mc-text);font-size:20px;cursor:pointer}
.ft-menu{position:absolute;right:12px;bottom:58px;z-index:30;min-width:170px;display:flex;flex-direction:column;padding:6px;border-radius:var(--mc-r-md);background:var(--mc-elevated);border:1px solid var(--mc-border-strong);box-shadow:var(--mc-shadow-3)}
.ft-menu button{min-height:44px;text-align:left;padding:8px 12px;border:0;border-radius:var(--mc-r-xs);background:none;color:var(--mc-text);font:inherit;font-size:var(--mc-fs-sm);cursor:pointer}
.ft-menu button:hover,.ft-menu button:focus-visible{background:var(--mc-surface-hover);outline:none}
.ft-menu button.danger{color:var(--mc-danger)}
.ft-empty{margin-top:12px}
/* edit */
.ft-edit{display:flex;flex-direction:column;height:var(--ft-h);min-height:460px}
.ft-top{flex:none;display:flex;align-items:center;gap:10px;margin-bottom:8px}
.ft-back{flex:none;display:inline-flex;align-items:center;gap:4px;min-height:44px;padding:0 12px;border-radius:var(--mc-r-sm);border:1px solid var(--mc-border);background:var(--mc-surface);color:var(--mc-text);font:inherit;font-size:var(--mc-fs-sm);cursor:pointer}
.ft-back span[aria-hidden]{font-size:22px;line-height:1}
.ft-namebox{flex:1 1 auto;min-width:0;display:flex;align-items:center;gap:8px}
.ft-name{flex:1 1 auto;min-width:80px;max-width:360px;font-family:var(--mc-font-display);font-size:var(--mc-fs-lg) !important}
.ft-dirty{flex:none;font-size:var(--mc-fs-xs);color:var(--mc-muted);white-space:nowrap}
.ft-dirty.warn{color:var(--mc-gold)}
.ft-saves{flex:none;display:flex;gap:6px;align-items:center}
.ft-saves .primary{min-height:44px;padding:8px 22px}
.ft-savenew .sm{display:none}
.ft-stage{min-height:0;display:flex;flex-direction:column;gap:8px;padding:10px;border-radius:var(--mc-r-lg);background:var(--mc-sunken);border:1px solid var(--mc-border)}
.ft-stagebar{flex:none;display:flex;gap:8px;align-items:center;flex-wrap:wrap}
.ft-stagebar .ft-lay{flex:0 1 240px}
.ft-stagebar .ft-photos{flex:0 1 150px}
.ft-stagebar .ft-undo{margin-left:auto}
.ft-cwrap{flex:1 1 auto;min-height:0;display:flex;align-items:center;justify-content:center;overflow:hidden}
.ft-canvas{display:block;max-width:100%;max-height:100%;border-radius:4px;box-shadow:var(--mc-shadow-photo);touch-action:none;cursor:grab}
.ft-canvas:focus-visible{outline:3px solid var(--mc-focus);outline-offset:3px}
.ft-hint{flex:none;text-align:center;color:var(--mc-faint);font-size:var(--mc-fs-xs)}
.ft-tools{position:relative;min-height:0;display:flex;flex-direction:column;border-radius:var(--mc-r-lg);background:var(--mc-surface);border:1px solid var(--mc-border);box-shadow:var(--mc-shadow-2)}
.ft-handle{display:none}
.ft-groups{flex:none;display:grid;grid-template-columns:repeat(7,minmax(0,1fr));gap:2px;padding:6px;border-bottom:1px solid var(--mc-border)}
.ft-groups button{min-height:52px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:3px;padding:4px 2px;border:0;border-radius:var(--mc-r-sm);background:none;color:var(--mc-muted);font:inherit;font-size:11.5px;cursor:pointer;white-space:normal;text-align:center;line-height:1.15}
.ft-groups button span{max-width:100%;overflow-wrap:anywhere}
.ft-groups button:hover{color:var(--mc-text);background:var(--mc-surface-2)}
.ft-groups button.on{color:var(--mc-gold);background:var(--mc-sel-bg)}
.ft-groups button:focus-visible{outline:2px solid var(--mc-focus);outline-offset:-2px}
.ft-panel{position:relative;flex:1 1 auto;min-height:0;overflow:auto;padding:8px 14px 12px;overscroll-behavior:contain}
.ft-pg{display:flex;flex-direction:column}
.ft-subseg{margin-bottom:6px !important}
.ft-eds button{font-size:12px;padding:0 4px;min-width:0}
.ft-tiles{display:grid;grid-template-columns:repeat(7,minmax(0,1fr));gap:5px}
.ft-tiles button{display:flex;flex-direction:column;align-items:center;gap:2px;padding:3px;min-height:44px;border-radius:var(--mc-r-sm);border:1.5px solid transparent;background:var(--mc-surface-2);color:var(--mc-muted);font:inherit;font-size:11px;cursor:pointer;overflow:hidden}
.ft-tiles button canvas{width:100%;max-width:56px;height:auto;aspect-ratio:1;border-radius:3px}
.ft-tiles button span{max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ft-tiles button.on,.ft-bgs button.on,.ft-chips button.on{border-color:var(--mc-gold);color:var(--mc-text);background:var(--mc-sel-bg)}
.ft-bgs{display:grid;grid-template-columns:repeat(auto-fill,minmax(46px,1fr));gap:6px}
.ft-bgs button{padding:3px;min-height:46px;aspect-ratio:1;border-radius:var(--mc-r-sm);border:1.5px solid var(--mc-border);background:none;cursor:pointer}
.ft-bgs button canvas{width:100%;height:100%;border-radius:6px;display:block}
.ft-fx{display:flex;flex-direction:column;gap:6px}
.ft-chips{display:flex;flex-wrap:wrap;gap:6px}
.ft-chips button{min-height:40px;padding:6px 12px;border-radius:var(--mc-r-pill);border:1.5px solid var(--mc-border);background:var(--mc-surface-2);color:var(--mc-text);font:inherit;font-size:var(--mc-fs-sm);cursor:pointer}
.ft-fonts{margin-top:8px}
.ft-fonts button{font-size:16px}
.ft-txlist{margin-bottom:6px}
.ft-txlist [data-v]{max-width:150px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.ft-txin{width:100%;margin-top:6px}
.ft-range{display:grid;grid-template-columns:76px minmax(0,1fr) 46px;align-items:center;gap:8px;min-height:38px;font-size:var(--mc-fs-sm);color:var(--mc-muted)}
.ft-range input{width:100%;margin:0}
.ft-val{text-align:right;font-variant-numeric:tabular-nums;font-size:var(--mc-fs-xs);color:var(--mc-text)}
.ft-color{display:inline-flex;align-items:center;gap:6px;min-height:44px;padding:6px 10px 6px 7px;border-radius:var(--mc-r-pill);border:1px solid var(--mc-border);background:var(--mc-surface-2);color:var(--mc-text);font:inherit;font-size:var(--mc-fs-sm);cursor:pointer}
.ft-sw{width:28px;height:28px;border-radius:50%;border:2px solid rgba(255,255,255,.75);box-shadow:0 0 0 1px rgba(0,0,0,.35)}
.ft-pop{position:absolute;z-index:40;left:12px;right:12px;bottom:12px;padding:12px;border-radius:var(--mc-r-md);background:var(--mc-elevated);border:1px solid var(--mc-border-strong);box-shadow:var(--mc-shadow-3);display:flex;flex-direction:column;gap:10px}
.ft-popt{font-size:var(--mc-fs-sm);font-weight:600}
.ft-pal{display:grid;grid-template-columns:repeat(8,1fr);gap:6px}
.ft-pal button{aspect-ratio:1;min-height:36px;border-radius:50%;border:2px solid rgba(255,255,255,.35);cursor:pointer}
.ft-pal button[aria-pressed="true"]{border-color:var(--mc-gold);box-shadow:0 0 0 2px var(--mc-gold)}
.ft-native{display:flex;align-items:center;gap:10px;min-height:44px;font-size:var(--mc-fs-sm);cursor:pointer}
.ft-native input{width:44px;height:36px;padding:0;border:1px solid var(--mc-border);border-radius:8px;background:none;cursor:pointer}
.ft-check{margin:0 !important}
.ft-stks{display:grid;grid-template-columns:repeat(auto-fill,minmax(44px,1fr));gap:4px}
.ft-stk{min-height:44px;aspect-ratio:1;padding:2px;border-radius:var(--mc-r-sm);border:1px solid transparent;background:var(--mc-surface-2);font-size:24px;line-height:1;cursor:pointer;font-family:'Apple Color Emoji','Segoe UI Emoji','Noto Color Emoji',sans-serif}
.ft-stk:hover{border-color:var(--mc-border-strong)}
.ft-stk canvas{width:34px;height:34px}
.ft-selbox{margin-top:4px;padding:6px 10px 10px;border-radius:var(--mc-r-md);border:1px solid var(--mc-gold);background:var(--mc-sel-bg)}
.ft-have{display:flex;gap:6px;flex-wrap:wrap;margin-top:10px}
.ft-have span{font-size:var(--mc-fs-xs);padding:4px 10px;border-radius:var(--mc-r-pill);border:1px solid var(--mc-border);color:var(--mc-muted)}
.ft-have span.on{border-color:var(--mc-gold);color:var(--mc-text)}
.ft-scrim{position:fixed;inset:0;z-index:300;display:flex;align-items:center;justify-content:center;padding:20px;background:var(--mc-scrim)}
.ft-dlg{width:min(420px,100%);padding:20px;border-radius:var(--mc-r-lg);background:var(--mc-elevated);border:1px solid var(--mc-border-strong);box-shadow:var(--mc-shadow-3);color:var(--mc-text);font-family:var(--mc-font-ui)}
.ft-dlg h3{margin:0 0 6px;font-size:var(--mc-fs-lg)}
.ft-dlg p{margin:0 0 14px;color:var(--mc-muted);font-size:var(--mc-fs-sm)}
.ft-dlgin{width:100%;margin:6px 0 14px}
.ft-dlgbtns{display:flex;gap:8px;flex-wrap:wrap;justify-content:flex-end}
.ft-dlgbtns button{min-height:44px;padding:8px 16px}
/* editor: thumbnail rail · real-size frame · layers · tools */
.ft{position:relative}
.ft-body{flex:1 1 auto;min-height:0;display:grid;grid-template-columns:236px minmax(0,1fr) minmax(360px,400px);grid-template-rows:minmax(0,5fr) minmax(0,6fr);grid-template-areas:"rail stage tools" "layers stage tools";gap:12px}
.ft-rail{grid-area:rail;min-height:0;overflow:auto;display:flex;flex-direction:column;gap:6px;padding:8px;border-radius:var(--mc-r-lg);background:var(--mc-surface);border:1px solid var(--mc-border);overscroll-behavior:contain}
.ft-rhead{flex:none;display:flex;align-items:baseline;justify-content:space-between;gap:6px;font-size:var(--mc-fs-xs);color:var(--mc-muted);margin:2px 2px 0}
.ft-rhead b{font-weight:600;letter-spacing:.04em;color:var(--mc-gold)}
.ft-rlist{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:5px}
.ft-rbtn{width:100%;min-height:44px;display:flex;flex-direction:column;align-items:center;justify-content:flex-end;gap:3px;padding:6px 4px 4px;border-radius:var(--mc-r-sm);border:1.5px solid transparent;background:var(--mc-sunken);color:var(--mc-muted);font:inherit;font-size:11px;line-height:1.25;cursor:pointer}
.ft-rbtn canvas{display:block;width:auto;height:auto;max-width:100%;max-height:78px;border-radius:2px;box-shadow:0 2px 6px rgba(0,0,0,.16)}
.ft-rbtn span{max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ft-rbtn:hover{border-color:var(--mc-border-strong);color:var(--mc-text)}
.ft-rbtn:focus-visible{outline:2px solid var(--mc-focus);outline-offset:1px}
.ft-ritem.on .ft-rbtn{border-color:var(--mc-gold);color:var(--mc-text);background:var(--mc-sel-bg)}
.ft-ritem.draft .ft-rbtn{cursor:default}
.ft-racts{flex:none;margin-top:auto;padding-top:4px}
.ft-racts .ft-file{width:100%;display:flex;align-items:center;justify-content:center}
.ft-layers{grid-area:layers;min-height:0;display:flex;flex-direction:column;border-radius:var(--mc-r-lg);background:var(--mc-surface);border:1px solid var(--mc-border)}
.ft-lhead{flex:none;display:flex;align-items:center;justify-content:space-between;min-height:40px;padding:2px 4px 2px 12px;border-bottom:1px solid var(--mc-border)}
.ft-lhead h3{margin:0;display:flex;align-items:center;gap:6px;font-size:var(--mc-fs-sm);font-weight:600;font-family:var(--mc-font-ui)}
.ft-lhead small{color:var(--mc-muted);font-weight:normal;font-size:var(--mc-fs-xs)}
.ft-lclose{display:none !important;font-size:22px}
.ft-laylist{flex:1 1 auto;min-height:0;overflow:auto;list-style:none;margin:0;padding:4px;overscroll-behavior:contain}
.ft-lrow{display:flex;align-items:center;min-height:44px;border-radius:var(--mc-r-sm);border:1px solid transparent}
.ft-lrow + .ft-lrow{margin-top:1px}
.ft-lrow.on{background:var(--mc-sel-bg);border-color:var(--mc-gold)}
.ft-lrow.off .ft-lname{color:var(--mc-faint)}
.ft-lrow.fixed .ft-lname{color:var(--mc-muted)}
.ft-lrow.drag{opacity:.55}
.ft-lrow.drop-above{box-shadow:inset 0 3px 0 var(--mc-gold)}
.ft-lrow.drop-below{box-shadow:inset 0 -3px 0 var(--mc-gold)}
.ft-lgrip{flex:none;width:20px;height:44px;display:flex;align-items:center;justify-content:center;color:var(--mc-faint);cursor:grab;touch-action:none}
.ft-lgrip.none{cursor:default}
.ft-lgrip .ft-ico svg{width:16px;height:16px}
.ft-ibtn{flex:none;width:38px;height:44px;display:inline-flex;align-items:center;justify-content:center;padding:0;border:0;border-radius:var(--mc-r-sm);background:none;color:var(--mc-muted);cursor:pointer}
.ft-ibtn:hover:not(:disabled){color:var(--mc-text);background:var(--mc-surface-2)}
.ft-ibtn:disabled{opacity:.32;cursor:default}
span.ft-ibtn{cursor:default}
.ft-ibtn.none{visibility:hidden}
.ft-ibtn.fixed{opacity:.45}
.ft-ibtn:focus-visible,.ft-lname:focus-visible,.ft-zlab:focus-visible{outline:2px solid var(--mc-focus);outline-offset:-2px}
.ft-llock.on{color:var(--mc-gold)}
.ft-lname{flex:1 1 auto;min-width:0;min-height:44px;display:flex;align-items:center;gap:8px;padding:0 6px;border:0;border-radius:var(--mc-r-sm);background:none;color:var(--mc-text);font:inherit;font-size:var(--mc-fs-sm);text-align:left;cursor:pointer}
.ft-lname .ft-ico{color:var(--mc-muted);flex:none}
.ft-lname .ft-ico svg{width:18px;height:18px}
.ft-lnm{min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ft-lacts{flex:none;display:flex;align-items:center;gap:2px;padding:2px 6px;border-top:1px solid var(--mc-border)}
.ft-lprops{display:none !important;margin-left:auto}
.ft-stage{grid-area:stage}
.ft-tools{grid-area:tools}
.ft-stagebar{row-gap:6px}
.ft-sbr{margin-left:auto;display:flex;align-items:center;gap:6px;flex-wrap:wrap;justify-content:flex-end}
.ft-zoom{display:flex;align-items:center;border:1px solid var(--mc-border);border-radius:var(--mc-r-sm);background:var(--mc-surface)}
.ft-zlab{min-width:74px;min-height:44px;padding:0 4px;border:0;background:none;color:var(--mc-text);font:inherit;font-size:var(--mc-fs-xs);font-variant-numeric:tabular-nums;cursor:pointer}
.ft-z11{min-height:34px !important;padding:2px 8px !important;margin:0 5px 0 2px;font-size:var(--mc-fs-xs) !important}
.ft-hist{display:flex;gap:4px}
.ft-undo,.ft-redo{display:inline-flex;align-items:center;justify-content:center;gap:4px}
.ft-redo{padding:8px 10px}
.ft-laybtn{display:none !important;align-items:center;gap:4px}
.ft-laywrap{position:relative;display:none}
.ft-laywrap .ft-menu{top:50px;left:0;right:auto;bottom:auto}
.ft-sfoot{flex:none;display:flex;align-items:center;justify-content:space-between;gap:8px}
.ft-sfoot .ft-hint{flex:1 1 auto;text-align:left}
.ft-laybtn[aria-pressed="true"]{border-color:var(--mc-gold);color:var(--mc-gold)}
.ft-cwrap{position:relative}
.ft-cwrap.ft-zoomed{display:block;overflow:auto;touch-action:none}
.ft-cwrap.ft-zoomed .ft-canvas{max-width:none;max-height:none;margin:4px auto}
.ft-saves{position:relative}
.ft-pngbox{position:relative}
.ft-png{display:inline-flex;align-items:center;gap:6px}
.ft-pngbox .ft-menu{top:50px;bottom:auto;right:0;min-width:220px}
.ft.ft-drop::after{content:attr(data-drop);position:absolute;inset:0;z-index:50;display:flex;align-items:center;justify-content:center;border:2px dashed var(--mc-gold);border-radius:var(--mc-r-lg);background:var(--mc-scrim);color:var(--mc-text);font-size:var(--mc-fs-md);pointer-events:none}
/* iPad and small laptops: thumbnails in a row on top; layers over the tools */
@media (max-width:1099px){
  .ft-stagebar > .ft-lay,.ft-stagebar > .ft-cnt{display:none}
  .ft-laywrap{display:block}
  .ft-hint{display:none}
  .ft-sfoot{justify-content:flex-end}
  .ft-body{grid-template-columns:minmax(0,1fr) minmax(320px,360px);grid-template-rows:auto minmax(0,2fr) minmax(0,3fr);grid-template-areas:"rail rail" "stage layers" "stage tools";gap:10px}
  .ft-rail{flex-direction:row;align-items:stretch;overflow-x:auto;overflow-y:hidden;padding:6px;gap:8px}
  .ft-rhead{flex-direction:column;justify-content:center;align-items:flex-start;margin:0 0 0 2px;min-width:44px}
  .ft-rlist{display:flex;gap:6px}
  .ft-rlist li{flex:none;width:72px}
  .ft-rbtn canvas{max-height:52px}
  .ft-racts{margin:0 0 0 auto;padding:0;display:flex;align-items:center}
  .ft-racts .ft-file{white-space:nowrap}
  .ft-groups button{font-size:11px}
  .ft-range{grid-template-columns:64px minmax(0,1fr) 42px}
  .ft-tiles{grid-template-columns:repeat(6,minmax(0,1fr))}
}
@media (max-width:1199px){ .ft-undo .lg{display:none} }
@media (max-width:860px){ .ft-savenew .lg{display:none} .ft-savenew .sm{display:inline} .ft-png .lg{display:none} .ft-z11{display:none} }
/* phones: thumbnails, then the frame; tools (or layers) in a bottom sheet */
@media (max-width:699px){
  .ft-top{gap:6px;margin-bottom:6px}
  .ft-back .lg,.ft-cancel{display:none}
  .ft-back{padding:0 10px}
  .ft-dirty{display:none}
  .ft-name{font-size:var(--mc-fs-md) !important}
  .ft-saves .primary{padding:8px 16px}
  .ft-png{padding:8px 10px}
  /* one row: 모양 · thumbnails · 레이어, then the frame */
  .ft-body{display:grid;grid-template-columns:auto minmax(0,1fr) auto;grid-template-rows:auto auto minmax(0,1fr);grid-template-areas:"lay rail lb" "ph ph ph" "cv cv cv";gap:6px}
  .ft-stage,.ft-stagebar,.ft-sbr{display:contents}
  .ft-laywrap{grid-area:lay;align-self:center}
  .ft-laymenu{padding:8px 10px !important;white-space:nowrap}
  .ft-photos{grid-area:ph}
  .ft-laybtn{grid-area:lb;align-self:center}
  .ft-cwrap{grid-area:cv;min-height:0;border-radius:var(--mc-r-lg);background:var(--mc-sunken);border:1px solid var(--mc-border)}
  .ft-edit{height:calc(var(--ft-h) - var(--ft-sheet,calc(40*var(--vh,1vh))));min-height:220px}
  .ft-rail{flex:none;padding:3px 4px;border-radius:var(--mc-r-md)}
  .ft-rhead{display:none}
  .ft-rlist li{width:44px}
  .ft-rbtn{padding:3px 2px;gap:1px;font-size:10px}
  .ft-rbtn canvas{max-height:36px}
  .ft-rbtn span{display:none}
  .ft-racts .ft-file{min-height:44px;padding:4px 10px}
  .ft-stage{flex:1 1 auto;min-height:0;padding:6px;gap:6px}
  .ft-stagebar{gap:6px}
  .ft-stagebar .ft-lay{flex:1 1 auto}
  .ft-sfoot{display:none}
  .ft-laybtn{display:inline-flex !important}
  .ft-hint{display:none}
  .ft-tools,.ft-layers{position:fixed;left:0;right:0;bottom:0;z-index:14;height:var(--ft-sheet,calc(40*var(--vh,1vh)));border-radius:var(--mc-r-xl) var(--mc-r-xl) 0 0;padding-bottom:env(safe-area-inset-bottom,0px);background:var(--mc-elevated);box-shadow:var(--mc-shadow-3)}
  body.mc-tabs .ft-tools,body.mc-tabs .ft-layers{bottom:calc(var(--mc-tabbar-h) + env(safe-area-inset-bottom,0px))}
  .ft-layers{z-index:15;display:none}
  .ft.ft-showlayers .ft-layers{display:flex}
  .ft-lclose,.ft-lprops{display:inline-flex !important}
  .ft-handle{display:flex;justify-content:center;align-items:center;flex:none;height:22px;min-height:22px;border:0;background:none;cursor:pointer;width:100%}
  .ft-handle span{width:44px;height:5px;border-radius:3px;background:var(--mc-border-strong)}
  .ft.ft-sheetmin{--ft-sheet:104px}
  .ft.ft-sheetmin .ft-panel{display:none}
  .ft-groups{padding:2px 6px 6px}
  .ft-groups button{min-height:50px;font-size:10.5px}
  .ft-cards{grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:10px}
  .ft-thumb{height:170px}
  .ft-gact .ft-lay{min-width:0;flex:1 1 100%}
}
@media (max-width:379px){ .ft-redo{display:none} .ft-laybtn span:not(.ft-ico){display:none} .ft-laybtn{padding:8px 10px} }
@media (prefers-reduced-motion: reduce){ .ft-card.ft-flash{animation:none;outline:2px solid var(--mc-gold)} }
`;
  (document.head || document.body).appendChild(st);
}

const api = {mount, unmount, open, openImage, importFile:importAny, mode:() => (mode === 'edit' && E ? 'edit' : 'grid'), dirty:() => isDirty(), onShoot:null,
  _t:{T, get E() { return E; }, save, leave, undo, redo, setGroup, applyTheme, setEdition, setBg, addPin, hitPin, sampleImages, readDraft, render, isDirty, ask,
    selKey, selectKey, buildLayers, showLayers, setZoom, savePng, startFrom}};
MC.frameTab = api;
MC.onReady(() => { ensure(); try { MC._studio && MC._studio.syncFtLinks && MC._studio.syncFtLinks(); } catch (e) {} });
})();
