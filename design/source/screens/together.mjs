// 함께: with a friend far away, with guests at an event, and games for the camera.
import { taskStrip, pad, tall, ask, at, colours, each, empty, face, field, gbtn, group, icon, li, menu, phone, photo, primary, quiet, row, rows, section, seg, sheet, shell, stack, strip, STRIP, task, toggle } from '../kit.mjs';

const qr = (size) => `<div style="padding:14px;background:#fff;flex:none"><img src="assets/qr.svg" alt="QR 코드" style="width:${size}px;height:${size}px"></div>`;
const LISTS = [['친구와', [['blend', '멀리 있는 친구와 찍기', '한 배경에 나란히 서요'], ['link', '릴레이 네컷', '친구들이 한 컷씩 채워요'], ['smartphone', '폰을 리모컨으로', '다른 폰으로 셔터를 눌러요']]],
  ['행사', [['qr-code', '손님 폰으로 찍기', '손님 사진이 이 화면에 모여요'], ['party-popper', '행사 모드', '손님이 차례로 혼자 찍어요'], ['images', '행사 프레임과 앨범', '이름을 넣고 사진을 모아요']]],
  ['놀이', [['shuffle', '포즈 미션', '컷마다 미션이 나와요'], ['paw-print', '반려동물과 찍기', '소리로 시선을 끌어요']]]];
const one = ([n, a, b]) => li(a, { name: n, sub: b, arrow: true });
const lists = (dev, on = -1) => LISTS.map(([t, l]) => group(t, l.map(([n, a, b]) => li(a, { name: n, sub: b, arrow: true }))));
const together = (dev, over = '') => dev === 'iphone'
  ? section(dev, { head: '함께', tabs: 3, over }, `<div class="col" style="gap:16px;margin-top:-8px">${lists(dev).join('')}</div>`)
  : dev === 'ipad' ? section(dev, { head: '함께', tabs: 3, over }, `<div class="col" style="gap:20px">${photo('duo-1.jpg', 754, 380, 'pic')}<div class="between"><div class="col"><h2 class="t-head">멀리 있는 친구와 찍기</h2><p class="second">서로 다른 곳에 있어도 한 배경에 나란히 서요</p></div><div style="width:170px">${primary('방 만들기')}</div></div></div><div class="row" style="gap:48px;align-items:flex-start;padding-top:36px"><div class="col" style="flex:1 1 0;gap:24px">${group(LISTS[0][0], LISTS[0][1].slice(1).map(one))}${group(LISTS[2][0], LISTS[2][1].map(one))}</div><div class="col" style="flex:1 1 0">${group(LISTS[1][0], LISTS[1][1].map(one))}</div></div>`)
  : section(dev, { head: '함께', tabs: 3, over }, `<div class="row" style="gap:56px;align-items:flex-start"><div class="col" style="gap:20px;width:540px;flex:none">${photo('duo-1.jpg', 540, 400, 'pic')}<div class="between"><div class="col"><h2 class="t-head">멀리 있는 친구와 찍기</h2><p class="second">서로 다른 곳에 있어도 한 배경에 나란히 서요</p></div><div style="width:150px">${primary('방 만들기')}</div></div></div><div class="col grow" style="gap:22px">${LISTS.map(([t, l]) => group(t, l.slice(t === '친구와' ? 1 : 0).map(([n, a, b]) => li(a, { name: n, sub: b, arrow: true })))).join('')}</div></div>`);

