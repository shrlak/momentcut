// 프레임: my frames, the studio and the market.
import { taskStrip, ask, at, colours, each, empty, face, field, FRAMES, gbtn, icon, li, menu, named, phone, photo, primary, quiet, row, rows, section, seg, sheet, sheet3, shell, slider, stack, strip, STRIP, task, title, toggle, undo } from '../kit.mjs';

const SIDE = (on) => seg(['내 프레임', '마켓'], on);
const PLUS = gbtn('plus', { label: '프레임 만들기' });
const frames = (dev, on, body, over = '') => section(dev, { head: '프레임', tabs: 1, side: dev === 'iphone' ? `<div class="row" style="gap:10px">${SIDE(on)}${PLUS}</div>` : SIDE(on), trail: dev === 'iphone' ? '' : PLUS, over }, body);
const G = { iphone: [234, 78, 4, 16.6], ipad: [330, 110, 5, 51], mac: [264, 88, 7, 61] };
const grid = (dev, list, line = 28) => { const [h, w, per, gap] = G[dev]; return rows(list.map(([n, t, s]) => named(n, h, t, s, { width: w })), per, gap, line); };

const MINE = [['party-claret', '지우의 생일', '촬영에 쓰는 중'], ['strip-sage', '봄 소풍', '12월 20일'], ['named-ivory', '우리 둘', '12월 11일'], ['theme-grad-1', '졸업', '11월 28일'], ['strip-ink', '밤', '11월 2일']];
const mine = (dev, over = '') => frames(dev, 0, grid(dev, MINE), over);

const OFFICIAL = [['theme-xmas-1', '눈 오는 밤', '무료'], ['theme-ny-1', '한지 설날', '무료'], ['theme-val-1', '러블리 핑크', '무료'], ['theme-grad-1', '네이비 골드', '무료'], ['theme-xmas-3', '캔디케인', '무료'], ['theme-ny-3', '홍색 한복', '무료'], ['theme-val-3', '초콜릿', '무료'], ['theme-grad-3', '졸업장', '무료']];
const PEOPLE = [['strip-blush', '벚꽃길', '1 Moment'], ['strip-butter', '레몬', '무료'], ['theme-bday-4', '줄무늬', '1 Moment'], ['strip-black', '필름', '무료'], ['strip-sky', '하늘', '무료'], ['theme-bday-2', '컨페티', '1 Moment'], ['strip-white', '여백', '무료'], ['theme-val-4', '러브레터', '1 Moment']];
const market = (dev, over = '') => { const [, w, per, gap] = G[dev], h = dev === 'iphone' ? 176 : dev === 'ipad' ? 210 : 224, r = (t, l, more) => `<section class="col" style="gap:10px"><div class="between"><h2 class="t-head">${t}</h2>${more}</div>${rows(l.slice(0, dev === 'ipad' && l === PEOPLE ? 8 : per).map(([n, a, b]) => named(n, h, a, b, { width: w })), per, gap, 20)}</section>`; return frames(dev, 1, `<div class="col" style="gap:${dev === 'iphone' ? 14 : 22}px;margin-top:${dev === 'iphone' ? 0 : -14}px">${dev === 'iphone' ? field('', '프레임 찾기', 'search').replace('height:52px', '') : ''}${r('공식 프레임', OFFICIAL, quiet('전체 보기'))}${r('사람들이 만든 프레임', PEOPLE, menu('인기순'))}</div>`, over); };

