// 계정 and 요금제. Prices and what a plan holds come from the server's list, never from here.
import { ask, each, face, field, gbtn, group, icon, li, menu, phone, primary, quiet, row, seg, sheet, sheet2, shell, strip, title, toggle } from '../kit.mjs';
import { settingsList, settingsPage } from './settings.mjs';
import { homePhone, homeWide } from './shoot.mjs';

const g = (...x) => `<div class="groups">${x.join('')}</div>`;
const home = (dev, over) => (dev === 'iphone' ? homePhone(0, over) : homeWide(dev, over));
const me = (dev) => g(`<div class="row" style="gap:18px;padding:6px 0">${face(84)}<div class="col"><span class="t-head">민지</span><span class="second">프로 · 1월 12일에 자동 갱신</span></div></div>`,
  group('', [li('프로필', { name: 'user-round', arrow: true }), li('Moments', { name: 'sparkles', value: '11', arrow: true }), li('구매와 판매', { name: 'store', arrow: true }), li('친구 초대', { name: 'gift', value: '1명', arrow: true }), li('소식 받기', { name: 'bell', value: '끔', arrow: true })]),
  group('', [li('로그아웃', {}), li('<span class="danger">계정 삭제</span>', {})]));
const sub = (dev, head, body, over = '') => settingsPage(dev, 0, head, body, { back: '계정', over });
const lock = `<span class="second" style="display:flex">${icon('lock', true)}</span>`;
const profile = g(`<div class="row" style="gap:18px;padding:6px 0">${face(84)}${quiet('사진 바꾸기')}</div>`, group('', [li('이름', { value: '민지', control: lock }), li('생일', { value: '2004년 5월 14일', control: lock }), li('이메일', { value: 'test@example.com', control: lock }), li('전화번호', { value: '+82 10-1234-5678', arrow: true })]) + '<p class="t-small second" style="padding-top:8px">이름, 생일, 이메일은 한 번만 저장할 수 있어요. 바꾸려면 고객 지원에 알려 주세요.</p>');
const profileNew = (dev, v = ['', '', '', '']) => `<div class="col" style="gap:12px;padding-top:6px"><div class="row" style="gap:18px">${face(72)}${quiet('사진 바꾸기')}</div>${field(v[0], '이름')}${field(v[1], '생일', 'calendar-days')}${field(v[2], '연락용 이메일')}<div class="row" style="gap:10px"><div style="width:110px;flex:none">${field('+82', '')}</div><div class="grow">${field(v[3], '전화번호')}</div></div><p class="t-small second">이름, 생일, 이메일은 한 번만 저장할 수 있어요.</p>${primary('프로필 저장')}</div>`;
const moments = g(`<div class="col" style="padding:6px 0"><span class="t-title">11 Moments</span><span class="second">마켓에서 프레임을 받을 때 써요</span></div>`, group('내역', [li('벚꽃길', { sub: '12월 24일', value: '−1' }), li('준호 초대', { sub: '12월 11일', value: '+5' }), li('봄 소풍 판매', { sub: '12월 2일', value: '+1' }), li('생일 선물', { sub: '5월 14일', value: '+6' })]));
const trade = g(seg(['구매', '판매'], 0), group('', [['strip-blush', '벚꽃길', '1 Moment · 12월 24일'], ['theme-bday-4', '줄무늬', '1 Moment · 11월 30일'], ['strip-butter', '레몬', '무료 · 11월 3일']].map(([n, a, b]) => li(a, { lead: strip(n, 50, 'thumb'), sub: b, arrow: true }))));
const invite = g(`<div class="col" style="gap:4px;padding:6px 0"><h2 class="t-head">친구가 오면 둘 다 5 Moments</h2><p class="second">다섯 명까지 초대할 수 있어요.</p></div>`, group('', [li('초대한 친구', { value: '5명 중 1명' })])) + `<div style="padding-top:20px">${primary('초대 링크 보내기')}</div>`;
const news = g(group('', [li('문자로 받기', { control: toggle(false) }), li('이메일로 받기', { control: toggle(false) })]) + '<p class="t-small second" style="padding-top:8px">새 프레임과 혜택을 알려 드려요. 언제든 끌 수 있어요.</p>');
const signedOut = (dev) => { const rowOut = li('<span class="t-head">로그인</span>', { lead: `<span class="face" style="width:${dev === 'mac' ? 48 : 60}px;height:${dev === 'mac' ? 48 : 60}px">${icon('user-round')}</span>`, sub: '갤러리와 이용권을 다른 기기에서도 써요', arrow: true }); const list = settingsList(dev).replace(/<div style="padding:8px 0 16px">[\s\S]*?<\/div><div class="li/, `<div style="padding:8px 0 16px">${rowOut}</div><div class="li`).replace('<span>프로</span>', '<span>무료</span>'); return dev === 'iphone' ? phone(`${title('설정')}<main class="page" style="padding-top:8px">${list}</main>`, { tabs: 4 }) : shell[dev](sheet2(title('설정') + list, `<div class="empty"><h2 class="t-head">로그인하면 이어서 쓸 수 있어요</h2><p>갤러리와 이용권을 다른 기기에서도 써요.</p>${primary('로그인')}</div>`), { tabs: 4 }); };
const login = (dev) => sheet(dev, { width: 420, height: 380 }, `<div class="col center" style="gap:6px;padding:4px 0 28px"><h2 class="t-title">로그인</h2><p class="second">갤러리와 이용권을 다른 기기에서도 써요</p></div><div class="col" style="gap:10px"><button class="primary" style="background:#fff;color:#1f1f1f;box-shadow:inset 0 0 0 1px #747775"><img src="assets/google.svg" alt="" style="width:20px;height:20px"><span>Google로 로그인</span></button><button class="primary" style="background:#fee500;color:#191600"><img src="assets/kakao.svg" alt="" style="width:20px;height:20px"><span>카카오 로그인</span></button></div><p class="t-small second" style="text-align:center;padding-top:18px">로그인하면 이용약관과 개인정보처리방침에 동의하는 거예요</p>`);
const consent = (dev) => sheet(dev, { width: 420, height: 380, right: '' }, `<div class="col" style="gap:6px;padding:${dev === 'iphone' ? 14 : 0}px 4px 10px"><h2 class="t-head">소식을 받아 볼까요?</h2><p class="second">새 프레임과 혜택을 알려 드려요. 받지 않아도 모든 기능을 쓸 수 있어요.</p></div>${li('문자로 받기', { control: toggle(false) })}${li('이메일로 받기', { control: toggle(false) })}<div class="col" style="gap:8px;padding-top:14px">${primary('선택 저장')}${primary('받지 않기', 'plain')}</div>`);

/* ---- plans ---- */
const PLANS = [['베이직', '₩9,900', '매달', ['워터마크 없음', '모든 프레임과 스티커']], ['프로', '₩15,000', '매달', ['베이직의 모든 기능', '친구와 찍기, 릴레이, 리모컨', '행사 모드와 손님 폰', '우리 앨범']], ['행사 7일', '₩12,900', '한 번 결제', ['베이직의 모든 기능', '행사 모드와 손님 폰', '로고와 이름을 넣은 프레임']]];
const planRow = ([n, p, t, l], on) => `<button class="row plans" style="width:100%;gap:14px;padding:16px;border-radius:20px;white-space:normal;align-items:flex-start;box-shadow:inset 0 0 0 ${on ? '2px var(--accent)' : '1px var(--fill)'}"><span class="col grow" style="gap:2px"><b class="t-head">${n}</b><span class="t-small second">${l.join(' · ')}</span></span><span class="col" style="align-items:flex-end;flex:none"><b class="t-head">${p}</b><span class="t-small second">${t}</span></span></button>`;
const planCol = ([n, p, t, l], on) => `<button class="col plans" style="flex:1 1 0;gap:4px;padding:22px;border-radius:24px;white-space:normal;align-items:flex-start;align-self:stretch;box-shadow:inset 0 0 0 ${on ? '2px var(--accent)' : '1px var(--fill)'}"><b class="t-head">${n}</b><span class="t-title">${p}</span><span class="t-small second">${t}</span><span class="col" style="gap:8px;padding-top:16px">${l.map((x) => `<span class="row t-label" style="gap:8px;align-items:flex-start">${icon('check', true)}<span>${x}</span></span>`).join('')}</span></button>`;
const legal = '<p class="t-small second" style="text-align:center">해지할 때까지 매달 자동으로 결제돼요. App Store에서 언제든 해지할 수 있어요.</p>';
const paywall = (dev, head = '친구와 찍으려면 프로가 필요해요') => sheet(dev, { width: dev === 'mac' ? 860 : 640, height: dev === 'mac' ? 540 : 600, full: true }, `<h2 class="t-title" style="padding:${dev === 'iphone' ? '4px 0 22px' : '0 0 22px'};white-space:normal">${head}</h2><div class="${dev === 'mac' ? 'row' : 'col'}" style="gap:${dev === 'mac' ? 14 : 12}px;${dev === 'mac' ? 'align-items:stretch' : ''}">${PLANS.map((p, i) => (dev === 'mac' ? planCol : planRow)(p, i === 1)).join('')}</div><div class="col" style="gap:10px;margin-top:auto;padding-top:18px">${primary('프로 시작하기')}${legal}<div class="row" style="justify-content:center;gap:20px">${quiet('구매 복원')}${quiet('이용약관')}${quiet('개인정보처리방침')}</div></div>`);
const planPage = (dev, over = '') => settingsPage(dev, 1, '요금제', g(`<div class="col" style="gap:2px;padding:6px 0"><span class="t-title">프로</span><span class="second">1월 12일에 ₩15,000이 결제돼요</span></div>`, group('', ['베이직의 모든 기능', '친구와 찍기, 릴레이, 리모컨', '행사 모드와 손님 폰', '우리 앨범'].map((t) => li(t, { name: 'check' }))), group('', [li('다른 요금제 보기', { arrow: true }), li('구독 관리', { arrow: true }), li('구매 복원', {})])), { over });
const planFree = (dev) => settingsPage(dev, 1, '요금제', `<div class="col" style="gap:12px;padding-top:6px"><p class="second" style="padding-bottom:6px">지금은 무료로 쓰고 있어요</p>${PLANS.map((p, i) => planRow(p, i === 1)).join('')}<div style="padding-top:10px">${primary('프로 시작하기')}</div>${legal}<div class="row" style="justify-content:center">${quiet('구매 복원')}</div></div>`).replaceAll('<span>프로</span></span>', '<span>무료</span></span>').replace('프로 · 11 Moments', '무료 · 11 Moments').replace('<span>프로</span>', '<span>무료</span>');

export default {
  area: '계정과 요금제', file: '09-account', screens: [
    { id: 'login', name: '로그인', ...each((d) => home(d, login(d))) },
    { id: 'signed-out', name: '설정: 로그인 전', ...each(signedOut) },
    { id: 'news-ask', name: '처음 로그인한 뒤', ...each((d) => home(d, consent(d))) },
    { id: 'account', name: '계정', ...each((d) => settingsPage(d, 0, '계정', me(d))) },
    { id: 'profile', name: '프로필', ...each((d) => sub(d, '프로필', profile)) },
    { id: 'profile-new', name: '프로필: 처음 적기', ...each((d) => sub(d, '프로필', profileNew(d))) },
    { id: 'profile-lock', name: '프로필: 저장 전에 묻기', ...each((d) => sub(d, '프로필', profileNew(d, ['민지', '2004년 5월 14일', 'test@example.com', '10-1234-5678']), ask(d, '이대로 저장할까요?', '이름 민지, 생일 2004년 5월 14일, 이메일 test@example.com. 저장한 뒤에는 바꿀 수 없어요.', '프로필 저장', { no: '다시 보기' }))) },
    { id: 'moments', name: 'Moments', ...each((d) => sub(d, 'Moments', moments)) },
    { id: 'trade', name: '구매와 판매', ...each((d) => sub(d, '구매와 판매', trade)) },
    { id: 'invite', name: '친구 초대', ...each((d) => sub(d, '친구 초대', invite)) },
    { id: 'news', name: '소식 받기', ...each((d) => sub(d, '소식 받기', news)) },
    { id: 'account-delete', name: '계정 삭제', ...each((d) => settingsPage(d, 0, '계정', me(d), { over: ask(d, '계정을 삭제할까요?', '프로필, Moments 11개, 산 프레임이 사라지고 되돌릴 수 없어요. 구독은 App Store에서 따로 해지해 주세요.', '계정 삭제', { risk: true }) })) },
    { id: 'paywall', name: '요금제 고르기', ...each((d) => home(d, paywall(d))) },
    { id: 'plan', name: '설정: 요금제', ...each((d) => planPage(d)) },
    { id: 'plan-free', name: '설정: 요금제 (무료)', ...each(planFree) },
  ],
};
