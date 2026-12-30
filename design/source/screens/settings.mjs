// 설정: the list, and one page for each row. Names, values and defaults: ../../settings-plan.md
import { ask, each, face, gbtn, group, icon, li, menu, phone, quiet, row, seg, sheet2, shell, strip, title, toggle } from '../kit.mjs';

const ROWS = [['ticket', '요금제', '프로'], ['camera', '촬영', '5초'], ['download', '사진과 저장', 'PNG'], ['volume-2', '소리와 진동', ''], ['globe', '언어', '한국어'], ['hard-drive', '저장 공간', '128장'], ['info', '정보', '1.0.0']];
export const account = (dev, on) => li('<span class="t-head">민지</span>', { lead: face(dev === 'mac' ? 48 : 60), sub: '프로 · 11 Moments', arrow: dev === 'iphone', pick: dev !== 'iphone', on });
export const settingsList = (dev, on = -1) => `<div class="list" style="gap:${dev === 'iphone' ? 0 : 2}px"><div style="padding:8px 0 16px">${account(dev, on === 0)}</div>${ROWS.map(([n, t, v], i) => li(t, { name: n, value: v, arrow: dev === 'iphone', pick: dev !== 'iphone', on: on === i + 1 })).join('')}</div>`;
/** One settings page. iPhone: pushed, with a back button. Wide: beside the list. */
export const settingsPage = (dev, row, head, body, { over = '', back = '' } = {}) => dev === 'iphone'
  ? phone(`<div class="top"><div class="lead">${gbtn('chevron-left', { label: back || '설정' })}</div></div>${title(head)}<main class="page">${body}</main>`, { tabs: 4, over })
  : shell[dev](sheet2(title('설정') + settingsList(dev, row), (back ? `<div class="row" style="gap:14px">${gbtn('chevron-left', { label: back })}${title(head)}</div>` : title(head)) + `<div style="max-width:620px;padding-top:8px">${body}</div>`), { tabs: 4, over });

const shoot = `<div class="groups">
  ${group('셔터', [li('타이머', { control: seg(['수동', '3초', '5초', '10초'], 2) }), li('손짓으로 찍기', { sub: '브이나 손바닥을 보이면 찍어요', control: toggle(false) }), li('말로 찍기', { sub: '‘김치’나 ‘치즈’라고 말하면 찍어요', control: toggle(false) })])}
  ${group('화면', [li('거울처럼 보기', { control: toggle(true) }), li('얼굴 안내선', { sub: '사진에는 나오지 않아요', control: toggle(false) })])}
  ${group('더 재미있게', [li('포즈', { control: seg(['끄기', '따라 하기', '미션'], 0) }), li('움직이는 네컷', { sub: '컷마다 2초 영상을 함께 찍어요', control: toggle(true) }), li('반려동물 시선 끌기', { control: toggle(false) })])}
</div>`;

