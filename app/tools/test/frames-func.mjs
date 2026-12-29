// Functional test of the React frames area (next) + cross-checks with the live app on the same origin.
import { launch, next, live, sleep, DB } from './frames-h.mjs';
import fs from 'node:fs';
const W = +(process.argv[2] || 393), H = +(process.argv[3] || 852);
const b = await launch();
const out = [], ok = (n, v, extra = '') => { out.push((v ? 'PASS ' : 'FAIL ') + n + (extra ? ' — ' + extra : '')); };
const p = await next(b, { w: W, h: H });
const shot = async (n) => { await sleep(350); await p.screenshot({ path: `/tmp/react-rw/shots-frames/next/f-${n}-${W}.png` }); };
const free = () => p.evaluate(() => { MC.billing.frames.left = () => 99; MC.billing.frames.need = async () => true; });
try {
  // 0. the gate: no frames bought → saving a new frame opens the purchase sheet, nothing saved
  await p.evaluate(() => MC.frameTab.open('blank')); await sleep(800);
  ok('editor opens at #/frames/studio', (await p.evaluate(() => location.hash)) === '#/frames/studio');
  const dirty = await p.evaluate(() => document.querySelector('[aria-live="polite"]')?.textContent || '');
  ok('top shows the price of a new frame', /₩4,900|\$4\.99/.test(dirty), dirty);
  await p.getByRole('button', { name: '저장', exact: true }).click(); await sleep(900);
  await shot('gate');
  const pay = await p.evaluate(() => [...document.body.children].map((e) => e.id || e.className).filter(Boolean).join(' | '));
  ok('purchase gate opens billing sheet (#mcpw)', /mcpw/.test(pay), pay);
  ok('nothing saved without a purchase', (await p.evaluate(() => MC._studio.count())) === 0);
  await p.keyboard.press('Escape'); await sleep(300);
  await p.evaluate(() => { document.querySelectorAll('.mcpay-scrim,.mc-pay,.mcpay').forEach((e) => e.remove()); });
  await free();
  // 1. edit: theme tab → edition, text, sticker, undo/redo
  await p.evaluate(() => MC.frameTab._t.setGroup('text')); await sleep(200);
  await p.getByRole('button', { name: '글자 더 넣기' }).click(); await sleep(200);
  await p.getByRole('button', { name: '+ 글자 추가' }).click(); await sleep(300);
  await p.getByRole('textbox', { name: '넣을 글자' }).fill('우리 송년회'); await sleep(300);
  ok('text added to the draft', await p.evaluate(() => MC.frameTab._t.E.cfg.texts[0].t === '우리 송년회'));
  await shot('text');
  await p.evaluate(() => MC.frameTab._t.setGroup('sticker')); await sleep(200);
  await p.getByRole('button', { name: '스티커', exact: true }).last().click(); await sleep(200);
  const stk = p.locator('[aria-label^="스티커 "]').first(); await stk.click(); await sleep(300);
  ok('sticker pinned', await p.evaluate(() => (MC.frameTab._t.E.cfg.frameStickers || []).length === 1));
  await shot('sticker');
  const n0 = await p.evaluate(() => MC.frameTab._t.E.undo.length);
  await p.evaluate(() => MC.frameTab._t.undo()); await sleep(200);
  ok('undo removes the sticker', await p.evaluate(() => !(MC.frameTab._t.E.cfg.frameStickers || []).length), 'undo ' + n0);
  await p.evaluate(() => MC.frameTab._t.redo()); await sleep(200);
  ok('redo puts it back', await p.evaluate(() => (MC.frameTab._t.E.cfg.frameStickers || []).length === 1));
  // drag the text on the canvas
  const cv = await p.locator('canvas[aria-label^="프레임 미리보기"]').boundingBox();
  const t0 = await p.evaluate(() => ({ ...MC.frameTab._t.E.cfg.texts[0] }));
  await p.mouse.move(cv.x + cv.width * t0.x, cv.y + cv.height * t0.y); await p.mouse.down();
  await p.mouse.move(cv.x + cv.width * t0.x + 20, cv.y + cv.height * t0.y + 40, { steps: 5 }); await p.mouse.up(); await sleep(200);
  const t1 = await p.evaluate(() => ({ ...MC.frameTab._t.E.cfg.texts[0] }));
  ok('text drags on the preview', Math.abs(t1.y - t0.y) > 0.01, `${t0.y.toFixed(3)}→${t1.y.toFixed(3)}`);
  // layers: open, hide the text, rename
  await p.getByRole('button', { name: '레이어', exact: true }).first().click().catch(() => {}); await sleep(300);
  await shot('layers');
  await p.getByRole('button', { name: '숨기기: 우리 송년회' }).click(); await sleep(250);
  ok('layer eye hides the text', await p.evaluate(() => MC._studio.layers.hidden(MC.frameTab._t.E.cfg, 't_' + MC.frameTab._t.E.cfg.texts[0].id)));
  await p.getByRole('button', { name: '보이기: 우리 송년회' }).click(); await sleep(250);
  await p.getByRole('button', { name: '잠그기: 우리 송년회' }).click(); await sleep(250);
  ok('layer lock', await p.evaluate(() => MC._studio.layers.locked(MC.frameTab._t.E.cfg, 't_' + MC.frameTab._t.E.cfg.texts[0].id)));
  await p.getByRole('button', { name: '잠금 풀기: 우리 송년회' }).click(); await sleep(250);
  await shot('layers2');
  await p.keyboard.press('Escape');
  // name + save
  await p.getByRole('textbox', { name: '프레임 이름' }).fill('React 프레임'); await sleep(200);
  await p.getByRole('button', { name: '저장', exact: true }).click(); await sleep(900);
  ok('saved → back to the grid', (await p.evaluate(() => location.hash)) === '#/frames');
  ok('one saved frame', (await p.evaluate(() => MC._studio.loadFrames().map((f) => f.name))).join() === 'React 프레임');
  await shot('grid-saved');
  // 2. menu: duplicate, rename
  await p.getByRole('button', { name: 'React 프레임 더 보기' }).click(); await sleep(200);
  await p.getByRole('menuitem', { name: '복제' }).click(); await sleep(400);
  ok('duplicate', (await p.evaluate(() => MC._studio.count())) === 2);
  await p.getByRole('button', { name: /React 프레임 \(2\) 더 보기/ }).click(); await sleep(200);
  await p.getByRole('menuitem', { name: '이름 바꾸기' }).click(); await sleep(200);
  await p.locator('input[aria-label="프레임 이름"]').last().fill('사본 프레임'); await p.keyboard.press('Enter'); await sleep(300);
  ok('rename', (await p.evaluate(() => MC._studio.loadFrames().map((f) => f.name))).includes('사본 프레임'));
  // 3. PNG export → re-import restores an editable frame
  const fr = await p.evaluate(() => MC._studio.loadFrames().find((f) => f.name === 'React 프레임').id);
  const [dl] = await Promise.all([p.waitForEvent('download'), p.evaluate((id) => MC._studio.exportFrame(MC._studio.getFrame(id)), fr)]);
  const file = '/tmp/react-rw/frames-h/exp.png'; await dl.saveAs(file);
  const buf = fs.readFileSync(file);
  ok('exported PNG has the momentcut-frame iTXt chunk', buf.includes(Buffer.from('iTXtmomentcut-frame')), dl.suggestedFilename());
  await p.evaluate((id) => MC._studio.deleteFrame(id, { ask: false }), fr); await sleep(300);
  await p.locator('input[type=file]').first().setInputFiles(file); await sleep(1500);
  const re = await p.evaluate(() => { const e = MC.frameTab._t.E; return e ? { name: e.name, texts: (e.cfg.texts || []).map((x) => x.t), pins: (e.cfg.frameStickers || []).length } : null; });
  ok('PNG re-import opens the frame, editable', !!re && re.texts[0] === '우리 송년회' && re.pins === 1, JSON.stringify(re));
  await p.evaluate(() => MC.frameTab._t.leave()); await sleep(500);
  // 4. share code: copy from one, import → free (no purchase claim)
  const code = await p.evaluate(() => MC._studio.makeShareCode(MC._studio.loadFrames()[0].cfg, '코드 프레임'));
  await p.evaluate(() => { MC.billing.frames.left = () => 0; MC.billing.frames.need = async () => false; });
  const paid0 = await p.evaluate(() => localStorage.getItem('momentcut:frames:paid:v1'));
  await p.getByRole('button', { name: '공유 코드' }).click(); await sleep(200);
  await p.locator('input[aria-label="받은 공유 코드"]').fill(code); await p.keyboard.press('Enter'); await sleep(700);
  ok('share code import (free, even with no purchased frame left)', (await p.evaluate(() => MC._studio.loadFrames().some((f) => f.name === '코드 프레임'))) && paid0 === (await p.evaluate(() => localStorage.getItem('momentcut:frames:paid:v1'))));
  await free();
  // 5. shoot with this frame → applied, #/frame, badge
  const nm = await p.evaluate(() => MC._studio.loadFrames()[0].name);
  await p.getByRole('button', { name: '이 프레임으로 찍기' }).first().click(); await sleep(700);
  ok('이 프레임으로 찍기 → #/frame with the frame applied', (await p.evaluate(() => location.hash)) === '#/frame' && await p.evaluate(() => MC._studio.sig(MC._studio.loadFrames()[0].cfg) === MC._studio.sig(MC.state.cfg)), nm);
  await p.goto('https://app.local/momentcut/next/#/frames'); await p.waitForFunction(() => window.MC && MC._studio); await sleep(800);
  ok('다음 촬영에 쓰는 중 badge', await p.getByText('다음 촬영에 쓰는 중').count() >= 1);
  await shot('grid-inuse');
  // 6. draft survives a reload
  await p.evaluate(() => MC.frameTab.open('new')); await sleep(600);
  await p.getByRole('textbox', { name: '프레임 이름' }).fill('초안'); await sleep(600);
  await p.reload(); await p.waitForFunction(() => window.MC && MC._studio); await sleep(800);
  ok('draft banner after reload', await p.getByText(/저장하지 않은 프레임 "초안"/).count() === 1, await p.evaluate(() => location.hash));
  await p.getByRole('button', { name: '버리기' }).click(); await sleep(300);
  // 7. cross-app: the live app sees the frames saved here (same storage)
  const names = await p.evaluate(() => MC._studio.loadFrames().map((f) => f.name));
  const L = await p.context().newPage();
  L.errs = []; L.on('pageerror', (e) => L.errs.push(e.message));
  await L.goto('https://app.local/momentcut/index.html'); await L.waitForFunction(() => window.MC && MC._ready && MC._studio); await sleep(500);
  ok('live app lists the same frames', JSON.stringify(await L.evaluate(() => MC._studio.loadFrames().map((f) => f.name))) === JSON.stringify(names), names.join(','));
  await L.close();
} catch (e) { out.push('ERROR ' + (e.stack || e).toString().slice(0, 600)); }
out.push('console errors: ' + JSON.stringify(p.errs));
console.log(out.join('\n'));
await b.close();
