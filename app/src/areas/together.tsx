// Area plug file (together): 함께 tab — 친구와 원격 촬영 (duo), 릴레이, 폰 리모컨, 손님 폰 촬영 + 슬라이드쇼, 행사 모드, 행사 맞춤,
// 행사 앨범 and the link-opened guest pages. Screens live in src/screens/together/, engines in src/engine/together/.
import { createRoot } from 'react-dom/client';
import { Together } from '../screens/together/Together';
import { Relay } from '../screens/together/Relay';
import { RemotePhone } from '../screens/together/RemotePhone';
import { GuestGallery } from '../screens/together/GuestGallery';
import { EventKit } from '../screens/together/EventKit';
import { EvAlbum } from '../screens/together/EvAlbum';
import { SharedAlbum } from '../screens/together/SharedAlbum';
import { EventPage } from '../screens/together/EventMode';
import { Bridge } from '../screens/together/Bridge';
import { installMC, ready, MC, query } from '../engine/together/common';
import * as Duo from '../engine/together/duo';
import * as Remote from '../engine/together/remote';
import * as RelayE from '../engine/together/relay';
import * as Guests from '../engine/together/guests';
import * as Ev from '../engine/together/event';
import * as Kit from '../engine/together/eventkit';
import { EN as EN_T } from '../engine/together/en';
export { CamStage, CamPanel } from '../screens/together/CamExtras';
export { GuestBanner, GuestSend } from '../screens/together/GuestGallery';
export { addTogetherCard } from '../engine/together/cards';
export { printPhoto } from '../engine/together/event';

export const routes: Record<string, () => JSX.Element> = {
  '/together': Together, '/relay': Relay, '/remote': RemotePhone, '/guests': GuestGallery,
  '/eventkit': EventKit, '/evalbum': EvAlbum, '/eventmode': EventPage,
};
export const EN: Record<string, string> = EN_T;

/* ---------- guest pages opened by a link (they replace the app: no header, no tabs, no music) ---------- */
const ALBUM_RE = /^[A-Za-z0-9_-]{22}$/;
function guestKind(q: URLSearchParams): '' | 'remote' | 'relay' | 'album' {
  if (q.has('get')) return '';
  if (q.has('remote')) return 'remote';
  if (q.get('relay') != null && q.has('relay')) return 'relay';
  const a = q.get('album'); if (a && ALBUM_RE.test(a) && !q.has('join')) return 'album';
  return '';
}
/** App.tsx: `const guest = A_together.guestScreen(new URLSearchParams(location.search)); if (guest) return <>…sprite…{guest}<ToastHost /></>;` */
export function guestScreen(q: URLSearchParams): JSX.Element | null {
  const k = guestKind(q); (window as any).__mcTogetherGuest = true;
  if (k === 'remote') return <RemotePhone />;
  if (k === 'relay') return <Relay />;
  if (k === 'album') return <SharedAlbum id={q.get('album')!} />;
  return null;
}

/* ---------- boot (runs once, when App.tsx imports this file) ---------- */
installMC();
const M = MC();
const put = (k: string, v: any) => { if (M[k] == null) M[k] = v; };
put('duo', { state: Duo.duo, end: Duo.end, join: Duo.startGuest, host: Duo.startHost, open: () => Duo.openModal('choose') });
put('remote', { open: Remote.openHostPaid, close: Remote.closeHostDialog, connected: Remote.connected, hosting: Remote.hosting, press: Remote.press, status: Remote.status, _host: Remote.host, _phone: Remote.phone });
put('relay', { open: RelayE.openHubPaid, openRelay: RelayE.openRelay, offline: RelayE.openOffline, isConfigured: RelayE.isConfigured, known: () => RelayE.local.known.slice() });
put('gallery', { open: Guests.openGallery, _gal: Guests.gal, _hostURL: Guests.hostURL, get _host() { return { photos: Guests.gal.photos }; }, get _guest() { return { on: Guests.guest.on }; } });
put('event', { resetSession: Ev.resetSession, isOn: Ev.isOn, open: Ev.open, options: Ev.options, _t: Ev._t });
put('eventkit', { open: () => location.hash = '#/eventkit', openAlbum: Kit.openAlbum, events: () => Kit.kit.events.map((e: any) => ({ ...e })), active: () => (Kit.activeEv() ? { ...Kit.activeEv() } : null), zip: Kit.zip, _t: Kit._t });

const q0 = query(); const kind = guestKind(q0);
if (kind === 'remote') Remote.routeRemote(String(q0.get('remote') || ''));
if (kind === 'relay') RelayE.routeRelay(String(q0.get('relay')));
if (kind) document.body.classList.add(kind === 'remote' ? 'mcr-remote' : kind === 'relay' ? 'mcr-guest' : 'mcek-guest');
const joining = !kind && Guests.routeJoin(q0);
ready().then(() => {
  Ev.startEvent(); Kit.wireCapture();
  if (!kind && q0.has('duo')) Duo.routeDuo(String(q0.get('duo') || ''));
  if (joining) Guests.guestStart();
});
// Guest pages stay silent: the app's music starts on the first pointerdown/keydown (App.tsx listens on window, after us).
const quiet = (e: Event) => {
  const g = document.body.classList;
  if (!(g.contains('mcr-remote') || g.contains('mcr-guest') || g.contains('mcek-guest'))) return;
  const tg = e.target as Element | null; if (e.type === 'keydown' && tg && tg.closest && tg.closest('[role="dialog"],input,textarea')) return;
  e.stopImmediatePropagation();
};
addEventListener('pointerdown', quiet, true); addEventListener('keydown', quiet, true);

const host = document.createElement('div'); host.id = 'mc-together';
document.body.appendChild(host);
createRoot(host).render(<Bridge guest={() => guestScreen(query())} />);
