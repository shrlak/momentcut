// 프레임 탭 state: the 내 프레임 grid and the frame editor session — a port of js/frametab.js without its DOM.
// The editor works on its own draft cfg (studio.js edit ops with the draft target T), so the cfg used for the next shoot
// changes only on 저장 of the frame that is in use, or on 이 프레임으로 찍기. The draft is kept in localStorage
// ('momentcut:frametab:draft', same record as the live app), so a reload or a tab switch never loses it.
// Screens re-render through useFT(); every change calls fire().
import { useSyncExternalStore } from 'react';
import * as core from '../legacy/core.js';
import { state } from '../store';
import { navigate, currentRoute } from '../../router';
import { toast as rawToast } from '../../components/Toast';
import { t } from '../i18n';
import { ask, askText } from './dialog';
import {
  studio, clone, clamp, lum, edOk, layoutOf, LAYS, layN, liveLayout, sampleImages, mineAvailable,
  frameFree, frameGate, frameClaim, type FrameRec, MC,
} from './studio';

export const DRAFT_KEY = 'momentcut:frametab:draft';
const PREF_KEY = 'momentcut:frametab:v1';
export const GROUPS: [string, string][] = [['theme', '테마'], ['bg', '배경·색'], ['slot', '사진 칸'], ['text', '글자'], ['sticker', '스티커'], ['logo', '로고'], ['art', '그림']];
export const PALETTE = ['#ffffff', '#f7f1e6', '#ffd6e0', '#f6e2b6', '#cfe8d4', '#c9dcef', '#b9a6e8', '#f2c14e', '#e8456b', '#c0283a', '#1f7048', '#2257b0', '#5a2558', '#3b4a66', '#1a1a1a', '#000000'];
const toast = (s: string) => rawToast(t(s));

export type Sel = { kind: 'text'; id: string } | { kind: 'pin'; i: number } | { kind: 'layer'; key: string } | null;
export interface Session {
  id: string | null; name: string; cfg: any; baseSig: string; baseName: string; baseOv: string[]; hold: Set<string>;
  undo: string[]; redo: string[]; histAt: number; sel: Sel; zoom: number; fit?: number;
  group: string; sub: { text: string; sticker: string; pal?: string }; photos: 'sample' | 'mine'; fresh: boolean; defName?: string;
}

/* ---------- store ---------- */
let E: Session | null = null;
let mode: 'grid' | 'edit' = 'grid';
let gridLay: string | null = null;
let ver = 0, drawVer = 0;
const subs = new Set<() => void>();
export function fire(draw = true) { ver++; if (draw) drawVer++; subs.forEach((f) => { try { f(); } catch (e) { console.warn(e); } }); }
let soonT: ReturnType<typeof setTimeout> | 0 = 0;
function fireSoon() { if (soonT) return; soonT = setTimeout(() => { soonT = 0; fire(); }, 16); }
export function useFT() { useSyncExternalStore((f) => { subs.add(f); return () => { subs.delete(f); }; }, () => ver); return E; }
export const session = () => E;
export const getMode = () => (mode === 'edit' && E ? 'edit' : 'grid');
export const drawVersion = () => drawVer;
export const getGridLay = () => gridLay || liveLayout();
export function setGridLay(v: string) { gridLay = v; fire(); }
const prefs: { group?: string } = (() => { try { return JSON.parse(localStorage.getItem(PREF_KEY) || '{}') || {}; } catch (e) { return {}; } })();
function savePrefs() { try { localStorage.setItem(PREF_KEY, JSON.stringify(prefs)); } catch (e) { /* */ } }
const S = () => studio()!;

// the editor lives at #/frames/studio, the grid at #/frames. cameFrom(): the route before the current one (back button).
let prevRoute = currentRoute(), lastRoute = '';
export function noteRoute(r = currentRoute()) { if (r !== prevRoute) { lastRoute = prevRoute; prevRoute = r; } }
window.addEventListener('hashchange', () => noteRoute());
export const cameFrom = () => lastRoute;
function show(m: 'grid' | 'edit') {
  mode = m;
  const r = currentRoute();
  if (m === 'edit' && r !== '/frames/studio') navigate('/frames/studio');
  else if (m === 'grid' && r === '/frames/studio') { navigate('/frames', true); lastRoute = ''; prevRoute = '/frames'; }
  fire();
}

