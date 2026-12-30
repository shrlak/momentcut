// 촬영: home, frames, camera, choosing the photos.
import { ask, mainStrip, pad, tall, at, colours, each, empty, FRAMES, gbtn, group, li, menu, named, phone, photo, primary, quiet, rows, seg, sheet, sheet3, shell, stack, STRIP, strip, thumbs, title, toggle } from '../kit.mjs';

const START = '촬영 시작', FRIEND = '멀리 있는 친구와 찍기', ALL = '전체 보기';
const menus = `<div class="menus">${menu('4컷')}${menu('세로')}</div>`;

/** The middle strip with a slice of the frame before and after it. */
const stage = (names, height = STRIP.iphone) => `<div class="row" style="justify-content:center;align-items:flex-start;gap:56px;height:${height + 18}px;padding-top:18px;flex:none">${names.map((n) => strip(n, height, n === names[1] ? 'strip' : 'thumb')).join('')}</div>`;

export const homePhone = (name = 0, over = '', edition = 0, strips = ['strip-butter', 'strip-ivory', 'strip-ink'], head = FRAMES[name][1]) => phone(`${title(head, quiet(ALL))}${stage(strips)}
  <div class="col grow" style="padding:14px 20px 0;gap:6px"><div class="between">${seg(['일반', '생일'], edition)}${menus}</div><div style="padding-top:6px">${primary(START)}</div><div class="row" style="justify-content:center">${quiet(FRIEND)}</div></div>`, { tabs: 0, over });
/** iPad: like the iPhone, with the frame before and after it at the edges. */
const homePad = (over, { edition, middle, head, sides, dark }) => pad(tall(head, stack(834, STRIP.pad, [[sides[0], -95], [middle, 292.33], [sides[1], 679.67]].map(([n, x]) => at(x, 0, strip(n, STRIP.pad, n === middle ? 'strip' : 'thumb'))).join(''), 'margin:0 -40px'),
  `<div class="between" style="padding-bottom:16px">${seg(['일반', '생일'], edition)}${menus}</div>${primary(START)}`, quiet(ALL)), { tabs: 0, trail: gbtn('', { text: FRIEND }), over, dark });
export const homeWide = (dev, over = '', { edition = 0, middle = 'strip-ivory', head = '아이보리', sides = ['strip-butter', 'strip-ink'], list = FRAMES.slice(0, 7).map((f) => `strip-${f[0]}`), on = 0, dark = false } = {}) => dev === 'ipad' ? homePad(over, { edition, middle, head, sides, dark }) : shell[dev](sheet3(
  `${title(head)}<div class="col" style="gap:10px"><div class="between">${seg(['일반', '생일'], edition)}${quiet(ALL)}</div>${thumbs(84, { list, on, gap: 12 })}</div>`,
  strip(middle, STRIP.wide),
  `<span></span><div class="col" style="gap:8px"><div class="row">${menus}</div>${primary(START)}</div>`), { tabs: 0, trail: gbtn('', { text: FRIEND }), over, dark });

