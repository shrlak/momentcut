import { useEffect } from 'react';
import { isNative } from '../engine/native';
import { Mark, Wordmark } from './Brand';
import { Icon, Sym } from './Icon';
import { navigate } from '../router';
import { useT } from '../engine/i18n';
import { MCx } from '../engine/services';
import { useEngine } from '../engine';
import { useUser, useServiceChange } from '../engine/useServices';
import { chipText } from '../engine/more/paywall';
import { skinAuthSheet } from '../engine/more/authskin';
import { MoreHost } from '../screens/more/MoreHost';
import '../screens/more/AuthSheet.css';
import s from './Header.module.css';

/** The live header row (index.html header + js/shell.js ⋯ + js/auth.js chip + js/billing.js plan badge), left → right:
 *  plan badge (only while a plan runs: 베이직 / 행사 / PRO / PLUS) · ⚙️ 설정 · ⋯ (phones ≤ 560 px: the badge, 설정 and
 *  전체 화면 move in here) · 전체 화면 · 🏠 홈 · profile (photo, initial, or a person mark; signed out → the login sheet).
 *  Also mounts <MoreHost/>, the "more" area's dialogs (paywall, waiver, 소식 받기, gift, message, capsule, album, cards). */
export function Header({ onMenu, hideActions }: { onMenu?: () => void; hideActions?: boolean }) {
  const t = useT(); useEngine(); useServiceChange('billing');
  const user = useUser();
  useEffect(() => { skinAuthSheet(); }, []);
  const A = MCx().auth; const B = MCx().backend;
  const real = !!(user && !user.is_anonymous);
  const name = real ? (A && A.nameOf ? A.nameOf(user) : user.name) : '';
  const ini = real && name && name !== '내 계정' ? Array.from(String(name).trim())[0] : '';
  const chip = chipText();
  const fs = () => { try { document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen(); } catch (e) { /* */ } };
  const acct = () => { if (real && MCx().account && MCx().account.open) MCx().account.open('profile'); else if (A && A.open) A.open(); else navigate('/login'); };
  const photo = real && /^https:\/\//.test(String(user.photo || '')) ? user.photo : '';
  return (
    <header className={s.bar}>
      <button type="button" className={s.logo} onClick={() => navigate('/')} title={t('처음으로')}>
        <Mark size={30} /><Wordmark size={22} /><span className="vh">Moment Cut</span>
      </button>
      {!hideActions && <div className={s.btns}>
        {chip && <button type="button" className={s.chip + ' ' + s.wideOnly} title={t(chip.title)} aria-label={t(chip.title)} onClick={() => MCx().pricing.open()}>{t(chip.text)}</button>}
        <button type="button" className={s.ib + ' ' + s.wideOnly} onClick={() => navigate('/settings')} title={t('설정')} aria-label={t('설정')}><Icon name="settings" size={20} /></button>
        {onMenu && <button type="button" className={s.ib + ' ' + s.narrowOnly} onClick={onMenu} title={t('더 보기')} aria-label={t('더 보기')} aria-haspopup="menu">
          <svg viewBox="0 0 24 24" width="24" height="24" aria-hidden="true" focusable="false" fill="currentColor"><circle cx="5.6" cy="12.2" r="1.55" /><circle cx="12" cy="11.9" r="1.55" /><circle cx="18.4" cy="12.1" r="1.55" /></svg></button>}
        {!isNative() && <button type="button" className={s.ib + ' ' + s.wideOnly} onClick={fs} title={t('전체 화면')} aria-label={t('전체 화면')}><Sym id="i-expand" size={20} /></button>}
        <button type="button" className={s.ib} onClick={() => navigate('/')} title={t('처음 화면으로 돌아가기')} aria-label={t('홈으로')}><Sym id="i-home" size={20} /></button>
        {B && B.configured && A && <button type="button" className={s.ib + ' ' + s.acct + (real ? ' ' + s.in : '')} onClick={acct}
          title={real ? t('내 정보') + ': ' + name : t('로그인')} aria-label={real ? t('내 정보') + ': ' + name : t('로그인')}>
          <span className={s.av}>{photo ? <img src={photo} alt="" referrerPolicy="no-referrer" decoding="async" /> : ini ? <span className={s.ini}>{ini.toUpperCase()}</span>
            : <span aria-hidden="true" dangerouslySetInnerHTML={{ __html: A.icon ? A.icon('user') : '' }} />}</span>
        </button>}
      </div>}
      <MoreHost />
    </header>
  );
}
