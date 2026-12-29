import { useEffect, useState } from 'react';
import { Mark, Wordmark } from './Brand';
import { Icon, Sym } from './Icon';
import { navigate } from '../router';
import { useT } from '../engine/i18n';
import { MCx } from '../engine/services';
import { useEngine } from '../engine';
import s from './Header.module.css';

/** Top bar: logo (→ home), more menu, home, account. */
export function Header({ onMenu, hideActions }: { onMenu?: () => void; hideActions?: boolean }) {
  const t = useT(); useEngine();
  const [user, setUser] = useState<any>(null);
  useEffect(() => { const B = MCx().backend; if (B && B.onUser) return B.onUser((u: any) => setUser(u)); }, []);
  const real = user && !user.is_anonymous;
  const name = real ? (MCx().auth && MCx().auth.nameOf ? MCx().auth.nameOf(user) : user.name) : '';
  return (
    <header className={s.bar}>
      <button type="button" className={s.logo} onClick={() => navigate('/')} title={t('처음으로')}>
        <Mark size={30} /><Wordmark size={22} /><span className="vh">Moment Cut</span>
      </button>
      {!hideActions && <div className={s.btns}>
        {onMenu && <button type="button" className={s.ib} onClick={onMenu} aria-label={t('메뉴')}><span className={s.dots} aria-hidden="true">•••</span></button>}
        <button type="button" className={s.ib} onClick={() => navigate('/')} aria-label={t('홈으로')}><Sym id="i-home" size={20} /></button>
        <button type="button" className={s.ib + ' ' + s.av} onClick={() => navigate(real ? '/settings/account' : '/login')} aria-label={real ? t('내 계정') : t('로그인')}>
          {real && user.photo ? <img src={user.photo} alt="" /> : real && name ? <b>{Array.from(String(name).trim())[0]?.toUpperCase()}</b> : <Icon name="pose" size={18} />}
        </button>
      </div>}
    </header>
  );
}