const shots = (dev, done, w, h, gap, perRow) => { const rows = []; for (let r = 0; r < 8 / perRow; r++) rows.push(`<div class="row" style="gap:${gap}px">${Array.from({ length: perRow }, (_, c) => { const n = r * perRow + c + 1; return n <= done ? photo(n, w, h) : `<i class="shot${n === done + 1 ? ' now' : ''}" style="width:${w}px;height:${h}px"></i>`; }).join('')}</div>`); return `<div class="col" style="gap:${gap}px">${rows.join('')}</div>`; };
const shutter = (run) => `<button class="shutter${run ? ' run' : ''}" aria-label="${run ? '멈추기' : '찍기'}"><i>${run ? '<b></b>' : ''}</i></button>`;
const camera = (dev, { done = 3, count = '2', run = true, over = '' } = {}) => {
  const big = (px) => `<strong class="count" style="font-size:${px}px;line-height:${Math.round(px * 0.76)}px">${count}</strong>`;
  if (dev === 'iphone') return phone(`<div class="between" style="padding:0 20px;height:44px;flex:none">${gbtn('x', { label: '닫기' })}${gbtn('sliders-horizontal', { label: '촬영 옵션' })}</div>
    <div class="col center" style="height:170px;flex:none">${count ? big(180) : ''}</div>
    <div class="row" style="justify-content:center">${photo(done + 1, 362, 272, 'pic')}</div>
    <div class="col" style="align-items:center;padding-top:20px">${shots(dev, done, 84.5, 63, 8, 4)}</div>
    <div class="between" style="padding:0 34px;position:absolute;left:0;right:0;bottom:50px">${gbtn('', { text: '5초' })}${shutter(run)}${gbtn('switch-camera', { label: '카메라 바꾸기' })}</div>`, { film: true, over });
  if (dev === 'ipad') return pad(`<main class="col grow" style="align-items:center;padding:0 40px 50px"><div class="col center" style="height:176px;flex:none">${count ? big(180) : ''}</div>${photo(done + 1, 754, 566, 'pic')}<div style="padding-top:26px">${shots(dev, done, 126, 94, 12, 4)}</div><div class="between" style="width:360px;margin-top:auto">${gbtn('', { text: '5초' })}${shutter(run)}${gbtn('switch-camera', { label: '카메라 바꾸기' })}</div></main>`, { film: true, lead: gbtn('x', { label: '닫기' }), trail: gbtn('sliders-horizontal', { label: '촬영 옵션' }), over });
  return shell[dev](`<main class="row grow" style="padding:0 40px 40px 20px;gap:32px;align-items:stretch">
    <div class="row">${photo(done + 1, 900, 675, 'pic')}</div>
    <div class="col grow" style="align-items:center;justify-content:space-between;padding:10px 0"><div class="col center" style="height:150px">${count ? big(180) : ''}</div>${shots(dev, done, 98, 74, 10, 2)}<div class="row" style="gap:18px">${gbtn('', { text: '5초' })}${shutter(run)}${gbtn('switch-camera', { label: '카메라 바꾸기' })}</div></div></main>`, { film: true, lead: gbtn('x', { label: '닫기' }), trail: gbtn('sliders-horizontal', { label: '촬영 옵션' }), over });
};
export const shootOptions = (dev) => `<div class="groups">
  ${group('셔터', [li('타이머', { control: seg(['수동', '3초', '5초', '10초'], 2) }), li('손짓으로 찍기', { control: toggle(false) }), li('말로 찍기', { control: toggle(false) })])}
  ${group('화면', [li('거울처럼 보기', { control: toggle(true) }), li('얼굴 안내선', { control: toggle(false) })])}
  ${group('더 재미있게', [li('포즈', { control: seg(['끄기', '따라 하기', '미션'], 0) }), li('움직이는 네컷', { control: toggle(true) }), li('반려동물 시선 끌기', { control: toggle(false) })])}
</div>`;

const PICKED = [2, 4, 7, 5];
const pickGrid = (w, h, gap, perRow) => { const rows = []; for (let r = 0; r < 8 / perRow; r++) rows.push(`<div class="row" style="gap:${gap}px">${Array.from({ length: perRow }, (_, c) => { const n = r * perRow + c + 1, k = PICKED.slice(0, 3).indexOf(n); return `<button style="position:relative;border-radius:10px;overflow:hidden;width:${w}px;height:${h}px;flex:none">${photo(n, w, h)}${k < 0 ? '' : `<span class="row center" style="position:absolute;right:6px;top:6px;width:24px;height:24px;border-radius:12px;background:var(--accent);color:var(--on-accent);font:600 14px/20px 'Asta Sans',sans-serif">${k + 1}</span>`}</button>`; }).join('')}</div>`); return `<div class="col" style="gap:${gap}px">${rows.join('')}</div>`; };
const pick = (dev) => dev === 'iphone'
  ? phone(`<div class="top">${`<div class="lead">${gbtn('chevron-left', { label: '카메라로' })}</div><div class="trail">${gbtn('ellipsis', { label: '한 번에 고르기' })}</div>`}</div>
    <div class="row" style="justify-content:center;padding-top:26px">${strip('pick-ivory', 408)}</div>
    <div class="col" style="padding:24px 20px 0;gap:12px"><p class="t-label">한 장 더 골라 주세요</p>${pickGrid(84.5, 63, 8, 4)}</div>
    <div style="position:absolute;left:20px;right:20px;bottom:42px">${primary('꾸미기').replace('class="primary ', 'class="primary off ')}</div>`)
  : dev === 'ipad' ? pad(tall('한 장 더 골라 주세요', strip('pick-ivory', STRIP.padTask), `<div style="padding-bottom:20px">${pickGrid(141, 106, 12, 4)}</div>${primary('꾸미기').replace('class="primary ', 'class="primary off ')}`), { lead: gbtn('chevron-left', { label: '카메라로' }), trail: gbtn('ellipsis', { label: '한 번에 고르기' }), tabs: 0 })
  : shell[dev](sheet3(`${title('한 장 더 골라 주세요')}<div class="row" style="gap:20px">${quiet('앞의 네 장')}${quiet('랜덤')}${quiet('지우기')}</div>`, strip('pick-ivory', STRIP.wide), `${pickGrid(164, 123, 12, 2)}${primary('꾸미기').replace('class="primary ', 'class="primary off ')}`), { lead: gbtn('chevron-left', { label: '카메라로' }), tabs: 0 });