/* ---------- draft target for studio.js ops ---------- */
export const T: any = {
  get cfg() { return E ? E.cfg : {}; },
  get sel() { return E && E.sel && E.sel.kind === 'text' ? E.sel.id : ''; },
  set sel(v: string) { if (E) E.sel = v ? { kind: 'text', id: v } : null; },
  render() { changed(); fire(); },
  soon() { changed(); fireSoon(); },
  mark() { /* */ },
  sync() { fire(false); },
  lists() { /* */ },
};
// Undo / redo: one step per action; sliders and colour pickers are grouped (≥ 0.6 s apart). force: always a new step (layer ops).
export function hist(force?: boolean) {
  if (!E) return;
  const now = Date.now();
  if (!force && now - (E.histAt || 0) < 600) { E.histAt = now; return; }
  E.histAt = now;
  E.undo.push(JSON.stringify(E.cfg));
  if (E.undo.length > 60) E.undo.shift();
  E.redo = [];
  for (const id of S().overlayIds(E.cfg)) E.hold.add(id);
  fire(false);
}
function restore(json: string) {
  if (!E) return;
  const k = selKey();
  E.cfg = JSON.parse(json);
  E.sel = null; E.histAt = 0;
  if (k && (S().layers.find(E.cfg, k) || !/^[tp]_/.test(k))) selectKey(k, { quiet: true });
  changed(); fire();
}
export function undo() {
  if (!E || !E.undo.length) { toast('되돌릴 것이 없어요'); return; }
  E.redo.push(JSON.stringify(E.cfg));
  restore(E.undo.pop()!);
}
export function redo() {
  if (!E || !E.redo || !E.redo.length) { toast('다시 할 것이 없어요'); return; }
  E.undo.push(JSON.stringify(E.cfg));
  restore(E.redo.pop()!);
}
/** op(fn) — snapshot for undo, then run a studio.js op or a local edit. */
export function op<A extends any[], R>(fn: (...a: A) => R) { return (...a: A): R | undefined => { if (!E) return; hist(); return fn(...a); }; }
let saveT: ReturnType<typeof setTimeout> | undefined;
export function changed() {
  if (!E) return;
  let fresh = false;
  for (const id of S().overlayIds(E.cfg)) if (!E.hold.has(id)) { E.hold.add(id); fresh = true; }
  clearTimeout(saveT);
  if (fresh) storeDraft();               // a new frame picture is recorded at once, so studio.js's clean-up keeps it
  else saveT = setTimeout(storeDraft, 350);
}
export function draw() { fire(); }
export function drawSoon() { fireSoon(); }

