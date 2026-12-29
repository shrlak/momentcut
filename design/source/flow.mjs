// Draws how the screens belong together, for the project board and for Figma: node flow.mjs [--fig]
//   ../flow/<name>.webp        one picture per way through the app, and the use case of the designer
//   ../figma/00-flow.fig       the same as an editable file (with --fig, needs OPENPENCIL as figma.mjs does)
// The small screens are the drawn ones of ../app, so run build.mjs first when a screen has changed.
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { icon } from './kit.mjs';
const { chromium } = createRequire('/')('playwright');

const here = fileURLToPath(new URL('.', import.meta.url)), FIG = process.argv.includes('--fig');
const FONTS = 'https://fonts.googleapis.com/css2?family=Asta+Sans:wght@400..800&display=swap';
const names = {}, places = {};
for (const f of readdirSync(here + 'screens').filter((n) => n.endsWith('.mjs'))) { const a = (await import(`./screens/${f}`)).default; for (const s of a.screens) { names[s.id] = s.name; places[s.id] = `${here}../app/${a.file}/${s.id}/iphone.webp`; } }

/* ---------- the ways ----------
   main: screen, [what one does], screen …   below: further ways that begin under a screen of the main row */
export const ways = [
  { id: '1-shoot', name: '혼자 찍기', main: ['home', '촬영 시작', 'camera', '다 찍으면', 'pick', '꾸미기', 'edit-frame', '완료', 'finish'],
    below: [{ under: 0, way: ['전체 보기', 'frames-all'] }, { under: 1, way: ['촬영 옵션', 'camera-options'] }, { under: 3, way: ['스티커', 'edit-sticker'] }, { under: 4, way: ['사진 저장', 'finish-save'] }] },
  { id: '2-send', name: '보내기와 더 만들기', main: ['finish', '더 만들기', 'finish-more', '선물 링크', 'gift', '링크 만들기', 'gift-done', '받는 사람이 열면', 'gift-open'],
    below: [{ under: 0, way: ['QR로 보내기', 'finish-qr', '받는 폰으로 비추면', 'receive-wait', '다 받으면', 'receive'] }] },
  { id: '3-duo', name: '멀리 있는 친구와 찍기', main: ['home', '멀리 있는 친구와 찍기', 'duo-start', '방 만들기', 'duo-wait', '친구가 들어오면', 'duo-one', '다 찍으면', 'pick'],
    below: [{ under: 1, way: ['받은 코드로 들어가기', 'duo-join'] }, { under: 3, way: ['사람을 끌면', 'duo-swap', '이어지게', 'duo-blend'] }] },
  { id: '4-frames', name: '내 프레임과 마켓', main: ['frames', '+', 'frames-new', '빈 프레임에서 시작', 'studio-background', '저장하고 프레임을 누르면', 'frames-menu', '마켓에 올리기', 'market-upload'],
    below: [{ under: 0, way: ['마켓', 'market', '프레임을 누르면', 'market-item', '1 Moment로 받기', 'market-buy'] }] },
  { id: '5-gallery', name: '갤러리', main: ['gallery', '사진을 누르면', 'photo', '앨범에 넣기', 'album-add'],
    below: [{ under: 0, way: ['앨범', 'albums', '앨범을 누르면', 'album'] }] },
  { id: '6-event', name: '행사', main: ['together', '행사 모드', 'event-mode', '행사 시작', 'event-start', '손님이 화면을 누르면', 'camera', '고르고 꾸미면', 'finish'],
    below: [{ under: 0, way: ['손님 폰으로 찍기', 'guests', '손님이 QR을 비추면', 'guest'] }] },
  { id: '7-account', name: '로그인과 요금제', main: ['signed-out', '로그인', 'login', '처음이면', 'news-ask', '계정 › 프로필', 'profile-new'],
    below: [{ under: 0, way: ['요금제', 'plan-free'] }] },
];

