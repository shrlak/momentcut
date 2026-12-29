// 반려동물 모드 (live js/pet.js): attention sounds before each shot, pet stickers and a pet frame pack. Sounds, art and
// frames are the live code (engine/extras/gen/pet.gen.js); PetControls = controls(), PetSheet = the "반려동물과 찍기" dialog,
// PetStickers = the 🐾 row in the editor's 스티커 tab.
import { useEffect, useRef } from 'react';
import { useT } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import * as E from '../../engine';
import { navigate } from '../../router';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { toast } from '../../components/Toast';
import { useSheet, commonStyles as c } from './common';
import s from './Pet.module.css';

export function PetControls() {
  const t = useT(); const X = useExtras(); const Pt = X.pet;
  if (!Pt) return null;
  const P = Pt.P(); const next = () => Pt.ROT[Pt.rot() % Pt.ROT.length];
  return (
    <div className={s.box}>
      <label className={c.check}><input type="checkbox" checked={P.on} onChange={(e) => { Pt.setOn(e.target.checked); toast(t(e.target.checked ? '반려동물 모드를 켰어요. 찍기 직전에 소리가 나요' : '반려동물 모드를 껐어요')); }} /> {t('찍기 직전에 소리로 시선 끌기')}</label>
      <div className={c.small}>{t('부르는 소리 (누르면 들려요)')}</div>
      <div className={s.seg} role="group" aria-label={t('부르는 소리')}>
        {Pt.SOUNDS.map((x: any) => <button key={x.id} type="button" aria-pressed={P.sound === x.id} onClick={() => { Pt.setSound(x.id); Pt.play(x.id === 'mix' ? next() : x.id); }}>{t(x.name)}</button>)}
      </div>
      <label className={s.vol}><span className={c.small}>{t('소리 크기')}</span>
        <input type="range" min="20" max="100" step="5" defaultValue={Math.round(P.vol * 100)} aria-label={t('소리 크기')}
          onChange={(e) => Pt.setVol(+e.target.value / 100)} onPointerUp={() => Pt.play(P.sound === 'mix' ? next() : P.sound)} onKeyUp={() => Pt.play(P.sound === 'mix' ? next() : P.sound)} /></label>
      <div className={s.row}>
        <Button onClick={() => { const r = Pt.play(); if (!r) toast(t('이 브라우저에서는 소리를 낼 수 없어요')); }}>{t('🔊 들어 보기')}</Button>
        <Button onClick={() => { const n = Pt.addFrames(); if (n) toast(t('내 프레임에 반려동물 프레임 {0}개를 넣었어요', { 0: n })); else if (n === 0 && (E.MC as any)._studio) toast(t('반려동물 프레임은 이미 내 프레임에 있어요')); }}>{t('🐾 반려동물 프레임 3개 넣기')}</Button>
      </div>
      <div className={c.small}>{t('타이머를 3초 이상으로 두면 마지막 1초에 소리가 나요. 수동 촬영이면 찍을 차례마다 소리가 나요. 꾸미기 화면의 스티커에 🐾 반려동물 줄이 생겨요.')}</div>
    </div>
  );
}
export function PetSheet() {
  const t = useT(); const X = useExtras();
  const [open, setOpen] = useSheet('pet');
  if (!X.pet || X.pet.GUEST) return null;
  return (
    <Sheet open={open} onClose={() => setOpen(false)} title={t('반려동물과 찍기')}>
      <div className={c.body}>
        <p className={c.lead}>{t('찍기 직전에 소리를 내서 카메라를 보게 해요.')}</p>
        <PetControls />
        <div className={s.row}><Button variant="primary" onClick={() => { if (!X.pet.P().on) X.pet.setOn(true); setOpen(false); navigate('/start'); }}>{t('📸 촬영하러 가기')}</Button></div>
      </div>
    </Sheet>
  );
}
/** 🐾 반려동물 sticker row (shown when pet mode is on or the frame uses pet stickers). */
export function PetStickers({ className }: { className?: string }) {
  const t = useT(); const X = useExtras(); E.useEngine(); const Pt = X.pet;
  if (!Pt || !(Pt.P().on || Pt.usesPet())) return null;
  return (
    <div className={s.stk} role="group" aria-label={t('반려동물 스티커')}>
      <div className={c.small}>{t('🐾 반려동물')}</div>
      <div className={className}>
        {Object.keys(Pt.ART).map((a) => <button key={a} type="button" aria-label={t('스티커') + ' ' + t(Pt.ART_NAMES[a])} title={t(Pt.ART_NAMES[a])} onClick={() => Pt.addSticker(a)}><PetArt a={a} /></button>)}
      </div>
    </div>
  );
}
function PetArt({ a }: { a: string }) {
  const ref = useRef<HTMLCanvasElement>(null); const X = useExtras();
  useEffect(() => { const x = ref.current?.getContext('2d'); if (!x || !X.pet) return; x.clearRect(0, 0, 64, 64); x.save(); x.translate(32, 34); X.pet.ART[a](x, 54); x.restore(); }, [a]);
  return <canvas ref={ref} width={64} height={64} />;
}
