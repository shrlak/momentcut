// 프레임 tab (#/frames · #/frames/studio · #/market): the "내 프레임 | 프레임 마켓" switch (hidden while a frame is being
// edited, as on the live app), the 내 프레임 grid, the frame editor, and the market. The tab remembers whether the market
// was open last ('momentcut:market:v1' {open}, same as js/market.js).
import { useEffect } from 'react';
import { useT } from '../../engine/i18n';
import { navigate, useRoute } from '../../router';
import { useStudio } from '../../engine/frames/studio';
import * as F from '../../engine/frames/session';
import * as M from '../../engine/frames/market';
import { MyFrames } from './MyFrames';
import { Studio } from './Studio';
import { FtDialogHost } from './Dialog';
import { Market } from '../market/Market';
import { cx, uiStyles as u } from './ui';
import s from './FramesTab.module.css';

export function FramesTab({ view }: { view: 'mine' | 'studio' | 'market' }) {
  const t = useT();
  const S = useStudio();
  const E = F.useFT();
  const route = useRoute();
  useEffect(() => {
    F.noteRoute(route);
    if (!S) return;
    if (view === 'studio' && !E) { navigate('/frames', true); return; }
    if (view === 'mine') {
      if (E && F.getMode() === 'edit') {
        // back from the editor → leave it (asks when unsaved); coming back to the tab from elsewhere → the editor again
        if (F.cameFrom() === '/frames/studio') F.leave(); else navigate('/frames/studio', true);
        return;
      }
      if (F.cameFrom() === '/market') M.setPrefOpen(false);   // back from the market
      else if (M.prefs.open) { navigate('/market', true); return; }
    }
    if (view === 'market') M.setPrefOpen(true);
  }, [view, !!S, !!E, route]);   // eslint-disable-line react-hooks/exhaustive-deps
  const editing = view === 'studio' && !!E;
  return (
    <main className={cx(s.page, editing && s.editing)}>
      {!editing && (
        <div className={s.switch}>
          <div className={u.seg} role="tablist" aria-label={t('프레임 보기')}>
            <button type="button" role="tab" aria-selected={view !== 'market'} className={view !== 'market' ? u.on : ''} tabIndex={view !== 'market' ? 0 : -1}
              onClick={() => { M.setPrefOpen(false); navigate('/frames'); }}>{t('내 프레임')}</button>
            <button type="button" role="tab" aria-selected={view === 'market'} className={view === 'market' ? u.on : ''} tabIndex={view === 'market' ? 0 : -1}
              onClick={() => { M.setPrefOpen(true); navigate('/market'); }}>{t('프레임 마켓')}</button>
          </div>
        </div>
      )}
      {!S ? <p className={s.loading}>{t('불러오는 중이에요…')}</p>
        : view === 'market' ? <Market />
        : editing ? <Studio />
        : <MyFrames />}
      <FtDialogHost />
    </main>
  );
}
