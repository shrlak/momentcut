// 처음 화면: which 4-cut? Only 일반 + 생일 on home (Spencer 2026-12-28). The other editions stay reachable from 프레임.
import { useEffect, useState } from 'react';
import * as E from '../engine';
import { useT } from '../engine/i18n';
import { navigate } from '../router';
import { Hero } from '../components/Brand';
import { StripCanvas } from '../components/StripCanvas';
import { Page } from '../components/Page';
import s from './Home.module.css';

const DESC: Record<string, string> = { basic: '깔끔한 단색 프레임', bday: '생일 축하 프레임' };

export function Home() {
  const t = useT(); E.useEngine();
  const [ready, setReady] = useState(false);
  // the live app shows a 1.3 s loading bar first; here the cards appear as soon as the fonts are in
  useEffect(() => { const id = setTimeout(() => setReady(true), 50); return () => clearTimeout(id); }, []);
  const pick = (ed: string) => { E.ac(); E.setEdition(ed); navigate('/start'); };
  return (
    <Page width="md" className={s.home}>
      <Hero sub={t('순간을 네 컷에 담는 포토부스')} />
      <p className={s.q}>{t('어떤 네컷을 찍을까요?')}</p>
      <div className={s.cards}>
        {ready && E.HOME_EDS.map((ed) => (
          <button key={ed} type="button" className={s.card} data-ed={ed} onClick={() => pick(ed)}>
            <StripCanvas className={s.prev} cfg={{ ...E.cfgFromPreset(E.ED[ed].first, ed), layout: 'strip', message: '', dateOn: false }} scale={0.3} />
            <b>{t(E.ED[ed].name)}</b><span>{t(DESC[ed] || '')}</span>
          </button>
        ))}
      </div>
    </Page>
  );
}
