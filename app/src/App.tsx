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
import { Placeholder } from './screens/Placeholder';

// Routes. Each screen is one file in src/screens/ (see README.md for the map).
const ROUTES: Record<string, () => JSX.Element> = {
  '/': Home, '/start': Start, '/frame': FramePick, '/shoot': Camera, '/select': Select, '/edit': Editor,
  '/settings': Settings, '/settings/account': Account, '/login': Login, '/pricing': Pricing, '/gallery': Gallery,
  '/frames': () => <Placeholder title="프레임" what="내 프레임 · 프레임 만들기(스튜디오) · 프레임 마켓" />,
  '/market': () => <Placeholder title="프레임 마켓" what="둘러보기 · 자세히 · 올리기 · 공식 프레임" />,
  '/together': () => <Placeholder title="함께" what="친구와 원격 촬영 · 릴레이 · 폰 리모컨 · 손님 폰 촬영 · 행사 모드" />,
};
const NO_TABS = new Set(['/', '/shoot']);

let booted = false;
function bootOnce() {
  if (booted) return; booted = true;
  E.setNavigator(navigate);
  installCompat({ toast, screen: () => ROUTE_SCREEN[currentRoute()] || '', go: navigate, exportCanvas });
  E.loadPrefs();
  // as the live app: restore the last edition's frame (the home screen still asks which edition)
  try { const p = JSON.parse(localStorage.getItem('merrycut:v1') || 'null'); const ed = p && E.EDS.includes(p.edition) ? p.edition : 'basic'; E.state.edition = ed; E.state.cfg = E.loadCfg(ed) || E.cfgFromPreset(E.ED[ed].first); document.body.classList.toggle('ed-' + ed, ed !== 'xmas'); } catch (e) { /* */ }
  bootServices().then(() => {
    // the React paywall replaces billing.js's own sheet
    const MC = MCx(); const orig = MC.requirePro;
    if (MC.billing && typeof orig === 'function' && !(window as any).MC_CONFIG?.ALL_FREE) MC.requirePro = async (feature: string) => { if (MC.billing.has && MC.billing.has(feature)) return true; navigate('/pricing'); return false; };
  });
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
      <ToastHost />
    </>
  );
}
