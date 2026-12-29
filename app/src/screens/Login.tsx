// #/login — the live app has no login page: login is js/auth.js's sheet ("Moment Cut 로그인": Google, Kakao; Apple off
// until the paid developer account). This route (other screens send people here) shows the same lead, provider buttons
// and legal line; each button opens the sheet, which shows progress and errors and signs in (MC.auth.signIn).
// Once signed in it goes on to 설정 > 계정.
import { useEffect } from 'react';
import * as E from '../engine';
import { useT } from '../engine/i18n';
import { MCx } from '../engine/services';
import { useUser } from '../engine/useServices';
import { isReal, pageURL } from '../engine/account';
import { navigate } from '../router';
import { Page } from '../components/Page';
import s from './Login.module.css';

export function Login() {
  const t = useT(); const user = useUser(); E.useEngine(); const A = MCx().auth;   // re-renders once the service modules (MC.auth) are there
  useEffect(() => { if (isReal(user)) navigate('/settings/account', true); }, [user]);
  const provs: { id: string; button: string }[] = A && A.providers ? A.providers() : [];
  return (
    <Page width="sm">
      <div className={s.card}>
        <h1>{t('Moment Cut 로그인')}</h1>
        {!A ? <p className={s.lead}>{t('로그인은 준비하고 있어요. 지금은 로그인하지 않아도 모든 기능을 쓸 수 있어요.')}</p> : <>
          <p className={s.lead}>{t('로그인하면 구독과 이용권을 다른 기기에서도 쓸 수 있어요.')}<br />{t('로그인하지 않아도 촬영은 그대로 할 수 있어요.')}</p>
          <div className={s.btns}>{provs.map((p) => (
            <button key={p.id} type="button" className={s.btn + ' ' + (s['p_' + p.id] || '')} onClick={() => { A.open(); A.signIn(p.id); }}>
              <span className={s.ic} aria-hidden="true" dangerouslySetInnerHTML={{ __html: A.icon ? A.icon(p.id) : '' }} />{t(p.button)}</button>))}</div>
          <p className={s.legal}>{t('로그인하면')} <a href={pageURL('terms.html')} target="_blank" rel="noopener">{t('이용약관')}</a>{t('과')} <a href={pageURL('privacy.html')} target="_blank" rel="noopener">{t('개인정보처리방침')}</a>{t('이 적용돼요.')}</p>
        </>}
      </div>
    </Page>
  );
}