/* ---- far-away friend ---- */
const BACK = ['sunset', 'studio', 'room', 'sea', 'blossom', 'forest', 'night', 'snow'];
/** Two people, each a layer of its own: drag them left or right in Figma as in the app. x is the centre, 0…1. */
const duo = (w, h, { mode = 0, back = 'sunset', x = [0.3, 0.7], on = -1 } = {}) => { const ph = h * 0.94, pw = ph * 0.8; return stack(w, h, (mode === 0 ? photo(`backdrop-${back}.jpg`, w, h, '') : photo(mode === 1 ? 'duo-blend.jpg' : 'duo-split.jpg', w, h, '')) + (mode === 0 ? ['person-1-v.png', 'person-2-v.png'].map((p, i) => at(w * x[i] - pw / 2, h - ph, `<img data-name="${i ? '친구' : '나'}" src="assets/photos/${p}" alt="" style="width:${pw}px;height:${ph}px">`)).join('') : '') + ['나', '친구'].map((t, i) => at(w * x[i] - 28, h - (h > 400 ? 52 : 40), `<span class="t-small row center" style="width:56px;height:28px;border-radius:14px;background:rgba(0,0,0,.46);color:#fff">${t}</span>`)).join(''), 'border-radius:28px;overflow:hidden'); };
const backs = (dev, on = 0) => rows(BACK.slice(0, dev === 'iphone' ? 5 : 8).map((b, i) => `<button aria-label="배경" style="padding:2px;border:2px solid ${i === on ? 'var(--film-accent)' : 'transparent'};border-radius:14px">${photo(`backdrop-${b}.jpg`, dev === 'iphone' ? 58 : dev === 'ipad' ? 80 : 86, dev === 'iphone' ? 44 : dev === 'ipad' ? 56 : 60)}</button>`), { iphone: 5, ipad: 8, mac: 2 }[dev], dev === 'iphone' ? 6 : 8);
const MODES = ['한 배경', '이어지게', '나란히'];
const shutter = `<button class="shutter" aria-label="찍기"><i></i></button>`;
const duoCamera = (dev, o = {}) => {
  const mode = o.mode ?? 0, choose = mode === 0 ? backs(dev) : `<p class="t-label" style="opacity:.7">${mode === 1 ? '두 방의 배경이 가운데에서 이어져요' : '각자의 배경 그대로 찍어요'}</p>`;
  if (dev === 'iphone') return phone(`<div class="between" style="padding:0 20px;height:44px;flex:none">${gbtn('x', { label: '나가기' })}<span class="t-label">준호와 찍는 중</span>${gbtn('sliders-horizontal', { label: '촬영 옵션' })}</div>
    <div class="row" style="justify-content:center;padding-top:76px">${duo(362, 272, o)}</div>
    <div class="col" style="padding:24px 20px 0;gap:18px;align-items:center">${seg(MODES, mode, true)}${choose}</div>
    <div class="between" style="padding:0 34px;position:absolute;left:0;right:0;bottom:50px">${gbtn('', { text: '5초' })}${shutter}${gbtn('arrow-left-right', { label: '자리 바꾸기' })}</div>`, { film: true, over: o.over ?? '' });
  if (dev === 'ipad') return pad(`<main class="col grow" style="align-items:center;padding:90px 40px 50px">${duo(754, 566, o)}<div class="col" style="padding-top:28px;gap:22px;align-items:center"><div style="width:520px">${seg(MODES, mode, true)}</div>${choose}</div><div class="between" style="width:360px;margin-top:auto">${gbtn('', { text: '5초' })}${shutter}${gbtn('arrow-left-right', { label: '자리 바꾸기' })}</div></main>`, { film: true, lead: gbtn('x', { label: '나가기' }), mid: '<span class="t-label">준호와 찍는 중</span>', trail: gbtn('sliders-horizontal', { label: '촬영 옵션' }), over: o.over ?? '' });
  return shell[dev](`<main class="row grow" style="padding:0 40px 40px 20px;gap:24px;align-items:stretch"><div class="row">${duo(900, 675, o)}</div><div class="col grow" style="align-items:center;justify-content:space-between;padding:4px 0"><div class="col" style="gap:18px;align-items:center;width:100%">${seg(MODES, mode, true)}${choose}</div><div class="row" style="gap:16px">${gbtn('', { text: '5초' })}${shutter}${gbtn('arrow-left-right', { label: '자리 바꾸기' })}</div></div></main>`, { film: true, lead: gbtn('x', { label: '나가기' }) + '<span class="t-label" style="margin-left:6px">준호와 찍는 중</span>', trail: gbtn('sliders-horizontal', { label: '촬영 옵션' }), over: o.over ?? '' });
};
const pictureTask = (dev, head, pic, o) => task(dev, { head, tabs: dev === 'iphone' ? null : 3, mid: 460, lead: gbtn('chevron-left', { label: '함께' }), preview: `<div style="padding-top:${dev === 'iphone' ? 24 : dev === 'ipad' ? 60 : 90}px">${pic}</div>`, ...o });
const PW = (dev) => ({ iphone: 340, ipad: 600, mac: 460 })[dev];
const duoStart = (dev) => pictureTask(dev, '친구와 찍기', photo('duo-1.jpg', PW(dev), PW(dev) * 0.75, 'pic'), { tray: `<p class="${dev === 'iphone' ? '' : ''}">방을 만들고 링크를 보내면 친구가 바로 들어와요. 친구는 앱이 없어도 돼요.</p>`, action: `<div class="col" style="gap:8px">${primary('방 만들기')}${primary('받은 코드로 들어가기', 'plain')}</div>` });
const waiting = (dev) => pictureTask(dev, '친구를 기다려요', `<div class="col center" style="gap:20px;width:${PW(dev)}px">${qr(dev === 'iphone' ? 200 : 260)}<b style="font:600 36px/44px Inter,sans-serif;letter-spacing:.14em">482 915</b><p class="second">친구가 이 코드를 쓰거나 QR을 비추면 시작해요</p></div>`, { action: `<div class="col" style="gap:8px">${primary('링크 보내기')}${primary('방 닫기', 'plain')}</div>` });
const join = (dev) => pictureTask(dev, '코드로 들어가기', `<div class="col center" style="gap:18px;width:${PW(dev)}px;padding-top:40px"><div class="row" style="gap:8px">${['4', '8', '2', '9', '', ''].map((c, i) => `<span class="row center" style="width:46px;height:58px;border-radius:14px;background:var(--fill);font:600 26px/32px Inter,sans-serif${i === 4 ? ';box-shadow:inset 0 0 0 2px var(--accent)' : ''}">${c}</span>`).join('')}</div><p class="second">친구에게 받은 여섯 자리 숫자예요</p></div>`, { action: `<div class="col" style="gap:8px">${primary('들어가기', 'off')}${quiet('QR 비추기', 'qr-code')}</div>` });
const lost = (dev) => duoCamera(dev, { over: ask(dev, '친구와 연결이 끊겼어요', '찍은 사진은 그대로 있어요. 친구가 링크를 다시 열면 이어져요.', '다시 연결하기', { no: '찍은 사진으로 꾸미기' }) });