const NEW = (dev) => sheet(dev, { head: '프레임 만들기', width: 440, height: dev === 'mac' ? 290 : 336 }, `<div class="list" style="padding-bottom:8px">${li('지금 프레임에서 시작', { lead: strip('strip-ivory', 44, 'thumb'), sub: '아이보리', arrow: true })}${li('빈 프레임에서 시작', { lead: `<i class="thumb" style="width:15px;height:44px;background:#fff"></i>`, arrow: true })}${li('파일이나 그림 불러오기', { name: 'upload', arrow: true })}${li('공유 코드 입력', { name: 'link', arrow: true })}</div>`);
const MENU = (dev) => sheet(dev, { head: '지우의 생일', width: 440, height: dev === 'mac' ? 440 : 540 }, `<div class="list" style="padding-bottom:8px">${[['camera', '이 프레임으로 찍기'], ['pencil', '고치기'], ['type', '이름 바꾸기'], ['copy', '복제'], ['link', '공유 코드 만들기'], ['download', '파일로 저장'], ['store', '마켓에 올리기']].map(([n, t]) => li(t, { name: n })).join('')}${li('<span class="danger">지우기</span>', { name: 'trash-2' })}</div>`);
const code = (dev) => sheet(dev, { head: '공유 코드', width: 420, height: 330 }, `<div class="col" style="gap:16px;padding:8px 0 4px"><div class="row center" style="height:84px;border-radius:16px;background:var(--fill);font:600 32px/40px Inter,sans-serif;letter-spacing:.12em">K7M 4QX</div><p class="t-small second">코드를 받은 사람은 이 프레임을 무료로 써요</p>${primary('코드 보내기')}</div>`);
const buyPlace = (dev) => sheet(dev, { head: '내 프레임 1개', width: 420, height: 330 }, `<div class="col" style="gap:8px;padding:8px 4px 20px"><h2 class="t-title">₩4,900</h2><p>직접 만든 프레임 하나를 저장해요</p><p class="t-small second">한 번 결제 · 계속 써요</p></div>${primary('프레임 자리 사기')}`);

/* the studio: tools at the left (top on iPhone), the frame in the middle, one inspector */
const STOOLS = [['palette', '배경'], ['grid-2x2', '사진 칸'], ['type', '글자'], ['sticker', '스티커'], ['image', '그림'], ];
const studio = (dev, tool, head, tray, inner, over = '') => { const h = taskStrip(dev); return task(dev, { head: dev === 'iphone' ? '' : head, lead: gbtn('x', { label: '닫기' }) + undo(true), trail: gbtn('layers', { label: '레이어' }) + gbtn('', { text: '저장', prime: true }), tabs: tool, items: STOOLS, tray: dev === 'iphone' ? `<div class="col" style="height:222px;justify-content:flex-end;gap:8px">${tray}</div>` : tray, preview: stack(h / 3, h, strip('empty-party', h) + inner(h)), over, note: dev === 'iphone' ? '' : `<div class="menus"${dev === 'ipad' ? ' style="justify-content:center"' : ''}>${menu('4컷')}${menu('세로')}${quiet('내 사진으로 보기')}</div>` }); };
const sel = (x, y, w, h) => (H) => at(H * x, H * y, '', `width:${H * w}px;height:${H * h}px;border:1.5px solid var(--accent)`);
const LAYERS = [['type', '지우의 열 번째 생일'], ['calendar-days', '날짜'], ['image', '로고'], ['grid-2x2', '사진 칸'], ['palette', '배경']];
const layers = (dev) => sheet(dev, { head: '레이어', width: 400, height: dev === 'mac' ? 330 : 400 }, `<div class="list" style="padding-bottom:8px">${LAYERS.map(([n, t], i) => li(t, { name: n, control: `<div class="row second" style="gap:6px">${icon('eye')}${i > 2 ? icon('lock') : icon('chevrons-up-down')}</div>` })).join('')}</div>`);

const item = (dev, over = '') => task(dev, { head: '벚꽃길', lead: gbtn('chevron-left', { label: '마켓' }), trail: gbtn('ellipsis', { label: '더 보기' }), tabs: dev === 'iphone' ? null : 1, preview: strip('strip-blush', dev === 'iphone' ? STRIP.tray + 40 : taskStrip(dev)), tray: `<div class="between"><div class="row" style="gap:10px">${face(40, 'person-1-heart.png')}<div class="col"><span class="t-label">하늘</span><span class="t-small second">프레임 6개</span></div></div><span class="t-label row" style="gap:4px">${icon('star', true)}4.8 (12)</span></div><p>분홍색 종이에 여백을 넉넉히 둔 프레임이에요.</p>`, action: primary('1 Moment로 받기'), over });
const upload = (dev) => task(dev, { head: '마켓에 올리기', tabs: dev === 'iphone' ? null : 1, preview: strip('strip-sage', dev === 'iphone' ? 330 : dev === 'ipad' ? 600 : STRIP.wide), tray: field('봄 소풍') + field('', '어떤 프레임인가요') + field('', '태그 (예: 봄, 초록)') + row('가격', seg(['무료', '1 Moment'], 0)), action: primary('마켓에 올리기') });
const terms = (dev) => sheet(dev, { head: '판매자 등록', width: 460, height: dev === 'ipad' ? 430 : 380 }, `<div class="col" style="gap:12px;padding:8px 0 20px">${field('', '판매자 이름')}<p class="t-small second">프레임 옆에 보이는 이름이에요</p>${li('판매자 약관에 동의해요', { control: toggle(false) })}${li('판매자 약관 보기', { arrow: true })}</div>${primary('판매자 등록')}`);

