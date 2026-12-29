// What the live js/shell.js, js/account.js, js/pricing.js and the boot put on window.MC, for the service modules (loaded
// verbatim) and other areas' ports: MC.shell (go, openSettings, addSettingsSection, addViewerAction, saveFormat …),
// MC.account, MC.pricing, MC.billing.open → the React paywall, MC.saveBlob / download / drawQR, and the one-time run of
// MC.hooks.route (?mc_bill=, ?mc_pay=, ?invite=, ?capsule=) that the live init() does after the modules load.
// Nothing here replaces a property another area already set (each is filled only when missing), except MC.billing.open,
// MC.requirePro and MC.toast, which are the React dialogs / toast.
import * as core from '../legacy/core.js';
import { navigate, currentRoute } from '../../router';
import { saveBlob, download, drawQR } from '../export';
import { openPaywall, requirePro } from './paywall';
import { addSection, getPage, settingsChanged } from './settings';
import { openDialog, closeDialog, dialogs, anyOpen } from './ui';
import * as A from '../account';

const MC = core.MC as any;
const LS = 'momentcut:shell';
/* ---------- 기본 저장 형식 (live shell prefs.saveFmt) ---------- */
const prefs: { saveFmt: 'png' | 'jpg' } = (() => { try { return Object.assign({ saveFmt: 'png' }, JSON.parse(localStorage.getItem(LS) || '{}')); } catch (e) { return { saveFmt: 'png' }; } })();
export const saveFormat = () => (prefs.saveFmt === 'jpg' ? 'jpg' : 'png');
export function setSaveFormat(f: string) {
  prefs.saveFmt = f === 'jpg' ? 'jpg' : 'png';
  try { const o = JSON.parse(localStorage.getItem(LS) || '{}'); o.saveFmt = prefs.saveFmt; localStorage.setItem(LS, JSON.stringify(o)); } catch (e) { /* */ }
  settingsChanged(); core.MC.hooks && (MC._saveFmtCbs || []).forEach((f2: () => void) => { try { f2(); } catch (e) { /* */ } });
}

/* ---------- photo viewer extra buttons (MC.shell.addViewerAction) ---------- */
export type ViewerAction = { id: string; label: string; onClick: (item: any, blob: Blob | null) => void };
export const viewerActions: ViewerAction[] = [];
export function addViewerAction(a: ViewerAction) {
  if (!a || !a.id || typeof a.onClick !== 'function') return null;
  const i = viewerActions.findIndex((x) => x.id === a.id); if (i >= 0) viewerActions.splice(i, 1);
  viewerActions.push({ id: String(a.id), label: String(a.label || a.id), onClick: a.onClick });
  return { remove() { const k = viewerActions.findIndex((x) => x.id === a.id); if (k >= 0) viewerActions.splice(k, 1); } };
}

const TAB_ROUTE: Record<string, string> = { shoot: '/start', home: '/start', frame: '/frames', gallery: '/gallery', together: '/together', settings: '/settings', options: '/settings/shoot' };
/** MC.shell.openSettings(pane, {back:'cam'}) → #/settings/<pane> (back to the camera when opened from there) */
export function openSettings(pane?: string, opts?: { back?: string }) {
  const id = pane || '';
  const to = id ? (getPage(id) && KNOWN_ROUTES.has(id) ? '/settings/' + id : '/settings?p=' + encodeURIComponent(id)) : '/settings';
  navigate(to + (opts && opts.back === 'cam' ? (to.includes('?') ? '&' : '?') + 'from=cam' : ''));
}
/** pane ids with a route of their own (src/areas/more.tsx registers these) */
export const KNOWN_ROUTES = new Set(['account', 'pricing', 'event', 'message', 'gift', 'capsule', 'save', 'sound', 'stamp', 'lang', 'data', 'app', 'info', 'shoot']);

