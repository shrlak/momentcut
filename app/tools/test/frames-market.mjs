// Market (React) against the real Worker: official frames, upload (seller agreement), browse, buy with Moments, owned / sales views.
import { launch, next, sleep, DB } from './frames-h.mjs';
const W = +(process.argv[2] || 393), H = +(process.argv[3] || 852);
const b = await launch();
const out = [], ok = (n, v, extra = '') => out.push((v ? 'PASS ' : 'FAIL ') + n + (extra ? ' — ' + extra : ''));
const shot = (p, n) => sleep(350).then(() => p.screenshot({ path: `/tmp/react-rw/shots-frames/next/m-${n}-${W}.png` }));
const errs = [];
try {
  // seller
  const p = await next(b, { w: W, h: H, uid: 'seller1' }, '#/market');
  await p.evaluate(() => { MC.billing.frames.left = () => 99; const S = MC._studio; const c = JSON.parse(JSON.stringify(MC.state.cfg)); c.texts = [{ id: 'aa1', t: '마켓 글자', x: .5, y: .5, size: 30 }]; S.addFrame({ id: 'sell1', name: '팔 프레임', at: Date.now(), cfg: S.sanitizeCfg(c) }); });
  await sleep(1500);
  ok('market opens', (await p.evaluate(() => location.hash)) === '#/market');
  ok('official row', await p.getByRole('heading', { name: '공식 프레임' }).count() === 1);
  await shot(p, 'browse-empty');
  // official → 무료로 받기
  await p.locator('[aria-label*=", 무료"]').first().click(); await sleep(800);
  await shot(p, 'official');
  await p.getByRole('button', { name: /무료로 받기|한 번 더 넣기/ }).click(); await sleep(1200);
  ok('official frame added → 내 프레임', (await p.evaluate(() => location.hash)) === '#/frames' && (await p.evaluate(() => MC._studio.count())) === 2);
  await p.getByRole('tab', { name: '프레임 마켓' }).click(); await sleep(800);
  // upload
  await p.getByRole('button', { name: '＋ 내 프레임 올리기' }).click(); await sleep(1200);
  await shot(p, 'upload');
  await p.locator('ul[aria-label="올릴 프레임"] button').filter({ hasText: '팔 프레임' }).click();
  await p.locator('select').filter({ hasText: '무료 나눔' }).selectOption('1');
  const sname = p.getByPlaceholder('마켓에 보일 판매자 이름'); if (await sname.count()) await sname.fill('판매자1');
  const agree = p.getByText('판매자 약관에 동의해요'); if (await agree.count()) await agree.click();
  await p.getByRole('button', { name: '마켓에 올리기' }).click(); await sleep(600);
  ok('own-work check required', (await p.getByText('직접 만든 프레임인지 확인해 주세요.').count()) === 1);
  await p.getByText('내가 직접 만들었고').click();
  await p.getByRole('button', { name: '마켓에 올리기' }).click(); await sleep(2500);
  const calls = await p.evaluate(() => (window.__calls || []).map((c) => c[0]));
  ok('upload sent (profile-update + raw market-upload)', calls.includes('profile-update'), calls.join(','));
  const row = DB.raw.prepare("SELECT id, title, price, status FROM market_items WHERE seller_id = 'seller1'").get();
  ok('item is live at 1 Moment', row && row.price === 1 && row.status === 'live', JSON.stringify(row));
  await shot(p, 'browse-mine');
  ok('grid shows 내가 올림', await p.getByText('내가 올림').count() >= 1);
  // sales view
  await p.goto('https://app.local/momentcut/next/#/settings/account?v=sales'); await sleep(1800);
  await shot(p, 'sales');
  ok('sales view lists my frame', await p.getByText('팔 프레임').count() >= 1 || await p.getByText(row ? row.title : '???').count() >= 1);
  errs.push(...p.errs.map((e) => 'seller: ' + e));
  // buyer with 3 Moments
  DB.raw.prepare("INSERT OR REPLACE INTO wallets (uid, balance, earned, updated_at) VALUES ('buyer1', 3, 0, ?)").run(Date.now());
  const q = await next(b, { w: W, h: H, uid: 'buyer1' }, '#/market');
  await sleep(1500);
  await q.locator('button[aria-label*="판매자1"]').first().click(); await sleep(1200);
  await shot(q, 'detail');
  await q.getByRole('button', { name: /1 Moments로 사기/ }).click(); await sleep(600);
  await shot(q, 'confirm');
  await q.getByRole('button', { name: '사기', exact: true }).click(); await sleep(2500);
  const bal = DB.raw.prepare("SELECT balance FROM wallets WHERE uid='buyer1'").get();
  ok('bought: balance 3 → 2, frame in 내 프레임', bal.balance === 2 && (await q.evaluate(() => MC._studio.loadFrames().some((f) => (f.cfg.texts || []).some((x) => x.t === '마켓 글자')))), 'balance ' + bal.balance + ' hash ' + await q.evaluate(() => location.hash));
  await q.goto('https://app.local/momentcut/next/#/settings/account?v=owned'); await sleep(1800);
  await shot(q, 'owned');
  ok('owned view lists it', await q.getByRole('button', { name: '내 프레임에 넣기' }).count() >= 1);
  errs.push(...q.errs.map((e) => 'buyer: ' + e));
} catch (e) { out.push('ERROR ' + (e.stack || e).toString().slice(0, 700)); }
out.push('console errors: ' + JSON.stringify(errs));
console.log(out.join('\n'));
await b.close();
