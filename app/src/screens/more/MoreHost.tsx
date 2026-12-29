// Every "more" dialog, mounted once (by the header, which every app screen has): the paywall and the EU/UK waiver,
// the 소식 받기 sheet, confirm boxes, and the gift / message / time-capsule / album / card makers. Each opens through
// src/engine/more/ui.ts (openDialog) — from the live service modules (MC.requirePro, MC.billing.open …) or a screen.
import { Suspense } from 'react';
import { GiftMake } from './Gift';
import { MessageModal } from './Message';
import { CapsuleModal } from './Capsule';
import { AlbumOverlay, AlbumEdit, AlbumTag } from './Album';
import { CardsMaker } from './Cards';
import { useDialogs, closeDialog } from '../../engine/more/ui';
import { useT } from '../../engine/i18n';
import { Paywall, WaiverDialog } from './Paywall';
import { ConsentSheet } from '../Account';
import { Modal } from './parts';
import s from './MoreHost.module.css';

export function MoreHost() {
  const d = useDialogs(); const t = useT();
  return (
    <Suspense fallback={null}>
      {d.paywall && <Paywall feature={d.paywall.feature} />}
      {d.waiver && <WaiverDialog productId={d.waiver.productId} resolve={d.waiver.resolve} />}
      {d.consent && <ConsentSheet onDone={d.consent.resolve} />}
      {d.gift && <GiftMake />}
      {d.message && <MessageModal kind={d.message.kind} />}
      {d.capsule && <CapsuleModal {...d.capsule} />}
      {d.album && <AlbumOverlay {...d.album} />}
      {d.albumEdit && <AlbumEdit {...d.albumEdit} />}
      {d.albumTag && <AlbumTag itemId={d.albumTag.itemId} />}
      {d.cards && <CardsMaker kind={d.cards.kind} tpl={d.cards.tpl} />}
      {d.confirm && <Modal onClose={() => { const c = d.confirm!; closeDialog('confirm'); c.resolve(false); }} title={d.confirm.title} labelId="mcsCfT" z={220} className={s.confirm}>
        <p className={s.text}>{d.confirm.text}</p>
        <div className={s.row}>
          <button type="button" className={s.sec} onClick={() => { const c = d.confirm!; closeDialog('confirm'); c.resolve(false); }}>{t('취소')}</button>
          <button type="button" className={s.pri + (d.confirm.danger ? ' ' + s.danger : '')} data-autofocus onClick={() => { const c = d.confirm!; closeDialog('confirm'); c.resolve(true); }}>{d.confirm.ok}</button>
        </div>
      </Modal>}
    </Suspense>
  );
}
