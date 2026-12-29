// 동작 셔터 (live js/gesture.js): ✌️ / ✋ (MediaPipe on this device) or saying "김치" presses the shutter. Recognition, hold
// timing and the shutter press are the live code (engine/extras/gen/gesture.gen.js); GestureChip is the feedback chip on the
// camera preview, GestureOptions the 설정 > 촬영 card.
import { useT } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import { toast } from '../../components/Toast';
import { commonStyles as c } from './common';
import s from './Gesture.module.css';

export function GestureChip() {
  const t = useT(); const X = useExtras(); const G = X.gesture;
  if (!G) return null;
  const ch = G.chip();
  return (<>
    {!ch.hidden && ch.text && <div className={s.chip + (ch.kind ? ' ' + s[ch.kind] : '')} style={{ ['--p' as any]: String(ch.p || 0) }} aria-hidden="true">
      <span className={s.ring} /><span className={s.t}>{t(ch.text)}</span></div>}
    <div className="vh" aria-live="polite">{ch.kind === 'done' ? t(ch.text) : ''}</div>
  </>);
}
export function GestureOptions() {
  const t = useT(); const X = useExtras(); const G = X.gesture;
  if (!G) return null;
  const row = (kind: 'hand' | 'voice', label: string, desc: string) => !G.available(kind) ? null : (
    <div className={s.row}>
      <label className={c.check}><input type="checkbox" checked={!!G.P[kind]} onChange={(e) => {
        G.setOn(kind, e.target.checked);
        if (kind === 'hand') toast(t(G.P.hand ? '손동작 셔터를 켰어요. 처음 한 번 인식 파일을 받아요' : '손동작 셔터를 껐어요'));
        else toast(t(G.P.voice ? '"김치" 셔터를 켰어요. 촬영 화면에서 마이크를 허용해 주세요' : '"김치" 셔터를 껐어요'));
        if (kind === 'hand' && G.P.hand) G.loadHand().catch(() => {});
      }} /> {t(label)}</label>
      <p className={c.small + ' ' + s.desc}>{t(desc)}</p>
    </div>
  );
  return (
    <div>
      {row('hand', '✌️ 브이나 ✋ 손바닥을 보이면 찍어요', '손을 0.5초쯤 그대로 들고 있으면 카운트다운이 시작돼요(수동 타이머면 바로 찍혀요). 화면은 이 기기 안에서만 살펴보고 어디에도 보내지 않아요. 처음 켤 때 인식 파일(약 20MB)을 한 번 받아요.')}
      {row('voice', '🗣️ "김치"나 "치즈"라고 말하면 찍어요', '브라우저의 음성 인식을 써요. Chrome에서는 말소리가 인식을 위해 Google 서버로 보내지고, Safari에서는 Apple 서버로 보내질 수 있어요. 촬영 화면에 있을 때만 들어요.')}
      {!G.available('hand') && !G.available('voice') && <p className={c.small}>{t('이 브라우저에서는 동작 셔터를 쓸 수 없어요.')}</p>}
      <p className={c.small}>{t('카운트다운이 진행 중일 때는 반응하지 않아요.')}</p>
    </div>
  );
}
