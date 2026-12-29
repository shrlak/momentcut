// Moment Cut engine: everything that is not UI. Screens import from here, never from ./legacy directly.
//
// ./legacy/core.js is GENERATED from the live index.html (tools/extract-engine.mjs): data (editions, presets, backgrounds,
// stickers, fonts), layouts, the canvas drawing + compose(), filters, the music synth and the page ambience — verbatim, so
// the photo strip is pixel-identical to the live app's. This file wires that code to React and adds the ported editor
// actions that lived in the live app's UI sections (index.html "editor" / "stickers").
import * as core from './legacy/core.js';
import { bump, state, type Cfg, type Sticker } from './store';

export * from './legacy/core.js';
// the typed state wins over the untyped one from core.js
export { bump, useEngine, state } from './store';
export type { Cfg, Sticker, EngineState } from './store';

/* ---------- the UI bridge: copied core functions call these (render, buildTiles, markAll, camHint, goSelect) ---------- */
type Nav = (to: string) => void;
let nav: Nav = () => {};
export function setNavigator(n: Nav) { nav = n; }
core.ui.render = () => { core.savePrefs(); bump(); core.musicSoon(); };
core.ui.buildTiles = () => bump();
core.ui.markAll = () => bump();
core.ui.camHint = () => {};
core.ui.goSelect = () => nav('/select');

/** Same as the live render(): saves the cfg and prefs, follows the music, re-renders the screens. */
export function render() { core.ui.render(); }

/* ---------- edition ---------- */
export const HOME_EDS = ['basic', 'bday'];   // Spencer 2026-12-28: home shows 일반 + 생일 only
export function setEdition(ed: string) {
  ed = core.edOk(ed);
  state.edition = ed;
  core.EDS.forEach((e: string) => { if (e !== 'xmas') document.body.classList.toggle('ed-' + e, e === ed); });
  const E = core.ED[ed];
  document.title = E.logo + ' · ' + E.small;
  state.cfg = core.loadCfg(ed) || core.cfgFromPreset(E.first);
  state.bgImg = null; state.stickers = []; state.history = []; state.active = -1;
  core.savePrefs();
  core.startMusic();
  bump();
}

/* ---------- frame (presets, backgrounds, decorations, text) — ports of applyPreset/setBg/chips in index.html ---------- */
export const presetLocked = (id: string) => { try { return !!(core.MC.billing && core.MC.billing.presetLocked && core.MC.billing.presetLocked(id)); } catch (e) { return false; } };
export const itemLocked = (kind: string, i: number, n: number) => { try { return !!(core.MC.billing && core.MC.billing.locked && core.MC.billing.locked(kind, i, n)); } catch (e) { return false; } };

export function applyPreset(id: string) {
  const o = state.cfg;
  const keep: Partial<Cfg> = { layout: o.layout, titleText: o.titleText, message: o.message, dateOn: o.dateOn, dateFmt: o.dateFmt, brandOn: o.brandOn, brandText: o.brandText, filter: o.filter, bgColor: o.bgColor, logo: o.logo };
  if (o.edition === 'bday') { keep.bdayName = o.bdayName || ''; keep.bdayAge = o.bdayAge || ''; }
  state.cfg = { ...core.cfgFromPreset(id), ...keep };
  render();
}
export function setBg(id: string) {
  const c = state.cfg; c.bg = id; const B = core.BGS.find((b: any) => b.id === id);
  if (B && B.title) { c.titleColor = B.title; c.textColor = B.text; }
  else { const d = core.lum(c.bgColor) < 0.55; c.titleColor = d ? '#ffffff' : '#b3263a'; c.textColor = d ? '#e8eefc' : '#3b4a66'; }
  c.preset = ''; render();
}
export function setBgImage(file: File, onError: () => void) {
  const im = new Image();
  im.onload = () => { state.bgImg = im; state.cfg.bg = 'image'; state.cfg.titleColor = '#ffffff'; state.cfg.textColor = '#f3f3f3'; state.cfg.preset = ''; render(); };
  im.onerror = onError; im.src = URL.createObjectURL(file);
}
/** One chip in 장식/글자 (top is multi-select). */
export function pickChip(kind: 'top' | 'corner' | 'bottom' | 'border' | 'titleFont' | 'dateFmt', v: string) {
  const c = state.cfg;
  if (kind === 'top') { const i = c.top.indexOf(v); i >= 0 ? c.top.splice(i, 1) : c.top.push(v); }
  else if (kind === 'dateFmt') { c.dateFmt = v; c.dateOn = true; }
  else (c as any)[kind] = v;
  c.preset = ''; render();
}
export function setCfg(patch: Partial<Cfg>, clearPreset = false) { Object.assign(state.cfg, patch); if (clearPreset) state.cfg.preset = ''; render(); }
export function setBorderColor(v: string) { state.cfg.borderColor = v; if (state.cfg.border === 'none') state.cfg.border = 'line'; state.cfg.preset = ''; render(); }
export function setBgColor(v: string) { state.cfg.bgColor = v; setBg('custom'); }
export function setBirthday(name: string, ageIn: string) {
  const c = state.cfg, age = String(ageIn || '').replace(/\D/g, '').slice(0, 3);
  c.bdayName = String(name || '').slice(0, 8); c.bdayAge = age; Object.assign(c, core.bdayTexts(c.bdayName, c.bdayAge)); render();
}
export function setFilter(id: string) { state.cfg.filter = id; render(); }
export function resetFrame() {
  state.cfg = { ...core.cfgFromPreset(core.ED[state.edition].first), layout: state.cfg.layout };
  state.bgImg = null; snapshot(); state.stickers = []; state.active = -1; render();
}
/** 4·6·9컷 and 세로/가로/사각형 — the live pickCount/pickLayout. Returns a message to toast, or ''.
 *  where 'edit' (editor with real photos): a new count needs enough shots, then the select screen picks them. */
