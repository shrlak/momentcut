// Shared plumbing for the 함께 area (duo, relay, remote, guest gallery, 행사 모드, 행사 맞춤):
// a tiny observable store per feature, PeerJS / TURN / QR helpers (the same ones the live app uses: lib/peerjs.min.js,
// MC.getIceServers, lib/qrcode.js), the camera actions the live modules called on MC (shoot, stop, status…), and the
// live MC functions these modules expect that the React app's compat layer doesn't put on MC.
import { useSyncExternalStore } from 'react';
import * as core from '../legacy/core.js';
import * as Cam from '../camera';
import { state, bump, onEngine } from '../store';
import { loadLib, bootServices } from '../services';
import { drawQR as drawQRx, saveBlob, download, exportCanvas } from '../export';
import { t } from '../i18n';
import { navigate, currentRoute } from '../../router';
import { toast as toastUI } from '../../components/Toast';

export const W = window as any;
export const MC = (): any => core.MC as any;
export { state, bump, onEngine, t, navigate, currentRoute, saveBlob, download, exportCanvas, Cam };

/* ---------- observable store ---------- */
export function store<T extends object>(init: T) {
  const subs = new Set<() => void>(); let v = 0;
  const s = Object.assign(init, {
    emit() { v++; subs.forEach((f) => { try { f(); } catch (e) { console.warn(e); } }); },
    sub(f: () => void) { subs.add(f); return () => { subs.delete(f); }; },
    ver: () => v,
  });
  return s as T & { emit(): void; sub(f: () => void): () => void; ver(): number };
}
export function useStore<S extends { sub(f: () => void): () => void; ver(): number }>(s: S): S {
  useSyncExternalStore(s.sub, s.ver); return s;
}

