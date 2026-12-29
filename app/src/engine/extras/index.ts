// Editor + camera extensions (live js/doodle.js, photofx.js, motion.js, flipbook.js, tilt.js, stamp.js, pet.js, outfit.js,
// pose.js, gesture.js and index.html "page snow"). Their engine parts are generated verbatim into ./gen/ by
// tools/extract-extras.mjs; this file gives them the bridge B they need and installs them in the live script order,
// after the service modules (billing.js …) have booted — as on the live site, so hook order (and pixels) match.
// The React screens read the modules through `X` and re-render with useExtras().
import { useSyncExternalStore } from 'react';
import * as core from '../legacy/core.js';
import { state, onEngine, bump } from '../store';
import { t } from '../i18n';
import * as Cam from '../camera';
import { loadLib } from '../services';
import * as X_ from './gen/index';
import './slots';

const MC = core.MC as any;

/* ---------- a small store for the extension modules' own state (React re-renders on xbump) ---------- */
let ver = 0; const subs = new Set<() => void>();
export function xbump() { ver++; subs.forEach((f) => { try { f(); } catch (e) { console.warn(e); } }); }
const sub = (f: () => void) => { subs.add(f); return () => { subs.delete(f); }; };
/** Re-render when any extension module changes (status lines, switches, chips …). */
export function useExtras() { useSyncExternalStore(sub, () => ver); return X; }

/* ---------- per-module UI bridges: the generated code calls UI.sync() / UI.open() …; screens set open/leave/… ---------- */
const mk = () => ({ sync: xbump } as Record<string, any>);
export const UI = { doodle: mk(), photofx: mk(), motion: mk(), flipbook: mk(), tilt: mk(), stamp: mk(), pet: mk(), outfit: mk(), pose: mk(), gesture: mk() };

/** Where lib/mediapipe lives: the live site's copy (the preview at /momentcut/next/ shares the origin), not a second 20 MB copy. */
export const MP_BASE = (() => {
  const b = import.meta.env.BASE_URL || '/';
  const env = (import.meta.env as any).VITE_MC_MEDIAPIPE as string | undefined;
  if (env) return env.endsWith('/') ? env : env + '/';
  return /\/next\/$/.test(b) ? b.replace(/next\/$/, '') + 'lib/mediapipe/' : b + 'lib/mediapipe/';
})();

/* ---------- camera: the countdown text / shot label the live modules watched on #count / #shotLabel ---------- */
const camSubs = new Set<(c: typeof Cam.live) => void>();
let lastCam = '';
onEngine(() => {
  const k = Cam.live.count + '\u0001' + Cam.live.label + '\u0001' + state.shooting;
  if (k === lastCam) return; lastCam = k;
  camSubs.forEach((f) => { try { f(Cam.live); } catch (e) { console.warn('[extras] cam', e); } });
});
function onCam(f: (c: typeof Cam.live) => void) { camSubs.add(f); return () => { camSubs.delete(f); }; }

/* ---------- page snow (live #snow canvas behind the app) ---------- */
let snowEl: HTMLCanvasElement | null = null;
function snowCanvas() {
  if (snowEl) return snowEl;
  snowEl = document.createElement('canvas'); snowEl.id = 'snow'; snowEl.setAttribute('aria-hidden', 'true');
  // behind the app (z-index:-1 keeps it under the content without touching App.tsx); hidden when printing
  snowEl.style.cssText = 'position:fixed;inset:0;width:100%;height:100%;pointer-events:none;z-index:-1';
  document.body.insertBefore(snowEl, document.body.firstChild);
  const st = document.createElement('style'); st.textContent = '@media print{#snow{display:none!important}} @media (prefers-reduced-motion:reduce){#snow{display:none}}'; document.head.appendChild(st);
  return snowEl;
}

const B = (ui: Record<string, any>) => ({ ui, t, onCam, cam: () => Cam.live, press: () => { Cam.pressShutter(); }, canPress: () => Cam.canPress() && !!Cam.live.video, MP_BASE, snowCanvas });

/* ---------- the modules (filled in at install) ---------- */
export const X: {
  ready: boolean; doodle: any; photofx: any; motion: any; flipbook: any; tilt: any; stamp: any; pet: any; outfit: any; pose: any; gesture: any;
} = { ready: false, doodle: null, photofx: null, motion: null, flipbook: null, tilt: null, stamp: null, pet: null, outfit: null, pose: null, gesture: null };

/** The camera API the live modules (js/duo.js, remote.js, relay.js, event.js …) call on MC, for the other areas' ports. */
function camCompat() {
  Object.assign(MC, {
    openCamera: (demo?: boolean, id?: string) => Cam.openCamera(!!demo, id), stopCamera: Cam.stopCamera, resetShots: Cam.resetShots,
    shootAll: Cam.shootAll, cancelShooting: Cam.cancelShooting, captureVideo: Cam.captureVideo, startRec: Cam.startRec, stopRec: Cam.stopRec,
    setCamIdle: () => { Cam.idleLabel(); bump(); }, renderThumbs: () => bump(), refreshPreviews: () => bump(),
    camPress: () => Cam.pressShutter(), camCanPress: Cam.canPress, camLive: () => Cam.live,
  });
  if (!MC.flash) MC.flash = () => { core.shutter(); Cam.live.flash++; bump(); };
}

let installed = false;
function installAll() {
  if (installed) return; installed = true;
  camCompat();
  loadLib('gifenc.js').catch((e) => console.warn('[extras] gifenc', e));   // live loads lib/gifenc.js at start-up (MCGif)
  const go = (name: keyof typeof UI, f: (b: any) => any) => { try { (X as any)[name] = f(B(UI[name])) || null; } catch (e) { console.warn('[extras] install', name, e); } };
  // live <script> order: motion, pose, photofx, doodle, gesture, flipbook, outfit, tilt, stamp, pet
  go('motion', X_.motion); go('pose', X_.pose); go('photofx', X_.photofx); go('doodle', X_.doodle); go('gesture', X_.gesture);
  go('flipbook', X_.flipbook); go('outfit', X_.outfit); go('tilt', X_.tilt); go('stamp', X_.stamp); go('pet', X_.pet);
  X.ready = true; xbump(); bump();
}
// page snow runs from the start, as the live index.html does (next task: this module is imported while i18n.ts is still loading)
setTimeout(() => { try { X_.snow(B({})); } catch (e) { console.warn('[extras] snow', e); } }, 0);
MC.onReady(installAll);

/** Everything the editor picture depends on besides cfg/stickers (doodle strokes and mode, 보정/배경, 도장, 미션 이름). */
export function renderSig(): string {
  try {
    return [MC.doodle ? MC.doodle.sig() + (X.doodle && X.doodle.mode() ? 'm' : '') : '', MC.photofx ? MC.photofx.sig() : '',
      MC.stamp2 ? JSON.stringify(MC.stamp2.prefs()) + JSON.stringify(MC.stamp2.data()) : '',
      MC.pose ? (MC.pose.sticker() ? 's' : '') + JSON.stringify(MC.pose.results()) : '', ver].join('|');
  } catch (e) { return String(ver); }
}