export default {
  area: '프레임', file: '04-frames', screens: [
    { id: 'frames', name: '내 프레임', ...each((d) => mine(d)) },
    { id: 'frames-empty', name: '내 프레임: 비어 있음', ...each((d) => frames(d, 0, empty('아직 만든 프레임이 없어요', '색과 글자를 골라 직접 만들어 보세요.', '프레임 만들기'))) },
    { id: 'frames-new', name: '프레임 만들기 시작', ...each((d) => mine(d, NEW(d))) },
    { id: 'frames-menu', name: '프레임 메뉴', ...each((d) => mine(d, MENU(d))) },
    { id: 'frames-code', name: '공유 코드', ...each((d) => mine(d, code(d))) },
    { id: 'frames-delete', name: '프레임 지우기', ...each((d) => mine(d, ask(d, '‘봄 소풍’을 지울까요?', '지운 프레임은 되돌릴 수 없어요.', '프레임 지우기', { risk: true }))) },
    { id: 'studio-background', name: '스튜디오: 배경', ...each((d) => studio(d, 0, '배경', colours(['#7d1f2d', '#f6efe2', '#1c1b29', '#c8d3bd', '#cddcec', '#f3d3d6', '#f6e6b8'], 0) + row('무늬', seg(['없음', '점', '줄', '체크'], 0)) + row('내 사진으로', quiet('사진 고르기')), () => '')) },
    { id: 'studio-slots', name: '스튜디오: 사진 칸', ...each((d) => studio(d, 1, '사진 칸', slider('간격', 0.3) + slider('모서리', 0.1) + slider('여백', 0.4) + row('테두리', toggle(false)), sel(0.0207, 0.0255, 0.292, 0.2197))) },
    { id: 'studio-text', name: '스튜디오: 글자', ...each((d) => studio(d, 2, '글자', field('지우의 열 번째 생일') + row('글꼴', menu('송명')) + slider('크기', 0.45) + colours(['#ffffff', '#f6e6b8', '#f3d3d6', '#141416', '#c8d3bd', '#cddcec', '#e8738a'], 0), sel(0.05, 0.945, 0.233, 0.026))) },
    { id: 'studio-layers', name: '스튜디오: 레이어', ...each((d) => studio(d, 2, '글자', field('지우의 열 번째 생일') + row('글꼴', menu('송명')) + slider('크기', 0.45), sel(0.05, 0.945, 0.233, 0.026), layers(d))) },
    { id: 'studio-leave', name: '스튜디오: 나가기 전에', ...each((d) => studio(d, 0, '배경', colours(['#7d1f2d', '#f6efe2', '#1c1b29', '#c8d3bd', '#cddcec', '#f3d3d6', '#f6e6b8'], 0), () => '', ask(d, '프레임을 저장할까요?', '저장하지 않아도 다음에 이어서 고칠 수 있어요.', '프레임 저장', { no: '저장하지 않고 나가기' }))) },
    { id: 'frame-buy', name: '프레임 자리 사기', ...each((d) => mine(d, buyPlace(d))) },
    { id: 'market', name: '마켓', ...each((d) => market(d)) },
    { id: 'market-item', name: '마켓: 프레임 자세히', ...each((d) => item(d)) },
    { id: 'market-buy', name: '마켓: 사기 전에', ...each((d) => item(d, ask(d, '1 Moment로 받을까요?', '지금 11 Moments가 있어요. 받은 뒤에는 10이 남아요.', '1 Moment 쓰고 받기'))) },
    { id: 'market-upload', name: '마켓에 올리기', ...each(upload) },
    { id: 'market-seller', name: '판매자 등록', ...each((d) => mine(d, terms(d))) },
  ],
};