/* ---------- drawing ---------- */
const W = 200, H = Math.round(200 * 874 / 402), GAP = 150, SIDE = 64, TOP = 136, NAME = 56, DROP = 92;
const pic = {}, T = (x, y, w, text, css) => `<p style="left:${x}px;top:${y}px;width:${w}px;${css}">${text}</p>`;
const node = (id, x, y) => `<img src="${pic[id]}" alt="" style="left:${x}px;top:${y}px;width:${W}px;height:${H}px">${T(x - 30, y + H + 14, W + 60, names[id], 'font:600 22px/28px var(--f);text-align:center')}`;
const line = (x1, y1, x2, y2) => { const flat = y1 === y2; return `<i style="left:${x1}px;top:${y1 - (flat ? 1 : 0)}px;width:${flat ? x2 - x1 : 2}px;height:${flat ? 2 : y2 - y1}px"></i>`; };
const head = (x, y, turn) => `<svg style="left:${x - 11}px;top:${y - 11}px" width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="#8A2433" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="${turn ? 'M4 8l7 7 7-7' : 'M8 4l7 7-7 7'}"/></svg>`;
const across = (x, y, text) => { const mid = y + H / 2; return line(x + W + 16, mid, x + W + GAP - 20, mid) + head(x + W + GAP - 22, mid) + T(x + W + 8, mid - 70, GAP - 16, text, 'height:60px;display:flex;align-items:flex-end;justify-content:center;font:500 20px/26px var(--f);text-align:center;color:#8A2433'); };
const lane = (w) => {
  const count = (list) => Math.ceil(list.length / 2), step = W + GAP, y2 = TOP + H + NAME + DROP, out = [T(SIDE, 40, 1000, w.name, 'font:700 40px/52px var(--f)')];
  const row = (list, from, y) => { for (let k = 0; k < list.length; k += 2) { const x = SIDE + (from + k / 2) * step; out.push(node(list[k], x, y)); if (list[k + 1]) out.push(across(x, y, list[k + 1])); } };
  row(w.main, 0, TOP);
  for (const b of w.below) {
    const x = SIDE + b.under * step + W / 2, a = TOP + H + NAME + 6;
    out.push(line(x - 1, a, x + 1, y2 - 14), head(x, y2 - 18, true), T(x + 16, a + 18, W + 60, b.way[0], 'font:500 20px/26px var(--f);color:#8A2433'));
    row(b.way.slice(1), b.under, y2);
  }
  const cols = Math.max(count(w.main), ...w.below.map((b) => b.under + count(b.way.slice(1))));
  return { id: w.id, name: w.name, w: 2 * SIDE + cols * W + (cols - 1) * GAP, h: y2 + H + NAME + 40, html: out.join('') };
};

/** The work of the designer: who does what. */
const useCase = () => {
  const w = 1600, h = 1120, out = [T(SIDE, 40, 1200, '디자인을 고쳐 앱에 옮기기', 'font:700 40px/52px var(--f)')], X = 420, BW = 760, OW = 400, OH = 84;
  const person = (x, y, name, note) => `<svg style="left:${x - 34}px;top:${y - 84}px" width="68" height="112" viewBox="0 0 68 112" fill="none" stroke="#141416" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><circle cx="34" cy="18" r="15"/><path d="M34 33v42M8 48h52M34 75l-22 34M34 75l22 34"/></svg>${T(x - 130, y + 42, 260, name, 'font:600 24px/32px var(--f);text-align:center')}${T(x - 130, y + 76, 260, note, 'font:400 20px/28px var(--f);text-align:center;color:#67676D')}`;
  out.push(`<b style="left:${X}px;top:130px;width:${BW}px;height:${h - 130 - 56}px;border-radius:28px;background:#F6F6F7"></b>`, T(X, 152, BW, 'Moment Cut 프로젝트', 'font:600 22px/30px var(--f);text-align:center;color:#67676D'));
  const cases = [['카드에서 화면 고르기', 1, 0], ['Figma 파일 열기', 1, 0], ['화면, 색, 글자 고치기', 1, 0], ['고친 파일 올리기', 1, 0], ['바뀐 점 묻고 답하기', 1, 1], ['앱 화면에 옮기기', 0, 1], ['기능 맞추기', 0, 1], ['앱 화면 확인하기', 1, 1]];
  const y0 = 208, step = 100, cx = X + BW / 2, L = [214, 560], R = [w - 206, 560], links = [];
  cases.forEach(([text, a, b], k) => {
    const y = y0 + k * step, mid = y + OH / 2;
    if (a) links.push(`M${L[0] + 74} ${L[1]}L${cx - OW / 2 - 6} ${mid}`); if (b) links.push(`M${R[0] - 74} ${R[1]}L${cx + OW / 2 + 6} ${mid}`);
    out.push(`<b style="left:${cx - OW / 2}px;top:${y}px;width:${OW}px;height:${OH}px;border-radius:${OH / 2}px;background:#fff"></b>`, T(cx - OW / 2, y + (OH - 30) / 2, OW, text, 'font:600 22px/30px var(--f);text-align:center'));
  });
  out.splice(3, 0, `<svg style="left:0;top:0" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" fill="none" stroke="#8A2433" stroke-width="2" stroke-linecap="round"><path d="${links.join('')}"/></svg>`);
  out.push(person(L[0], L[1], '친구', '디자인 담당'), person(R[0], R[1], '저장소 주인', '기능 담당'));
  return { id: 'use-case', name: '유스케이스: 디자인 담당', w, h, html: out.join('') };
};

