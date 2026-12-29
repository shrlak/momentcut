// 👯 친구와 같이 찍기 dialog (live js/duo.js modal): 방 만들기 / 코드 입력 → 방 코드 + QR, or the 6-digit code box.
import { useT } from '../../engine/i18n';
import { useStore } from '../../engine/together/common';
import * as Duo from '../../engine/together/duo';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { Qr } from './Qr';
import u from './ui.module.css';

export function DuoSheet() {
  const t = useT(); const d = useStore(Duo.duo);
  if (!d.modal) return null;
  const title = d.modal === 'choose' ? '👯 ' + t('친구와 같이 찍기') : d.modal === 'host' ? t('방 코드') : t('코드 입력');
  return (
    <Sheet open onClose={Duo.closeModal} title={title}>
      <div className={u.dlg}>
        {d.modal === 'choose' && <>
          <p>{t('서로 멀리 있어도 각자의 카메라로 한 프레임에 같이 찍혀요.')}</p>
          <div className={u.choices}>
            <Button variant="primary" onClick={Duo.startHost}>{t('방 만들기')}<small>{t('코드를 만들어 친구에게 알려요')}</small></Button>
            <Button onClick={() => Duo.openModal('guest')}>{t('코드 입력')}<small>{t('친구에게 받은 코드로 들어가요')}</small></Button>
          </div>
        </>}
        {d.modal === 'host' && <>
          <p>{t('친구가 이 코드를 입력하거나 QR을 찍으면 연결돼요.')}</p>
          <div className={u.code}>{d.code ? Duo.spaced(d.code) : '··· ···'}</div>
          <Qr text={d.code ? Duo.linkFor(d.code) : ''} size={360} label={t('방 코드 QR')} />
          <div className={u.row}><Button disabled={!d.code} onClick={Duo.copyLink}>🔗 {t('링크 보내기')}</Button></div>
          <p className={u.status} aria-live="polite">{t(d.hostStatus)}</p>
        </>}
        {d.modal === 'guest' && <>
          <p>{t('친구에게 받은 6자리 코드를 입력해 주세요.')}</p>
          <input className={u.codeIn} type="text" inputMode="numeric" pattern="[0-9]*" autoComplete="off" maxLength={6} placeholder="000000" aria-label={t('6자리 코드')}
            value={d.input} onChange={(e) => Duo.setInput(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') Duo.startGuest(d.input); }} autoFocus={!d.input} />
          <Button variant="primary" block disabled={d.joinDisabled} onClick={() => Duo.startGuest(d.input)} autoFocus={!!d.input}>{t('연결하기')}</Button>
          <p className={u.status} aria-live="polite">{t(d.guestStatus)}</p>
        </>}
      </div>
    </Sheet>
  );
}