const BDAY = [1, 2, 3, 4].map((n) => `theme-bday-${n}`);
/** Every frame of an edition, in one sheet. */
const allFrames = (dev) => sheet(dev, { left: seg(['일반', '생일'], 0), width: dev === 'mac' ? 860 : 640, height: dev === 'mac' ? 650 : 680, full: true }, `<div style="padding-top:${dev === 'iphone' ? 16 : 20}px">${dev === 'iphone' ? rows(FRAMES.map(([id, n], i) => named(`strip-${id}`, 180, n, '', { width: 60 })), 5, 15, 28) : dev === 'ipad' ? rows(FRAMES.map(([id, n]) => named(`strip-${id}`, 216, n, '', { width: 80 })), 5, 46, 28) : rows(FRAMES.map(([id, n]) => named(`strip-${id}`, 216, n, '', { width: 146 })), 5, 18, 24)}</div>`);
const home = (dev, over = '') => dev === 'iphone' ? homePhone(0, over) : homeWide(dev, over);
const FILTERS = ['원본', '맑게', '따뜻하게', '필름', '흑백'];
/** The list of filters lies on the picture, only while it is used. */
const filterTray = (dev) => at(0, 0, `<div class="row glass" style="padding:4px;border-radius:26px">${FILTERS.map((f, i) => `<button class="t-label" style="height:44px;padding:0 ${dev === 'iphone' ? 10 : 16}px;border-radius:22px${i === 1 ? ';background:rgba(255,255,255,.24)' : ''}">${f}</button>`).join('')}</div>`);

export default {
  area: '촬영', file: '01-shoot', screens: [
    { id: 'home', name: '홈', ...each((d) => home(d)) },
    { id: 'home-birthday', name: '홈: 생일', iphone: () => homePhone(0, '', 1, [BDAY[3], BDAY[0], BDAY[1]], '파티 핑크'), ...Object.fromEntries(['ipad', 'mac'].map((d) => [d, () => homeWide(d, '', { edition: 1, middle: BDAY[0], sides: [BDAY[3], BDAY[1]], head: '파티 핑크', list: BDAY })])) },
    { id: 'home-dark', name: '홈: 어두운 화면', iphone: () => homePhone().replace('screen iphone', 'screen iphone dark'), ipad: () => homeWide('ipad', '', { dark: true }), mac: () => homeWide('mac', '', { dark: true }) },
    { id: 'frames-all', name: '전체 프레임', ...each((d) => home(d, allFrames(d))) },
    { id: 'resume', name: '찍던 사진 이어 하기', ...each((d) => home(d, ask(d, '찍던 사진이 있어요', '10분 전에 찍은 8컷이에요.', '이어서 고르기', { no: '새로 시작' }))) },
    { id: 'camera-ready', name: '카메라: 시작 전', ...each((d) => camera(d, { done: 0, count: '', run: false })) },
    { id: 'camera', name: '카메라: 찍는 중', ...each((d) => camera(d)) },
    { id: 'camera-options', name: '촬영 옵션', ...each((d) => camera(d, { done: 0, count: '', run: false, over: sheet(d, { head: '촬영 옵션', width: 520, height: d === 'mac' ? 560 : 660 }, shootOptions(d)) })) },
    { id: 'camera-off', name: '카메라를 쓸 수 없을 때', ...each((d) => shell[d](`${d === 'iphone' ? `<div class="top">${gbtn('x', { label: '닫기' })}</div>` : ''}${empty('카메라를 켤 수 없어요', '설정에서 카메라 사용을 허용해 주세요.', '설정 열기').replace(/<\/button><\/div>$/, `</button>${quiet('카메라 없이 해 보기')}</div>`)}`, { film: true, lead: gbtn('x', { label: '닫기' }) })) },
    { id: 'pick', name: '고르기', ...each(pick) },
  ],
};
