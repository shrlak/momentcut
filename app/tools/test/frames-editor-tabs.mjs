import { launch, next, sleep } from './frames-h.mjs';
const W = +(process.argv[2] || 393), H = +(process.argv[3] || 852);
const b = await launch();
const out = [], ok = (n, v, x = '') => out.push((v ? 'PASS ' : 'FAIL ') + n + (x ? ' — ' + x : ''));
const p = await next(b, { w: W, h: H }, '#/edit');
const shot = (n) => sleep(350).then(() => p.screenshot({ path: `/tmp/react-rw/shots-frames/next/e-${n}-${W}.png` }));
try {
  await p.evaluate(() => { MC.billing.frames.left = () => 99; MC._studio.setPro(true); });
  await p.getByRole('tab', { name: '만들기' }).click(); await sleep(500);
  await shot('make');
  await p.getByText('글자 더 넣기').click(); await sleep(200);
  await p.getByRole('button', { name: '+ 글자 추가' }).click(); await sleep(300);
  ok('text added to the live cfg', await p.evaluate(() => (MC.state.cfg.texts || []).length === 1));
  await p.locator('#stTxIn').fill('에디터 글자'); await sleep(300);
  ok('text typed', await p.evaluate(() => MC.state.cfg.texts[0].t === '에디터 글자'));
  const out0 = await p.evaluate(() => { const c = document.getElementById('out'); return c ? c.tagName : null; });
  ok('editor canvas is #out while 만들기 is open', out0 === 'CANVAS');
  await p.evaluate(() => { const c = document.getElementById('out'), r = c.getBoundingClientRect(), y = MC.state.cfg.texts[0].y; window.scrollBy(0, r.top + r.height * y - innerHeight / 2); }); await sleep(300);
  const bb = await p.locator('#out').boundingBox(); const t0 = await p.evaluate(() => ({ ...MC.state.cfg.texts[0] }));
  await p.mouse.move(bb.x + bb.width * t0.x, bb.y + bb.height * t0.y); await p.mouse.down(); await p.mouse.move(bb.x + bb.width * t0.x + 10, bb.y + bb.height * t0.y + 30, { steps: 4 }); await p.mouse.up(); await sleep(300);
  const t1 = await p.evaluate(() => ({ ...MC.state.cfg.texts[0] }));
  ok('text drags on the strip', Math.abs(t1.y - t0.y) > 0.005, `${t0.y.toFixed(3)}→${t1.y.toFixed(3)}`);
  await shot('make-text');
  // custom background
  await p.getByText('색 직접 고르기').click(); await sleep(200);
  await p.getByRole('button', { name: '줄무늬' }).click(); await sleep(300);
  ok('custom background (bg studio, stripes)', await p.evaluate(() => MC.state.cfg.bg === 'studio' && MC.state.cfg.bgFx.mode === 'stripes'));
  // 내 프레임 tab: save
  await p.getByRole('tab', { name: '내 프레임' }).click(); await sleep(400);
  await p.locator('#stName').fill('에디터 저장'); await p.locator('#stSave').click(); await sleep(600);
  ok('saved from the editor', await p.evaluate(() => MC._studio.loadFrames().some((f) => f.name === '에디터 저장' && f.cfg.texts && f.cfg.bg === 'studio')));
  await shot('mine');
  // share code copy → textarea filled
  await p.getByRole('button', { name: '지금 프레임 코드 복사' }).click(); await sleep(500);
  ok('share code in the box', /^MC[12]\./.test(await p.locator('#stCode').inputValue()));
  // apply from the list
  await p.getByRole('button', { name: '적용' }).first().click(); await sleep(400);
  ok('apply from 내 프레임 list', await p.evaluate(() => MC._studio.sig(MC._studio.loadFrames()[0].cfg) === MC._studio.sig(MC.state.cfg)));
  // 프레임 탭에서 크게 만들기 →
  await p.getByRole('button', { name: /프레임 탭에서 내 프레임 고치기/ }).click(); await sleep(700);
  ok('shortcut opens the 프레임 tab', /#\/frames/.test(await p.evaluate(() => location.hash)), await p.evaluate(() => location.hash));
  // frame-pick tiles
} catch (e) { out.push('ERROR ' + String(e.stack || e).slice(0, 500)); }
out.push('console errors: ' + JSON.stringify(p.errs));
console.log(out.join('\n'));
await b.close();