/* ---------- small helpers (as in the live modules) ---------- */
export const toast = (s: string) => { try { toastUI(t(s)); } catch (e) { /* not mounted */ } };
export const sleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));
export const isOpen = (c: any) => !!(c && c.open);
export const reduceMotion = () => { try { return matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (e) { return false; } };
export const isDemo = () => { try { return new URLSearchParams(location.search).has('demo'); } catch (e) { return false; } };
export const query = () => { try { return new URLSearchParams(location.search); } catch (e) { return new URLSearchParams(''); } };
export const vibrate = (p: number | number[]) => { try { if (navigator.vibrate) navigator.vibrate(p); } catch (e) { /* ignore */ } };
export function dropParam(name: string) {
  try { const q = new URLSearchParams(location.search); if (!q.has(name)) return; q.delete(name); const s = q.toString(); history.replaceState(history.state, '', location.pathname + (s ? '?' + s : '') + location.hash); } catch (e) { /* ignore */ }
}
export const appBase = (): string => core.appBase();
/** The public https address (relay / album links must work on another phone). */
export function publicBase() {
  let b = ''; try { b = appBase(); } catch (e) { b = ''; }
  const pub = MC().PUBLIC_URL || 'https://shrlak.github.io/momentcut/';
  if (!/^https:\/\//.test(b) || /^https?:\/\/(localhost|127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|\[)/.test(b)) b = pub;
  return b.split('?')[0].split('#')[0];
}

/* ---------- services, billing, login ---------- */
export const ready = () => bootServices();
/** Paid features: same rules as the live modules (MC.requirePro(feature) shows the paywall; true without billing). */
export async function requirePro(feature: string): Promise<boolean> {
  await ready(); const M = MC();
  if (typeof M.requirePro !== 'function') return true;
  try { return !!(await M.requirePro(feature)); } catch (e) { return false; }
}
/** js/shell.js paidActive(): 친구와 cards show only with the 프로 월 구독 running (or ALL_FREE, an old 플러스 / 7-day 프로). */
export function paidActive() {
  const C = W.MC_CONFIG || {}; if (C.ALL_FREE) return true;
  try { const st = MC().billing && MC().billing.state && MC().billing.state(); return !!(st && (st.plus || st.tier === 'pro')); } catch (e) { return false; }
}
export function loggedIn() { try { return !!(MC().auth && typeof MC().auth.signedIn === 'function' && MC().auth.signedIn()); } catch (e) { return false; } }
export const rooms = () => { const R = MC().rooms; return R && typeof R.available === 'function' && R.available() ? R : null; };
export function roomMessage(e: any, side: 'host' | 'guest') { try { return MC().rooms.message(e, side); } catch (x) { return '연결하지 못했어요.'; } }

/* ---------- PeerJS / TURN / QR (same as index.html makePeer/iceServers/drawQR) ---------- */
export async function iceServers(): Promise<any[]> {
  await ready();
  if (typeof MC().getIceServers === 'function') { try { const l = await MC().getIceServers(); if (Array.isArray(l) && l.length) return l; } catch (e) { console.warn('iceServers', e); } }
  return [{ urls: ['stun:stun.cloudflare.com:3478', 'stun:stun.l.google.com:19302'] }];
}
export async function loadPeer() { await loadLib('peerjs.min.js'); return !!W.Peer; }
/** new Peer(id?) with the app's TURN servers. */
export async function newPeer(id?: string | null) {
  await loadPeer();
  const cfg = { debug: 0, config: { iceServers: await iceServers(), iceCandidatePoolSize: 4 } };
  return id ? new W.Peer(id, cfg) : new W.Peer(cfg);
}
export async function drawQR(text: string, c: HTMLCanvasElement | null) { if (!c) return; try { await drawQRx(text, c); } catch (e) { console.warn(e); } }
export function clearQR(c: HTMLCanvasElement | null) { if (!c) return; const x = c.getContext('2d'); if (x) { x.fillStyle = '#fff'; x.fillRect(0, 0, c.width, c.height); } }

/* ---------- the camera, as the live modules drove it ---------- */
export const onRoute = (r: string) => currentRoute() === r;
/** live MC.onScreen ids, mapped from the React routes */
export function screenNow(): string {
  const r = currentRoute();
  return ({ '/': 's-edition', '/start': 's-intro', '/frame': 's-frame', '/shoot': 's-cam', '/select': 's-select', '/edit': 's-edit', '/gallery': 's-library', '/settings': 's-settings', '/together': 's-together', '/frames': 's-frametab' } as Record<string, string>)[r] || r;
}
/** The camera screen's shoot button (React Camera.tsx), found in the page; null when not on the camera. */
export function shootBtn(): HTMLButtonElement | null {
  const v = Cam.live.video; const main = v && v.isConnected ? (v.closest('main') || document) : null; if (!main) return null;
  const b = main.querySelector('button[class*="_shoot"],button[class*="shoot_"]') as HTMLButtonElement | null;
  if (b) return b;
  return Array.from(main.querySelectorAll('button')).find((x) => /촬영 시작|컷 다시 찍기|촬영 중|Start shooting|Retake/i.test(x.textContent || '')) as HTMLButtonElement || null;
}
/** Starts the shooting session the way the camera screen's 촬영 시작 does (MC.camShoot when Camera.tsx provides it). */
export async function camShoot(): Promise<void> {
  const M = MC();
  if (typeof M.camShoot === 'function') { await M.camShoot(); return; }
  if (state.shooting) return;
  const done = await Cam.shootAll();
  if (done) navigate('/select'); else Cam.idleLabel();
  bump();
}
export function camIdle() { Cam.idleLabel(); bump(); }
export function cancelShooting() { Cam.cancelShooting(); }
export async function openCamera(demo = isDemo()) { const m = await Cam.openCamera(demo); if (m) toast(m); return !m; }
export function goCam() { if (state.retake < 0 && !state.stream) Cam.resetShots(); navigate('/shoot'); }

/* ---------- live MC functions other modules expect (added only when missing) ---------- */
export function installMC() {
  const M = MC(); if (M.__together) return; M.__together = true;
  const put = (k: string, v: any) => { if (M[k] == null) M[k] = v; };
  put('iceServers', iceServers);
  put('makePeer', () => newPeer());
  put('drawQR', (text: string, c: HTMLCanvasElement) => { drawQR(text, c); });
  put('saveBlob', saveBlob); put('download', download);
  put('openCamera', (demo: boolean, id?: string) => Cam.openCamera(!!demo, id));
  put('stopCamera', Cam.stopCamera); put('resetShots', Cam.resetShots); put('cancelShooting', Cam.cancelShooting);
  put('startRec', Cam.startRec); put('stopRec', Cam.stopRec);
  put('renderThumbs', () => bump()); put('refreshPreviews', () => bump());
  put('setCamIdle', camIdle);
  put('shootAll', camShoot);
  put('goFrame', () => { Cam.cancelShooting(); navigate('/frame'); });
  put('goSelect', () => navigate('/select'));
  put('goEditor', () => { state.active = -1; state.orderPick = -1; navigate('/edit'); core.runHooks('onEditor'); bump(); });
  put('goEditionPicker', () => { Cam.cancelShooting(); Cam.stopCamera(); Cam.resetShots(); state.stickers = []; state.history = []; state.active = -1; navigate('/'); });
  put('flash', () => { core.shutter(); Cam.live.flash++; bump(); });
  put('exportCanvas', exportCanvas);
}
export { core };
