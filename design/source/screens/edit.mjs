// 꾸미기 and 완성.
import { mainStrip, pad, tall, ask, at, colours, each, field, FRAMES, gbtn, icon, li, menu, phone, photo, primary, quiet, row, rows, seg, sheet, sheet3, shell, slider, stack, strip, STRIP, thumbs, title, toggle, TOOLS, undo } from '../kit.mjs';

const SUB = ['프레임', '배경', '장식', '내 프레임'];
const words = (items, on) => `<div class="row" style="gap:12px">${items.map((t, k) => `<button class="quiet${k === on ? '' : ' second'}"${k === on ? ' style="font-weight:600"' : ''}><span>${t}</span></button>`).join('')}</div>`;
/** iPhone: the tool's tray lies under the strip, above the five tools. Wide: it stands right of the strip. */
export const editor = (dev, tool, { head, tray, strip: name = 'strip-ivory', left = '', over = '' }) => dev === 'iphone'
  ? phone(`<div class="top"><div class="lead">${gbtn('chevron-left', { label: '사진 고르기' })}${undo()}</div><div class="trail">${gbtn('', { text: '완료', prime: true })}</div></div>
    <div class="row" style="justify-content:center;padding-top:26px">${strip(name, 408)}</div><div class="col" style="position:absolute;left:0;right:0;bottom:98px;padding:0 20px;gap:4px">${tray}</div>`, { tabs: tool, items: TOOLS, over })
  : dev === 'ipad' ? pad(tall(head, strip(name, STRIP.pad), tray), { tabs: tool, items: TOOLS, lead: gbtn('chevron-left', { label: '사진 고르기' }) + undo(), trail: gbtn('', { text: '완료', prime: true }), over })
  : shell[dev](sheet3(`${title(head)}${left}`, strip(name, 680), `<div class="col" style="gap:14px">${tray}</div>`), { tabs: tool, items: TOOLS, lead: gbtn('chevron-left', { label: '사진 고르기' }) + undo(), trail: gbtn('', { text: '완료', prime: true }), over });

const GRID5 = { iphone: [156, 8], ipad: [146, 8.5], mac: [150, 8] };
const bar = (dev, on, right = '') => `<div class="between" style="height:${dev === 'iphone' ? 44 : 52}px;flex:none">${words(SUB, on)}${right}</div>`;
const shape = `<div class="menus">${menu('4컷')}${menu('세로')}</div>`;
const pickFrames = (dev, list = FRAMES.map((f) => `strip-${f[0]}`), on = 0) => dev === 'iphone' ? `<div style="height:178px">${thumbs(GRID5.iphone[0], { gap: 8, list, on })}</div>` : thumbs(GRID5[dev][0], { gap: GRID5[dev][1], wrap: dev === 'mac', list, on });
const frameTool = (dev) => editor(dev, 0, { head: '아이보리', tray: bar(dev, 0, dev === 'iphone' ? '' : shape) + pickFrames(dev) });

const PAPERS = ['#f6efe2', '#ffffff', '#1c1b29', '#7d1f2d', '#c8d3bd', '#cddcec', '#f3d3d6', '#f6e6b8'];
const backgroundTool = (dev) => editor(dev, 0, { head: '배경', tray: bar(dev, 1) + `<div class="col" style="gap:8px;${dev === 'iphone' ? 'height:178px;justify-content:center' : ''}">${colours(PAPERS)}${row('무늬', seg(['없음', '점', '줄', '체크']))}${row('내 사진으로', quiet('사진 고르기'))}</div>` });
const decoTool = (dev) => editor(dev, 0, { head: '장식', tray: bar(dev, 2) + `<div class="col" style="gap:8px;${dev === 'iphone' ? 'height:178px;justify-content:center' : ''}">${row('테두리', seg(['없음', '얇게', '두껍게']))}${row('사진 모서리', seg(['각지게', '둥글게']))}${row('모서리 그림', menu('없음'))}</div>` });
const mineTool = (dev) => editor(dev, 0, { head: '지우 생일', strip: 'theme-bday-3', tray: bar(dev, 3) + pickFrames(dev, ['theme-bday-3', 'theme-val-2', 'theme-grad-1'], 0) });

