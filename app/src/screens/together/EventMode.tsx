// 🔒 행사 모드 (live js/event.js): setup dialog (PIN ×2, idle 30/60/120 s, 프레임 고정), PIN question, the "다음 분을 위해"
// countdown, the header badge, the 이어서 하기 question, and the 설정 › 행사 모드 page (#/eventmode).
import { useEffect, useState } from 'react';
import { useT } from '../../engine/i18n';
import { useStore, MC } from '../../engine/together/common';
import * as Ev from '../../engine/together/event';
import * as G from '../../engine/together/guests';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { Page } from '../../components/Page';
import u from './ui.module.css';
import s from './EventMode.module.css';

function Pin({ id, label, value, onChange, onEnter, autoFocus }: { id?: string; label: string; value: string; onChange: (v: string) => void; onEnter?: () => void; autoFocus?: boolean }) {
  return <input id={id} className={u.pin} type="password" inputMode="numeric" pattern="[0-9]*" maxLength={4} autoComplete="off" aria-label={label} placeholder="••••" autoFocus={autoFocus}
    value={value} onChange={(e) => onChange(e.target.value.replace(/\D/g, '').slice(0, 4))} onKeyDown={(e) => { if (e.key === 'Enter' && onEnter) onEnter(); }} />;
}

export function EventSetup() {
  const t = useT(); const ui = useStore(Ev.evui);
  const [p1, setP1] = useState(''); const [p2, setP2] = useState(''); const [idle, setIdle] = useState(Ev.options().idle); const [lock, setLock] = useState(false); const [err, setErr] = useState('');
  useEffect(() => { if (ui.setup) { setP1(''); setP2(''); setErr(''); setIdle(Ev.options().idle); setLock(ui.setup.lock); } }, [ui.setup]);
  if (!ui.setup) return null;
  const ok = async () => { const e = await Ev.enable(p1, p2, idle, lock); if (e) { setErr(e); if (e === '두 PIN이 달라요') setP2(''); } };
  return (
    <Sheet open onClose={Ev.closeSetup} title={t('행사 모드')}>
      <div className={s.form}>
        <p>{t('손님이 쓰는 동안 메뉴를 숨기고, 다 찍고 나면 처음 화면으로 돌아가요. 끌 때는 PIN이 필요해요.')}</p>
        <label className={u.lbl} htmlFor="mcevP1">{t('관리자 PIN 4자리')}</label>
        <Pin id="mcevP1" label={t('관리자 PIN')} value={p1} onChange={setP1} autoFocus />
        <label className={u.lbl} htmlFor="mcevP2">{t('PIN 한 번 더')}</label>
        <Pin id="mcevP2" label={t('PIN 한 번 더')} value={p2} onChange={setP2} onEnter={ok} />
        <span className={u.lbl}>{t('아무도 안 쓰면 처음 화면으로')}</span>
        <div className={s.seg} role="group" aria-label={t('아무도 안 쓰면 처음 화면으로')}>
          {[30, 60, 120].map((v) => <button key={v} type="button" className={v === idle ? s.on : ''} aria-pressed={v === idle} onClick={() => setIdle(v)}>{t(v + '초')}</button>)}
        </div>
        <label className={u.check}><input type="checkbox" checked={lock} onChange={(e) => setLock(e.target.checked)} /><span>{t('지금 프레임으로 고정해요 (바로 촬영)')}</span></label>
        <div className={u.err} aria-live="polite">{t(err)}</div>
        <div className={u.row}><Button variant="primary" onClick={ok}>{t('행사 모드 켜기')}</Button><Button onClick={Ev.closeSetup}>{t('취소')}</Button></div>
        <p className={u.small}>{t('PIN을 잊으면 이 브라우저의 사이트 데이터를 지워야 풀려요.')}</p>
      </div>
    </Sheet>
  );
}
export function PinAsk() {
  const t = useT(); const ui = useStore(Ev.evui); const [v, setV] = useState(''); const [err, setErr] = useState('');
  useEffect(() => { setV(''); setErr(''); }, [ui.pin]);
  if (!ui.pin) return null;
  const P = ui.pin;
  const submit = async () => {
    if (!Ev.digits4(v)) { setErr('PIN 4자리를 넣어 주세요'); return; }
    const r = await Ev.checkPin(v);
    if (r === 'ok') { P.resolve(true); return; }
    setV(''); setErr(r === 'locked' ? '여러 번 틀렸어요. 30초 뒤에 다시 해 주세요' : 'PIN이 맞지 않아요');
  };
  return (
    <Sheet open onClose={() => P.resolve(false)} title={t(P.title)}>
      <div className={s.form}>
        {P.desc && <p>{t(P.desc)}</p>}
        <Pin label={t('관리자 PIN')} value={v} onChange={setV} onEnter={submit} autoFocus />
        <div className={u.err} aria-live="polite">{t(err)}</div>
        <div className={u.row}><Button variant="primary" onClick={submit}>{t('확인')}</Button><Button onClick={() => P.resolve(false)}>{t('취소')}</Button></div>
      </div>
    </Sheet>
  );
}
export function EventOver() {
  const t = useT(); const ui = useStore(Ev.evui);
  if (!ui.over) return null;
  return <div className={s.over} role="alertdialog" aria-label={t('처음 화면으로 돌아가요')}>
    <div className={s.box}><h2>{t('다음 분을 위해 처음 화면으로 돌아가요')}</h2><div className={s.num} aria-live="polite">{Math.max(0, ui.over)}</div>
      <Button variant="primary" autoFocus onClick={Ev.more}>{t('더 할게요')}</Button></div>
  </div>;
}
export function EventBadge() {
  const t = useT(); const ui = useStore(Ev.evui);
  if (!ui.on) return null;
  return <button type="button" className={s.badge} title={t('행사 모드 설정')} onClick={() => Ev.onBadge()}>🔒 {t('행사 모드')}</button>;
}
export function Recovery() {
  const t = useT(); const ui = useStore(Ev.evui);
  if (!ui.recovery) return null;
  const { n, mins } = ui.recovery;
  return <Sheet open onClose={() => { Ev.evui.recovery = null; Ev.evui.emit(); }} title={t('찍던 사진이 남아 있어요')}>
    <div className={s.form}><p>{t('이어서 할까요?')}</p><p className={u.small}>{t(`${n}장 · ${mins < 60 ? mins + '분' : Math.round(mins / 60) + '시간'} 전`)}</p>
      <div className={u.row}><Button variant="primary" autoFocus onClick={Ev.recoveryGo}>{t('이어서 하기')}</Button><Button onClick={Ev.recoveryDrop}>{t('지우기')}</Button></div></div>
  </Sheet>;
}
/** 설정 › 행사 모드 (live js/shell.js drawEvent pane). */
export function EventPage() {
  const t = useT(); const ui = useStore(Ev.evui); const o = Ev.options(); void ui; void MC;
  return <Page width="md">
    <div className={u.head}><h2>{t('행사 모드')}</h2></div>
    <div className={u.card}>
      <p>{t('손님이 쓰는 동안 메뉴를 숨기고, 다 찍으면 처음 화면으로 돌아가요. 끌 때는 관리자 PIN이 필요해요.')}</p>
      <div className={s.kv}><span>{t('상태')}</span><span className={o.on ? s.onTxt : ''}>{t(o.on ? '켜져 있어요' : '꺼져 있어요')}</span></div>
      <div className={s.kv}><span>{t('아무도 안 쓰면 처음으로')}</span><b>{t(o.idle + '초')}</b></div>
      <div className={s.kv}><span>{t('프레임 고정')}</span><b>{t(o.lock ? '고정해요' : '손님이 골라요')}</b></div>
      <div className={u.row}><Button variant="primary" onClick={() => Ev.open()}>🔒 {t('행사 모드 켜기')}</Button><Button onClick={G.openGallery}>📲 {t('손님 폰으로 찍기')}</Button></div>
      <p className={u.small}>{t('PIN, 시간, 프레임 고정은 켤 때 나오는 창에서 정해요. 행사 맞춤 프레임과 행사 앨범은 함께 탭에 있어요.')}</p>
    </div>
  </Page>;
}
