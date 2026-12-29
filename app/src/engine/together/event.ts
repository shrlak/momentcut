// 🔒 행사 모드 + 이어서 하기 (crash recovery) + 인쇄 (4×6, strip ×2) — port of js/event.js without the DOM.
// Same storage: localStorage 'momentcut:event' {on, hash ('sha256:…' of 'momentcut-event:'+PIN, 'fnv:' fallback), idle 30|60|120,
// lock, edition, cfg, ts}; IndexedDB 'momentcut' store 'recovery' (keys 'meta', 'shot:<i>' JPEG blobs, 3 h).
// The guards the live module put on DOM buttons are route guards here: in 행사 모드 only the shooting screens open
// (/start /frame /shoot /select /edit); 홈 / logo / tabs ask the admin PIN and start over for the next guest.
import { MC, state, store, toast, t, navigate, currentRoute, requirePro, core, bump, Cam, isDemo, exportCanvas } from './common';
import { setEdition } from '../index';

const LS_KEY = 'momentcut:event';
const HAS_IDB = typeof indexedDB !== 'undefined' && !!indexedDB;
const now = () => Date.now();
const clone = (o: any) => JSON.parse(JSON.stringify(o));
const NSHOTS = () => core.shotCount() || 8;
const NPICK = () => { try { return core.photoCount(); } catch (e) { return 4; } };
const MAXSHOTS = () => { const p = core.SHOT_PLAN; return Math.max(NSHOTS(), ...(p && typeof p === 'object' ? Object.values(p).filter((v: any) => Number.isInteger(v) && v > 0 && v <= 40) as number[] : [])); };
export const digits4 = (v: string) => /^\d{4}$/.test(v || '');
const GUEST_ROUTES = new Set(['/start', '/frame', '/shoot', '/select', '/edit']);

/* ---------- PIN ---------- */
export async function hashPin(pin: string, alg?: string) {
  const s = 'momentcut-event:' + pin;
  if (alg !== 'fnv') {
    try { const c = crypto; if (c && c.subtle && typeof TextEncoder !== 'undefined') { const b = await c.subtle.digest('SHA-256', new TextEncoder().encode(s)); return 'sha256:' + [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, '0')).join(''); } } catch (e) { /* fall back */ }
  }
  let x = 0x811c9dc5; for (let i = 0; i < s.length; i++) { x ^= s.charCodeAt(i); x = Math.imul(x, 16777619); }
  return 'fnv:' + (x >>> 0).toString(16);
}
let wrong = 0, lockUntil = 0;
export async function checkPin(pin: string) {
  if (now() < lockUntil) return 'locked';
  const stored = ev.hash || '';
  const got = await hashPin(pin, stored.startsWith('fnv:') ? 'fnv' : 'sha');
  if (got === stored) { wrong = 0; return 'ok'; }
  if (++wrong >= 5) { wrong = 0; lockUntil = now() + 30000; return 'locked'; }
  return 'bad';
}

/* ---------- state ---------- */
type Ev = { on: boolean; idle: number; lock: boolean; hash?: string; edition?: string; cfg?: any; ts?: number };
function loadEv() { try { return JSON.parse(localStorage.getItem(LS_KEY) || 'null'); } catch (e) { return null; } }
function saveEv() { try { localStorage.setItem(LS_KEY, JSON.stringify(ev)); } catch (e) { /* ignore */ } }
let ev: Ev = Object.assign({ on: false, idle: 60, lock: false }, loadEv() || {});
if (![30, 60, 120].includes(+ev.idle)) ev.idle = 60;
if (ev.on && !ev.hash) ev.on = false;
export const isOn = () => !!ev.on;
export const options = () => ({ on: !!ev.on, idle: +ev.idle || 60, lock: !!ev.lock });

export type PinAsk = { title: string; desc: string; resolve: (ok: boolean) => void };
export const evui = store({
  on: !!ev.on, setup: null as null | { lock: boolean }, pin: null as null | PinAsk, over: 0,
  recovery: null as null | { n: number; mins: number; data: any },
});
const sync = () => { evui.on = !!ev.on; evui.emit(); };
let lockedBg: any = null, lastInput = now(), doneAt = 0, qrWasOpen = false, tickTimer: any = null, overTimer: any = null;

