// 설정: 촬영 기본값, 언어, 계정, 요금제, 정보. (live js/shell.js 설정 + js/i18n.js toggle)
import * as E from '../engine';
import { useT, setLang, lang } from '../engine/i18n';
import { useUser } from '../engine/useServices';
import { MCx } from '../engine/services';
import { pageURL, isReal } from '../engine/account';
import { navigate } from '../router';
import { Page, Title } from '../components/Page';
import { Card, Segmented, Switch } from '../components/Controls';
import { Button } from '../components/Button';
import s from './Settings.module.css';

export function Settings() {
  const t = useT(); const st = E.useEngine(); const user = useUser();
  const set = (k: 'mirror' | 'sound' | 'guide', v: boolean) => { E.state[k] = v; E.savePrefs(); E.bump(); };
  const real = isReal(user); const B = MCx().backend;
  const name = real ? (MCx().auth?.nameOf ? MCx().auth.nameOf(user) : user.name) : '';
  return (
    <Page width="md">
      <Title>{t('설정')}</Title>
      <Card title={t('계정')}>
        {!B || !B.configured ? <p className={s.calm}>{t('로그인은 준비 중이에요.')}</p>
          : real ? <div className={s.acct}>
              <span className={s.av}>{user.photo ? <img src={user.photo} alt="" /> : Array.from(String(name || '🙂'))[0]}</span>
              <div className={s.who}><b>{name}</b><small>{user.email || ''}</small></div>
              <Button size="sm" variant="primary" onClick={() => navigate('/settings/account')}>{t('내 계정')}</Button>
            </div>
          : <div className={s.acct}><p className={s.calm}>{t('로그인하면 요금제와 Moments를 여러 기기에서 써요.')}</p><Button size="sm" variant="primary" onClick={() => navigate('/login')}>{t('로그인')}</Button></div>}
        <div className={s.links}><Button variant="link" onClick={() => navigate('/pricing')}>{t('요금제 보기')}</Button>
          {real && <Button variant="link" onClick={() => MCx().auth.signOut()}>{t('로그아웃')}</Button>}</div>
      </Card>
      <Card title={t('촬영')}>
        <div className={s.row}><span>{t('타이머')}</span>
          <Segmented label={t('타이머')} value={st.timer} onChange={(v) => { E.state.timer = v; E.savePrefs(); E.bump(); }}
            options={[{ v: 0, label: t('수동') }, { v: 3, label: t('3초') }, { v: 5, label: t('5초') }, { v: 10, label: t('10초') }]} /></div>
        <Switch checked={st.mirror} onChange={(v) => set('mirror', v)}>{t('거울 모드 (좌우 반전)')}</Switch>
        <Switch checked={st.sound} onChange={(v) => set('sound', v)}>{t('카운트다운 소리')}</Switch>
        <Switch checked={st.guide} onChange={(v) => set('guide', v)}>{t('얼굴 위치 가이드')}</Switch>
      </Card>
      <Card title={t('언어')}>
        <Segmented label={t('언어')} value={lang()} onChange={(v) => setLang(v)} options={[{ v: 'ko', label: '한국어' }, { v: 'en', label: 'English' }]} />
      </Card>
      <Card title={t('정보')}>
        <div className={s.links}>
          <a href={pageURL('about.html')} target="_blank" rel="noopener">{t('소개')}</a>
          <a href={pageURL('support.html')} target="_blank" rel="noopener">{t('고객센터')}</a>
          <a href={pageURL('terms.html')} target="_blank" rel="noopener">{t('이용약관')}</a>
          <a href={pageURL('privacy.html')} target="_blank" rel="noopener">{t('개인정보 처리방침')}</a>
        </div>
        <p className={s.calm}>Moment Cut · React preview</p>
      </Card>
    </Page>
  );
}