export function pickCount(n: number, where: 'pre' | 'edit' = 'pre'): string {
  n = +n; if (!core.PHOTO_COUNTS.includes(n) || n === core.photoCount()) return '';
  const edit = where === 'edit' && core.livePhotos();
  if (edit && state.shots.length < n) return `${n}컷은 ${core.SHOT_PLAN[n]}장을 찍어야 해요. 전부 다시 찍기로 찍어 주세요`;
  core.setPhotoCount(n);
  if (edit) { nav('/select'); return `${n}장을 골라 주세요`; }
  return '';
}
export function pickLayout(id: string, where: 'pre' | 'edit' = 'pre'): string {
  if (core.layInfo(id).n !== core.photoCount()) return pickCount(core.layInfo(id).n, where);
  core.setLayout(id); return '';
}

/* ---------- photos ---------- */
export const images = (): HTMLCanvasElement[] => state.selected.map((i) => core.filtered(i));
export function toggleSelect(i: number): 'ok' | 'full' {
  const k = state.selected.indexOf(i);
  if (k >= 0) state.selected.splice(k, 1);
  else if (state.selected.length < core.photoCount()) state.selected.push(i);
  else return 'full';
  bump(); return 'ok';
}
export function setSelected(list: number[]) { state.selected = list.slice(0, core.photoCount()); bump(); }
export function swapOrder(a: number, b: number) { [state.selected[a], state.selected[b]] = [state.selected[b], state.selected[a]]; render(); }

/* ---------- stickers (port of index.html "stickers") ---------- */
export function snapshot() { state.history.push(JSON.stringify(state.stickers)); if (state.history.length > 60) state.history.shift(); }
export function undo(): boolean { if (!state.history.length) return false; state.stickers = JSON.parse(state.history.pop() as string); state.active = -1; render(); return true; }
export function addSticker(st: Partial<Sticker>) {
  snapshot(); const L = core.getLayout(state.cfg.layout);
  state.stickers.push({ x: 0.3 + Math.random() * 0.4, y: 0.2 + Math.random() * 0.5, s: 70 * L.k, r: 0, ...st } as Sticker);
  state.active = state.stickers.length - 1; render();
}
export function modSticker(fn: (s: Sticker) => void) { const s = state.stickers[state.active]; if (!s) return; snapshot(); fn(s); render(); }
export function deleteActive() { if (state.active < 0) return; snapshot(); state.stickers.splice(state.active, 1); state.active = -1; render(); }
export function stickerToFront() { if (state.active < 0) return; snapshot(); state.stickers.push(state.stickers.splice(state.active, 1)[0]); state.active = state.stickers.length - 1; render(); }
export function duplicateSticker() { const s = state.stickers[state.active]; if (!s) return; snapshot(); state.stickers.push({ ...s, x: Math.min(1, s.x + 0.04), y: Math.min(1, s.y + 0.03) }); state.active = state.stickers.length - 1; render(); }
export function clearStickers() { if (!state.stickers.length) return false; snapshot(); state.stickers = []; state.active = -1; render(); return true; }
/** Index of the sticker under a point (0–1 coordinates of the strip), or -1. */
export function hitSticker(p: { x: number; y: number }) {
  const L = core.getLayout(state.cfg.layout);
  for (let i = state.stickers.length - 1; i >= 0; i--) {
    const s = state.stickers[i];
    const dx = (p.x - s.x) * L.W, dy = (p.y - s.y) * L.H, c = Math.cos(-(s.r || 0)), sn = Math.sin(-(s.r || 0)), lx = dx * c - dy * sn, ly = dx * sn + dy * c;
    if (Math.abs(lx) < core.stickerHalfW(s) && Math.abs(ly) < s.s * 0.62) return i;
  }
  return -1;
}
/** Stickers offered for the edition: canvas drawings (ART) first, then emoji. */
export function stickersFor(ed: string) {
  return { arts: Object.keys(core.ART).filter((a) => core.ART_ED[a] === ed), emoji: core.ED[ed].stickers as string[] };
}

/* ---------- small helpers the screens share ---------- */
export const forEd = core.forEd as <T>(arr: T[], ed?: string) => T[];
export function homeReset() {
  state.stickers = []; state.history = []; state.active = -1;
  state.videoBlob = null; state.shots = []; state.selected = []; state.retake = -1; core.filterCache.clear();
  core.runHooks('onReset'); bump();
}