function applyEvent() {
  const on = !!ev.on;
  document.body.classList.toggle('mc-event', on);
  document.body.classList.toggle('mc-lock', on && !!ev.lock);
  if (on) { lastInput = now(); doneAt = 0; if (!tickTimer) tickTimer = setInterval(tick, 1000); }
  else { hideOver(); if (tickTimer) { clearInterval(tickTimer); tickTimer = null; } }
  sync();
}
function applyLockedCfg() {
  if (!(ev.on && ev.lock && ev.cfg)) return;
  const st = state; st.cfg = clone(ev.cfg);
  if (st.cfg.bg === 'image') {
    if (lockedBg) st.bgImg = lockedBg;
    else { const P = core.PRESETS.find((p: any) => p.id === st.cfg.preset) || core.PRESETS.find((p: any) => p.id === core.ED[st.edition].first); if (P) st.cfg.bg = P.bg; }
  }
  try { core.savePrefs(); bump(); } catch (e) { /* ignore */ }
}
/** 함께 › 행사 모드 / the 설정 page: open the setup (paid) or, when on, ask the PIN to turn it off. */
export function open(o?: { lock?: boolean }) { return ev.on ? onBadge() : onEntry(o); }
export async function onEntry(o?: { lock?: boolean }) { if (!(await requirePro('event'))) return; evui.setup = { lock: o && o.lock != null ? !!o.lock : !!ev.lock }; evui.emit(); }
export function closeSetup() { evui.setup = null; evui.emit(); }
/** The setup dialog's 행사 모드 켜기: returns an error text or ''. */
export async function enable(p1: string, p2: string, idle: number, lock: boolean): Promise<string> {
  if (!digits4(p1)) return 'PIN 4자리를 숫자로 넣어 주세요';
  if (p1 !== p2) return '두 PIN이 달라요';
  const st = state;
  ev = { on: true, hash: await hashPin(p1), idle, lock: !!lock, edition: st.edition, cfg: lock ? clone(st.cfg) : null, ts: now() };
  lockedBg = st.bgImg || null;
  saveEv(); closeSetup(); applyEvent(); blockBack();
  toast(ev.lock ? '행사 모드를 켰어요. 시작하면 바로 촬영해요' : '행사 모드를 켰어요');
  if (!GUEST_ROUTES.has(currentRoute())) navigate('/start');   // js/shell.js: guests start at the intro
  return '';
}
export function askPin(title: string, desc: string) {
  return new Promise<boolean>((resolve) => { evui.pin = { title, desc, resolve: (ok) => { evui.pin = null; evui.emit(); resolve(ok); } }; evui.emit(); });
}
export async function onBadge() {
  if (!ev.on) return;
  if (!(await askPin('행사 모드를 끌까요?', '관리자 PIN을 넣어 주세요.'))) return;
  ev = { on: false, idle: ev.idle, lock: ev.lock }; saveEv(); applyEvent(); toast('행사 모드를 껐어요');
}
/** Reset for the next guest. The camera stream stays open so the next start is fast. */
export function resetSession() {
  hideOver();
  try { Cam.cancelShooting(); } catch (e) { /* ignore */ }
  if (ev.edition && state.edition !== ev.edition) { try { setEdition(ev.edition); } catch (e) { /* ignore */ } }
  try { Cam.resetShots(); } catch (e) { /* ignore */ }
  state.stickers = []; state.history = []; state.active = -1; state.orderPick = -1;
  applyLockedCfg();
  doneAt = 0; qrWasOpen = false; lastInput = now();
  allowNav = true; navigate('/start'); allowNav = false; bump();
}
function showOver() {
  evui.over = 10; evui.emit();
  clearInterval(overTimer);
  overTimer = setInterval(() => { evui.over--; evui.emit(); if (evui.over <= 0) resetSession(); }, 1000);
}
export function hideOver() { clearInterval(overTimer); overTimer = null; if (evui.over) { evui.over = 0; evui.emit(); } }
export function more() { hideOver(); doneAt = 0; lastInput = now(); }
const modalsOpen = () => !!document.querySelector('[role="dialog"][aria-modal="true"]');
function tick() {
  if (!ev.on || evui.over) return;
  const tm = now();
  const qrOpen = !!document.querySelector('[role="dialog"][aria-modal="true"] canvas');   // the editor's QR sheet
  if (qrOpen || modalsOpen() || evui.pin || evui.setup) { qrWasOpen = qrWasOpen || qrOpen; lastInput = tm; return; }
  if (qrWasOpen) { qrWasOpen = false; doneAt = tm; }
  const r = currentRoute(); if (!(r === '/select' || r === '/edit')) return;
  if (state.shooting) { lastInput = tm; return; }
  const idle = (+ev.idle || 60) * 1000, limit = doneAt ? Math.min(20000, idle) : idle;
  if (tm - Math.max(lastInput, doneAt) >= limit) showOver();
}
let backBlocked = false;
function blockBack() {
  try {
    if (!history.pushState || backBlocked) return; backBlocked = true;
    history.pushState({ mcev: 1 }, '', location.href);
    addEventListener('popstate', () => { if (!ev.on) return; history.pushState({ mcev: 1 }, '', location.href); toast('행사 모드에서는 뒤로 갈 수 없어요'); });
  } catch (e) { /* ignore */ }
}
/* ---- route guard (the live module stopped clicks on #home, #edBtn, the tab bar…) ---- */
let lastRoute = currentRoute(), allowNav = false, asking = false;
addEventListener('hashchange', () => {
  const r = currentRoute(), from = lastRoute;
  if (!ev.on || allowNav || r === from) { lastRoute = r; return; }
  if (ev.lock && r === '/frame' && from === '/start') { lastRoute = '/shoot'; navigate('/shoot', true); goShootNow(); return; }   // 프레임 고정: start → camera
  if (GUEST_ROUTES.has(r)) { lastRoute = r; return; }
  // 홈 / logo / tabs / 설정…: stay; from a session screen ask the PIN and start over
  history.replaceState(history.state, '', '#' + from); lastRoute = from;
  window.dispatchEvent(new HashChangeEvent('hashchange'));
  if (from === '/start' || asking) return;
  asking = true;
  askPin('처음 화면으로 갈까요?', '찍은 사진이 사라져요. 관리자 PIN을 넣어 주세요.').then((ok) => { asking = false; if (ok) resetSession(); });
});
function goShootNow() { if (!state.stream) Cam.openCamera(isDemo()).then(() => bump()); }
// activity marks, the "done" moments (save / copy / print / video in the editor)
['pointerdown', 'keydown', 'wheel', 'touchstart', 'input'].forEach((ty) => addEventListener(ty, () => { lastInput = now(); }, { capture: true, passive: true }));
addEventListener('click', (e) => {
  const b = e.target && (e.target as HTMLElement).closest ? (e.target as HTMLElement).closest('button') : null;
  if (b && currentRoute() === '/edit' && /저장|복사|인쇄|영상|Save|Copy|Print|Video/i.test(b.textContent || '')) doneAt = now();
}, true);
addEventListener('beforeunload', (e) => { if (ev.on) { e.preventDefault(); (e as any).returnValue = ''; } });
addEventListener('afterprint', () => { doneAt = now(); lastInput = now(); });
core.MC.hooks.onShow.push((id: string) => {
  if (ev.on && id === 's-edition') Promise.resolve().then(() => { try { setEdition(ev.edition || 'xmas'); applyLockedCfg(); } catch (e) { /* ignore */ } });
  if (id === 's-intro' || id === 's-cam') hideOver();
});

