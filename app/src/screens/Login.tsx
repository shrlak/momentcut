// 로그인: the providers js/auth.js offers (Google, Kakao; Apple later). MC.auth.signIn does the real work.
import { useState } from 'react';
import { useT } from '../engine/i18n';
import { MCx } from '../engine/services';
import { useUser } from '../engine/useServices';
import { isReal, pageURL } from '../engine/account';
import { navigate } from '../router';
import { Page, Title } from '../components/Page';
import { Card } from '../components/Controls';
import { Button } from '../components/Button';
import s from './Login.module.css';

export function Login() {
  const t = useT(); const user = useUser(); const [busy, setBusy] = useState('');
  const A = MCx().auth;
  if (isReal(user)) { setTimeout(() => navigate('/settings/account', true), 0); }
  const provs: { id: string; label: string; button?: string }[] = A && A.providers ? A.providers() : [];
  return (
    <Page width="sm">
      <Title sub={t('로그인하면 요금제와 Moments, 프로필을 여러 기기에서 써요.')}>{t('로그인')}</Title>
      <Card>
        {!A ? <p className={s.calm}>{t('로그인은 준비 중이에요.')}</p> : provs.map((p) => (
          <Button key={p.id} block size="lg" className={s[p.id]} disabled={!!busy}
            icon={<span className={s.ic} dangerouslySetInnerHTML={{ __html: A.icon ? A.icon(p.id) : '' }} />}
            onClick={() => { setBusy(p.id); Promise.resolve(A.signIn(p.id)).finally(() => setBusy('')); }}>
            {busy === p.id ? t('여는 중…') : t(p.button || p.label)}
          </Button>
        ))}
        <p className={s.small}>{t('로그인하면')} <a href={pageURL('terms.html')} target="_blank" rel="noopener">{t('이용약관')}</a> · <a href={pageURL('privacy.html')} target="_blank" rel="noopener">{t('개인정보 처리방침')}</a>{t('에 동의하는 것으로 봐요.')}</p>
      </Card>
    </Page>
  );
}