/* ---------- files ---------- */
const browser = await chromium.launch(), p = await browser.newPage({ deviceScaleFactor: 1 });
const used = new Set(ways.flatMap((w) => [w.main, ...w.below.map((b) => ['', ...b.way])].flatMap((l, n) => l.filter((_, k) => (n ? k % 2 === 0 && k > 0 : k % 2 === 0)))));
for (const id of used) {
  if (!places[id]) throw new Error('no screen ' + id);
  // small, with the round corners and the thin edge of a phone
  pic[id] = await p.evaluate(async ([src, w, h]) => {
    const im = new Image(); im.src = src; await im.decode();
    const c = Object.assign(document.createElement('canvas'), { width: w * 2, height: h * 2 }), g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.scale(2, 2);
    g.beginPath(); g.roundRect(1, 1, w - 2, h - 2, 26); g.save(); g.clip(); g.drawImage(im, 0, 0, w, h); g.restore(); g.lineWidth = 1.5; g.strokeStyle = '#D9D9DD'; g.stroke();
    return c.toDataURL('image/png');
  }, ['data:image/webp;base64,' + readFileSync(places[id]).toString('base64'), W, H]);
}
const CSS = `:root{--f:'Asta Sans',sans-serif}*{margin:0;box-sizing:border-box;word-break:keep-all}.lane{position:relative;background:#fff;color:#141416;overflow:hidden}.lane>*{position:absolute}.lane>i{background:#8A2433}`;
const page = (list) => `<!doctype html><html lang="ko"><head><meta charset="utf-8"><link rel="stylesheet" href="${FONTS}"><style>${CSS}</style></head><body>${list.map((l) => `<div class="lane" id="${l.id}" data-name="${l.name}" style="width:${l.w}px;height:${l.h}px">${l.html}</div>`).join('')}</body></html>`;
const all = [...ways.map(lane), useCase()];
mkdirSync(here + '../flow', { recursive: true }); mkdirSync(here + '.build', { recursive: true });
writeFileSync(here + '.build/00-flow.html', page(all));
await p.setViewportSize({ width: 2000, height: 1200 });
await p.goto(`file://${here}.build/00-flow.html`, { waitUntil: 'load' }); await p.evaluate(() => document.fonts.ready);
const wrong = await p.evaluate(() => [...document.querySelectorAll('.lane p')].filter((e) => e.scrollWidth > e.clientWidth + 1 || e.scrollHeight > Math.max(e.clientHeight, 1) + 1).map((e) => e.textContent));
if (wrong.length) console.log('does not fit:', wrong.join(' | '));
const cdp = await p.context().newCDPSession(p);
for (const l of all) {
  const box = await p.locator('#' + CSS_ID(l.id)).boundingBox();
  const { data } = await cdp.send('Page.captureScreenshot', { format: 'webp', quality: 86, captureBeyondViewport: true, clip: { ...box, scale: 1 } });
  writeFileSync(`${here}../flow/${l.id}.webp`, Buffer.from(data, 'base64'));
}
function CSS_ID(id) { return id.replace(/^\d/, (d) => `\\3${d} `); }
await browser.close();
console.log(all.map((l) => `${l.id} ${l.w}x${l.h}`).join(', '));

if (FIG) {
  const [cmd, ...pre] = (process.env.OPENPENCIL || 'openpencil').split(' '), op = (...a) => execFileSync(cmd, [...pre, ...a], { maxBuffer: 1 << 28, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  const raw = here + '.build/00-flow.fig', names = Object.fromEntries(all.map((l) => [l.id, l.name]));
  op('import', here + '.build/00-flow.html', '--pageName', '사용자 흐름도', '--no-icon-names', '-o', raw, '--json');
  console.log(op('eval', raw, '-c', `
    const names = ${JSON.stringify(names)}, first = figma.currentPage, second = figma.createPage(); second.name = '유스케이스'; let y = 0; const lost = [];
    for (const f of [...first.children]) { if (!names[f.name]) { lost.push(f.name); continue; } if (f.name === 'use-case') { second.appendChild(f); f.x = 0; f.y = 0; } else { f.x = 0; f.y = y; y += f.height + 120; } f.name = names[f.name]; }
    return { pages: figma.root.children.map((p) => [p.name, p.children.length, p.findAll((n) => n.type === 'TEXT').length]), lost };`, '-o', `${here}../figma/00-flow.fig`, '--json').trim());
}
