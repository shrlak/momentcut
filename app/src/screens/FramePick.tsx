// 어떤 프레임으로 찍을까요? (live s-frame): preview, count + layout, themes, then the camera.
import * as E from '../engine';
import { useT } from '../engine/i18n';
import { navigate } from '../router';
import { Page } from '../components/Page';
import { Card } from '../components/Controls';
import { Button } from '../components/Button';
import { Sym } from '../components/Icon';
import { StripCanvas } from '../components/StripCanvas';
import { CountLayout, PresetGrid } from '../components/FrameControls';
import { MyFrameTiles } from './frames/MyFrameTiles';
import s from './FramePick.module.css';

export function FramePick() {
  const t = useT(); const st = E.useEngine();
  return (
    <Page width="lg" className={s.wrap}>
      <div className={s.prevBox}><StripCanvas className={s.prev + ' ' + s[st.cfg.layout]} cfg={st.cfg} scale={0.6} bgImg={st.bgImg} deps={[JSON.stringify(st.cfg)]} label={t('프레임 미리보기')} /></div>
      <Card title={t('어떤 프레임으로 찍을까요?')} className={s.panel}>
        <CountLayout where="pre" />
        <div className={s.themes}><div className={s.lbl}>{t('프레임 테마')}</div><PresetGrid /></div>
        {/* 내 프레임 (live js/studio.js buildFrameRow #stPreMine): saved frames, tap = apply */}
        <MyFrameTiles />
        <Button variant="primary" size="lg" block icon={<Sym id="i-camera" />} onClick={() => navigate('/shoot')}>{t('이 프레임으로 촬영하기')}</Button>
      </Card>
    </Page>
  );
}