/* ================= 이어서 하기 (IndexedDB) ================= */
const DB = 'momentcut', STORE = 'recovery', MAX_AGE = 3 * 3600 * 1000;
let dbp: Promise<IDBDatabase | null> | null = null, gen = 0, restored = false, cont = false, opening = false, hasData = false, lastMeta = '';
function openDb(version?: number) {
  return new Promise<IDBDatabase | null>((res) => {
    let r: IDBOpenDBRequest; try { r = version ? indexedDB.open(DB, version) : indexedDB.open(DB); } catch (e) { res(null); return; }
    r.onupgradeneeded = () => { const d = r.result; if (!d.objectStoreNames.contains(STORE)) d.createObjectStore(STORE); };
    r.onsuccess = () => res(r.result); r.onerror = () => res(null);
  });
}
function db() {
  if (!HAS_IDB) return null;
  if (!dbp) dbp = openDb().then(async (d) => {
    if (d && !d.objectStoreNames.contains(STORE)) { const v = d.version + 1; d.close(); d = await openDb(v); }
    if (d) d.onversionchange = () => { try { d!.close(); } catch (e) { /* ignore */ } dbp = null; };
    return d;
  }).catch(() => null);
  return dbp;
}
function tx(mode: IDBTransactionMode, fn: (s: IDBObjectStore) => any): Promise<any> {
  const p = db(); if (!p) return Promise.resolve(null);
  return p.then((d) => d && new Promise((res) => {
    let tr: IDBTransaction; try { tr = d.transaction(STORE, mode); } catch (e) { res(null); return; }
    const out = fn(tr.objectStore(STORE)); tr.oncomplete = () => res(out); tr.onerror = tr.onabort = () => res(null);
  }));
}
function meta() { const st = state; return { v: 1, ts: now(), edition: st.edition, cfg: clone(st.cfg), selected: (st.selected || []).slice(), stickers: clone(st.stickers || []), n: st.shots.length }; }
const sigOf = (m: any) => JSON.stringify([m.cfg, m.selected, m.stickers, m.n]);
function saveShot(i: number, c: HTMLCanvasElement) {
  if (!HAS_IDB || !c || !c.toBlob) return;
  const g = gen;
  try { c.toBlob((b) => { if (!b || g !== gen) return; const m = meta(); lastMeta = sigOf(m); tx('readwrite', (s) => { s.put(b, 'shot:' + i); s.put(m, 'meta'); }).then(() => { if (g === gen) hasData = true; }); }, 'image/jpeg', 0.9); } catch (e) { /* ignore */ }
}
function saveMeta() {
  if (!HAS_IDB || !hasData || !state.shots.length) return;
  const m = meta(), sig = sigOf(m); if (sig === lastMeta) return; lastMeta = sig;
  const g = gen; tx('readwrite', (s) => { if (g === gen) s.put(m, 'meta'); });
}
export function clearRecovery() { gen++; hasData = false; lastMeta = ''; if (HAS_IDB) tx('readwrite', (s) => { s.clear(); }); }
function readRecovery() {
  return tx('readonly', (s) => {
    const o: any = { meta: null, blobs: [] };
    const rm = s.get('meta'); rm.onsuccess = () => { o.meta = rm.result || null; };
    for (let i = 0; i < MAXSHOTS(); i++) { const r = s.get('shot:' + i); r.onsuccess = () => { o.blobs[i] = r.result || null; }; }
    return o;
  });
}
const countShots = (blobs: any[]) => { let n = 0; while (n < blobs.length && blobs[n]) n++; return n; };
function blobToCanvas(b: Blob): Promise<HTMLCanvasElement | null> {
  const draw = (img: any, w: number, hh: number) => { const c = document.createElement('canvas'); c.width = w; c.height = hh; c.getContext('2d')!.drawImage(img, 0, 0, w, hh); return c; };
  if (typeof createImageBitmap === 'function') return createImageBitmap(b).then((bm) => { const c = draw(bm, bm.width, bm.height); try { bm.close(); } catch (e) { /* ignore */ } return c; }).catch(() => null);
  return new Promise((res) => { const u = URL.createObjectURL(b), im = new Image(); im.onload = () => { const c = draw(im, im.naturalWidth || im.width, im.naturalHeight || im.height); URL.revokeObjectURL(u); res(c); }; im.onerror = () => { URL.revokeObjectURL(u); res(null); }; im.src = u; });
}
core.MC.hooks.afterShot.push((i: number, c: HTMLCanvasElement) => saveShot(i, c));
core.MC.hooks.onReset.push(() => { clearRecovery(); restored = false; cont = false; });
core.MC.hooks.onShow.push((id: string) => {
  if (id === 's-select' || id === 's-edit') saveMeta();
  if (id === 's-cam' && restored && !state.stream && !opening) {
    opening = true;
    Promise.resolve().then(() => Cam.openCamera(isDemo())).catch(() => {}).then(() => { opening = false; bump(); if (cont && currentRoute() === '/shoot') contLabel(); });
  }
  if (cont) {
    if (id === 's-select' && state.shots.length < NSHOTS()) Promise.resolve().then(nextCont);
    else if (id === 's-select') { cont = false; toast(t(NSHOTS() + '장을 다 찍었어요. ' + NPICK() + '장을 골라요')); }
    else if (id !== 's-cam') cont = false;
  }
});
function contLabel() { const n = state.shots.length; Cam.live.label = t(`${n + 1} / ${NSHOTS()} · 이어서 찍어요`); bump(); }
function nextCont() {
  if (!cont || state.shooting) return;
  state.retake = state.shots.length;   // the camera's one-shot path fills this index, then opens the select screen
  navigate('/shoot'); setTimeout(contLabel, 60); bump();
}
async function restore(data: any) {
  const blobs = data.blobs.slice(0, countShots(data.blobs));
  const ed = core.edOk(data.meta.edition);
  try { Cam.cancelShooting(); } catch (e) { /* ignore */ }
  setEdition(ed);
  const canvases: HTMLCanvasElement[] = [];
  for (const b of blobs) { const c = await blobToCanvas(b); if (!c) break; canvases.push(c); }
  if (!canvases.length) { toast('사진을 불러오지 못했어요'); clearRecovery(); return; }
  const st = state, m = data.meta, n = canvases.length;
  if (m.cfg && typeof m.cfg === 'object') {
    st.cfg = Object.assign({}, st.cfg, m.cfg, { edition: ed });
    if (!Array.isArray(st.cfg.top)) st.cfg.top = [];
    if (st.cfg.bg === 'image') { const P = core.PRESETS.find((p: any) => p.id === st.cfg.preset) || core.PRESETS.find((p: any) => p.id === core.ED[ed].first); if (P) st.cfg.bg = P.bg; }
  }
  st.bgImg = null; st.retake = -1; st.videoBlob = null; st.shots = canvases;
  if (!core.isLayout(st.cfg.layout)) st.cfg.layout = 'strip';
  for (let i = 0; i < Math.max(n, NSHOTS()); i++) { try { core.clearCacheFor(i); } catch (e) { /* ignore */ } }
  st.selected = (Array.isArray(m.selected) ? m.selected : []).filter((i: any) => Number.isInteger(i) && i < n).slice(0, NPICK());
  st.stickers = Array.isArray(m.stickers) ? m.stickers : []; st.history = []; st.active = -1;
  hasData = true; restored = true;
  try { core.savePrefs(); } catch (e) { /* ignore */ }
  bump();
  if (n >= NPICK()) { navigate('/select'); toast(n < NSHOTS() ? t(`${n}장을 불러왔어요. ${NPICK()}장을 골라요`) : '찍던 사진을 불러왔어요'); }
  else { cont = true; nextCont(); toast(t(`${n}장을 불러왔어요. 이어서 찍어요`)); }
}
let autoClose: any = null;
export function recoveryGo() { const r = evui.recovery; clearTimeout(autoClose); evui.recovery = null; evui.emit(); if (r) restore(r.data).catch((e) => { console.warn(e); toast('사진을 불러오지 못했어요'); }); }
export function recoveryDrop() { clearTimeout(autoClose); evui.recovery = null; evui.emit(); clearRecovery(); toast('남은 사진을 지웠어요'); }
function offerRecovery(data: any) {
  const n = countShots(data.blobs), mins = Math.max(1, Math.round((now() - data.meta.ts) / 60000));
  evui.recovery = { n, mins, data }; evui.emit();
  if (ev.on) autoClose = setTimeout(() => { evui.recovery = null; evui.emit(); }, 60000);
}
async function checkRecovery() {
  if (!HAS_IDB) return;
  const q = new URLSearchParams(location.search);
  if (q.has('get') || q.has('join') || q.has('duo') || q.has('remote') || q.has('relay') || q.has('album') || q.has('msg')) return;
  const data = await readRecovery();
  if (!data || !data.meta) return;
  const n = countShots(data.blobs);
  if (!(now() - (+data.meta.ts || 0) < MAX_AGE) || n < 1) { clearRecovery(); return; }
  if (state.shots.length) return;
  hasData = true; offerRecovery(data);
}