/* ---------- sessions ---------- */
export function storeDraft() {
  clearTimeout(saveT);
  if (!E) return;
  try { localStorage.setItem(DRAFT_KEY, JSON.stringify({ id: E.id, name: E.name, cfg: E.cfg, baseSig: E.baseSig, baseName: E.baseName, baseOv: E.baseOv, hold: [...E.hold], at: Date.now() })); } catch (e) { /* */ }
}
export interface Draft { id: string | null; name: string; cfg: any; baseSig: string; baseName: string; baseOv: string[]; hold: string[] }
export function readDraft(): Draft | null {
  try {
    const d = JSON.parse(localStorage.getItem(DRAFT_KEY) || 'null');
    if (!d || typeof d !== 'object' || !d.cfg) return null;
    const cfg = S().sanitizeCfg(d.cfg);
    if (!cfg) return null;
    cfg.layout = LAYS.some((x) => x[0] === d.cfg.layout) ? d.cfg.layout : cfg.layout;
    return { id: typeof d.id === 'string' ? d.id : null, name: String(d.name || '').slice(0, 30), cfg, baseSig: String(d.baseSig || ''), baseName: String(d.baseName || ''),
      baseOv: Array.isArray(d.baseOv) ? d.baseOv.filter((x: unknown) => typeof x === 'string') : [], hold: Array.isArray(d.hold) ? d.hold.filter((x: unknown) => typeof x === 'string') : [] };
  } catch (e) { return null; }
}
export function dropDraftRecord() { try { localStorage.removeItem(DRAFT_KEY); } catch (e) { /* */ } }
export function startSession(o: { id: string | null; name: string; cfg: any; baseSig?: string; baseName?: string; baseOv?: string[]; hold?: string[] }) {
  const cfg = o.cfg;
  E = { id: o.id || null, name: o.name || '', cfg, baseSig: o.baseSig != null ? o.baseSig : S().sig(cfg), baseName: o.baseName != null ? o.baseName : (o.name || ''),
    baseOv: o.baseOv || S().overlayIds(cfg), hold: new Set([...(o.hold || []), ...S().overlayIds(cfg)]), undo: [], redo: [], histAt: 0, sel: null, zoom: 1,
    group: prefs.group && GROUPS.some((g) => g[0] === prefs.group) ? prefs.group : 'theme', sub: { text: 'main', sticker: 'top' }, photos: 'sample', fresh: !o.id };
  if (!LAYS.some((x) => x[0] === E!.cfg.layout)) E.cfg.layout = liveLayout();
  storeDraft();
}
export function resumeDraft(d: Draft) { startSession(d); show('edit'); }
export function discardDraft(d: Draft) { dropDraftRecord(); const gone = d.hold.filter((x) => !d.baseOv.includes(x)); if (gone.length) S().dropImages(gone); fire(); }
export function blankCfg(ed: string) {
  ed = edOk(ed);
  const base = core.cfgFromPreset(core.ED[ed].first, ed);   // ed: the 일반 start frame (기본 · 아이보리) has no edition of its own
  return S().sanitizeCfg({ ...base, bg: 'studio', bgFx: { mode: 'solid', c1: '#f7f1e6', c2: '#e8d9c4', angle: 180, size: 28 }, top: [], corner: 'none', bottom: 'none',
    border: 'white', borderColor: '#ffffff', titleText: '', message: '', dateOn: false, brandOn: false, titleColor: '#3b2a1a', textColor: '#5a4a3a', edition: ed });
}
// kind: 'blank' | 'new' (the current shooting theme) | 'preset' (preset id: a theme as a template)
export function newFrame(kind: 'blank' | 'new' | 'preset', presetId?: string) {
  const live = state.cfg, ed = edOk((E && E.cfg && E.cfg.edition) || state.edition || live.edition);
  let cfg;
  if (kind === 'blank') cfg = blankCfg(ed);
  else if (kind === 'preset' && (core.PRESETS || []).some((p: any) => p.id === presetId)) cfg = S().sanitizeCfg({ ...core.cfgFromPreset(presetId), preset: presetId });
  else { const c = clone(live); if (c.bg === 'image') c.bg = 'custom'; cfg = S().sanitizeCfg(c); }
  if (!cfg) cfg = blankCfg(ed);
  cfg.layout = liveLayout();
  const n = S().count() + 1;
  startSession({ id: null, name: '', cfg, baseSig: '', baseName: '' });
  const P = kind === 'preset' ? (core.PRESETS || []).find((p: any) => p.id === presetId) : null;
  E!.defName = ((kind === 'blank' ? '새 프레임 ' : ((P && P.name) || String(cfg.titleText || '').trim().slice(0, 20) || '새 프레임') + ' ') + n).trim();
  show('edit');
}
export function editFrame(id: string) {
  const fr = S().getFrame(id);
  if (!fr) { toast('프레임을 찾을 수 없어요'); return false; }
  const cfg = clone(fr.cfg);
  cfg.layout = gridLay || liveLayout();
  startSession({ id: fr.id, name: fr.name, cfg });
  show('edit');
  return true;
}
export function isDirty() {
  if (!E) return false;
  if (!E.id) return true;   // a new frame isn't saved yet
  return S().sig(E.cfg) !== E.baseSig || E.name.trim() !== E.baseName.trim();
}
// ids this session added and the result no longer needs (the studio keeps any id a stored frame or cfg still names)
function endSession(keepIds?: string[]) {
  if (!E) return;
  const keep = new Set([...(keepIds || []), ...E.baseOv]);
  const gone = [...E.hold].filter((id) => !keep.has(id));
  E = null;
  dropDraftRecord();
  if (gone.length) S().dropImages(gone);
}
export function resolvedName() { return E ? (E.name.trim() || E.defName || '내 프레임').slice(0, 30) : ''; }
export function setName(v: string) { if (!E) return; E.name = v; changed(); fire(false); }
let flashId = '';
export const flashed = () => flashId;
function flash(id: string) { flashId = id; fire(false); setTimeout(() => { if (flashId === id) { flashId = ''; fire(false); } }, 1600); }
export async function save(asNew?: boolean): Promise<FrameRec | false> {
  if (!E) return false;
  const creating = !(E.id && !asNew && S().getFrame(E.id));
  if (creating && !frameFree()) {
    if (!(await frameGate())) { toast('프레임을 구매하면 저장할 수 있어요. 만든 내용은 그대로 있어요.'); return false; }
    if (!E) return false;
  }
  const cfg = S().sanitizeCfg(clone(E.cfg));
  if (!cfg) { toast('저장하지 못했어요'); return false; }
  cfg.layout = E.cfg.layout;
  let name = resolvedName();
  if (asNew && E.id && name === E.baseName.trim()) name = (name.slice(0, 26) + ' 사본').trim();
  let fr: FrameRec | null = null, applied = '';
  if (E.id && !asNew) {
    const old = S().getFrame(E.id);
    if (!old) { asNew = true; }
    else {
      const inUse = S().sig(old.cfg) === S().sig(state.cfg);
      fr = S().updateFrame(E.id, { cfg, name });
      if (!fr) return false;
      if (inUse) {
        if (fr.cfg.edition === state.edition) { await S().applyFrame(fr, { quiet: true }); applied = ' · 다음 촬영에 바로 쓰여요'; }
        else applied = ' · 에디션이 바뀌어서 다음 촬영 프레임은 그대로예요';
      }
    }
  }
  if (!fr) {
    fr = { id: S().uid(), name, at: Date.now(), cfg };
    if (!S().addFrame(fr)) return false;
    frameClaim(fr.id);
  }
  const savedId = fr.id;
  endSession(S().overlayIds(cfg));
  show('grid');
  flash(savedId);
  rawToast(t(`"${name}" 프레임을 저장했어요${applied}`));
  return fr;
}
/** Leave the editor; asks first when something isn't saved. Resolves true when it left. */
export async function leave(): Promise<boolean> {
  if (!E) { show('grid'); return true; }
  if (isDirty()) {
    const a = await ask(E.id ? '바꾼 내용을 저장할까요?' : '만든 프레임을 저장할까요?', '저장하지 않으면 지금 고친 내용이 사라져요.',
      [['save', '저장', 'primary'], ['drop', '저장 안 함', 'secondary'], ['stay', '계속 고치기', 'secondary']]);
    if (a === 'save') return !!(await save(false));
    if (a !== 'drop') { show('edit'); return false; }
  }
  endSession();
  show('grid');
  return true;
}
/** open(): the grid · open(id): edit that frame · open('new'): new from the current theme · open('blank'): new blank frame */
export async function open(what?: string) {
  if (!studio()) return;
  if (!what) { if (E) { show('edit'); return; } show('grid'); return; }
  if (E) {
    if (what === E.id) { show('edit'); return; }
    show('edit');
    if (!(await leave())) return;
  }
  if (what === 'new' || what === 'blank') newFrame(what);
  else if (!editFrame(what)) show('grid');
}
/** A new frame from a template (asks first when the open frame isn't saved). */
export async function startFrom(what: string) {
  if (E && isDirty() && !(await leave())) return;
  if (what === 'blank' || what === 'new') return newFrame(what);
  newFrame('preset', what);
}

