// 📱 폰으로 셔터 — host dialog on the camera (live js/remote.js host modal): QR / 6-digit code, status, 링크 복사, 연결 끊기.
import { useT } from '../../engine/i18n';
import { useStore, toast } from '../../engine/together/common';
import * as R from '../../engine/together/remote';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { Qr } from './Qr';
import u from './ui.module.css';

export function RemoteHost() {
  const t = useT(); const h = useStore(R.host);
  if (!h.open) return null;
  const on = h.state === 'connected';
  return (
    <Sheet open onClose={R.closeHostDialog} title={'📱 ' + t('폰으로 셔터')}>
      <div className={u.dlg}>
        <p>{t('폰 카메라로 QR을 찍으면 그 폰이 리모컨이 돼요. 와이파이든 LTE든 괜찮아요.')}</p>
        <Qr text={h.id && h.state !== 'opening' ? R.linkFor(h.id) : ''} size={240} label={t('폰으로 찍을 QR 코드')} />
        {h.code && <p>{t('QR 대신 코드로도 돼요 (폰: 함께 › 폰을 리모컨으로)')} <b className={u.calm}>{h.code.slice(0, 3) + ' ' + h.code.slice(3)}</b></p>}
        <p className={u.status} role="status" aria-live="polite">{t(h.text)}</p>
        <div className={u.row}>
          <Button disabled={!h.id} onClick={R.copyLink}>{t('링크 복사')}</Button>
          {on && <Button onClick={() => { R.stopHost(); R.closeHostDialog(); toast('폰 리모컨 연결을 끊었어요'); }}>{t('연결 끊기')}</Button>}
        </div>
        <p className={u.small}>{t('폰에는 사진이 가지 않고 셔터 신호만 오가요. 연결은 이 창을 닫아도 유지돼요.')}</p>
      </div>
    </Sheet>
  );
}
