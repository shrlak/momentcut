// English for the frames area's React strings that the live dictionary (js/i18n-en.js) doesn't have.
// (A module without imports, so src/engine/i18n.ts can read it even while the frames screens are still loading.)
export const EN: Record<string, string> = {
  // 내 프레임 grid
  '{0}/{1}개 · 만든 프레임을 고치거나 바로 찍어요 · 저장한 PNG를 끌어 놓으면 다시 고칠 수 있어요': '{0}/{1} · edit a frame you made or shoot with it right away · drop a saved PNG here to edit it again',
  'PNG 불러오기': 'Open PNG',
  '여기에 놓으면 프레임 PNG를 불러와요': 'Drop it here to open the frame PNG',
  // editor
  '프레임 목록': 'Frame list', '템플릿': 'Templates', '빈 프레임': 'Blank frame', '(만드는 중)': '(in progress)',
  '레이어': 'Layers', '레이어 닫기': 'Close layers', '레이어 (위가 앞)': 'Layers (top is in front)', '끌어서 순서 바꾸기': 'Drag to reorder',
  '{0} 레이어': '{0} layer', ', 숨김': ', hidden', ', 잠김': ', locked',
  '숨기기: {0}': 'Hide: {0}', '보이기: {0}': 'Show: {0}', '잠그기: {0}': 'Lock: {0}', '잠금 풀기: {0}': 'Unlock: {0}',
  '숨기기': 'Hide', '보이기': 'Show', '잠그기': 'Lock', '잠금 풀기': 'Unlock',
  '고정된 레이어': 'Fixed layer', '고른 레이어': 'Selected layer', '속성': 'Properties', '위로': 'Up', '아래로': 'Down',
  '글자와 스티커는 끌어서 옮겨요 · 두 손가락이나 Ctrl+휠로 확대해요': 'Drag texts and stickers to move them · zoom with two fingers or Ctrl+wheel',
  '확대': 'Zoom in', '축소': 'Zoom out', '확대 {0}%, 누르면 화면에 맞춰요': 'Zoom {0}%, tap to fit the screen', '맞춤 {0}%': 'Fit {0}%',
  '실제 크기 (저장되는 PNG의 픽셀 그대로)': "Actual size (the saved PNG's own pixels)", '실제 크기로 보기': 'View at actual size',
  '배경 {0}': 'Background {0}', '테마 {0}': 'Theme {0}',
  '기본 아이보리': 'Basic Ivory', '기본 잉크': 'Basic Ink', '기본 클라렛': 'Basic Claret', '기본 세이지': 'Basic Sage', '기본 스카이': 'Basic Sky',
  '기본 화이트': 'Basic White', '기본 블랙': 'Basic Black', '기본 블러시': 'Basic Blush', '기본 버터': 'Basic Butter',
  'Moment Cut 로고·날짜만': 'Moment Cut logo and date only',
  // market
  '내 {0}': 'My {0}', '공식 프레임': 'Official frames', '공식 프레임 나라': 'Official frames by country', '한국 명절': 'Korean holidays', '미국 기념일': 'US holidays',
  'Moment Cut 공식': 'Moment Cut official', 'Moment Cut · 무료': 'Moment Cut · free',
  '무료예요. 로그인하지 않아도 받을 수 있어요. 받으면 이 프레임의 에디션 음악과 스티커로 바뀌고, 4·6·9컷 모든 모양에 맞춰져요.':
    "It's free, and you don't need to sign in. With it you get this frame's edition music and stickers, and it fits every 4-, 6- and 9-cut shape.",
  '이 조건에 맞는 공식 프레임이 없어요.': 'No official frames match this.',
  // editor's 내 프레임 tab
  '저장한 PNG에는 프레임 그림·로고와 고칠 수 있는 정보가 함께 들어가요. 다시 불러오면 그대로 고칠 수 있어요.':
    'The saved PNG holds the frame picture, the logo and everything needed to edit it. Open it again to keep editing.',
};