/* ---- relay, remote, guests ---- */
const H = taskStrip;
const base = (dev, head, o) => task(dev, { head, tabs: dev === 'iphone' ? null : 3, lead: gbtn('chevron-left', { label: '함께' }), ...o });
const relay = (dev) => base(dev, '릴레이 네컷', { preview: strip('relay-sky', H(dev)), trail: gbtn('ellipsis', { label: '더 보기' }), tray: `<div class="between"><b class="t-label">두 칸이 남았어요</b><span class="t-small second">2027년 1월 28일까지</span></div><div class="list">${li('민지', { lead: face(36, 'person-1-v.png'), value: '1번째 칸' })}${li('준호', { lead: face(36, 'person-2-v.png'), value: '2번째 칸' })}</div>`, action: primary('링크 보내기') });
const relayNew = (dev) => base(dev, '릴레이 만들기', { preview: strip('empty-sky', H(dev)), tray: field('', '제목 (예: 우리 반)') + row('컷 수', seg(['4컷', '6컷', '9컷'], 0)) + (dev === 'iphone' ? '' : row('프레임', menu('스카이'))), action: `<div class="col" style="gap:8px">${primary('릴레이 만들기')}${quiet('이 기기로 돌아가며 찍기')}</div>` });
const remote = (dev) => pictureTask(dev, '폰을 리모컨으로', `<div class="col center" style="gap:20px;width:${PW(dev)}px">${qr(dev === 'iphone' ? 220 : 280)}<p class="second">리모컨으로 쓸 폰의 카메라로 비춰 주세요</p></div>`, { action: `<div class="col" style="gap:8px">${primary('카메라 열기')}${primary('이 폰을 리모컨으로 쓰기', 'plain')}</div>` });
const guests = (dev) => dev === 'iphone' ? pictureTask(dev, '손님 폰으로 찍기', `<div class="col center" style="gap:16px;width:340px">${qr(200)}<p class="second">손님이 비추면 바로 찍을 수 있어요</p></div>`, { tray: `<b class="t-label">받은 사진 3장</b><div class="row" style="gap:12px">${['party-claret', 'theme-bday-1', 'theme-bday-3'].map((n) => strip(n, 170, 'thumb')).join('')}</div>`, action: primary('모두 저장') })
  : dev === 'ipad' ? section(dev, { head: '손님 폰으로 찍기', tabs: 3, lead: gbtn('chevron-left', { label: '함께' }), side: `<div style="width:160px">${primary('모두 저장')}</div>` }, `<div class="col center" style="gap:16px;padding:20px 0 56px">${qr(280)}<p class="second">손님이 비추면 바로 찍을 수 있어요</p></div><div class="col" style="gap:16px"><b class="t-label">받은 사진 5장</b><div class="between">${['party-claret', 'theme-bday-1', 'theme-bday-3', 'theme-bday-2', 'strip-blush'].map((n) => strip(n, 360, 'thumb')).join('')}</div></div>`)
  : section(dev, { head: '손님 폰으로 찍기', tabs: 3, lead: gbtn('chevron-left', { label: '함께' }), side: `<div style="width:160px">${primary('모두 저장')}</div>` }, `<div class="row" style="gap:64px;align-items:flex-start"><div class="col center" style="gap:16px;width:300px;flex:none">${qr(250)}<p class="second">손님이 비추면 바로 찍을 수 있어요</p></div><div class="col" style="gap:14px"><b class="t-label">받은 사진 5장</b><div class="row" style="gap:18px">${['party-claret', 'theme-bday-1', 'theme-bday-3', 'theme-bday-2', 'strip-blush'].map((n) => strip(n, 280, 'thumb')).join('')}</div></div></div>`);

