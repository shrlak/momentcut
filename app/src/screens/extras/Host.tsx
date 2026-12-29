// The extension dialogs, mounted once for the whole app (they open from the editor's ••• / 더 만들기 sheets, 함께 cards,
// or MC.flipbook.open() / MC.tilt.open() … as on the live site), plus the slot items this area adds to other screens.
import { MoreSheet, MoreButton } from './More';
import { MotionSheet, MotionButton } from './Motion';
import { FlipbookSheet } from './Flipbook';
import { TiltSheet } from './Tilt';
import { StampSheet, StampControls } from './Stamp';
import { OutfitSheet } from './Outfit';
import { PetSheet } from './Pet';
import { PoseCard, MissionBox } from './Pose';
import { GestureChip } from './Gesture';
import { CamOptionsLink } from './CamLink';
import { slots } from '../../engine/extras/slots';
import { X, UI } from '../../engine/extras';
import { navigate } from '../../router';
import { toast } from '../../components/Toast';
import { t } from '../../engine/i18n';
import './ShootOptions';
import { UnmarkButton } from './Unmark';

export function ExtrasHost() {
  return (<>
    <MoreSheet /><MotionSheet /><FlipbookSheet /><TiltSheet /><StampSheet /><OutfitSheet /><PetSheet />
  </>);
}

// editor ••• sheet (live #slotEdit): 워터마크 없애기 (js/billing.js mountUnmark), 움직이는 네컷, ✨ 더 만들기, 🎯 미션 box
slots.editor.add({ id: 'unmark', order: 10, render: () => <UnmarkButton /> });
slots.editor.add({ id: 'motion', order: 20, render: () => <MotionButton /> });
slots.editor.add({ id: 'more', order: 40, render: () => <MoreButton /> });
slots.editor.add({ id: 'posemission', order: 90, wide: true, render: () => <MissionBox /> });
// camera options sheet (live #slotCam): the ⚙︎ 촬영 옵션 link with the one-line summary
slots.cam.add({ id: 'shootopts', order: 0, render: () => <CamOptionsLink /> });
// camera picture (live #stage children): pose card, gesture chip
slots.stage.add({ id: 'pose', order: 10, render: () => <PoseCard /> });
slots.stage.add({ id: 'gesture', order: 20, render: () => <GestureChip /> });
// 설정 > 사진: 날짜·날씨 도장 (live MC.shell.addSettingsSection('날짜·날씨 도장', …, {group:'photo', icon:'📍', order:40}))
slots.settings.add({ id: 'stamp', order: 40, group: 'photo', icon: '📍', title: '날짜·날씨 도장', render: () => <StampControls /> });
// 함께 > 더 즐기기 (live MC.shell.addHomeCard({tab:'together', group:'more'}))
slots.homeMore.add({ id: 'posemission', order: 30, icon: '🎯', title: '포즈 미션 게임', group: 'more',
  desc: () => (X.pose ? X.pose.homeDesc() : '컷마다 깜짝 미션! 놀이처럼 찍어요'),
  onClick: () => {
    const Po = X.pose; if (!Po) return;
    if (!Po.P().mission) { Po.setMission(true); toast(t('포즈 미션을 켰어요! 촬영을 시작해 보세요')); navigate('/start'); }
    else navigate('/settings/shoot');
  } });
slots.homeMore.add({ id: 'pet', order: 60, icon: '🐾', title: '반려동물과 찍기', group: 'more',
  desc: () => (X.pet && X.pet.P().on ? '켜져 있어요 · 찍기 직전에 소리가 나요' : '소리로 시선을 끌고, 동물 프레임과 스티커를 써요'),
  onClick: () => { UI.pet.open && UI.pet.open(); } });
