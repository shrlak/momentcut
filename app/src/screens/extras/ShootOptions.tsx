// 설정 > 촬영 extension cards (live MC.shell.addShootOption: 움직이는 네컷, 포즈 가이드, 포즈 미션 게임, 동작 셔터, 반려동물 모드),
// as a list any screen can show (<ShootOptionCards/>) and as the page #/settings/shoot (the camera's "⚙︎ 촬영 옵션" link).
import { useT } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import { slots, useSlot } from '../../engine/extras/slots';
import { navigate, back } from '../../router';
import { Page, Title } from '../../components/Page';
import { Card } from '../../components/Controls';
import { Button } from '../../components/Button';
import { toast } from '../../components/Toast';
import { PoseOptions, MissionOptions } from './Pose';
import { GestureOptions } from './Gesture';
import { PetControls } from './Pet';
import { commonStyles as c } from './common';
import s from './ShootOptions.module.css';

export function MotionOptions() {
  const t = useT(); const X = useExtras(); const Mo = X.motion;
  if (!Mo) return null;
  return (
    <div className={c.body}>
      <label className={c.check}><input type="checkbox" checked={Mo.on()} onChange={(e) => { Mo.setOn(e.target.checked); toast(t(Mo.on() ? '움직이는 네컷을 켰어요. 컷마다 2초씩 같이 찍어요' : '움직이는 네컷을 껐어요')); }} /> {t('컷마다 2초 영상을 같이 찍어요')}</label>
      <div className={c.small}>{t('꾸미기 화면에서 GIF나 짧은 라이브 영상으로 저장해요. 영상은 이 기기 안에만 있어요.')}</div>
    </div>
  );
}
// the live order: motion.js, pose.js (2), gesture.js, pet.js
slots.shootOptions.add({ id: 'motion', order: 10, title: '움직이는 네컷', render: () => <MotionOptions /> });
slots.shootOptions.add({ id: 'pose', order: 20, title: '포즈 가이드', render: () => <PoseOptions /> });
slots.shootOptions.add({ id: 'posemission', order: 21, title: '포즈 미션 게임', render: () => <MissionOptions /> });
slots.shootOptions.add({ id: 'gesture', order: 30, title: '동작 셔터', render: () => <GestureOptions /> });
slots.shootOptions.add({ id: 'pet', order: 40, title: '반려동물 모드', render: () => <PetControls />, when: () => !((window as any).MC.pet && new URLSearchParams(location.search).has('get')) });

/** The 설정 > 촬영 extension cards, in order (mount inside the settings screen's 촬영 section). */
export function ShootOptionCards() {
  const t = useT(); const list = useSlot('shootOptions');
  return <>{list.filter((it) => !it.when || it.when()).map((it) => <Card key={it.id} title={t(it.title || '')}>{it.render && it.render()}</Card>)}</>;
}
/** #/settings/shoot — opened from the camera's 촬영 옵션 (live go('settings', {pane:'shoot', back:'cam'})). */
export function ShootOptionsPage() {
  const t = useT();
  return (
    <Page width="md">
      <Title sub={t('촬영할 때 쓰는 기능을 켜고 꺼요.')}>{t('촬영 옵션')}</Title>
      <div className={s.list}><ShootOptionCards /></div>
      <div className={s.go}>
        <Button onClick={() => back('/settings')}>{t('돌아가기')}</Button>
        <Button variant="primary" onClick={() => navigate('/shoot')}>{t('📸 촬영하러 가기')}</Button>
      </div>
    </Page>
  );
}
/** One line for the camera's options sheet: "움직이는 네컷 켬 · 포즈 가이드 끔" (live refreshCamLink). */
export function camSummary(t: (s: string) => string) {
  const X = (window as any).MC, bits: string[] = [];
  try { if (X.motion && X.motion.on) bits.push(t('움직이는 네컷') + ' ' + t(X.motion.on() ? '켬' : '끔')); } catch (e) { /* */ }
  try { if (X.pose && X.pose.on) bits.push(t('포즈 가이드') + ' ' + t(X.pose.on() ? '켬' : '끔')); } catch (e) { /* */ }
  return bits.join(' · ');
}