/** A frame around one photo of the strip: the chosen cut. h is the height of the strip on screen. */
const chosen = (h, cut, inner = '') => stack(h / 3, h, strip('strip-ivory', h) + at(h * 0.0207, h * (0.0255 + 0.2278 * cut), '', `width:${h * 0.292}px;height:${h * 0.2197}px;border:3px solid var(--accent);border-radius:2px`) + inner);
const withStrip = (html, inner) => html.replace(/<img class="strip"[^>]*>/, () => inner);
const cutHeight = (dev) => (dev === 'iphone' ? STRIP.tray : mainStrip(dev));
const SHOTS = [2, 4, 7, 5];
const photoTool = (dev) => withStrip(editor(dev, 1, { head: '첫 번째 사진', tray: `<div class="col" style="gap:${dev === 'iphone' ? 4 : 8}px;${dev === 'iphone' ? 'height:222px;justify-content:flex-end' : ''}">${seg(['필터', '보정', '배경'], 0, true)}<div class="row" style="gap:${dev === 'mac' ? 8 : 10}px;padding:10px 0">${[['원본', 1], ['맑게', 1], ['따뜻하게', 1], ['필름', 1], ...(dev === 'ipad' ? [['흑백', 1]] : [])].map(([t], i) => `<div class="col" style="gap:6px;flex:1 1 0;min-width:0">${photo(1, dev === 'iphone' ? 83 : dev === 'ipad' ? 96 : 79, dev === 'iphone' ? 62 : dev === 'ipad' ? 64 : 72).replace('class="shot"', `class="shot" ${i === 0 ? 'data-on' : ''}`)}<span class="t-small${i ? ' second' : ''}" style="text-align:center">${t}</span></div>`).join('')}</div><div class="between">${quiet('다시 찍기', 'camera')}${quiet('바꾸기', 'images')}${quiet('순서', 'move')}</div></div>` }), chosen(cutHeight(dev), 0));
const lightTool = (dev) => withStrip(editor(dev, 1, { head: '첫 번째 사진', tray: `<div class="col" style="gap:4px;${dev === 'iphone' ? 'height:222px;justify-content:flex-end' : ''}">${seg(['필터', '보정', '배경'], 1, true)}<div style="height:6px"></div>${slider('피부', 0.4)}${slider('밝기', 0.55)}${slider('대비', 0.5)}</div>` }), chosen(cutHeight(dev), 0));
const BACK = ['studio', 'room', 'sea', 'blossom', 'sunset', 'forest', 'night', 'snow'];
const backTool = (dev) => withStrip(editor(dev, 1, { head: '첫 번째 사진', tray: `<div class="col" style="gap:12px;${dev === 'iphone' ? 'height:222px;justify-content:flex-end' : ''}">${seg(['필터', '보정', '배경'], 2, true)}${rows(BACK.map((b) => photo(`backdrop-${b}.jpg`, dev === 'iphone' ? 83 : dev === 'ipad' ? 66 : 77, dev === 'iphone' ? 46 : dev === 'ipad' ? 50 : 60)), dev === 'ipad' ? 8 : 4, 10)}<div class="between">${quiet('원래대로')}${quiet('흐리게')}${quiet('내 사진')}</div></div>` }), chosen(cutHeight(dev), 0));
const textTool = (dev) => editor(dev, 2, { head: '글자', strip: 'named-ivory', tray: `<div class="col" style="gap:8px;${dev === 'iphone' ? 'height:222px;justify-content:flex-end' : ''}">${field('민지와 준호')}${row('글꼴', menu('송명'))}${row('날짜', `<div class="row" style="gap:14px">${menu('2026.12.29')}${toggle(true)}</div>`)}${row('날씨', toggle(false))}</div>` });