/* ---------- draft edits (core fields) ---------- */
const C = () => E!.cfg;
function heldStudio(c: any) { const o: any = {}; for (const k of S().consts.STUDIO_KEYS) if (c[k] !== undefined) o[k] = c[k]; return o; }
export function applyTheme(id: string) {
  const o = C(), keep: any = { layout: o.layout, titleText: o.titleText, message: o.message, dateOn: o.dateOn, dateFmt: o.dateFmt, brandOn: o.brandOn, brandText: o.brandText,
    filter: o.filter, bgColor: o.bgColor, bdayName: o.bdayName, bdayAge: o.bdayAge };
  for (const k in keep) if (keep[k] === undefined) delete keep[k];
  E!.cfg = { ...core.cfgFromPreset(id), ...keep, ...heldStudio(o) };
  T.render();
}
export function setFrameEdition(ed: string) {
  ed = edOk(ed);
  const o = C();
  if (o.edition === ed) return;
  E!.cfg = { ...core.cfgFromPreset(core.ED[ed].first, ed), layout: o.layout, ...heldStudio(o) };
  E!.sel = null;
  T.render();
}
export function setBg(id: string) {
  const c = C();
  if (id === 'studio') { S().ops.setFx({}, T); return; }
  const B = (core.BGS || []).find((b: any) => b.id === id);
  if (!B) return;
  c.bg = id; c.preset = '';
  if (B.title) { c.titleColor = B.title; c.textColor = B.text; }
  else { const d = lum(c.bgColor) < 0.55; c.titleColor = d ? '#ffffff' : '#b3263a'; c.textColor = d ? '#e8eefc' : '#3b4a66'; }
  T.render();
}
export function setKey(k: string, v: unknown) { C()[k] = v; C().preset = ''; T.soon(); }
export function toggleTop(id: string) { const tp = Array.isArray(C().top) ? C().top : (C().top = []); const i = tp.indexOf(id); if (i >= 0) tp.splice(i, 1); else tp.push(id); C().preset = ''; T.render(); }
export function setLayout(v: string) { if (!E) return; E.cfg.layout = v; changed(); fire(); }
export function setPhotos(v: 'sample' | 'mine') { if (!E) return; E.photos = v; fire(); }
export function previewImages() {
  if (E && E.photos === 'mine' && mineAvailable()) { try { return MC.images(); } catch (e) { /* */ } }
  return sampleImages();
}

