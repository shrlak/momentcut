// 설정 (live js/shell.js s-settings): a grouped list (iOS-settings style); each row opens a page.
// Phones: the list, and a tapped row pushes its page (‹ 설정 goes back). ≥ 901 px: the list on the left stays put
// (sticky, never cut off) while the page on the right scrolls. Pages come from the registry (src/engine/more/settings.ts):
// 계정, 요금제, 행사 모드, 사진 속 메시지, 선물 링크, 타임캡슐, 저장, 소리, 언어, 데이터, 앱, 정보, and any page another
// area adds. 촬영 옵션 has no row: the camera opens it (#/settings/shoot?from=cam) and ‹ goes back to the camera.
import { useEffect, useRef, useSyncExternalStore } from 'react';
import * as E from '../engine';
import { useT } from '../engine/i18n';
import { useUser, useServiceChange } from '../engine/useServices';
import { GROUPS, useSettingsPages, getPage, pageOK, rowVisible, firstPane, type SettingsPage } from '../engine/more/settings';
import { KNOWN_ROUTES } from '../engine/more/compat';
import { navigate, useRoute } from '../router';
import { Page } from '../components/Page';
import { Icon } from '../components/Icon';
import { DomNodes, LineIcon, MCard, Lead } from './more/parts';
import s from './Settings.module.css';

const mq = (q: string) => (f: () => void) => { const m = matchMedia(q); m.addEventListener('change', f); return () => m.removeEventListener('change', f); };
const TWO = '(min-width:901px)';
export const useTwoPane = () => useSyncExternalStore(mq(TWO), () => matchMedia(TWO).matches);
const hashQuery = () => new URLSearchParams((location.hash.split('?')[1]) || '');

/** The pane the address asks for: #/settings/<id> or #/settings?p=<id> */
function wantedPane(route: string): string {
  if (route.startsWith('/settings/')) return route.slice('/settings/'.length);
  return hashQuery().get('p') || '';
}
/** The address of a settings page. */
export function routeOf(id: string) { return KNOWN_ROUTES.has(id) ? '/settings/' + id : '/settings?p=' + encodeURIComponent(id); }

export function Settings() {
  const t = useT(); const route = useRoute(); const pages = useSettingsPages(); const two = useTwoPane();
  E.useEngine(); useUser(); useServiceChange('billing'); useServiceChange('wallet');
  useSyncExternalStore((f) => { addEventListener('hashchange', f); return () => removeEventListener('hashchange', f); }, () => location.hash);
  const fromCam = hashQuery().get('from') === 'cam';
  let id = wantedPane(route);
  if (id && !pageOK(getPage(id))) id = two ? firstPane() : '';
  if (!id && two) id = firstPane();
  const cur = id ? getPage(id) : null;
  const head = useRef<HTMLHeadingElement>(null);
  useEffect(() => { if (cur && wantedPane(route)) { try { head.current?.focus({ preventScroll: true }); } catch (e) { /* */ } } if (!two) window.scrollTo(0, 0); }, [cur && cur.id]);
  const back = () => { if (fromCam) { navigate('/shoot'); return; } navigate('/settings'); };
  const open = (p: SettingsPage) => { if (p.action) { try { p.action(); } catch (e) { console.warn('[settings] row', e); } return; } navigate(routeOf(p.id)); };
  const showList = two || !cur;
  return (
    <Page width="xl" className={s.page}>
      {showList && <div className={s.head}><h1 id="mcsSetT" tabIndex={-1}>{t('설정')}</h1><p>{t('계정, 요금제, 저장 방식을 바꿔요.')}</p></div>}
      <div className={s.wrap + (cur && !two ? ' ' + s.inpane : '')}>
        {showList && <nav className={s.nav} aria-label={t('설정 목록')}>
          {GROUPS.map(([g, label]) => {
            const rows = pages.filter((p) => p.group === g && rowVisible(p));
            if (!rows.length) return null;
            return <div key={g} className={s.group} role="group" aria-labelledby={'mcsG-' + g}>
              <h3 id={'mcsG-' + g}>{t(label)}</h3>
              <ul className={s.list} role="list">{rows.map((p) => {
                let v = ''; try { v = p.value ? String(p.value() || '') : ''; } catch (e) { v = ''; }
                const on = !!cur && cur.id === p.id && two;
                return <li key={p.id}><button type="button" className={s.rowbtn} aria-current={on ? 'true' : undefined} aria-label={t(p.title) + (v ? ', ' + t(v) : '')}
                  aria-controls={p.action ? undefined : 'mcsPane-' + p.id} onClick={() => open(p)}>
                  <LineIcon name={p.icon} className={s.rico} /><span className={s.rtt}>{t(p.title)}</span><span className={s.rval}>{v ? t(v) : ''}</span>
                  <span className={s.rchev} aria-hidden="true"><Icon name="chev" size={18} /></span></button></li>;
              })}</ul>
            </div>;
          })}
        </nav>}
        {cur && <div className={s.detail}>
          <div className={s.pane} id={'mcsPane-' + cur.id} role="region" aria-labelledby={'mcsPaneT-' + cur.id}>
            {(!two || fromCam) && <div className={s.backRow}><button type="button" className={s.back} onClick={back} aria-label={fromCam ? t('카메라로 돌아가기') : t('설정 목록으로')}>
              <Icon name="back" size={20} /><span>{fromCam ? t('카메라') : t('설정')}</span></button></div>}
            <div className={s.paneHead}><h2 id={'mcsPaneT-' + cur.id} ref={head} tabIndex={-1}>{t(cur.title)}</h2></div>
            {cur.lead && <Lead>{t(cur.lead)}</Lead>}
            {cur.Component && <cur.Component />}
            {cur.nodes && cur.nodes.length > 0 && <MCard><DomNodes nodes={cur.nodes} /></MCard>}
          </div>
        </div>}
      </div>
    </Page>
  );
}
