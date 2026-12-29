// Frame studio engine for the React app.
// The live js/studio.js is loaded VERBATIM (public/legacy-frames/studio.js, copied by tools/extract-frames.mjs) as a classic
// script on the same window.MC, exactly as on the live site. It owns the frame data model and everything that must stay
// byte-identical: cfg fields (logo, overlay, bgFx, texts, frameStickers, layers, slot*), sanitising, 'momentcut:myframes',
// IndexedDB 'momentcut-studio', the compose/layer hooks that draw those fields, frame PNG files (iTXt 'momentcut-frame',
// zlib JSON v:3), share codes (MC1./MC2.), and the edit ops on any target {cfg, render, soon, mark, sync, lists, sel}.
// Its old DOM (the vanilla editor's 만들기/내 프레임 tabs) never builds here because those host elements don't exist.
// This file adds the few MC functions studio.js expects from the live index.html and are not in services.installCompat.
import { useSyncExternalStore } from 'react';
import * as core from '../legacy/core.js';
import { bump } from '../store';
import { download } from '../export';
import { navigate } from '../../router';
import { setEdition } from '..';

const W = window as any;
const MC = core.MC as any;
const SRC = import.meta.env.BASE_URL + 'legacy-frames/studio.js';

/* ---------- the studio API (MC._studio) — loose typing, the same object live modules use ---------- */
export interface FrameRec { id: string; name: string; at: number; cfg: any }
export type Studio = any;

let S: Studio | null = null;
let loading: Promise<Studio> | null = null;
const subs = new Set<() => void>();
let ver = 0;
const fire = () => { ver++; subs.forEach((f) => { try { f(); } catch (e) { console.warn(e); } }); };

/** What the live index.html puts on MC / window.__merrycut that studio.js reads (only what React doesn't provide yet). */
function shims() {
  if (!MC.$) MC.$ = (s: string) => document.querySelector(s);
  if (!MC.$$) MC.$$ = (s: string) => Array.from(document.querySelectorAll(s));
  if (!MC.download) MC.download = download;
  if (!MC.refreshPreviews) MC.refreshPreviews = () => bump();
  if (!MC.goEditor) MC.goEditor = () => navigate('/edit');
  if (!MC.goFrame) MC.goFrame = () => navigate('/frame');
  if (!MC.setEdition) MC.setEdition = (ed: string) => setEdition(ed);
  if (!MC.music && core.music) MC.music = core.music;
  // option lists for sanitizeCfg and the date text (live: window.__merrycut, index.html wiring)
  W.__merrycut = Object.assign(W.__merrycut || {}, {
    TOPS: core.TOPS, CORNERS: core.CORNERS, BOTTOMS: core.BOTTOMS, BORDERS: core.BORDERS, DATE_FMTS: core.DATE_FMTS, TITLE_FONTS: core.TITLE_FONTS,
    dateStr: core.dateStr, ED: core.ED, EDS: core.EDS, edOk: core.edOk, PRESETS: core.PRESETS, BGS: core.BGS, compose: core.compose, getLayout: core.getLayout,
    cfgFromPreset: core.cfgFromPreset, LAYOUTS: core.LAYOUTS, photoCount: core.photoCount, layoutName: core.layoutName, state: core.state,
  });
}

/** Loads js/studio.js once (after installCompat has put LAYOUTS etc. on MC — it reads them at load time). */
export function ensureStudio(): Promise<Studio> {
  if (S) return Promise.resolve(S);
  if (loading) return loading;
  loading = (async () => {
    for (let i = 0; i < 400 && !(MC.LAYOUTS && MC.compose && MC.state && MC.toast); i++) await new Promise((r) => setTimeout(r, 10));
    shims();
    if (!MC._studio) {
      await new Promise<void>((res, rej) => {
        const s = document.createElement('script'); s.src = SRC; s.async = false;
        s.onload = () => res(); s.onerror = () => rej(new Error('load studio.js'));
        document.head.appendChild(s);
      });
    }
    // its onReady (custom background, slot support, pro check) runs after the service modules
    await new Promise<void>((r) => MC.onReady(() => r()));
    S = MC._studio;
    if (!S) throw new Error('studio.js did not start');
    S.onChange(() => fire());
    S.onRedraw(() => { fire(); bump(); });
    fire(); bump();   // strips drawn before the studio hooks existed draw again with them
    return S;
  })();
  loading.catch((e) => { console.warn('[frames]', e); loading = null; });
  return loading;
}
export const studio = (): Studio | null => S;
/** Re-renders on saved-frame changes and async image loads (frame pictures, logos); returns MC._studio or null while loading. */
export function useStudio(): Studio | null {
  useSyncExternalStore((f) => { subs.add(f); return () => { subs.delete(f); }; }, () => ver);
  if (!S && !loading) ensureStudio();
  return S;
}
export const studioChanged = fire;
export const onStudio = (f: () => void) => { subs.add(f); return () => { subs.delete(f); }; };