/* ---------- pinned stickers on the draft ---------- */
export function pins(): any[] { return E && Array.isArray(C().frameStickers) ? C().frameStickers : []; }
export function selPin() { return E && E.sel && E.sel.kind === 'pin' ? pins()[E.sel.i] || null : null; }
export function addPin(p: any) {
  const arr = Array.isArray(C().frameStickers) ? C().frameStickers : (C().frameStickers = []);
  if (arr.length >= S().consts.MAX_PINS) { toast(`프레임 스티커는 ${S().consts.MAX_PINS}개까지 붙일 수 있어요`); return null; }
  const L = layoutOf(C()), k = clamp(L.k, 0.5, 3), R = Math.random;
  p = { ...p }; delete p.id;   // a copy gets its own id
  const pin = p.s ? S().sanitizePin({ ...p, x: clamp((+p.x || 0.5) + 0.04, 0, 1), y: clamp((+p.y || 0.5) + 0.03, 0, 1) })
    : S().sanitizePin({ ...p, x: 0.35 + R() * 0.3, y: 0.3 + R() * 0.4, s: (p.a ? 110 : 70) * k, r: 0, k });
  if (!pin) return null;
  arr.push(pin);
  E!.sel = { kind: 'pin', i: arr.length - 1 };
  T.render();
  return pin;
}
export function delPin() {
  if (!selPin() || !E || !E.sel || E.sel.kind !== 'pin') return;
  const arr = pins(); arr.splice(E.sel.i, 1);
  if (!arr.length) delete C().frameStickers;
  E.sel = null; T.render();
}
export function clearPins() { if (!E) return; hist(); delete C().frameStickers; E.sel = null; T.render(); }
export function pinSize(p: any) { const L = layoutOf(C()); return clamp(+p.s, 8, 400) * L.k / clamp(+p.k || 1, 0.5, 3); }
export function setPin(patch: any) { const q = selPin(); if (q) { Object.assign(q, patch); T.soon(); } }

