// 보정 · 배경 바꾸기 (live js/photofx.js, editor 사진 tab): skin / brightness / contrast sliders and the person cut-out
// over a new background (MediaPipe on this device). The per-photo processing, scenes and segmentation are the live code
// (engine/extras/gen/photofx.gen.js); this is the panel.
import { useEffect, useRef, useState } from 'react';
import * as E from '../../engine';
import { useT } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import s from './PhotoFx.module.css';

export function PhotoFxPanel() {
  const t = useT(); const X = useExtras(); const st = E.useEngine(); const F = X.photofx;
  const file = useRef<HTMLInputElement>(null);
  // sliders show the value while dragging; the engine applies it 90 ms later (live input → setAdjust, change → now)
  const [drag, setDrag] = useState<Record<string, number>>({});
  if (!F) return null;
  const FX = F.FX, sel: number[] = F.selectedShots();
  const ids = F.targets().map((i: number) => FX.bg[i] || 'none');
  const one = ids.length && ids.every((v: string) => v === ids[0]) ? ids[0] : null;
  const ST = F.status();
  const slider = (key: 'skin' | 'bright' | 'contrast', label: string, min: number, max: number) => {
    const v = key in drag ? drag[key] : FX[key];
    return (
      <label className={s.range}><span>{t(label)}</span>
        <input type="range" min={min} max={max} step="1" value={v} aria-label={t(label)}
          onChange={(e) => { const n = +e.target.value; setDrag((d) => ({ ...d, [key]: n })); F.setAdjust({ [key]: n }, false); }}
          onPointerUp={(e) => { F.setAdjust({ [key]: +(e.target as HTMLInputElement).value }, true); setDrag((d) => { const o = { ...d }; delete o[key]; return o; }); }}
          onKeyUp={(e) => { F.setAdjust({ [key]: +(e.target as HTMLInputElement).value }, true); setDrag((d) => { const o = { ...d }; delete o[key]; return o; }); }} />
        <output>{v}</output></label>
    );
  };
  return (<>
    <section className={s.sec}>
      <h3>{t('보정')}</h3>
      {slider('skin', '피부 보정', 0, 100)}
      {slider('bright', '밝기', -40, 40)}
      {slider('contrast', '대비', -40, 40)}
      <div className={s.row}><button type="button" className={s.btn} onClick={() => { setDrag({}); F.setAdjust({ skin: 0, bright: 0, contrast: 0 }, true); }}>{t('보정 처음으로')}</button></div>
      <p className={s.small}>{t('피부는 매끈하게, 눈·눈썹·머리카락은 또렷하게 둬요.')}</p>
    </section>
    <section className={s.sec} aria-busy={ST.kind === 'busy'}>
      <h3>{t('배경 바꾸기')}</h3>
      <p className={s.small}>{t('사람만 따서 배경을 바꿔요. 바꿀 사진을 고른 뒤 배경을 눌러요.')}</p>
      <div className={s.pick} role="group" aria-label={t('배경을 바꿀 사진')}>
        <button type="button" className={FX.target === 'all' ? s.on : ''} aria-pressed={FX.target === 'all'} aria-label={t('네 장 모두')} onClick={() => F.setTarget('all')}>{t('모두')}</button>
        {sel.map((si, k) => <button key={k + ':' + si} type="button" className={FX.target === k ? s.on : ''} aria-pressed={FX.target === k} aria-label={t('{0}번 사진만', { 0: k + 1 })} onClick={() => F.setTarget(k)}>
          <Thumb shot={st.shots[si]} /><span>{k + 1}</span></button>)}
      </div>
      <div className={s.tiles} role="group" aria-label={t('새 배경')}>
        {F.backgrounds().map((b: any) => <button key={b.id} type="button" className={b.id === one ? s.on : ''} aria-pressed={b.id === one}
          onClick={() => { if (b.id === 'upload') { file.current?.click(); return; } F.setBg(b.id); }}>
          <Tile id={b.id} ver={b.id === 'upload' ? FX.uploadVer : 0} />{t(b.name)}</button>)}
      </div>
      <input ref={file} type="file" accept="image/*" className={s.file} tabIndex={-1} aria-hidden="true"
        onChange={(e) => { const f = e.target.files && e.target.files[0]; e.target.value = ''; F.useUpload(f); }} />
      <p className={s.small + ' ' + s.st + (ST.kind ? ' ' + s[ST.kind] : '')} role="status" aria-live="polite">{ST.text ? t(ST.text) : ''}</p>
      <p className={s.small + ' ' + s.note}>{t('사진은 이 기기 안에서만 처리되고, 원본은 그대로 남아요.')}</p>
    </section>
  </>);
}
function Thumb({ shot }: { shot?: HTMLCanvasElement }) {
  const ref = useRef<HTMLCanvasElement>(null); const X = useExtras();
  useEffect(() => { const c = ref.current; if (!c || !shot || !X.photofx) return; try { X.photofx.drawCover(c.getContext('2d'), shot, 64, 48); } catch (e) { /* */ } }, [shot]);
  return <canvas ref={ref} width={64} height={48} />;
}
function Tile({ id, ver }: { id: string; ver: number }) {
  const ref = useRef<HTMLSpanElement>(null); const X = useExtras();
  useEffect(() => { const el = ref.current; if (!el || !X.photofx) return; const c = X.photofx.tileThumb(id); el.replaceChildren(c); }, [id, ver]);
  return <span ref={ref} className={s.tthumb} aria-hidden="true" />;
}
