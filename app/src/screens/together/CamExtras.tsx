// What the 함께 features add to the camera screen (live #stage overlays and #slotCam):
//   CamStage — 같이 찍기 live picture (host left / guest right), 나/친구 tags, waiting text with the code; 📱 리모컨 연결됨 badge.
//   CamPanel — 📱 폰으로 셔터 button (paid) and the 👯 같이 찍기 panel (코드 보기 / 연결 끊기).
// Camera.tsx can render these in place (<CamStage/> inside the stage, <CamPanel/> above 촬영 시작); until it does, the
// together Bridge mounts them there through portals.
import { useEffect, useRef } from 'react';
import { useT } from '../../engine/i18n';
import { useEngine } from '../../engine';
import { useStore } from '../../engine/together/common';
import * as Duo from '../../engine/together/duo';
import * as R from '../../engine/together/remote';
import s from './CamExtras.module.css';

export function CamStage() {
  const t = useT(); const d = useStore(Duo.duo); const h = useStore(R.host);
  const box = useRef<HTMLDivElement>(null);
  useEffect(() => {   // the engine paints into its own canvas (also the session-video source); show it here
    const el = box.current, c = Duo.liveCanvas(); if (!el) return;
    if (c && c.parentNode !== el) el.insertBefore(c, el.firstChild);
    if (c) c.className = s.live;
  });
  const host = d.role === 'host';
  return (
    <div className={s.stage} data-mc-together="stage" aria-hidden={!d.active && h.state !== 'connected'}>
      {d.active && <div ref={box} className={s.ov}>
        <span className={s.tag + ' ' + s.l}>{t(host ? '나' : '친구')}</span>
        <span className={s.tag + ' ' + s.r}>{t(host ? '친구' : '나')}</span>
        {!d.remoteOK && <div className={s.wait + ' ' + (host ? s.wr : s.wl)}>
          {host && !d.connected && d.code ? <>{t('친구를 기다리는 중…')}<b>{Duo.spaced(d.code)}</b>{t('이 코드를 친구에게 알려 주세요')}</> : t('친구 카메라를 기다리는 중…')}
        </div>}
      </div>}
      {h.state === 'connected' && !d.active && <span className={s.badge}>📱 {t('리모컨 연결됨')}</span>}
    </div>
  );
}

export function CamPanel() {
  const t = useT(); const d = useStore(Duo.duo); const h = useStore(R.host); useEngine();
  const on = h.state === 'connected';
  return (
    <div className={s.panel} data-mc-together="panel">
      {d.active && <div className={s.duo}>
        <div className={s.dt}>👯 {t('친구와 같이 찍기')}</div>
        <div className={s.ds}>{d.role !== 'host' ? t(Duo.GUEST_IDLE) : !d.connected ? t(`코드 ${Duo.spaced(d.code || '······')} · 친구를 기다리는 중이에요`) : t('친구와 연결됐어요. 촬영 시작을 누르면 같이 찍혀요')}</div>
        {d.role === 'host' && d.blockedBtn && <div className={s.ds}>{t(Duo.WAIT_BTN)}</div>}
        <div className={s.row}>
          {d.role === 'host' && <button type="button" onClick={() => Duo.openModal('host')}>{t('코드 보기')}</button>}
          <button type="button" onClick={Duo.end}>{t('연결 끊기')}</button>
        </div>
      </div>}
      {d.role !== 'guest' && <button type="button" className={s.remote + (on ? ' ' + s.on : '')} aria-label={on ? t('폰 리모컨 연결됨, 연결 설정 열기') : t('폰으로 셔터 누르기 설정')} onClick={R.openHostPaid}>
        {on ? '📱 ' + t('폰 리모컨 연결됨') : '📱 ' + t('폰으로 셔터')}</button>}
    </div>
  );
}