/* ---- events ---- */
const eventMode = (dev) => base(dev, '행사 모드', { preview: strip('empty-party', H(dev)), tray: `${row('찍은 뒤 처음으로', seg(['30초', '1분', '2분'], 1))}${row('손님 수 보이기', toggle(true))}${row('잠금 번호', quiet('네 자리 정하기', 'lock'))}`, action: primary('행사 시작') });
const eventLock = (dev) => shell[dev]((dev === 'iphone' ? '<div style="height:44px"></div>' : '') + `<main class="col grow center" style="gap:${dev === 'iphone' ? 28 : 32}px;padding-bottom:40px">${strip('empty-party', { iphone: 420, ipad: 720, mac: 480 }[dev])}<div class="col center" style="gap:6px"><h1 class="t-title">지우의 열 번째 생일</h1><p class="second">화면을 누르면 시작해요</p></div></main>`, { trail: gbtn('lock', { label: '행사 끝내기' }) });
const KINDS = [['heart', '결혼식'], ['party-popper', '생일 파티'], ['crown', '회사 행사'], ['sun', '교회'], ['users-round', '동아리'], ['sparkles', '기타']];
const eventKit = (dev) => base(dev, '행사 프레임', { preview: strip('party-claret', dev === 'iphone' ? 330 : dev === 'ipad' ? 600 : H(dev)), tray: `<div class="row" style="gap:8px">${KINDS.slice(0, 6).map(([n, t], i) => `<button class="col center" style="flex:1 1 0;height:62px;border-radius:14px;gap:2px;font:var(--type-small)${i === 1 ? ';background:var(--fill);font-weight:600' : ''}">${icon(n)}<span>${t.split(' ')[0]}</span></button>`).join('')}</div>${field('지우의 열 번째 생일')}${row('날짜', menu('2026.12.29'))}${row('손님과 앨범 공유', toggle(true))}`, action: primary('행사 프레임 쓰기') });
const eventAlbum = (dev) => section(dev, { head: '지우의 생일', tabs: 3, lead: gbtn('chevron-left', { label: '함께' }), trail: gbtn('ellipsis', { label: '더 보기' }), side: quiet('손님에게 QR 보이기', 'qr-code') }, `<div class="col" style="gap:20px"><p class="second">사진 12장 · 모으는 중</p>${rows(['party-claret', 'theme-bday-1', 'theme-bday-3', 'theme-bday-2', 'strip-blush', 'theme-bday-4', 'strip-claret', 'strip-sky'].slice(0, dev === 'iphone' ? 8 : 8).map((n) => strip(n, dev === 'iphone' ? 220 : dev === 'ipad' ? 390 : 264, 'thumb')), dev === 'mac' ? 8 : 4, dev === 'iphone' ? 22 : dev === 'ipad' ? 78 : 34, dev === 'ipad' ? 36 : 22)}</div>`);

