import { open } from '../rw-test.mjs';
const [w, h] = (process.argv[2] || '393x852').split('x').map(Number);
const lang = process.argv[3] || 'ko';
const { b, p, errs } = await open({ width: w, height: h }, { mobile: w < 800, touch: w < 1100 });
if (lang === 'en') await p.addInitScript(() => localStorage.setItem('momentcut:lang', 'en'));
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const D = '/tmp/react-rw/shots-extras/';
const shot = async (n) => { await sleep(400); await p.screenshot({ path: `${D}next-${n}-${w}x${h}${lang === 'en' ? '-en' : ''}.png` }); console.log('shot', n); };
p.on('console', m => { if (/\[extras\]|hook|photofx|motion|doodle/i.test(m.text())) console.log('LOG', m.type(), m.text().slice(0, 200)); });
await p.goto('http://app.local/momentcut/next/?demo', { waitUntil: 'load' });
await p.waitForFunction(() => window.MC && MC._ready && MC.doodle && MC.photofx, null, { timeout: 30000 });
console.log('modules:', await p.evaluate(() => ['doodle','photofx','motion','flipbook','tilt','stamp2','pet','outfit','pose','gesture','editorMore'].map(k => k + ':' + !!MC[k]).join(' ')));
console.log('more items:', await p.evaluate(() => MC.editorMore.items().map(i => i.id).join(',')));
await p.click('[data-ed="basic"]'); await sleep(500);
await p.goto('http://app.local/momentcut/next/?demo#/shoot'); await sleep(2000);
await p.getByRole('button', { name: lang === 'en' ? /^Manual$/ : /^수동$/ }).first().click();
await p.getByRole('button', { name: lang === 'en' ? /Start shooting/i : /촬영 시작/ }).click();
for (let i = 0; i < 8; i++) { await sleep(450); await p.keyboard.press('Space'); }
await sleep(2500);
console.log('route', await p.evaluate(() => location.hash), 'shots', await p.evaluate(() => MC.state.shots.length), 'clips', await p.evaluate(() => MC.motion._t.M.clips.filter(Boolean).length));
await p.getByRole('button', { name: lang === 'en' ? /First 4/i : /앞의 4장/ }).click(); await sleep(300);
await p.getByRole('button', { name: lang === 'en' ? /decorate/i : /꾸미러 가기/ }).click(); await sleep(1500); await shot('edit');
// 낙서
await p.getByRole('tab', { name: lang === 'en' ? /Doodle/i : /낙서/ }).click(); await sleep(600);
const box = await p.locator('#out ~ canvas').first().boundingBox(); console.log('overlay', JSON.stringify(box));
if (box) { await p.mouse.move(box.x + box.width * 0.2, box.y + box.height * 0.2); await p.mouse.down(); for (let i = 0; i < 20; i++) await p.mouse.move(box.x + box.width * (0.2 + i * 0.03), box.y + box.height * (0.2 + i * 0.02)); await p.mouse.up(); }
await sleep(400); await shot('edit-doodle');
console.log('strokes', await p.evaluate(() => MC.doodle.strokes().length));
await p.getByRole('button', { name: lang === 'en' ? /Done drawing/i : '그리기 끝' }).click(); await sleep(500); await shot('edit-after-doodle');
for (const [name, n] of [[lang === 'en' ? /^Make$/ : /^만들기$/, 'make'], [lang === 'en' ? /^My frames$/ : /^내 프레임$/, 'mine']]) {
  const tb = p.getByRole('tab', { name }); if (await tb.count()) { await tb.first().click(); await sleep(800); await shot('edit-' + n); } else console.log('no tab', n);
}
// 사진 tab
await p.getByRole('tab', { name: lang === 'en' ? /^Photos?$/ : /^사진$/ }).click(); await sleep(600); await shot('edit-photo');
await p.locator('[aria-label] button, button').filter({ hasText: lang === 'en' ? /Blur/i : '배경 흐리게' }).first().click(); await sleep(8000);
console.log('photofx status', await p.evaluate(() => document.querySelector('[role=status][aria-live=polite]') && [...document.querySelectorAll('p[role=status]')].map(e => e.textContent).join(' | ')));
await shot('edit-photo-blur');
// ••• sheet
await p.getByRole('button', { name: lang === 'en' ? /More save/i : /저장 · 공유 더 보기/ }).click(); await sleep(500); await shot('edit-dots');
await p.getByRole('button', { name: lang === 'en' ? /Moving 4-cut/i : /움직이는 네컷 \(GIF\)/ }).click(); await sleep(4000); await shot('edit-motion');
await p.keyboard.press('Escape'); await sleep(300);
await p.getByRole('button', { name: lang === 'en' ? /More save/i : /저장 · 공유 더 보기/ }).click(); await sleep(400);
await p.getByRole('button', { name: lang === 'en' ? /Make more/i : /더 만들기/ }).click(); await sleep(500); await shot('edit-more');
for (const name of (lang === 'en' ? ['Flipbook', '3D view', 'Match my outfit', 'Date & weather stamp'] : ['플립북', '입체 보기', '옷 색 맞춤', '날짜·날씨 도장'])) {
  await p.locator('[role=dialog] button', { hasText: name }).first().click(); await sleep(1500); await shot('edit-x-' + name);
  await p.keyboard.press('Escape'); await sleep(300);
  await p.evaluate(() => MC.editorMore.open()); await sleep(300);
}
await p.keyboard.press('Escape');
await p.goto('http://app.local/momentcut/next/?demo#/settings/shoot'); await sleep(800); await shot('shootopts');
console.log('ERRORS', errs.length); errs.forEach(e => console.log(' ', e));
await b.close();
