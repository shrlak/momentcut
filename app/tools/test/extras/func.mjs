import { open } from '../rw-test.mjs';
const { b, p, errs } = await open({ width: 1280, height: 860 });
await p.addInitScript(() => { localStorage.setItem('momentcut:pose:v1', JSON.stringify({ on: false, order: 'seq', mission: true, stick: true })); localStorage.setItem('momentcut:pet:v1', JSON.stringify({ on: true, sound: 'mix', vol: 0.8 })); });
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const D = '/tmp/react-rw/shots-extras/';
await p.goto('http://app.local/momentcut/next/?demo', { waitUntil: 'load' });
await p.waitForFunction(() => window.MC && MC._ready && MC.pose && MC.gesture, null, { timeout: 30000 });
await p.click('[data-ed="basic"]'); await sleep(400);
await p.goto('http://app.local/momentcut/next/?demo#/shoot'); await sleep(1800);
await p.getByRole('button', { name: /^수동$/ }).first().click();
await p.getByRole('button', { name: /촬영 시작/ }).click();
await sleep(600); await p.screenshot({ path: D + 'func-mission-card.png' });
console.log('mission card:', await p.evaluate(() => document.querySelector('[class*="_card_"]')?.textContent || 'none'));
for (let i = 0; i < 8; i++) { await sleep(450); await p.keyboard.press('Space'); }
await sleep(2500);
await p.getByRole('button', { name: /앞의 4장/ }).click(); await sleep(300);
await p.getByRole('button', { name: /꾸미러 가기/ }).click(); await sleep(1500);
console.log('mission results:', JSON.stringify(await p.evaluate(() => MC.pose.results())));
await p.getByRole('button', { name: /저장 · 공유 더 보기/ }).click(); await sleep(500);
const chips = p.locator('[role=dialog] button', { hasText: /볼|하트|브이|윙크|등|표정|놀라|꽃|빵빵|가리키|안경|키|고양이|쉿|탐정|만세/ });
console.log('mission chips', await chips.count()); if (await chips.count()) await chips.first().click(); await sleep(300);
console.log('after mark:', JSON.stringify(await p.evaluate(() => MC.pose.results().done)));
await p.screenshot({ path: D + 'func-mission-box.png' });
await p.keyboard.press('Escape'); await sleep(300);
// pet sticker row
await p.getByRole('tab', { name: '스티커' }).click(); await sleep(400);
console.log('pet row:', await p.locator('[aria-label="반려동물 스티커"]').count());
// doodle keyboard
await p.getByRole('tab', { name: /낙서/ }).click(); await sleep(500);
const box = await p.locator('#out ~ canvas').first().boundingBox();
for (let k = 0; k < 2; k++) { await p.mouse.move(box.x + 30, box.y + 60 + k * 100); await p.mouse.down(); for (let i = 0; i < 10; i++) await p.mouse.move(box.x + 30 + i * 15, box.y + 60 + k * 100 + i * 5); await p.mouse.up(); }
console.log('strokes', await p.evaluate(() => MC.doodle.strokes().length));
await p.keyboard.press('Control+z'); console.log('after ctrl+z', await p.evaluate(() => MC.doodle.strokes().length));
await p.keyboard.press('Control+Shift+z'); console.log('after redo', await p.evaluate(() => MC.doodle.strokes().length));
console.log('stickers before ctrl+z (must stay):', await p.evaluate(() => MC.state.stickers.length));
await p.keyboard.press('Escape'); await sleep(300);
console.log('tab after Esc:', await p.evaluate(() => document.querySelector('[role=tab][aria-selected=true]').textContent), 'mode', await p.evaluate(() => MC.doodle._t.mode()));
// export contains doodle + mission names
const has = await p.evaluate(() => { const c = MC.exportCanvas(); return c.width + 'x' + c.height; }); console.log('export', has);
// gesture hand model loads from the live lib path
const g = await p.evaluate(async () => { try { await MC.gesture._t.loadHand(); return MC.gesture.state().hand; } catch (e) { return 'ERR ' + e.message; } });
console.log('gesture hand:', g);
console.log('ERRORS', errs.length, errs.slice(0, 5));
await b.close();