/* ---------- selection ↔ layers ---------- */
export function selKey() {
  if (!E || !E.sel) return '';
  if (E.sel.kind === 'text') return 't_' + E.sel.id;
  if (E.sel.kind === 'pin') { const p = pins()[E.sel.i]; return p && p.id ? 'p_' + p.id : ''; }
  return E.sel.kind === 'layer' ? E.sel.key : '';
}
// which tool group shows a layer's properties
const GROUP_OF: Record<string, [string, string?]> = { logo: ['logo'], overlay: ['art'], deco: ['sticker', 'top'], title: ['text', 'main'], msg: ['text', 'main'], date: ['text', 'main'], brand: ['text', 'main'], photos: ['slot'], bg: ['bg'] };
export function selectKey(key: string, opts?: { quiet?: boolean }) {
  opts = opts || {};
  if (!E) return;
  if (!key) { E.sel = null; }
  else if (key.startsWith('t_')) { E.sel = { kind: 'text', id: key.slice(2) }; if (!opts.quiet) { E.group = 'text'; E.sub.text = 'more'; } }
  else if (key.startsWith('p_')) {
    const i = pins().findIndex((p) => 'p_' + p.id === key);
    E.sel = i >= 0 ? { kind: 'pin', i } : null;
    if (!opts.quiet) { E.group = 'sticker'; E.sub.sticker = 'pins'; }
  } else {
    E.sel = { kind: 'layer', key };
    const g = GROUP_OF[key];
    if (g && !opts.quiet) { E.group = g[0]; if (g[1]) (E.sub as any)[g[0]] = g[1]; }
  }
  if (opts.quiet) return;
  fire();
}
export function setSel(s: Sel) { if (!E) return; E.sel = s; fire(); }
export function setGroup(g: string) { if (!E || !GROUPS.some((x) => x[0] === g)) return; E.group = g; prefs.group = g; savePrefs(); fire(); }
export function setSub(k: 'text' | 'sticker' | 'pal', v: string) { if (!E) return; (E.sub as any)[k] = v; fire(); }
export function setZoomValue(z: number) { if (!E) return; E.zoom = z; fire(); }

/* ---------- layers (every layer op: one undo step) ---------- */
function lop<A extends any[], R>(fn: (...a: A) => R) { return (...a: A): R | undefined => { if (!E) return; hist(true); const r = fn(...a); fire(); return r; }; }
export const layerHide = lop((k: string) => S().ops.layerHide(k, undefined, T));
export const layerLock = lop((k: string) => S().ops.layerLock(k, undefined, T));
export const layerMove = lop((k: string, d: number) => S().ops.layerMove(k, d, T));
export const layerMoveTo = lop((k: string, idx: number) => S().ops.layerMoveTo(k, idx, T));
export const layerDup = lop((k: string) => { const nk = S().ops.layerDup(k, T); if (nk) selectKey(nk, { quiet: true }); return nk; });
export const layerDel = lop((k: string) => { const ok = S().ops.layerDelete(k, T); if (ok && selKey() === k && E) E.sel = null; return ok; });
export async function layerRename(k: string) {
  if (!E) return;
  const row = S().layers.list(C()).find((x: any) => x.key === k);
  if (!row) return;
  const n = await askText('레이어 이름', row.name, '레이어 이름', 30);
  if (n == null || !E) return;
  hist(true); S().ops.layerRename(k, n, T); fire();
}