const EMOJI = ['❤️', '💛', '💚', '💙', '💜', '🤍', '✨', '⭐', '🌙', '☁️', '🌈', '🌸', '🌷', '🍀', '🎵'];
const box = (size, glyph) => `<div style="position:relative;width:${size}px;height:${size}px;border:1.5px solid var(--accent);display:flex;align-items:center;justify-content:center;font-size:${size * 0.68}px;line-height:${size}px">${glyph}</div>`;
const stickerTool = (dev) => { const h = cutHeight(dev), s = dev === 'iphone' ? 48 : 76; return withStrip(editor(dev, 3, { head: '스티커', tray: `<div class="col" style="gap:8px;${dev === 'iphone' ? 'height:222px;justify-content:flex-end' : ''}">${seg(['그림', '이모지', '글자'], 1, true)}${rows((dev === 'ipad' ? [...EMOJI, '🎀', '🎈', '🎂'] : EMOJI).map((e) => `<button style="font-size:28px;line-height:44px;width:${dev === 'mac' ? 60 : dev === 'ipad' ? 58 : 64}px;height:48px;justify-content:center">${e}</button>`), dev === 'ipad' ? 9 : 5, dev === 'mac' ? 8 : dev === 'ipad' ? 9 : 10, 4)}</div>` }), stack(h / 3, h, strip('strip-ivory', h) + at(h * 0.2, h * 0.17, box(s, '🌷')) + at(h * 0.02, h * 0.66, `<span style="font-size:${s * 0.6}px;line-height:${s * 0.7}px">⭐</span>`) + at(h * 0.2 + s - 14, h * 0.17 - 14, `<span class="row center" style="width:28px;height:28px;border-radius:14px;background:var(--raised);box-shadow:0 1px 4px rgba(0,0,0,.25)">${icon('x', true)}</span>`) + at(h * 0.2 + s - 14, h * 0.17 + s - 14, `<span class="row center" style="width:28px;height:28px;border-radius:14px;background:var(--raised);box-shadow:0 1px 4px rgba(0,0,0,.25)">${icon('rotate-ccw', true)}</span>`))); };
const INK = ['#ffffff', '#141416', '#8a2433', '#e8738a', '#f2c14e', '#5b8f6b', '#4a7fb5'];
const heart = (w) => `<svg width="${w}" height="${w * 0.9}" viewBox="0 0 100 90" fill="none" stroke="#e8738a" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"><path d="M50 82C22 60 8 44 10 27 12 8 38 4 50 27 60 5 88 8 90 27c2 18-14 34-40 55z"/></svg>`;
const doodleTool = (dev) => { const h = cutHeight(dev); return withStrip(editor(dev, 4, { head: '낙서', tray: `<div class="col" style="gap:8px;${dev === 'iphone' ? 'height:222px;justify-content:flex-end' : ''}">${seg(['펜', '붓', '형광펜', '지우개'], 0, true)}${colours(INK, 3)}${slider('굵기', 0.35)}<div class="row">${quiet('모두 지우기')}</div></div>` }), stack(h / 3, h, strip('strip-ivory', h) + at(h * 0.225, h * 0.04, heart(h * 0.07)) + at(h * 0.04, h * 0.735, heart(h * 0.05)))); };

const MORE = [['film', '움직이는 네컷'], ['book-open', '플립북'], ['mail', '카드'], ['mic', '메시지'], ['gift', '선물 링크'], ['hourglass', '타임캡슐']];
const send = `<div class="between">${quiet('공유', 'share')}${quiet('QR로 보내기', 'qr-code')}${quiet('인쇄', 'printer')}</div>`;
// 손님 폰: the big button sends the strip to the screen of the event.
const toHost = `<p class="t-small second" style="text-align:center">다 꾸몄으면 눌러서 보내 주세요</p>${primary('행사 갤러리로 보내기')}${primary('사진 저장', 'plain')}`;
const finishPad = (action, h, o) => pad(tall('완성', strip('strip-ivory', h), `<div class="col" style="gap:8px">${send}${action}<div class="row" style="justify-content:center"><button class="quiet"><span>더 만들기</span>${icon('chevron-right', true)}</button></div></div>`), { lead: gbtn('chevron-left', { label: '꾸미기로' }), trail: gbtn('', { text: '새로 찍기' }), ...o });
const guestFinish = (dev) => dev === 'iphone'
  ? phone(`<div class="top"><div class="lead">${gbtn('chevron-left', { label: '꾸미기로' })}</div><b class="t-head">완성</b><div class="trail">${gbtn('', { text: '새로 찍기' })}</div></div>
    <div class="row" style="justify-content:center;padding-top:22px">${strip('strip-ivory', 440)}</div><div class="col" style="position:absolute;left:20px;right:20px;bottom:34px;gap:8px">${send}${toHost}<button class="quiet between"><span>더 만들기</span>${icon('chevron-right', true)}</button></div>`)
  : dev === 'ipad' ? finishPad(toHost, STRIP.padTask, { tabs: null })
  : shell[dev](sheet3(`${title('완성')}<div class="col" style="gap:4px"><p class="t-small second">더 만들기</p>${[0, 3].map((i) => `<div class="row">${MORE.slice(i, i + 3).map(([n, t]) => `<div class="row" style="flex:1 1 0">${quiet(t, n)}</div>`).join('')}</div>`).join('')}</div>`, strip('strip-ivory', 680), `<span></span><div class="col" style="gap:8px">${send}${toHost}</div>`), { tabs: null, lead: gbtn('chevron-left', { label: '꾸미기로' }), trail: gbtn('', { text: '새로 찍기' }) });