/* ---- games ---- */
const mission = (dev) => pictureTask(dev, '포즈 미션', `<div class="col center" style="gap:22px;width:${PW(dev)}px">${photo(2, PW(dev), PW(dev) * 0.75, 'pic')}<h2 class="t-title">손가락 하트</h2></div>`, { tray: row('난이도', seg(['쉽게', '보통', '웃기게'], 1)) + row('사진에 미션 이름 넣기', toggle(false)), action: primary('미션 시작') });
const pet = (dev) => pictureTask(dev, '반려동물과 찍기', `<div class="col center" style="gap:26px;width:${PW(dev)}px;padding-top:${dev === 'iphone' ? 20 : 0}px"><span class="row center" style="width:150px;height:150px;border-radius:75px;background:var(--fill)"><span style="transform:scale(2.6);display:flex">${icon('paw-print')}</span></span>${seg(['삑삑이', '간식 봉지', '새소리', '야옹'], 0)}</div>`, { tray: row('소리 내는 때', seg(['찍기 직전', '계속'], 0)) + row('소리 들어 보기', quiet('듣기', 'volume-2')), action: primary('카메라 열기') });

export default {
  area: '함께', file: '06-together', screens: [
    { id: 'together', name: '함께', ...each((d) => together(d)) },
    { id: 'duo-start', name: '친구와 찍기: 시작', ...each(duoStart) },
    { id: 'duo-wait', name: '친구와 찍기: 기다리기', ...each(waiting) },
    { id: 'duo-join', name: '친구와 찍기: 코드로 들어가기', ...each(join) },
    { id: 'duo-one', name: '친구와 찍기: 한 배경', ...each((d) => duoCamera(d)) },
    { id: 'duo-swap', name: '친구와 찍기: 자리 옮기기', ...each((d) => duoCamera(d, { x: [0.72, 0.34], back: 'sunset' })) },
    { id: 'duo-blend', name: '친구와 찍기: 이어지게', ...each((d) => duoCamera(d, { mode: 1 })) },
    { id: 'duo-split', name: '친구와 찍기: 나란히', ...each((d) => duoCamera(d, { mode: 2 })) },
    { id: 'duo-lost', name: '친구와 찍기: 연결이 끊겼을 때', ...each(lost) },
    { id: 'relay-new', name: '릴레이 만들기', ...each(relayNew) },
    { id: 'relay', name: '릴레이 네컷', ...each(relay) },
    { id: 'remote', name: '폰을 리모컨으로', ...each(remote) },
    { id: 'guests', name: '손님 폰으로 찍기', ...each(guests) },
    { id: 'event-mode', name: '행사 모드', ...each(eventMode) },
    { id: 'event-start', name: '행사 모드: 손님 화면', ...each(eventLock) },
    { id: 'event-frame', name: '행사 프레임', ...each(eventKit) },
    { id: 'event-album', name: '행사 앨범', ...each(eventAlbum) },
    { id: 'mission', name: '포즈 미션', ...each(mission) },
    { id: 'pet', name: '반려동물과 찍기', ...each(pet) },
  ],
};
