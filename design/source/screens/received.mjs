// What opens from a link or a QR code of someone else.
import { at, each, empty, field, gbtn, icon, li, phone, photo, primary, quiet, row, seg, shell, stack, strip, STRIP, task } from '../kit.mjs';

const H = (d) => (d === 'iphone' ? STRIP.iphone : STRIP.wide);
const open = (dev, head, o) => task(dev, { head, lead: gbtn('x', { label: '닫기' }), ...o });
const wave = `<div class="row" style="gap:4px;height:56px;justify-content:center">${[10, 18, 30, 44, 26, 38, 52, 40, 22, 34, 48, 54, 42, 28, 46, 30, 18, 36, 24, 14, 26, 40, 20, 12].map((h, i) => `<i style="width:5px;height:${h}px;border-radius:3px;background:${i < 7 ? 'var(--accent)' : 'var(--fill)'}"></i>`).join('')}</div>`;
const remote = (dev) => shell[dev]((dev === 'iphone' ? `<div class="between" style="padding:0 20px;height:44px;flex:none">${gbtn('x', { label: '연결 끊기' })}<span class="t-label">iPad와 연결됨</span><span style="width:44px"></span></div>` : '') + `<main class="col grow center" style="gap:36px;padding-bottom:${dev === 'iphone' ? 60 : 40}px"><button aria-label="찍기" class="row center" style="width:236px;height:236px;border-radius:118px;border:6px solid var(--film-ink)"><i style="width:204px;height:204px;border-radius:102px;background:var(--film-ink)"></i></button><p class="t-head">누르면 5초 뒤에 찍어요</p>${seg(['수동', '3초', '5초', '10초'], 2)}</main>`, { film: true, lead: gbtn('x', { label: '연결 끊기' }) });

export default {
  area: '받은 링크', file: '07-received', screens: [
    { id: 'receive', name: 'QR로 받은 사진', ...each((d) => open(d, '사진이 왔어요', { preview: strip('strip-ivory', H(d)), action: `<div class="col" style="gap:8px">${primary('사진 저장')}${primary('영상도 저장', 'plain')}</div>` })) },
    { id: 'receive-wait', name: 'QR로 받는 중', ...each((d) => open(d, '사진을 받고 있어요', { preview: strip('empty-ivory', H(d)), tray: `<div class="row" style="height:6px;border-radius:3px;background:var(--fill)"><i style="width:62%;height:6px;border-radius:3px;background:var(--accent)"></i></div><p class="t-small second">보내는 기기의 화면을 켜 두세요</p>` })) },
    { id: 'guest', name: '손님으로 찍기', ...each((d) => open(d, '지우의 생일', { preview: strip('empty-party', H(d)), tray: `<p class="second">네 컷을 찍으면 행사 화면으로 보내져요.</p>`, action: primary('촬영 시작') })) },
    { id: 'remote-phone', name: '리모컨이 된 폰', ...each(remote) },
    { id: 'relay-join', name: '릴레이에 참여하기', ...each((d) => open(d, '민지의 릴레이', { preview: strip('relay-sky', d === 'iphone' ? STRIP.tray : STRIP.wide), tray: field('', '사진과 함께 보일 이름'), action: primary('세 번째 칸 찍기') })) },
    { id: 'gift-open', name: '받은 선물', ...each((d) => { const h = d === 'iphone' ? STRIP.iphone : STRIP.wide, w = h / 3; return open(d, '민지가 보낸 선물', { preview: stack(w, h, strip('strip-ivory', h) + at(0, 0, '', `width:${w}px;height:${h}px;background:#8a2433`) + [[0.06, 0.03, 0.88, 0.21, 2], [0.1, 0.27, 0.8, 0.18, 1]].map(([x, y, a, b, n]) => at(w * x, h * y, photo(n, w * a, h * b, '').replace('style="', 'style="border-radius:44px;'))).join('')), tray: `<p class="second">손가락으로 긁어 보세요</p>`, action: primary('한 번에 열기', 'plain') }); }) },
    { id: 'message-open', name: '받은 메시지', ...each((d) => open(d, '민지의 메시지', { preview: strip('strip-ivory', d === 'iphone' ? STRIP.tray + 20 : STRIP.wide), tray: wave + `<div class="row center" style="gap:20px">${quiet('파일 저장', 'download')}</div>`, action: primary('메시지 듣기') })) },
    { id: 'link-gone', name: '열 수 없는 링크', ...each((d) => shell[d]((d === 'iphone' ? `<div class="top">${gbtn('x', { label: '닫기' })}</div>` : '') + empty('링크를 열 수 없어요', '기간이 지났거나 보낸 사람이 지웠어요.', '홈으로 가기'), { lead: gbtn('x', { label: '닫기' }) })) },
    { id: 'offline', name: '인터넷이 끊겼을 때', ...each((d) => shell[d]((d === 'iphone' ? `<div class="top">${gbtn('x', { label: '닫기' })}</div>` : '') + empty('인터넷에 연결되어 있지 않아요', '연결한 뒤 다시 열어 주세요.', '다시 열기'), { lead: gbtn('x', { label: '닫기' }) })) },
  ],
};
