// Installable web app (PWA): service worker registration, update prompt, "앱으로 설치" — a port of the live js/pwa.js.
// Web only: inside the Capacitor app (window.Capacitor.isNativePlatform()) MC.pwa exists but does nothing.
// The UI (update toast, iPhone install help) is React: src/components/PwaHost.tsx renders from usePwa().
//
// Same API on MC.pwa as the live module (settings, tests and other modules call it):
//   canInstall(), install() → 'accepted'|'dismissed'|'ios-help'|'unavailable', isStandalone(), onChange(fn) → unsubscribe,
//   state() → {supported, standalone, canInstall, installKind:'prompt'|'ios'|'inapp'|null, updateReady, registered},
//   hasUpdate(), applyUpdate(), checkForUpdate(), showInstallHelp(), setHeaderButton(bool) (kept; the app has no header button,
//   as live where js/shell.js turns it off), native.
// Debug: ?nosw=1 unregisters the service worker and clears its caches (live kill switch).
// The worker is public/sw.js (generated precache list: tools/sw-plugin.mjs). It is registered only by the build served at the
// site root (base /momentcut/); the /momentcut/next/ preview registers none, so it never fights the live worker's scope.
import { useSyncExternalStore } from 'react';
import * as core from './legacy/core.js';
import { isNative } from './native';
import { settingsChanged } from './more/settings';

const W = window as any;
const nav = navigator as any;
const NATIVE = isNative();
const ua = String(nav.userAgent || '');
const IOS = /iPad|iPhone|iPod/.test(ua) || (nav.platform === 'MacIntel' && (nav.maxTouchPoints || 0) > 1);
const INAPP = /KAKAOTALK|Instagram|FBAN|FBAV|FB_IAB|Line\/|NAVER\(inapp|DaumApps|everytimeApp|; wv\)/i.test(ua);
const BASE = import.meta.env.BASE_URL || '/';
/** false for the /next/ preview and the dev server: they register no worker */
export const SW_ENABLED = !/\/next\/$/.test(BASE) && !import.meta.env.DEV;

const secure = () => { const l = location; return l.protocol === 'https:' || l.hostname === 'localhost' || l.hostname === '127.0.0.1' || l.hostname === '[::1]'; };
const swSupported = () => SW_ENABLED && !NATIVE && secure() && !!(nav.serviceWorker && nav.serviceWorker.register);
export function isStandalone() {
  if (NATIVE) return false;
  try {
    if (nav.standalone === true) return true;
    for (const m of ['standalone', 'fullscreen', 'minimal-ui', 'window-controls-overlay']) if (matchMedia(`(display-mode: ${m})`).matches) return true;
  } catch (e) { /* */ }
  return false;
}

export type InstallKind = 'prompt' | 'ios' | 'inapp' | null;
export interface PwaState { supported: boolean; standalone: boolean; canInstall: boolean; installKind: InstallKind; updateReady: boolean; registered: boolean }

let deferred: any = null;            // BeforeInstallPromptEvent
let reg: ServiceWorkerRegistration | null = null;
let waiting: ServiceWorker | null = null;
let reloading = false, userAskedUpdate = false, headerOn = true, lastCheck = 0;
/** UI state for PwaHost: the update toast (dismissable) and the install help sheet */
const ui = { toast: false, help: false as false | 'ios' | 'inapp' };
const subs = new Set<(s: PwaState) => void>();
let version = 0;
const viewSubs = new Set<() => void>();

const installKind = (): InstallKind => {
  if (NATIVE || isStandalone()) return null;
  if (deferred) return 'prompt';
  if (IOS && INAPP) return 'inapp';
  if (IOS) return 'ios';
  return null;
};
export const state = (): PwaState => ({ supported: swSupported(), standalone: isStandalone(), canInstall: !!installKind(), installKind: installKind(), updateReady: !!waiting, registered: !!reg });
function emit() {
  const s = state();
  subs.forEach((fn) => { try { fn(s); } catch (e) { console.warn(e); } });
  version++; viewSubs.forEach((f) => { try { f(); } catch (e) { /* */ } });
  try { settingsChanged(); } catch (e) { /* */ }      // 설정 > 앱 row (when / value)
}
/** Re-render on every PWA change (settings > 앱, PwaHost). */
export function usePwa() {
  useSyncExternalStore((f) => { viewSubs.add(f); return () => { viewSubs.delete(f); }; }, () => version);
  return { ...state(), toast: ui.toast, help: ui.help };
}

export function showInstallHelp() { const k = installKind(); ui.help = k === 'inapp' ? 'inapp' : 'ios'; emit(); }
export function closeInstallHelp() { ui.help = false; emit(); }
export function dismissUpdateToast() { ui.toast = false; emit(); }

