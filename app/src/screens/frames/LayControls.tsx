// 사진 수 + 모양 segments for a preview layout (frame editor stage bar, 내 프레임 grid) — js/frametab.js layControls.
import { useT } from '../../engine/i18n';
import { LAYS, COUNTS, layN, layLabel, layForCount } from '../../engine/frames/studio';
import { cx, uiStyles as u } from './ui';
import s from './LayControls.module.css';

export function LayControls({ value, onPick, label, className }: { value: string; onPick: (v: string) => void; label: string; className?: string }) {
  const t = useT();
  const n = layN(value);
  return (
    <>
      {COUNTS.length > 1 && <div className={cx(u.seg, s.cnt, className)} role="group" aria-label={t(label + ' 사진 수')}>
        {COUNTS.map((c) => <button key={c} type="button" className={c === n ? u.on : ''} aria-pressed={c === n} onClick={() => { if (layN(value) !== c) onPick(layForCount(c, value)); }}>{t(c + '컷')}</button>)}
      </div>}
      <div className={cx(u.seg, s.lay, className)} role="group" aria-label={t(label + ' 모양')}>
        {LAYS.filter((x) => x[2] === n).map(([v, nm]) => <button key={v} type="button" className={v === value ? u.on : ''} aria-pressed={v === value} aria-label={t(layLabel(v))} onClick={() => onPick(v)}>{t(nm)}</button>)}
      </div>
    </>
  );
}
