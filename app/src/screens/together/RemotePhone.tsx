// 📱 리모컨 — the phone page (live s-remote): ?remote=<id> from the camera's QR (free), or 함께 › 폰을 리모컨으로 with a code.
// Big shutter, 멈추기, 마지막 컷 다시, timer, n/8 dots, live countdown. It never receives photos.
import { useEffect, useRef, useState } from 'react';
import { useT } from '../../engine/i18n';
import { useStore } from '../../engine/together/common';
import * as R from '../../engine/together/remote';
import { Button } from '../../components/Button';
import u from './ui.module.css';
import s from './RemotePhone.module.css';

export function RemotePhone() {
  const t = useT(); const p = useStore(R.phone);
  const [code, setCode] = useState('');
  const sec = useRef<HTMLElement>(null);
  useEffect(() => { const el = sec.current; if (!el || !p.flash) return; el.classList.remove(s.flash); void el.offsetWidth; el.classList.add(s.flash); }, [p.flash]);
  const st = p.st, conn = p.conn && !!st, dis = !conn;
  let big = '', label = '', sh = '촬영 시작', shDis = dis;
  if (!conn) label = p.hostId ? (p.connecting ? '연결하는 중이에요…' : '연결이 끊겼어요.') : '';
  else if (st!.guest) { label = '같이 찍기 중에는 친구 쪽에서 찍어요.'; shDis = true; }
  else if (st!.scr === 'select') label = '찍기 끝! 화면에서 네 장을 골라요.';
  else if (st!.scr === 'edit') label = '꾸미는 중이에요.';
  else if (st!.scr !== 'cam') label = '촬영 화면을 열면 찍을 수 있어요.';
  else if (st!.shooting && st!.count) { big = String(st!.count); label = st!.label || '카운트다운'; sh = '카운트다운 중'; shDis = true; }
  else if (st!.waiting) { label = (st!.label || '') + ' · ' + t('셔터를 눌러 찍어요'); sh = '찰칵'; }
  else if (st!.shooting) { label = st!.label || '찍는 중…'; sh = '찍는 중…'; shDis = true; }
  else { label = st!.retake >= 0 ? t(`${st!.retake + 1}번 컷을 다시 찍어요`) : '준비되면 셔터를 눌러요'; sh = st!.retake >= 0 ? '다시 찍기' : '촬영 시작'; shDis = !st!.canStart; }
  const tot = (st && st.total) || 8, n = (st && st.n) || 0;
  return (
    <main className={s.wrap} ref={sec as any} aria-labelledby="mcrRT">
      <div className={s.head}><h2 id="mcrRT">📱 {t('리모컨')}</h2><span className={s.pill + ' ' + (s[p.pillCls] || '')} role="status" aria-live="polite">{t(p.pill)}</span></div>
      {p.hostId ? (
        <div className={s.ctl}>
          <div className={s.big + (big ? ' ' + s.on : '')} aria-hidden="true">{big}</div>
          <p className={s.label} role="status" aria-live="polite">{t(label)}</p>
          <div className={s.dots} aria-hidden="true" title={`${n} / ${tot}`}>{Array.from({ length: tot }, (_, i) => <i key={i} className={i < n ? s.dotOn : ''} />)}</div>
          <button type="button" className={s.shutter} disabled={shDis} aria-label={t('셔터') + ': ' + t(sh)} onClick={() => R.cmd('shoot')}><span className={s.ring} /><span className={s.shT}>{t(sh)}</span></button>
          <div className={u.row}>
            <Button disabled={dis || !st!.shooting} onClick={() => R.cmd('stop')}>■ {t('멈추기')}</Button>
            <Button disabled={dis || !st!.canRetake} onClick={() => R.cmd('retake')}>↻ {t('마지막 컷 다시')}</Button>
          </div>
          <h3 className={s.h3}>{t('타이머')}</h3>
          <div className={s.seg} role="group" aria-label={t('타이머')}>
            {R.TIMERS.map((v) => { const on = conn && st!.timer === v; return <button key={v} type="button" className={on ? s.segOn : ''} aria-pressed={on} disabled={dis || st!.shooting} onClick={() => R.cmd('timer', { v })}>{v ? t(v + '초') : t('수동')}</button>; })}
          </div>
        </div>
      ) : (
        <div className={s.entry}>
          <p>{t('촬영할 기기(아이패드 등)에서 카메라 화면의 📱 폰으로 셔터를 누르고, 이 폰의 카메라로 QR을 찍어요.')}</p>
          {p.codeOk && <div className={s.join}>
            <label className={u.small} htmlFor="mcrCode">{t('촬영 기기 화면에 코드가 보이면 입력해요')}</label>
            <div className={u.row}>
              <input id="mcrCode" className={u.in + ' ' + s.codeIn} type="text" inputMode="numeric" autoComplete="one-time-code" maxLength={7} placeholder="123 456" aria-label={t('6자리 코드')} value={code} onChange={(e) => setCode(e.target.value)} />
              <Button variant="primary" disabled={p.joining} onClick={() => R.joinByCode(code)}>{t('연결하기')}</Button>
            </div>
            <p className={u.small} role="status" aria-live="polite">{t(p.joinMsg)}</p>
          </div>}
        </div>
      )}
      {p.hostId && !p.conn && !p.connecting && <Button variant="primary" onClick={R.retry}>{t('다시 연결')}</Button>}
      <p className={u.small + ' ' + s.note}>{t('이 폰에는 사진이 오지 않아요. 셔터 신호만 보내요.')}</p>
      <Button variant="link" onClick={R.leaveRemote}>{t('리모컨 끝내기')}</Button>
    </main>
  );
}
