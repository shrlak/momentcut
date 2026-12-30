// 갤러리: photos, albums, and what you made for others.
import { mainStrip, ask, each, empty, gbtn, icon, li, named, photo, primary, quiet, rows, section, seg, sheet, strip, STRIP, task, toggle } from '../kit.mjs';

const G = { iphone: [234, 78, 4, 16.6], ipad: [245, 82, 6, 52], mac: [264, 88, 8, 40] };
const tabs3 = (on) => seg(['사진', '앨범', '선물'], on);
const DAYS = [['오늘', ['strip-ivory', 'duo-ivory', 'strip-ink', 'theme-xmas-1']], ['12월 24일 목요일', ['theme-xmas-3', 'strip-claret', 'theme-xmas-2', 'strip-sage']], ['11월 14일 토요일', ['party-claret', 'theme-bday-1', 'strip-sky', 'strip-blush', 'theme-bday-3']]];
const img = (n, h) => `<button aria-label="사진 보기">${strip(n, h, 'thumb')}</button>`;
const photos = (dev, over = '') => { const [h, , , gap] = G[dev]; const day = ([t, l]) => `<section class="col" style="gap:12px"><h2 class="t-label">${t}</h2><div class="row" style="gap:${dev === 'iphone' ? gap : 24}px">${l.map((n) => img(n, h)).join('')}</div></section>`; return section(dev, { head: '갤러리', tabs: 2, side: tabs3(0), over }, dev !== 'mac' ? `<div class="col" style="gap:26px">${DAYS.slice(0, dev === 'ipad' ? 3 : 2).map(day).join('')}</div>` : `<div class="col" style="gap:30px"><div class="row" style="gap:56px">${DAYS.slice(0, 2).map(day).join('')}</div>${day(DAYS[2])}</div>`); };
const viewer = (dev, over = '') => task(dev, { head: '12월 24일', lead: gbtn('chevron-left', { label: '갤러리' }), trail: gbtn('ellipsis', { label: '더 보기' }), tabs: dev === 'iphone' ? null : 2, preview: strip('strip-claret', dev === 'iphone' ? 560 : mainStrip(dev)), note: dev !== 'mac' ? '' : `<div class="col">${quiet('앨범에 넣기', 'book-open').replace('class="quiet"', 'class="quiet" style="align-self:flex-start"')}${quiet('다시 꾸미기', 'pencil').replace('class="quiet"', 'class="quiet" style="align-self:flex-start"')}${quiet('<span class="danger">지우기</span>', 'trash-2').replace('class="quiet"', 'class="quiet" style="align-self:flex-start"')}</div>`, tray: dev === 'iphone' ? `<div class="between">${quiet('공유', 'share')}${quiet('QR로 보내기', 'qr-code')}${quiet('인쇄', 'printer')}</div>` : '', action: dev === 'iphone' ? primary('사진 저장') : `<div class="col" style="gap:8px"><div class="between">${quiet('공유', 'share')}${quiet('QR로 보내기', 'qr-code')}${quiet('인쇄', 'printer')}</div>${primary('사진 저장')}</div>` });
const ALBUMS = [['duo-ivory', '우리', '사진 24장'], ['theme-bday-1', '지우 생일', '사진 8장'], ['theme-grad-2', '졸업', '사진 12장']];
const albums = (dev, over = '') => { const [h, , , gap] = G[dev]; return section(dev, { head: '갤러리', tabs: 2, side: tabs3(1), over, trail: '' }, `<div class="row" style="gap:${dev === 'iphone' ? 36 : 56}px;align-items:flex-start">${ALBUMS.map(([n, a, b]) => named(n, h, a, b, { width: dev === 'iphone' ? 96 : 110 })).join('')}</div><div class="row" style="padding-top:28px">${quiet('새 앨범', 'plus')}</div>`); };
const album = (dev) => dev === 'iphone' ? section(dev, { head: '우리', tabs: 2, lead: gbtn('chevron-left', { label: '갤러리' }), trail: gbtn('ellipsis', { label: '더 보기' }) }, `<div class="row" style="gap:32px;justify-content:center;align-items:flex-start;padding-top:20px">${strip('duo-ivory', 420)}${strip('strip-ivory', 420)}</div><p class="t-label" style="text-align:center;padding-top:26px">2026년 12월</p>`)
  : section(dev, { head: '우리', tabs: 2, lead: gbtn('chevron-left', { label: '갤러리' }), trail: gbtn('ellipsis', { label: '더 보기' }) }, `<div class="row" style="gap:${dev === 'ipad' ? 24 : 44}px;justify-content:center;align-items:flex-start">${['theme-bday-2', 'duo-ivory', 'strip-ivory', 'theme-xmas-1'].map((n) => strip(n, dev === 'ipad' ? 400 : 540)).join('')}</div><p class="t-label" style="text-align:center;padding-top:26px">2026년 12월</p>`);
const tag = (dev) => sheet(dev, { head: '앨범에 넣기', width: 420, height: dev === 'mac' ? 320 : 380 }, `<div class="list" style="padding-bottom:12px">${ALBUMS.map(([n, a, b], i) => li(a, { lead: strip(n, 44, 'thumb'), sub: b, control: i === 0 ? icon('check') : '' })).join('')}${li('새 앨범', { name: 'plus' })}</div>`);
const GIFTS = [['gift', '준호에게', '선물 링크 · 어제 열어 봤어요'], ['mic', '엄마에게', '목소리 메시지 · 18초'], ['hourglass', '1년 뒤의 우리에게', '타임캡슐 · 2027년 12월 29일에 열려요']];
const gifts = (dev, over = '') => section(dev, { head: '갤러리', tabs: 2, side: tabs3(2), over }, `<div class="list" style="${dev === 'iphone' ? '' : 'max-width:720px'}">${GIFTS.map(([n, a, b]) => li(a, { name: n, sub: b, control: `<button aria-label="더 보기" class="row center" style="width:44px;height:44px">${icon('ellipsis')}</button>` })).join('')}</div>`);

export default {
  area: '갤러리', file: '05-gallery', screens: [
    { id: 'gallery', name: '사진', ...each((d) => photos(d)) },
    { id: 'gallery-empty', name: '사진: 비어 있음', ...each((d) => section(d, { head: '갤러리', tabs: 2, side: tabs3(0) }, empty('아직 사진이 없어요', '찍은 네컷이 이곳에 모여요.', '촬영 시작'))) },
    { id: 'photo', name: '사진 보기', ...each((d) => viewer(d)) },
    { id: 'photo-delete', name: '사진 지우기', ...each((d) => photos(d, ask(d, '이 사진을 지울까요?', '갤러리에서 지운 사진은 되돌릴 수 없어요.', '사진 지우기', { risk: true }))) },
    { id: 'albums', name: '앨범', ...each((d) => albums(d)) },
    { id: 'album', name: '앨범 보기', ...each(album) },
    { id: 'album-add', name: '앨범에 넣기', ...each((d) => photos(d, tag(d))) },
    { id: 'gifts', name: '선물', ...each((d) => gifts(d)) },
  ],
};