let installed = false;
/** Called at the end of services.installCompat (App's boot, before the modules load). */
export function installMoreCompat() {
  if (installed) return; installed = true;
  const put = (o: any, k: string, v: any) => { if (o[k] === undefined) o[k] = v; };
  put(MC, 'saveBlob', saveBlob); put(MC, 'download', download);
  put(MC, 'drawQR', (url: string, c: HTMLCanvasElement) => { drawQR(url, c); });
  put(MC, 'goFrame', () => navigate('/frame'));
  put(MC, 'goEditionPicker', () => navigate('/'));
  put(MC, 'confirmLeave', () => true);
  MC.shell = MC.shell || {};
  const S = MC.shell;
  put(S, 'go', (tab: string, o?: { pane?: string }) => { if (tab === 'settings' && o && o.pane) openSettings(o.pane); else navigate(TAB_ROUTE[tab] || '/start'); });
  put(S, 'tab', () => { const r = currentRoute(); return r.startsWith('/settings') || r === '/login' || r === '/pricing' ? 'settings' : r.startsWith('/gallery') ? 'gallery' : r.startsWith('/together') ? 'together' : r.startsWith('/frames') || r.startsWith('/market') ? 'frame' : 'shoot'; });
  put(S, 'update', () => settingsChanged());
  put(S, 'openSettings', openSettings);
  put(S, 'addSettingsSection', (title: string, node: HTMLElement, opts?: any) => addSection(String(title || ''), node || null, opts || {}));
  put(S, 'addViewerAction', addViewerAction);
  put(S, 'saveFormat', saveFormat); put(S, 'setSaveFormat', setSaveFormat);
  put(MC, 'pricing', { open: () => navigate('/settings/pricing'), refresh: () => settingsChanged() });
  put(MC, 'account', {
    open: (v?: string) => { if (!A.configured()) { MC.toast('계정 기능은 준비 중이에요'); return; } if (!A.signedIn()) { navigate('/login'); return; } navigate('/settings/account' + (v ? '?v=' + v : '')); },
    available: () => A.configured() && A.signedIn(), pendingInvite: A.pendingInvite,
    inviteLink: () => (A.configured() && A.signedIn() ? A.loadInvite().then((r: any) => (r && r.code ? A.inviteURL(r.code) : null)).catch(() => null) : Promise.resolve(null)),
    askConsent: () => (A.configured() && A.signedIn() ? askConsent(MC.backend.user() && MC.backend.user().id) : Promise.resolve(false)),
    refresh: () => settingsChanged(), view: () => new URLSearchParams(location.hash.split('?')[1] || '').get('v') || 'profile',
  });
  // the invite route hook (js/account.js) — runs with the others after the boot
  if (MC.hooks && Array.isArray(MC.hooks.route)) MC.hooks.route.push((q: URLSearchParams) => A.inviteRoute(q));
}

/** The 소식 받기 sheet once after the first sign-in (React <ConsentSheet/>). */
export function askConsent(uid: string): Promise<boolean> {
  return new Promise((resolve) => openDialog('consent', { uid, resolve: (v) => { closeDialog('consent'); resolve(v); } }));
}

let after = false;
/** Called by services.bootServices once the service modules have loaded and the onReady callbacks ran. */
export function afterBoot() {
  if (after) return; after = true;
  const b = MC.billing;
  if (b && !(window as any).MC_CONFIG?.ALL_FREE) {
    b.open = (feature?: string) => openPaywall(feature || null);
    MC.requirePro = requirePro;   // the one requirePro: the React paywall (live billing.js requirePro)
  }
  // the live init(): MC.hooks.route once, unless this is a ?get= receiver
  const q = new URLSearchParams(location.search);
  if (!q.get('get') && !MC._routeHooksRan) {
    MC._routeHooksRan = true;
    for (const f of MC.hooks.route || []) { try { if (f(new URLSearchParams(location.search))) break; } catch (e) { console.warn('[route]', e); } }
  }
  // after a real sign-in: the invite first (it must come before anything else is recorded), then birthday, then 소식 받기
  const B = MC.backend;
  if (B && B.configured && typeof B.onUser === 'function') {
    let lastUid: string | null = null;
    B.onUser((u: any) => {
      const real = u && !u.is_anonymous ? u.id : null;
      if (real && real !== lastUid) {
        setTimeout(() => { A.claimInvite(MC.toast).finally(() => A.birthdayCheck(MC.toast).finally(() => setTimeout(() => A.maybeAskConsent(real, askConsent, () => anyOpen() && !dialogs().consent), 1200))); }, 600);
      }
      lastUid = real;
    });
  }
  A.inviteHint(MC.toast);
}