const g = (...x) => `<div class="groups">${x.join('')}</div>`;
const check = icon('check');
const saving = g(group('저장 형식', [li('선명하게', { sub: 'PNG', control: check }), li('용량이 작게', { sub: 'JPG' })]), group('', [li('완성하면 사진첩에 바로 저장', { control: toggle(false) }), li('날짜·날씨 도장', { value: '끔', arrow: true })]));
const stamp = (dev) => `<div class="row" style="gap:${dev === 'iphone' ? 0 : 48}px;align-items:flex-start;flex-direction:${dev === 'iphone' ? 'column' : 'row'}"><div class="grow" style="width:100%">${g(group('', [li('날짜·날씨 도장', { control: toggle(true) }), li('모양', { control: seg(['필름', '우표', '손글씨'], 0) }), li('날짜', { value: '2026.12.29', arrow: true })]), group('날씨', [li('날씨도 찍기', { control: toggle(true) }), li('도시', { value: '서울', arrow: true }), li('온도', { control: seg(['섭씨', '화씨'], 0) })]))}</div></div>`;
const sound = (dev) => g(group('', [li('카운트다운 소리', { control: toggle(true) }), li('배경 음악', { sub: '프레임에 어울리는 음악이 나와요', control: toggle(true) }), ...(dev === 'iphone' ? [li('찍힐 때 진동', { control: toggle(true) })] : [])]));
const language = g(group('', [li('앱 언어', { control: menu('한국어') })]) + '<p class="t-small second">사진에 직접 적은 글자는 바뀌지 않아요.</p>');
// The menu under 앱 언어, open. The names are those of AppLanguage.name in apple/MomentKit/Sources/MomentServices/Core/Localizer.swift.
const LANGUAGES = ['한국어', 'English', '日本語', '简体中文', '繁體中文', 'Tiếng Việt', 'ไทย', 'Bahasa Indonesia', 'हिन्दी', 'Español', 'Português (Brasil)', 'Français', 'Deutsch', 'Italiano', 'Türkçe', 'Русский'];
const languageMenu = (dev) => { const [right, top, w, row] = { iphone: [20, 146, 250, 43], ipad: [100, 128, 250, 42], mac: [40, 168, 210, 30] }[dev]; return `<div class="glass" style="position:absolute;z-index:9;right:${right}px;top:${top}px;width:${w}px;border-radius:${dev === 'mac' ? 12 : 22}px;padding:8px 0;background:#fff">${LANGUAGES.map((n, i) => `<div class="row" style="height:${row}px;padding:0 16px;gap:10px;font:var(--type-body)"><span style="width:20px;display:flex">${i ? '' : icon('check')}</span><span${i === 6 || i === 8 ? ` style="letter-spacing:0;font-family:'Noto Sans ${i === 6 ? 'Thai' : 'Devanagari'}',sans-serif"` : ''}>${n}</span></div>`).join('')}</div>`; };
const space = g(group('', [li('갤러리 사진', { value: '128장 · 412MB' }), li('내 프레임', { value: '5개 · 9MB' })]), group('', [li('<span class="danger">갤러리 비우기</span>'), li('<span class="danger">내 프레임 모두 지우기</span>')]));
const about = g(`<div class="col" style="gap:2px;padding:8px 0"><span style="font:italic 600 30px/38px 'Playfair Display',serif;letter-spacing:-.01em">Moment Cut</span><span class="t-small second">버전 1.0.0</span></div>`, group('', [li('고객 지원', { arrow: true }), li('앱 권한', { arrow: true }), li('Moment Cut 소개', { arrow: true })]), group('', [li('개인정보처리방침', { arrow: true }), li('이용약관', { arrow: true })]));

export default {
  area: '설정', file: '08-settings', screens: [
    { id: 'settings', name: '설정', iphone: () => phone(`${title('설정')}<main class="page" style="padding-top:8px">${settingsList('iphone')}</main>`, { tabs: 4 }), ipad: () => settingsPage('ipad', 2, '촬영', shoot), mac: () => settingsPage('mac', 2, '촬영', shoot) },
    { id: 'settings-shoot', name: '설정: 촬영', iphone: () => settingsPage('iphone', 2, '촬영', shoot) },
    { id: 'settings-saving', name: '설정: 사진과 저장', ...each((d) => settingsPage(d, 3, '사진과 저장', saving)) },
    { id: 'settings-stamp', name: '설정: 날짜·날씨 도장', ...each((d) => settingsPage(d, 3, '날짜·날씨 도장', stamp(d), { back: '사진과 저장' })) },
    { id: 'settings-sound', name: '설정: 소리와 진동', ...each((d) => settingsPage(d, 4, d === 'iphone' ? '소리와 진동' : '소리', sound(d)).replace(/소리와 진동<\/span><\/span>/, d === 'iphone' ? '$&' : '소리</span></span>')) },
    { id: 'settings-language', name: '설정: 언어', ...each((d) => settingsPage(d, 5, '언어', language)) },
    { id: 'settings-language-menu', name: '설정: 언어 고르기', ...each((d) => settingsPage(d, 5, '언어', language, { over: languageMenu(d) })) },
    { id: 'settings-storage', name: '설정: 저장 공간', ...each((d) => settingsPage(d, 6, '저장 공간', space)) },
    { id: 'settings-storage-clear', name: '설정: 갤러리 비우기', ...each((d) => settingsPage(d, 6, '저장 공간', space, { over: ask(d, '사진 128장을 지울까요?', '이 기기의 갤러리에서 모두 사라지고 되돌릴 수 없어요.', '128장 모두 지우기', { risk: true }) })) },
    { id: 'settings-about', name: '설정: 정보', ...each((d) => settingsPage(d, 7, '정보', about)) },
  ],
};