export const finish = (dev, over = '') => dev === 'iphone'
  ? phone(`<div class="top"><div class="lead">${gbtn('chevron-left', { label: '꾸미기로' })}</div><b class="t-head">완성</b><div class="trail">${gbtn('', { text: '새로 찍기' })}</div></div>
    <div class="row" style="justify-content:center;padding-top:26px">${strip('strip-ivory', 476)}</div><div class="col" style="position:absolute;left:20px;right:20px;bottom:90px;gap:4px">${send}${primary('사진 저장')}<button class="quiet between"><span>더 만들기</span>${icon('chevron-right', true)}</button></div>`, { tabs: 0, over })
  : dev === 'ipad' ? finishPad(primary('사진 저장'), STRIP.pad, { tabs: 0, over })
  : shell[dev](sheet3(`${title('완성')}<div class="col" style="gap:4px"><p class="t-small second">더 만들기</p>${[0, 3].map((i) => `<div class="row">${MORE.slice(i, i + 3).map(([n, t]) => `<div class="row" style="flex:1 1 0">${quiet(t, n)}</div>`).join('')}</div>`).join('')}</div>`, strip('strip-ivory', 680), `<span></span><div class="col" style="gap:8px">${send}${primary('사진 저장')}</div>`), { tabs: 0, lead: gbtn('chevron-left', { label: '꾸미기로' }), trail: gbtn('', { text: '새로 찍기' }), over });


const saveSheet = (dev) => sheet(dev, { head: '저장', width: 420, height: dev === 'mac' ? 290 : 340 }, `<div class="list" style="padding:4px 0 16px">${li('선명하게', { sub: 'PNG', control: icon('check'), cls: 'on' })}${li('용량이 작게', { sub: 'JPG' })}${li('촬영 영상도 함께', { control: toggle(false) })}</div>${primary('사진 저장')}`);
const moreSheet = (dev) => sheet(dev, { head: '더 만들기', width: 460, height: dev === 'mac' ? 440 : 550 }, `<div class="list" style="padding-bottom:8px">${[...MORE, ['move', '입체 사진'], ['palette', '옷에 어울리는 색']].map(([n, t]) => li(t, { name: n, arrow: true })).join('')}</div>`);
const qr = (size) => `<img src="assets/qr.svg" alt="QR 코드" style="width:${size}px;height:${size}px">`;
const qrSheet = (dev) => sheet(dev, { head: 'QR로 보내기', width: 440, height: dev === 'mac' ? 480 : dev === 'ipad' ? 470 : 520 }, `<div class="col center" style="gap:16px;padding:16px 0 12px"><div style="padding:16px;background:#fff">${qr(220)}</div><p class="t-body">받을 폰의 카메라로 비춰 주세요</p><p class="t-small second">다 받을 때까지 이 화면을 열어 두세요</p></div>`);

export default {
  area: '꾸미기와 완성', file: '02-edit', screens: [
    { id: 'edit-frame', name: '꾸미기: 프레임', ...each(frameTool) },
    { id: 'edit-background', name: '꾸미기: 배경', ...each(backgroundTool) },
    { id: 'edit-deco', name: '꾸미기: 장식', ...each(decoTool) },
    { id: 'edit-mine', name: '꾸미기: 내 프레임', ...each(mineTool) },
    { id: 'edit-photo', name: '꾸미기: 사진 필터', ...each(photoTool) },
    { id: 'edit-photo-light', name: '꾸미기: 사진 보정', ...each(lightTool) },
    { id: 'edit-photo-back', name: '꾸미기: 사진 배경', ...each(backTool) },
    { id: 'edit-text', name: '꾸미기: 글자', ...each(textTool) },
    { id: 'edit-sticker', name: '꾸미기: 스티커', ...each(stickerTool) },
    { id: 'edit-doodle', name: '꾸미기: 낙서', ...each(doodleTool) },
    { id: 'finish', name: '완성', ...each((d) => finish(d)) },
    { id: 'guest-finish', name: '손님 폰: 완성', ...each(guestFinish) },
    { id: 'finish-save', name: '저장 형식', ...each((d) => finish(d, saveSheet(d))) },
    { id: 'finish-qr', name: 'QR로 보내기', ...each((d) => finish(d, qrSheet(d))) },
    { id: 'finish-more', name: '더 만들기', ...each((d) => finish(d, moreSheet(d))) },
    { id: 'finish-new', name: '새로 찍기 전에 묻기', ...each((d) => finish(d, ask(d, '저장하지 않은 사진이에요', '새로 찍으면 이 사진은 사라져요.', '저장하고 새로 찍기', { no: '저장하지 않고 새로 찍기' }))) },
  ],
};
