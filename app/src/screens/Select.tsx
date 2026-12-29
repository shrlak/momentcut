// 네 장을 골라 주세요 (live s-select): tap in order, 이 컷만 다시 (retake one), then the editor.
import { useEffect } from 'react';
import * as E from '../engine';
import { useT } from '../engine/i18n';
import { navigate } from '../router';
import { Page, Title } from '../components/Page';
import { Button } from '../components/Button';
import { toast } from '../components/Toast';
import { thumb } from './Camera';
import s from './Select.module.css';

const COUNT_WORD: Record<number, string> = { 4: '네', 6: '여섯', 9: '아홉' };
export function Select() {
  const t = useT(); const st = E.useEngine(); const n = E.photoCount();
  useEffect(() => { if (!E.state.shots.length) navigate('/shoot', true); else E.setSelected(E.state.selected.filter((i) => i < E.state.shots.length)); }, []);
  const tog = (i: number) => { if (E.toggleSelect(i) === 'full') toast(t('{0}장까지 고를 수 있어요', { 0: n })); };
  const sub = st.shots.length < n ? t('{0}컷은 {1}장을 찍어야 해요. 전부 다시 찍어 주세요 ({2}/{0})', { 0: n, 1: E.shotCount(), 2: st.selected.length })
    : t('누른 순서대로 프레임에 들어가요 ({0}/{1})', { 0: st.selected.length, 1: n });
  const goEdit = () => { E.state.active = -1; E.state.orderPick = -1; navigate('/edit'); E.runHooks('onEditor'); };
  useEffect(() => { const k = (e: KeyboardEvent) => { if (e.key === 'Enter' && E.state.selected.length === E.photoCount()) { e.preventDefault(); goEdit(); } }; addEventListener('keydown', k); return () => removeEventListener('keydown', k); }, []);
  return (
    <Page width="lg">
      <Title sub={sub}>{t(`${COUNT_WORD[n] || n} 장을 골라 주세요`)}</Title>
      <div className={s.quick}>
        <Button size="sm" variant="ghost" onClick={() => E.setSelected(st.shots.map((_, i) => i))}>{t('앞의 {0}장', { 0: n })}</Button>
        <Button size="sm" variant="ghost" onClick={() => { const a = st.shots.map((_, i) => i); for (let i = a.length - 1; i > 0; i--) { const j = Math.random() * (i + 1) | 0; [a[i], a[j]] = [a[j], a[i]]; } E.setSelected(a); }}>🎲 {t('랜덤 {0}장', { 0: n })}</Button>
        <Button size="sm" variant="ghost" onClick={() => E.setSelected([])}>{t('선택 지우기')}</Button>
      </div>
      <div className={s.grid + (st.shots.length > E.SHOTS ? ' ' + s.many : '')}>
        {st.shots.map((c, i) => {
          const k = st.selected.indexOf(i);
          return (
            <div key={i} className={s.pick + (k >= 0 ? ' ' + s.sel : '')} role="button" tabIndex={0} aria-pressed={k >= 0} aria-label={t('{0}번 사진', { 0: i + 1 })}
              onClick={() => tog(i)} onKeyDown={(e) => { if (e.target === e.currentTarget && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); e.stopPropagation(); tog(i); } }}>
              <img src={thumb(c)} alt="" />
              {k >= 0 && <span className={s.n}>{k + 1}</span>}
              <button type="button" className={s.re} aria-label={t('이 컷만 다시 찍기 ({0}번)', { 0: i + 1 })}
                onClick={(e) => { e.stopPropagation(); E.state.retake = i; E.bump(); navigate('/shoot'); }}>↻ <span>{t('이 컷만 다시')}</span></button>
            </div>
          );
        })}
      </div>
      <div className={s.bottom}>
        <Button onClick={() => { E.state.retake = -1; E.homeReset(); navigate('/shoot'); }}>{t('전부 다시 찍기')}</Button>
        <Button variant="primary" disabled={st.selected.length !== n} onClick={goEdit}>{t('꾸미러 가기 →')}</Button>
      </div>
    </Page>
  );
}
