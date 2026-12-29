// 촬영 (live s-cam): live camera, countdown, 8 (10, 12) shots in a row, then the select screen.
import { useEffect, useRef, useState } from 'react';
import * as E from '../engine';
import * as Cam from '../engine/camera';
import { useT } from '../engine/i18n';
import { navigate } from '../router';
import { Page } from '../components/Page';
import { Button } from '../components/Button';
import { Segmented, Switch, Label, Chips } from '../components/Controls';
import { Sheet } from '../components/Sheet';
import { Icon } from '../components/Icon';
import { StripCanvas } from '../components/StripCanvas';
import { toast } from '../components/Toast';
import { useSlot } from '../engine/extras/slots';
import { CamStage, CamPanel } from '../areas/together';
import s from './Camera.module.css';

Cam.setCamNavigator(navigate);
// the live #shootBtn click for the other modules (폰 리모컨, 같이 찍기 …): start the session, then the select screen
(E.MC as any).camShoot = () => Cam.pressShutter();

export function Camera() {
  const t = useT(); const st = E.useEngine();
  const vid = useRef<HTMLVideoElement>(null);
  const [err, setErr] = useState(''); const [opts, setOpts] = useState(false);
  const [cams, setCams] = useState<{ id: string; label: string }[]>([]);
  const demo = new URLSearchParams(location.search).has('demo');

  const open = async (d: boolean, id?: string) => { const m = await Cam.openCamera(d, id); Cam.live.error = m; setErr(m); if (!m && !d) setCams(await Cam.listCams()); };
  const stageSlot = useSlot('stage'); const camSlot = useSlot('cam');
  useEffect(() => { Cam.idleLabel(); if (!st.stream) open(demo); return () => { if (E.state.shooting) Cam.cancelShooting(); }; }, []);
  useEffect(() => { const v = vid.current; Cam.live.video = v; if (v && st.stream && v.srcObject !== st.stream) { v.srcObject = st.stream; v.play().catch(() => {}); } }, [st.stream]);

  // the shutter (live #shootBtn): also pressed by 동작 셔터 and remote shutters through Cam.pressShutter / MC.camPress
  const go = () => { if (E.state.shooting) return; Cam.pressShutter(); };
  const stage = () => { if (Cam.manualShot()) return; if (E.IS_TOUCH && !st.shooting) go(); };
  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      const tag = (document.activeElement as HTMLElement | null)?.tagName; if (tag === 'INPUT' || tag === 'SELECT' || tag === 'TEXTAREA') return;
      if (e.code === 'Space') { e.preventDefault(); if (!Cam.manualShot() && !E.state.shooting) go(); }
      if (e.key === 'Escape' && E.state.shooting) { Cam.cancelShooting(); Cam.idleLabel(); toast(t('촬영을 멈췄어요')); }
    };
    addEventListener('keydown', k); return () => removeEventListener('keydown', k);
  }, []);
  const [flashOn, setFlashOn] = useState(false);
  useEffect(() => { if (!Cam.live.flash) return; setFlashOn(true); const id = setTimeout(() => setFlashOn(false), 260); return () => clearTimeout(id); }, [Cam.live.flash]);

  const NS = Math.max(E.shotCount(), st.shots.length);
  const filterCss = (E.FILTERS.find((f: any) => f.id === st.cfg.filter) || E.FILTERS[0]).css;
  const shootLabel = st.shooting ? t('촬영 중…') : st.retake >= 0 ? t('{0}번 컷 다시 찍기', { 0: st.retake + 1 }) : t('촬영 시작');
  const hint = st.timer === 0 ? (E.IS_TOUCH ? t('수동 모드: 화면을 한 번 누를 때마다 한 장씩 찍어요.') : t('수동 모드: 한 장씩 Space나 화면을 눌러 찍어요. Esc로 멈춰요.'))
    : t('{0}장을 연속으로 찍은 뒤 마음에 드는 {1}장을 골라요.', { 0: E.shotCount(), 1: E.photoCount() });

  return (
    <Page width="xl" className={s.wrap}>
      <div className={s.stage} onClick={stage}>
        <video ref={vid} id="video" className={st.mirror ? s.mirror : ''} style={{ filter: filterCss }} playsInline muted autoPlay />
        {/* 같이 찍기 combined picture + 폰 리모컨 badge (live .duo-* / .mcr-badge over #stage) */}
        <CamStage />
        {st.guide && <div className={s.guide} aria-hidden="true" />}
        <div className={s.pill}>{Cam.live.label}</div>
        {st.demo && <div className={s.demo}>{t('데모 카메라')}</div>}
        {Cam.live.count && <div className={s.count + (Cam.live.countSmall ? ' ' + s.small : '')} key={Cam.live.count}>{Cam.live.count}</div>}
        {stageSlot.map((it) => <div key={it.id} className={s.slot}>{it.render && it.render()}</div>)}
        <div className={s.flash + (flashOn ? ' ' + s.on : '')} />
        {err && <div className={s.err} onClick={(e) => e.stopPropagation()}><p>{err}</p>
          <div className={s.row}><Button onClick={() => open(false)}>{t('다시 시도')}</Button><Button variant="primary" onClick={() => open(true)}>{t('데모 카메라로 해 보기')}</Button></div></div>}
      </div>
      <div className={s.thumbs} style={{ ['--tn' as any]: Math.ceil(NS / 2) }}>
        {Array.from({ length: NS }, (_, i) => <div key={i} className={s.t + (st.shots[i] ? ' ' + s.has : '') + (i === st.retake ? ' ' + s.re : '')}>
          {st.shots[i] && <img src={thumb(st.shots[i])} alt="" />}</div>)}
      </div>
      <div className={s.panel}>
        {/* 같이 찍기 status + 폰 리모컨 button (live: above the shutter row) */}
        <CamPanel />
        <div className={s.timer}><Label>{t('타이머')}</Label>
          <Segmented label={t('타이머')} value={st.timer} onChange={(v) => { E.state.timer = v; E.savePrefs(); E.bump(); }}
            options={[{ v: 0, label: t('수동') }, { v: 3, label: t('3초') }, { v: 5, label: t('5초') }, { v: 10, label: t('10초') }]} /></div>
        <div className={s.actions}>
          <button type="button" className={s.frameBtn} disabled={st.shooting} onClick={() => navigate('/frame')}>
            <StripCanvas cfg={st.cfg} images={st.shots.slice(0, E.photoCount()).map((_, i) => E.filtered(i))} scale={0.12} bgImg={st.bgImg} deps={[st.shots.length, JSON.stringify(st.cfg)]} />
            <span>{t('프레임 바꾸기')}</span></button>
          <Button variant="primary" size="lg" className={s.shoot} disabled={st.shooting || !!err} onClick={go}>{shootLabel}</Button>
          <Button className={s.opt} onClick={() => setOpts(true)} aria-label={t('촬영 옵션')}><Icon name="options" /><span>{t('옵션')}</span></Button>
        </div>
        <p className={s.hint}>{hint}</p>
      </div>
      <Sheet open={opts} onClose={() => setOpts(false)} title={t('촬영 옵션')}>
        <Switch checked={st.mirror} onChange={(v) => { E.state.mirror = v; E.savePrefs(); E.bump(); }}>{t('거울 모드 (좌우 반전)')}</Switch>
        <Switch checked={st.guide} onChange={(v) => { E.state.guide = v; E.savePrefs(); E.bump(); }}>{t('얼굴 위치 가이드')}</Switch>
        <Switch checked={st.sound} onChange={(v) => { E.state.sound = v; E.savePrefs(); E.bump(); }}>{t('카운트다운 소리')}</Switch>
        <Label>{t('필터')}</Label>
        <Chips items={E.FILTERS.map((f: any) => ({ id: f.id, name: t(f.name) }))} isOn={(id) => st.cfg.filter === id} onPick={(id) => E.setFilter(id)} />
        {cams.length > 1 && <><Label>{t('카메라')}</Label>
          <select className={s.sel} value={Cam.currentDeviceId()} onChange={(e) => open(false, e.target.value)}>{cams.map((c) => <option key={c.id} value={c.id}>{c.label}</option>)}</select></>}
        {/* live #slotCam: ⚙︎ 촬영 옵션 (and the other areas' items, e.g. 📱 폰으로 셔터) */}
        {camSlot.map((it) => <div key={it.id} className={s.slot}>{it.render && it.render()}</div>)}
      </Sheet>
    </Page>
  );
}
const thumbs = new WeakMap<HTMLCanvasElement, string>();
function thumb(c: HTMLCanvasElement) {
  let u = thumbs.get(c); if (u) return u;
  const tc = document.createElement('canvas'); tc.width = 320; tc.height = Math.round(320 * c.height / c.width); tc.getContext('2d')!.drawImage(c, 0, 0, tc.width, tc.height);
  u = tc.toDataURL('image/jpeg', 0.8); thumbs.set(c, u); return u;
}
export { thumb };