export async function install(): Promise<'accepted' | 'dismissed' | 'ios-help' | 'unavailable'> {
  const kind = installKind();
  if (kind === 'prompt' && deferred) {
    const ev = deferred; deferred = null;            // a prompt can be used once
    try { await ev.prompt(); const choice = await ev.userChoice; emit(); return choice && choice.outcome === 'accepted' ? 'accepted' : 'dismissed'; }
    catch (e) { emit(); return 'dismissed'; }
  }
  if (kind === 'ios' || kind === 'inapp') { showInstallHelp(); return 'ios-help'; }
  return 'unavailable';
}

const busy = () => {
  try { const s: any = core.state; return !!s.shooting || (Array.isArray(s.shots) && s.shots.some(Boolean)); } catch (e) { return false; }
};
export function applyUpdate(): boolean {
  if (!waiting) return false;
  if (busy() && !W.confirm('새로고침하면 지금 찍은 사진이 사라져요. 먼저 저장했나요?\n계속하려면 확인을 눌러 주세요.')) return false;
  userAskedUpdate = true;
  try { waiting.postMessage({ type: 'SKIP_WAITING' }); } catch (e) { return false; }
  return true;
}
function track(r: ServiceWorkerRegistration) {
  reg = r;
  const setWaiting = (w: ServiceWorker) => { waiting = w; ui.toast = true; emit(); };
  if (r.waiting && nav.serviceWorker.controller) setWaiting(r.waiting);
  r.addEventListener('updatefound', () => {
    const nw = r.installing; if (!nw) return;
    // installed + an existing controller = an update (not the very first install)
    nw.addEventListener('statechange', () => { if (nw.state === 'installed' && nav.serviceWorker.controller) setWaiting(nw); });
  });
}
export function checkForUpdate(force?: boolean) {
  if (!reg) return;
  const now = Date.now();
  if (!force && now - lastCheck < 30 * 60 * 1000) return;
  lastCheck = now;
  try { const p: any = reg.update(); if (p && p.catch) p.catch(() => {}); } catch (e) { /* */ }
}
async function killSwitch() {
  try {
    const regs = await nav.serviceWorker.getRegistrations(); await Promise.all(regs.map((r: any) => r.unregister()));
    if (W.caches) { const keys = await caches.keys(); await Promise.all(keys.filter((k) => k.startsWith('momentcut-')).map((k) => caches.delete(k))); }
  } catch (e) { /* */ }
}
function register(): Promise<ServiceWorkerRegistration | null> {
  if (!swSupported()) return Promise.resolve(null);
  const params = new URLSearchParams(location.search);
  if (params.has('nosw')) return killSwitch().then(() => null);
  nav.serviceWorker.addEventListener('controllerchange', () => {
    if (!userAskedUpdate || reloading) return;       // the first install claims the page: no reload needed
    reloading = true; location.reload();
  });
  return nav.serviceWorker.register(BASE + 'sw.js', { scope: BASE }).then((r: ServiceWorkerRegistration) => {
    track(r); emit(); lastCheck = Date.now(); return r;
  }).catch((e: any) => { console.warn('[pwa] service worker not registered', e); return null; });
}

export const api = {
  canInstall: () => !!installKind(), install, isStandalone, state,
  onChange(fn: (s: PwaState) => void) { if (typeof fn === 'function') subs.add(fn); return () => subs.delete(fn); },
  hasUpdate: () => !!waiting, applyUpdate, checkForUpdate: () => checkForUpdate(true), showInstallHelp,
  setHeaderButton(on: boolean) { headerOn = !!on; void headerOn; },
  native: NATIVE, _register: register,
};

let started = false;
/** Puts MC.pwa in place and (on the web) registers the worker after load. Called once from App.tsx's boot. */
export function startPwa() {
  if (started) return; started = true;
  W.MC = W.MC || core.MC; (core.MC as any).pwa = api;
  if (NATIVE) return;                               // nothing else inside the native app
  addEventListener('beforeinstallprompt', (e: any) => { e.preventDefault(); deferred = e; emit(); });
  addEventListener('appinstalled', () => { deferred = null; emit(); try { (core.MC as any).toast('앱으로 설치했어요'); } catch (e) { /* */ } });
  try { const mq = matchMedia('(display-mode: standalone)'); if (mq && mq.addEventListener) mq.addEventListener('change', emit); } catch (e) { /* */ }
  document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') checkForUpdate(false); });
  // after load, so the precache doesn't compete with the first paint and the camera start
  if (document.readyState === 'complete') register(); else addEventListener('load', () => register(), { once: true });
}
