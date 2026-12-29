// "⚙︎ 촬영 옵션" in the camera's options sheet with the one-line summary (live js/shell.js buildCamLink / refreshCamLink).
import * as E from '../../engine';
import { useT } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import { navigate } from '../../router';
import { camSummary } from './ShootOptions';
import s from './CamLink.module.css';

export function CamOptionsLink() {
  const t = useT(); useExtras(); const st = E.useEngine();
  return (
    <div className={s.row}>
      <span className={s.sum}>{camSummary(t)}</span>
      <button type="button" className={s.link} aria-label={t('촬영 옵션 더 보기')} onClick={() => { if (st.shooting) return; navigate('/settings/shoot?from=cam'); }}>{t('⚙︎ 촬영 옵션')}</button>
    </div>
  );
}
