import { useEffect, useMemo, useState } from 'react';
import { SPRITE } from './engine/legacy/icons.js';
import * as E from './engine';
import { exportCanvas } from './engine/export';
import { bootServices, installCompat, ROUTE_SCREEN, MCx } from './engine/services';
import { navigate, useRoute, currentRoute } from './router';
import { Header } from './components/Header';
import { TabBar } from './components/TabBar';
import { ToastHost, toast } from './components/Toast';
import { Home } from './screens/Home';
import { Start } from './screens/Start';
import { FramePick } from './screens/FramePick';
import { Camera } from './screens/Camera';
import { Select } from './screens/Select';
import { Editor } from './screens/Editor';
import { Receive } from './screens/Receive';
import { Settings } from './screens/Settings';
import { Login } from './screens/Login';
import { Account } from './screens/Account';
import { Pricing } from './screens/Pricing';
import { Gallery } from './screens/Gallery';
import { MenuSheet } from './screens/MenuSheet';
import { PwaHost } from './components/PwaHost';
import { NativeBar } from './components/NativeBar';
import { startPwa } from './engine/pwa';
import { startNative } from './engine/native';
import { Placeholder } from './screens/Placeholder';
import * as A_frames from './areas/frames';
import * as A_together from './areas/together';
import * as A_extras from './areas/extras';
import * as A_more from './areas/more';

// Routes. Each screen is one file in src/screens/ (see README.md for the map).
const ROUTES: Record<string, () => JSX.Element> = {
  '/': Home, '/start': Start, '/frame': FramePick, '/shoot': Camera, '/select': Select, '/edit': Editor,
  '/settings': Settings, '/settings/account': Account, '/login': Login, '/pricing': Pricing, '/gallery': Gallery,
  ...A_frames.routes, ...A_together.routes, ...A_extras.routes, ...A_more.routes,
};
const NO_TABS = new Set(['/', '/shoot']);

let booted = false;
function bootOnce() {
  if (booted) return; booted = true;
  E.setNavigator(navigate);
  installCompat({ toast, screen: () => ROUTE_SCREEN[currentRoute()] || '', go: navigate, exportCanvas });
  startNative();   // iOS app: album save, share sheet, haptics (js/native.js); nothing on the web
  startPwa();      // MC.pwa + the service worker (js/pwa.js); web only, root build only
  E.loadPrefs();
  // as the live app: restore the last edition's frame (the home screen still asks which edition)
  try { const p = JSON.parse(localStorage.getItem('merrycut:v1') || 'null'); const ed = p && E.EDS.includes(p.edition) ? p.edition : 'basic'; E.state.edition = ed; E.state.cfg = E.loadCfg(ed) || E.cfgFromPreset(E.ED[ed].first); document.body.classList.toggle('ed-' + ed, ed !== 'xmas'); } catch (e) { /* */ }
  // MC.requirePro / MC.billing.open become the React paywall right after the boot (src/engine/more/compat.ts afterBoot)
  bootServices();
  // the music starts on the first gesture away from home (live: init kick)
  const kick = () => { if (currentRoute() === '/') return; E.startMusic(); removeEventListener('pointerdown', kick, true); removeEventListener('keydown', kick, true); };
  addEventListener('pointerdown', kick, true); addEventListener('keydown', kick, true);
  if ((document as any).fonts && (document as any).fonts.addEventListener) (document as any).fonts.addEventListener('loadingdone', () => E.bump());
}

export function App() {
  bootOnce();
  const route = useRoute();
  const [menu, setMenu] = useState(false);
  const getId = useMemo(() => new URLSearchParams(location.search).get('get'), []);
  // page colours follow the frame (live "ambience"): frame screens → the frame's colours, editor → the finished strip
  useEffect(() => {
    const mode = ({ '/frame': 'cfg', '/shoot': 'cfg', '/select': 'cfg', '/start': 'cfg', '/edit': 'out' } as Record<string, string>)[route];
    if (!mode) E.ambReset(); else if (mode === 'cfg') E.ambFromCfg(E.state.cfg);
  }, [route]);
  useEffect(() => { MCx().hooks?.onShow?.forEach((f: (id: string) => void) => { try { f(ROUTE_SCREEN[route] || ''); } catch (e) { /* */ } }); }, [route]);
  if (getId) return <><div hidden dangerouslySetInnerHTML={{ __html: SPRITE }} /><Receive id={getId} /><ToastHost /></>;
  // a page opened by a link (?remote= phone remote, ?relay= relay friend, ?album= shared album) replaces the app
  const guest = A_together.guestScreen(new URLSearchParams(location.search)); if (guest) return <><div hidden dangerouslySetInnerHTML={{ __html: SPRITE }} />{guest}<ToastHost /></>;
  const Screen = ROUTES[route] || (() => <Placeholder title="없는 화면" what={route} />);
  return (
    <>
      <div hidden dangerouslySetInnerHTML={{ __html: SPRITE }} />
      <div className="app" style={{ minHeight: 'calc(100*var(--vh))', display: 'flex', flexDirection: 'column' }}>
        <Header onMenu={() => setMenu(true)} />
        <Screen />
        {!NO_TABS.has(route) && <TabBar />}
      </div>
      <MenuSheet open={menu} onClose={() => setMenu(false)} />
      <PwaHost />
      <NativeBar />
      <ToastHost />
    </>
  );
}
