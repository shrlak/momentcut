// 촬영 탭 첫 화면 (live s-intro): four sample strips of the edition, start button, which edition + 바꾸기.
import * as E from '../engine';
import { useT } from '../engine/i18n';
import { navigate } from '../router';
import { Hero } from '../components/Brand';
import { StripCanvas } from '../components/StripCanvas';
import { Button } from '../components/Button';
import { Sym } from '../components/Icon';
import { Page } from '../components/Page';
import s from './Start.module.css';

export function Start() {
  const t = useT(); const st = E.useEngine(); const ED = E.ED[st.edition];
  return (
    <Page width="md" center className={s.start}>
      <Hero sub={t(ED.sub)} />
      <div className={s.strips}>
        {ED.intro.map(([pr, lay, r]: [string, string, number], i: number) => (
          <StripCanvas key={i} className={lay === 'strip' ? s.tall : s.wide} style={{ ['--r' as any]: r + 'deg' }}
            cfg={{ ...E.cfgFromPreset(pr), layout: lay, message: '', dateOn: false, brandOn: false }} scale={0.4} deps={[st.edition]} />
        ))}
      </div>
      <Button variant="primary" size="lg" icon={<Sym id="i-camera" />} onClick={() => { E.ac(); navigate('/frame'); }}>{t('프레임 고르고 시작하기')}</Button>
      <p className={s.ed}>{ED.emoji} {t(ED.name)} · <button type="button" onClick={() => navigate('/')}>{t('바꾸기')}</button></p>
    </Page>
  );
}