/* ================= 인쇄 ================= */
let printAt = 0, printCss: HTMLStyleElement | null = null, printBox: HTMLDivElement | null = null;
function setPrintPage(size: string) {
  if (printCss) printCss.remove();
  printCss = document.createElement('style'); printCss.id = 'mcev-print';
  printCss.textContent = `@page{size:${size};margin:0}
@media print{body>*:not(.mcev-print-area){display:none!important}
.mcev-print-area{display:flex!important;width:100vw;height:100vh;align-items:center;justify-content:center;overflow:hidden;break-inside:avoid;page-break-inside:avoid}
.mcev-print-area img{width:100%!important;height:100%!important;max-width:none!important;max-height:none!important;object-fit:contain}}
@media screen{.mcev-print-area{display:none}}`;
  document.head.appendChild(printCss);
}
/** The live app's 인쇄 (every print, not only in 행사 모드): a 4×6 sheet; a 세로 strip twice side by side. */
export function printPhoto() {
  toast('인쇄 창을 여는 중이에요');
  const tm = now(); if (tm - printAt < 6000) return; printAt = tm;
  let c: HTMLCanvasElement; try { c = exportCanvas(); } catch (e) { toast('인쇄할 사진을 만들지 못했어요'); return; }
  let out = c, size = '4in 6in';
  if (state.cfg.layout === 'strip') {
    const d = document.createElement('canvas'); d.width = c.width * 2; d.height = c.height;
    const x = d.getContext('2d')!; x.fillStyle = '#fff'; x.fillRect(0, 0, d.width, d.height); x.drawImage(c, 0, 0); x.drawImage(c, c.width, 0); out = d;
  } else if (c.width > c.height) size = '6in 4in';
  setPrintPage(size);
  if (!printBox) { printBox = document.createElement('div'); printBox.className = 'mcev-print-area'; printBox.appendChild(document.createElement('img')); document.body.appendChild(printBox); }
  const im = printBox.firstChild as HTMLImageElement;
  im.onload = () => { im.onload = null; setTimeout(() => { try { window.print(); } catch (e) { toast('인쇄를 시작하지 못했어요'); } }, 60); };
  im.src = out.toDataURL('image/png');
  try { const L = MC().library; if (L && typeof L.captureNow === 'function') setTimeout(() => L.captureNow('print'), 700); } catch (e) { /* ignore */ }
  return { canvas: out, size };
}
addEventListener('afterprint', () => { setTimeout(() => { if (printCss) { printCss.remove(); printCss = null; } }, 300); });

/* ================= start ================= */
let started = false;
export function startEvent() {
  if (started) return; started = true;
  const M = MC(); M._printImgCore = M.printImg; M.printImg = printPhoto;
  const q = new URLSearchParams(location.search), away = q.has('get') || q.has('join') || q.has('duo');
  if (ev.on && !away) { try { setEdition(ev.edition || 'xmas'); applyLockedCfg(); } catch (e) { /* ignore */ } blockBack(); if (!GUEST_ROUTES.has(currentRoute())) { allowNav = true; navigate('/start', true); allowNav = false; } }
  applyEvent();
  setInterval(() => { if (currentRoute() === '/edit') saveMeta(); }, 10000);
  addEventListener('pagehide', saveMeta);
  checkRecovery().catch((e) => console.warn('recovery', e));
}
export const _t = { printPhoto, restore, offerRecovery, tick, hashPin, checkPin, ev: () => ev, setEv: (o: Ev) => { ev = o; applyEvent(); } };
