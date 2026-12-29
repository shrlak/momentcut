import { open } from './rw-test.mjs';
const [w, h] = (process.argv[2] || '393x852').split('x').map(Number);
const tag = process.argv[3] || 'ko';
const { b, p, errs } = await open({ width: w, height: h }, { mobile: w < 800, touch: w < 1100, locale: tag === 'en' ? 'en-US' : 'ko-KR' });
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const shot = async (n) => { await sleep(500); await p.screenshot({ path: `/tmp/react-rw/shots/${n}-${w}x${h}${tag === 'en' ? '-en' : ''}.png` }); console.log('shot', n, await p.evaluate(() => location.hash)); };
await p.goto('http://app.local/momentcut/next/?demo', { waitUntil: 'load' });
await p.waitForSelector('[data-ed="basic"]', { timeout: 20000 });
await sleep(800); await shot('01-home');
await p.click('[data-ed="basic"]'); await sleep(600); await shot('02-start');
await p.getByRole('button', { name: tag === 'en' ? /Pick a frame/i : /프레임 고르고/ }).click(); await sleep(800); await shot('03-frame');
await p.getByRole('button', { name: tag === 'en' ? /Shoot with this frame/i : /이 프레임으로 촬영하기/ }).click();
await sleep(2500); await shot('04-camera');
// manual timer → tap to shoot 8 times
await p.evaluate(() => { const S = JSON.parse(localStorage.getItem('merrycut:v1') || '{}'); });
const timerBtn = p.getByRole('button', { name: tag === 'en' ? /^Manual$/ : /^수동$/ }).first(); await timerBtn.click();
await p.getByRole('button', { name: tag === 'en' ? /Start shooting/i : /촬영 시작/ }).click();
for (let i = 0; i < 8; i++) { await sleep(350); await p.keyboard.press('Space'); }
await sleep(2500); await shot('05-select');
await p.getByRole('button', { name: tag === 'en' ? /First 4/i : /앞의 4장/ }).click(); await sleep(300);
await p.getByRole('button', { name: tag === 'en' ? /decorate/i : /꾸미러 가기/ }).click(); await sleep(1500); await shot('06-editor');
for (const [name, n] of [['배경', '07-ed-bg'], ['장식', '08-ed-deco'], ['글자', '09-ed-text'], ['스티커', '10-ed-sticker']]) {
  if (tag === 'en') break; await p.getByRole('tab', { name }).click(); await sleep(400); await shot(n);
}
if (tag !== 'en') { await p.locator('[aria-label^="스티커 "]').first().click(); await sleep(500); await shot('11-ed-sticker-added'); }
await p.goto('http://app.local/momentcut/next/?demo#/settings'); await sleep(1500); await shot('12-settings');
await p.goto('http://app.local/momentcut/next/?demo#/login'); await sleep(800); await shot('13-login');
await p.goto('http://app.local/momentcut/next/?demo#/pricing'); await sleep(800); await shot('14-pricing');
await p.goto('http://app.local/momentcut/next/?demo#/gallery'); await sleep(800); await shot('15-gallery');
await p.goto('http://app.local/momentcut/next/?demo#/frames'); await sleep(500); await shot('16-frames-placeholder');
try { const m = await p.evaluate(() => window.MCI18N ? MCI18N.misses() : []); console.log('I18N_MISSES', m.length, JSON.stringify(m.slice(0, 80))); } catch (e) {}
console.log('ERRORS', errs.length); errs.forEach(e => console.log(' ', e));
await b.close();