/* ---------- PNG save / open ---------- */
export async function importAny(file: File) {
  if (!file || !studio()) return;
  if (E && isDirty() && !(await leave())) return;
  const r = await S().importFile(file);
  if (!r) return;
  if (r.frame) { thumbCache.clear(); await open(r.frame.id); return; }
  if (r.image) return openImage(r.image, r.note);
}
/** A plain picture → a new blank frame with it as the frame picture, in the layout closest to its shape. */
export async function openImage(file: File, note?: string) {
  if (!studio()) return;
  if (E && isDirty() && !(await leave())) return;
  let ar = 0;
  try { const u = URL.createObjectURL(file); const im = new Image(); ar = await new Promise<number>((res) => { im.onload = () => res(im.width / im.height); im.onerror = () => res(0); im.src = u; }); URL.revokeObjectURL(u); } catch (e) { /* */ }
  newFrame('blank');
  if (ar > 0 && E) {
    const n = layN(E.cfg.layout);
    const best = LAYS.filter((x) => x[2] === n).map((x) => { const L = core.getLayout(x[0]); return [x[0], Math.abs(Math.log((L.W / L.H) / ar))] as [string, number]; }).sort((a, b) => a[1] - b[1])[0];
    if (best && best[0] !== E.cfg.layout) { E.cfg.layout = best[0]; fire(); }
  }
  hist(true);
  await S().ops.overlayFromFile(file, T);
  if (!E) return;
  E.group = 'art'; fire();
  if (note) toast(note);
}
export async function savePng(preview: boolean) {
  if (!E) return;
  // a new frame isn't free to keep: it is saved (and paid for, when frames cost) before it leaves as a file
  if (!E.id && !frameFree()) {
    const a = await ask('먼저 프레임을 저장해 주세요', '새 프레임은 내 프레임에 저장한 뒤 PNG로 받을 수 있어요.', [['save', '저장하기', 'primary'], ['no', '취소', 'secondary']]);
    if (a !== 'save') return;
    const fr = await save(false);
    if (fr) await S().exportFrame(fr, { preview, images: sampleImages() });
    return;
  }
  const cfg = S().sanitizeCfg(clone(E.cfg));
  if (!cfg) { toast('저장하지 못했어요'); return; }
  cfg.layout = E.cfg.layout;
  return S().exportFrame({ id: E.id, name: resolvedName(), cfg }, { preview, images: previewImages() });
}
/** 이 프레임으로 찍기: apply, then the frame-pick screen (live default onShoot). */
export async function shootWith(fr: FrameRec) {
  const ok = await S().applyFrame(fr);
  if (ok === false) return;
  navigate('/frame');
}
/* grid actions */
export async function renameFrame(fr: FrameRec) { const n = await askText('새 이름을 적어 주세요', fr.name, '프레임 이름'); if (n != null) S().renameFrame(fr.id, n); fire(); }
export function duplicateFrame(fr: FrameRec) {
  const go = () => { const c = S().duplicateFrame(fr.id); if (c) { frameClaim(c.id); fire(); flash(c.id); } };
  if (frameFree()) go(); else frameGate().then((ok) => { if (ok) go(); });
}
export async function deleteFrame(fr: FrameRec) {
  if (await ask(`"${fr.name}" 프레임을 지울까요?`, '지운 프레임은 되돌릴 수 없어요.', [['yes', '지우기', 'primary'], ['no', '취소', 'secondary']]) !== 'yes') return;
  if (S().deleteFrame(fr.id, { ask: false })) fire();
}
export async function importCode() {
  const code = await askText('공유 코드로 불러오기', '', '받은 공유 코드', 40000);
  if (code == null || !code.trim()) return;
  const fr = await S().importShareCode(code);   // frames received by share code are free (no purchase claim)
  if (fr) { fire(); flash(fr.id); }
}

/* ---------- thumbnails (cached per frame + layout) ---------- */
export const thumbCache = new Map<string, HTMLCanvasElement>();
export function railThumb(cfg: any, key: string | null, lay: string) {
  const k = key + '|' + lay;
  let src = key ? thumbCache.get(k) : null;
  if (!src) {
    src = document.createElement('canvas');
    const sc = lay === 'strip' || lay === 'grid6' ? 0.09 : lay === 'wide' || lay === 'grid6w' ? 0.07 : 0.1;
    try { S().renderPreview(src, cfg, { scale: sc, layout: lay, images: sampleImages() }); } catch (e) { /* */ }
    if (thumbCache.size > 80) thumbCache.delete(thumbCache.keys().next().value as string);
    if (key) thumbCache.set(k, src);
  }
  return src;
}
export { C as draftCfg };