/* ---------- small shared helpers (ports from js/frametab.js) ---------- */
export const clone = <T,>(o: T): T => JSON.parse(JSON.stringify(o));
export const clamp = (v: number, a: number, b: number) => Math.min(b, Math.max(a, v));
export const HEX = /^#[0-9a-f]{6}$/i;
export const lum = (hex: string) => { const n = parseInt(String(hex).slice(1), 16) || 0; return (0.299 * (n >> 16 & 255) + 0.587 * (n >> 8 & 255) + 0.114 * (n & 255)) / 255; };
export const forEd = (arr: any[] | undefined, ed: string): any[] => (arr || []).filter((x: any) => !x.ed || x.ed === ed);
export const edOk = (ed: string): string => core.edOk(ed);
export const EDS = (): string[] => core.EDS;
export const edInfo = (ed: string): any => core.ED[core.edOk(ed)] || { name: ed, emoji: '' };
export function rng(seed: number) { let a = seed | 0; return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
export function layoutOf(cfg: any) { try { return core.getLayout(cfg.layout, cfg); } catch (e) { return core.getLayout('strip'); } }
// [id, shape name, photos]; 단체 모드 adds 6컷 (세로 · 가로) and 9컷 (사각형)
export const LAYS: [string, string, number][] = (core.LAYOUTS as any[]).map((l) => [l.id, l.name, l.n]);
export const layN = (v: string) => (LAYS.find((x) => x[0] === v) || LAYS[0])[2];
export const COUNTS = [...new Set(LAYS.map((x) => x[2]))];
export const layLabel = (v: string): string => { try { return core.layoutName(v); } catch (e) { return (LAYS.find((x) => x[0] === v) || LAYS[0])[1]; } };
export const layShape = (v: string) => (LAYS.find((x) => x[0] === v) || LAYS[0])[1];
// same shape in another photo count (세로 → 세로); 6컷 has no 사각형 (→ 세로)
export const layForCount = (n: number, from: string) => {
  const nm = layShape(from), list = LAYS.filter((x) => x[2] === n);
  return (list.find((x) => x[1] === nm) || (nm === '사각형' && list.find((x) => x[1] === '세로')) || list[0] || LAYS[0])[0];
};
export function liveLayout() { const l = core.state && core.state.cfg && core.state.cfg.layout; return LAYS.some((x) => x[0] === l) ? l : 'strip'; }
export const fontFamily = (tpl: string) => String(tpl || '').replace(/^.*\{s\}px\s*/, '') || 'inherit';
export const isPhone = () => { try { return matchMedia('(max-width: 699px)').matches; } catch (e) { return false; } };
export const reduceMotion = () => { try { return matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (e) { return false; } };

/* ---------- sample photos (original drawings: soft backdrop, bokeh, people silhouettes) — js/frametab.js sampleImages ---------- */
let samples: HTMLCanvasElement[] | null = null;
export function sampleImages(): HTMLCanvasElement[] {
  if (samples) return samples;
  const looks: [string, string, number][] = [['#f3c6cf', '#e9a2b4', 1], ['#c7dcf2', '#9ab9e3', 2], ['#cfe8d4', '#9fcfae', 3], ['#f6e2b6', '#eec37e', 2],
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
    } catch (e) { /* */ }
    return c;
  });
  return samples;
}
/** The 4 (6, 9) shots picked for the next strip, when there are that many. */
export function mineAvailable() {
  const st = core.state, n = typeof core.photoCount === 'function' ? core.photoCount() : 4;
  return !!(st && Array.isArray(st.selected) && st.selected.length === n && st.selected.every((i: number) => st.shots && st.shots[i]));
}

/* ---------- custom-frame purchase (js/billing.js MC.billing.frames: ₩4,900 / $4.99 per saved frame) ---------- */
const frameBill = () => (MC.billing && MC.billing.frames) || null;
export function frameFree() { const f = frameBill(); if (!f || typeof f.left !== 'function') return true; try { return f.left() > 0; } catch (e) { return true; } }
export async function frameGate() { const f = frameBill(); if (!f || typeof f.need !== 'function') return true; try { return !!(await f.need()); } catch (e) { return false; } }
export function frameClaim(id: string) { const f = frameBill(); if (f && typeof f.claim === 'function') { try { f.claim(id); } catch (e) { /* */ } } }
export function frameHint(): string {
  const f = frameBill();
  if (!f || typeof f.left !== 'function') return '';
  const left = f.left();
  if (left === Infinity) return '';
  return left > 0 ? `저장할 수 있는 새 프레임 ${left}개` : `${f.note()}`;
}
export function framePriceLabel(): string { const f = frameBill(); return f && typeof f.left === 'function' && f.left() <= 0 ? f.price() : ''; }
export function onBilling(f: () => void): () => void { try { if (MC.billing && typeof MC.billing.onChange === 'function') return MC.billing.onChange(f) || (() => {}); } catch (e) { /* */ } return () => {}; }

/** "그림 · 로고 · 글자 2 · 스티커 3" (with the edition first) — js/frametab.js frameTags */
export function frameTags(fr: FrameRec) {
  const c = fr.cfg, t = [(edInfo(c.edition).name || '')];
  if (c.overlay) t.push('그림'); if (c.logo) t.push('로고');
  if (c.texts) t.push('글자 ' + c.texts.length); if (c.frameStickers) t.push('스티커 ' + c.frameStickers.length);
  return t.filter(Boolean);
}
export { MC };
