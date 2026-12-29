// Area plug file (extras): what extends shooting and editing — 낙서, 보정·배경 바꾸기, 움직이는 네컷, 플립북, 입체 보기,
// 날짜·날씨 도장, 반려동물 모드, 옷 색 맞춤, 포즈 가이드·미션, 동작 셔터, page snow/confetti (src/engine/extras/, src/screens/extras/).
// Importing this file installs the engine (on MC.onReady, after the service modules, as on the live site) and mounts the
// extension dialogs once in their own root, so App.tsx needs no change.
import { createRoot } from 'react-dom/client';
import '../engine/extras';
import { ExtrasHost } from '../screens/extras/Host';
import { ShootOptionsPage } from '../screens/extras/ShootOptions';

if (typeof document !== 'undefined' && !document.getElementById('mc-extras-host')) {
  const el = document.createElement('div'); el.id = 'mc-extras-host'; document.body.appendChild(el);
  createRoot(el).render(<ExtrasHost />);
}

// #/settings/shoot is the 설정 page 촬영 옵션 (areas/more.tsx, ShootPane shows <ShootOptionCards/>); ShootOptionsPage stays exported
export const routes: Record<string, () => JSX.Element> = {};
void ShootOptionsPage;
// English for the few strings this area's React screens use that the live dictionary (js/i18n-en.js) doesn't have
export const EN: Record<string, string> = {
  '촬영할 때 쓰는 기능을 켜고 꺼요.': 'Turn the shooting features on and off.',
  '돌아가기': 'Back',
  // editor / camera strings of the React screens (src/screens/Editor.tsx, Camera.tsx) that the live dictionary words differently
  '내 색으로': 'My colour', '넣기': 'Add', '다시 시도': 'Try again', '데모 카메라로 해 보기': 'Try the demo camera',
  '두 장을 차례로 누르면 자리가 바뀌어요': 'Tap two photos in turn to swap them', '맨 앞으로': 'To front', '사진 고르기': 'Choose a photo',
  '사진 순서': 'Photo order', '사진으로 배경': 'Photo as background', '사진을 찍으면 여기서 순서를 바꿀 수 있어요': 'Take photos to reorder them here',
  '수동 모드: 한 장씩 Space나 화면을 눌러 찍어요. Esc로 멈춰요.': 'Manual mode: press Space or tap the screen for each shot. Esc stops.',
  '아래 작은 글씨': 'Small text at the bottom', '주인공 이름': "Birthday person's name", '한 줄 문구': 'One-line message',
};
