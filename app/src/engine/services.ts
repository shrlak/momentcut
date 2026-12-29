// Service layer: the live app's non-UI client modules, loaded verbatim (public/legacy/*, copied by tools/extract-engine.mjs)
// as classic scripts in the live order, on the same window.MC object the generated core creates.
//   config.js          prices, products, region → currency (window.MC_CONFIG / MC_REGION)
//   backend-config.js  Firebase + Worker address (window.MC_BACKEND)
//   firebase.js        Firebase JS SDK (window.MCFirebase)
//   backend.js         MC.backend (session, invoke(name, body)), MC.getIceServers, MC.rooms
//   auth.js            MC.auth (signIn('google'|'kakao'), signOut, deleteAccount) — its own sheet is never opened here
//   billing.js         MC.billing (plans, buy, state, watermark layer hook, locks) — its paywall is replaced by a React screen
//   library.js         MC.library (on-device gallery in IndexedDB 'momentcut-library')
//   wallet.js          MC.wallet (Moments balance / history)
// So the server calls, Firebase session, localStorage and IndexedDB keys are exactly the live app's.
// Because the preview is served from the same origin (shrlak.github.io), it also shares the live app's login and data.
import * as core from './legacy/core.js';
import { state, bump } from './store';
import list from './legacy/services.json';
import { i18n } from './legacy/i18n-core.js';
import { installMoreCompat, afterBoot } from './more/compat';

const W = window as any;
const BASE = import.meta.env.BASE_URL + 'legacy/';
const loaded = new Map<string, Promise<void>>();

/** Loads one public/legacy/ script once (classic script, so the IIFEs behave as on the live site). */
export function loadLib(name: string): Promise<void> {
  if (!loaded.has(name)) {
    loaded.set(name, new Promise<void>((res, rej) => {
      const s = document.createElement('script'); s.src = BASE + name; s.async = false;
      s.onload = () => res(); s.onerror = () => { loaded.delete(name); rej(new Error('load ' + name)); };
      document.head.appendChild(s);
    }));
  }
  return loaded.get(name)!;
}

/** What the live init() put on MC for the modules (index.html wiring), minus the DOM-only ones. */
export function installCompat(api: { toast: (s: string) => void; screen: () => string; go: (to: string) => void; exportCanvas: () => HTMLCanvasElement }) {
  const MC = core.MC;
  Object.assign(MC, {
    EDS: core.EDS, edOk: core.edOk, edName: core.edName, ART_ED: core.ART_ED, ART_NAMES: core.ART_NAMES, seasonInfo: core.seasonInfo, edOrder: core.edOrder,
    state, ED: core.ED,
    // the live toast() translated its text in the English UI (i18n.js); the modules toast Korean
    toast: (s: string) => api.toast(i18n.t(String(s || '')) as string), sleep: core.sleep, stamp: core.stamp, compose: core.compose, getLayout: core.getLayout,
    exportCanvas: api.exportCanvas, images: () => state.selected.map((i: number) => core.filtered(i)), filtered: core.filtered, clearCacheFor: core.clearCacheFor,
    appBase: core.appBase, cfgFromPreset: core.cfgFromPreset, savePrefs: core.savePrefs, loadCfg: core.loadCfg, startMusic: core.startMusic,
    beep: core.beep, PRESETS: core.PRESETS, BGS: core.BGS, IS_TOUCH: core.IS_TOUCH, LIGHT_BGS: core.LIGHT_BGS, TITLE_FONTS: core.TITLE_FONTS,
    FILTERS: core.FILTERS, ART: core.ART, LAYOUTS: core.LAYOUTS, PHOTO_COUNTS: core.PHOTO_COUNTS, SHOT_PLAN: core.SHOT_PLAN, photoCount: core.photoCount,
    shotCount: core.shotCount, layoutsFor: core.layoutsFor, layoutName: core.layoutName, layInfo: core.layInfo, isLayout: core.isLayout,
    setLayout: core.setLayout, setPhotoCount: core.setPhotoCount, syncCount: core.syncCount,
    render: () => core.ui.render(), markAll: () => bump(), buildTiles: () => bump(), buildStickers: () => bump(),
    // screen ids the modules ask about, mapped from the React routes
    onScreen: (id: string) => api.screen() === id,
    show: (id: string) => { const to = SCREEN_ROUTE[id]; if (to) api.go(to); },
  });
  Object.defineProperty(MC, 'SHOTS', { get: () => core.shotCount(), configurable: true, enumerable: true });
  installMoreCompat();   // MC.shell / MC.account / MC.pricing / MC.saveBlob … (src/engine/more/compat.ts)
}
const SCREEN_ROUTE: Record<string, string> = { 's-edition': '/', 's-intro': '/start', 's-frame': '/frame', 's-cam': '/shoot', 's-select': '/select', 's-edit': '/edit', 's-library': '/gallery', 's-settings': '/settings', 's-frametab': '/frames', 's-together': '/together' };
export const ROUTE_SCREEN: Record<string, string> = Object.fromEntries(Object.entries(SCREEN_ROUTE).map(([k, v]) => [v, k]));

let booted: Promise<void> | null = null;
/** Loads the service modules in order, then runs the modules' MC.onReady callbacks (as the live boot() does). */
export function bootServices(): Promise<void> {
  if (booted) return booted;
  booted = (async () => {
    for (const name of list as string[]) {
      if (name === 'peerjs.min.js' || name === 'qrcode.js' || name === 'gifenc.js') continue;   // loaded when needed
      try { await loadLib(name); } catch (e) { console.warn('[services]', e); }
    }
    const MC = core.MC; MC._extDone = true; MC._ready = true;
    const cbs = MC._readyCbs.splice(0); cbs.forEach((f: () => void) => { try { f(); } catch (e) { console.warn(e); } });
    try { afterBoot(); } catch (e) { console.warn('[services] afterBoot', e); }   // paywall, route hooks, invite / consent
    bump();
  })();
  return booted;
}
export const MCx = () => core.MC as any;
