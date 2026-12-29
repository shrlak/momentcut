// 날짜·날씨 도장 (live js/stamp.js): a round postmark with the date, city and weather on the finished 4-cut. Prefs, the
// weather/city lookups (MET Norway, BigDataCloud — only after the tap) and the drawing are the live code
// (engine/extras/gen/stamp.gen.js); StampControls is buildControls(), StampSheet the editor dialog (also 설정 > 사진).
import { useEffect, useRef } from 'react';
import { useT } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { toast } from '../../components/Toast';
import * as E from '../../engine';
import { useSheet, commonStyles as c } from './common';
import s from './Stamp.module.css';

export function StampControls({ preview }: { preview?: boolean }) {
  const t = useT(); const X = useExtras(); const S = X.stamp;
  const prev = useRef<HTMLCanvasElement>(null);
  const P = S ? S.P() : null; const D = S ? S.data() : null;
  useEffect(() => {
    const el = prev.current; if (!el || !S) return; const x = el.getContext('2d')!; x.clearRect(0, 0, 240, 240);
    if (D.date || D.city || D.wx || D.temp != null) {
      let ink = '#f2c14e'; try { ink = E.state && E.state.cfg ? S.inkFor(E.state.cfg) : ink; } catch (e) { /* */ }
      x.fillStyle = '#f7f1e6'; x.beginPath(); x.arc(120, 120, 118, 0, 7); x.fill();   // live preview paper colour
      x.drawImage(S.stampCanvas(D, 220, ink), 10, 10, 220, 220);
    }
  });
  if (!S || !P) return null;
  const st = S.status(); const stText = P.mode === 'auto' && !S.busy() ? (st.t || S.statusText()) : st.t;
  return (
    <div className={s.box}>
      <label className={c.check}><input type="checkbox" checked={P.on} onChange={(e) => { S.set({ on: e.target.checked }); toast(t(e.target.checked ? '사진에 날짜 도장을 찍어요' : '도장을 껐어요')); }} /> {t('사진에 날짜·날씨 도장 찍기')}</label>
      {preview && <div className={s.prev}><canvas ref={prev} width={240} height={240} role="img" aria-label={t('도장 미리 보기')} /></div>}
      <div className={c.small}>{t('도시와 날씨')}</div>
      <div className={c.seg} role="group" aria-label={t('도시와 날씨')}>
        {[{ id: 'manual', name: '직접 입력' }, { id: 'auto', name: '내 위치로' }].map((it) =>
          <button key={it.id} type="button" aria-pressed={P.mode === it.id} onClick={() => S.set({ mode: it.id })}>{t(it.name)}</button>)}
      </div>
      {P.mode === 'manual' && <div className={s.box}>
        <div className={s.inputs}>
          <label>{t('도시')}<input type="text" maxLength={20} placeholder={t('예: 서울')} autoComplete="address-level2" defaultValue={P.city} onInput={(e) => S.setCity((e.target as HTMLInputElement).value)} /></label>
          <label>{t('기온 (°C, 선택)')}<input type="number" inputMode="numeric" min={-60} max={60} step={1} placeholder={t('예: 3')} defaultValue={P.temp} onInput={(e) => S.setTemp((e.target as HTMLInputElement).value)} /></label>
        </div>
        <div className={s.wx} role="group" aria-label={t('날씨')}>
          {[{ id: '', name: '없음' }, ...S.WX].map((w: any) => <button key={w.id} type="button" aria-pressed={P.wx === w.id} aria-label={t('날씨') + ' ' + t(w.name)} onClick={() => S.set({ wx: w.id })}>
            {w.id ? <WxIcon id={w.id} /> : <span aria-hidden="true">—</span>}<span>{t(w.name)}</span></button>)}
        </div>
        <div className={s.note}>{t('직접 입력하면 아무 데도 보내지 않아요.')}</div>
      </div>}
      {P.mode === 'auto' && <div className={s.box}>
        <Button onClick={() => S.refresh()}>{t('📍 위치로 가져오기')}</Button>
        <div className={s.st + (st.err ? ' ' + s.err : '')} aria-live="polite">{stText ? t(stText) : ''}</div>
        <div className={s.note}>{t('누르면 이 기기의 위치를 물어봐요. 위치는 약 1km 단위로 줄여서 날씨는 MET Norway(api.met.no)에, 도시 이름은 BigDataCloud에 보내요. 다른 곳에는 보내지 않고, 위치는 저장하지 않아요. 가져온 도시·날씨는 이번 방문 동안만 기억해요.')}</div>
        <div className={s.note}>{t('날씨 정보: Based on data from MET Norway (CC BY 4.0) · 도시 이름: BigDataCloud')}</div>
      </div>}
      <div className={c.small}>{t('도장에 넣을 것')}</div>
      <div className={s.shows}>
        {([['date', '날짜'], ['city', '도시'], ['wx', '날씨']] as const).map(([k, label]) =>
          <label key={k} className={c.check}><input type="checkbox" checked={P.show[k]} onChange={(e) => S.set({ show: { [k]: e.target.checked } })} /> {t(label)}</label>)}
      </div>
      <div className={c.small}>{t('위치')}</div>
      <div className={c.seg} role="group" aria-label={t('도장 위치')}>
        {S.POS.map((it: any) => <button key={it.id} type="button" aria-pressed={P.pos === it.id} onClick={() => S.set({ pos: it.id })}>{t(it.name)}</button>)}
      </div>
    </div>
  );
}
function WxIcon({ id }: { id: string }) {
  const ref = useRef<HTMLCanvasElement>(null); const X = useExtras();
  useEffect(() => { const x = ref.current?.getContext('2d'); if (!x || !X.stamp) return; x.clearRect(0, 0, 44, 44); const col = getComputedStyle(ref.current!).color || '#1f1c2b'; x.strokeStyle = col; x.fillStyle = col; X.stamp.glyph(x, id, 22, 22, 40); }, [id]);
  return <canvas ref={ref} width={44} height={44} aria-hidden="true" />;
}
export function StampSheet() {
  const t = useT(); const X = useExtras();
  const [open, setOpen] = useSheet('stamp', '/edit');
  if (!X.stamp || X.stamp.GUEST) return null;
  return (
    <Sheet open={open} onClose={() => setOpen(false)} title={t('날짜·날씨 도장')}>
      <StampControls preview />
      <div className={s.done}><Button variant="primary" onClick={() => setOpen(false)}>{t('완료')}</Button></div>
    </Sheet>
  );
}
