// Shared by the frame picker and the editor: 사진 수 (4·6·9컷), 모양 (세로·가로·사각형), 프레임 테마 grid.
import * as E from '../engine';
import { useT } from '../engine/i18n';
import { Segmented, Label } from './Controls';
import { StripCanvas } from './StripCanvas';
import { toast } from './Toast';
import s from './FrameControls.module.css';

export function CountLayout({ where }: { where: 'pre' | 'edit' }) {
  const t = useT(); const st = E.useEngine();
  const n = E.photoCount(), lay = st.cfg.layout, live = where === 'edit' && E.livePhotos();
  const hint = n === 4 ? t('{0}장을 찍고 마음에 드는 4장을 골라요', { 0: E.shotCount() }) : t('{0}장을 찍고 {1}장을 골라요 · 사람이 많은 모임에 좋아요', { 0: E.shotCount(), 1: n });
  return (
    <div className={s.cl}>
      <div><Label>{t('사진 수')}</Label>
        <Segmented label={t('사진 수')} value={n} onChange={(v) => toast(E.pickCount(v, where))}
          options={E.PHOTO_COUNTS.map((c: number) => ({ v: c, label: t('{0}컷', { 0: c }), title: t('{0}컷 · {1}장을 찍고 {0}장을 골라요', { 0: c, 1: E.SHOT_PLAN[c] }), disabled: live && st.shots.length < c && c !== n }))} /></div>
      <div><Label>{t('모양')}</Label>
        <Segmented label={t('모양')} value={lay} onChange={(v) => toast(E.pickLayout(v, where))}
          options={E.layoutsFor(n).map((L: any) => ({ v: L.id, label: t(L.name), title: E.layoutName(L.id) + ' (' + L.grid + ')' }))} /></div>
      <p className={s.hint}>{hint}</p>
    </div>
  );
}

/** 프레임 테마: one tile per preset of the edition, drawn with the current layout. */
export function PresetGrid() {
  const t = useT(); const st = E.useEngine(); const lay = st.cfg.layout, sc = lay === 'strip' ? 0.1 : 0.07;
  return (
    <div className={s.grid + (lay === 'strip' ? '' : ' ' + s.wideGrid)}>
      {E.forEd(E.PRESETS).map((P: any) => {
        const locked = E.presetLocked(P.id);
        return (
          <button key={P.id} type="button" className={st.cfg.preset === P.id ? s.on : ''} aria-pressed={st.cfg.preset === P.id}
            aria-label={t(P.name) + (locked ? ' (' + t('구독 필요') + ')' : '')}
            onClick={() => { if (locked) { Promise.resolve(E.MC.requirePro('frames')).then((ok: boolean) => { if (ok) E.applyPreset(P.id); }).catch(() => {}); return; } E.applyPreset(P.id); }}>
            <StripCanvas cfg={{ ...E.cfgFromPreset(P.id), layout: lay, message: '', dateOn: false, brandOn: false }} scale={sc} deps={[lay, st.edition]} />
            <span>{t(P.name)}</span>{locked && <i className={s.lock} aria-hidden="true">🔒</i>}
          </button>
        );
      })}
    </div>
  );
}
