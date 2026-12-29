// 같이 찍기 cross test: (C) React host + live guest, (D) live host + React guest. ROOMS=1 → server rooms (room-create/join).
import { startPeer, browser, page, seed, sleep, LIVE_URL, NEXT_URL } from './h.mjs';
const rooms = !!process.env.ROOMS;
await startPeer(); seed();
const b = await browser(); const out = [];
const shotsInfo = (p) => p.evaluate(() => ({ n: MC.state.shots.length, w: MC.state.shots[0] && MC.state.shots[0].width, h: MC.state.shots[0] && MC.state.shots[0].height }));
// ---- C: React host, live guest
{
  const host = await page(b, { w: 1180, h: 820, mobile: false, rooms });
  await host.goto(NEXT_URL + '?demo#/together'); await host.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 }); await sleep(1500);
  await host.screenshot({ path: '/tmp/react-rw/shots-together/together-react-1180.png' });
  await host.getByRole('button', { name: /멀리 있는 친구와 같이 찍기/ }).click();
  await host.getByRole('button', { name: /방 만들기/ }).click();
  await host.waitForFunction(() => MC.duo.state.code, null, { timeout: 20000 });
  const code = await host.evaluate(() => MC.duo.state.code);
  await sleep(500); await host.screenshot({ path: '/tmp/react-rw/shots-together/duo-host-react.png' });
  const g = await page(b, { rooms });
  await g.goto(LIVE_URL + '?duo=' + code); await g.waitForFunction(() => window.MC && MC._ready && document.querySelector('.duo-modal') && !document.querySelector('.duo-modal').hidden, null, { timeout: 20000 });
  await g.locator('.duo-modal .primary:visible').click(); // 연결하기
  await host.waitForFunction(() => MC.duo.state.connected && MC.duo.state.remoteOK, null, { timeout: 25000 });
  await g.waitForFunction(() => MC.duo.state.active, null, { timeout: 15000 });
  await sleep(1500);
  await host.screenshot({ path: '/tmp/react-rw/shots-together/duo-host-react-connected.png' });
  await g.screenshot({ path: '/tmp/react-rw/shots-together/duo-guest-live-connected.png' });
  await host.getByRole('button', { name: '수동' }).click(); await sleep(300);
  await host.getByRole('button', { name: /^촬영 시작$/ }).click(); await sleep(600);
  for (let i = 0; i < 40; i++) { const n = await host.evaluate(() => { if (typeof MC.state.manualResolve === 'function') MC.state.manualResolve(); return MC.state.shots.length; }); if (n >= 8) break; await sleep(400); }
  await host.waitForFunction(() => location.hash === '#/select', null, { timeout: 10000 }).catch(() => {});
  await g.waitForFunction(() => MC.onScreen('s-select') && MC.state.shots.length === 8, null, { timeout: 25000 }).catch(() => {});
  const hs = await shotsInfo(host), gs = await shotsInfo(g);
  out.push(['C react host + live guest', { code, host: hs, guest: gs, ok: hs.n === 8 && gs.n === 8 && hs.w === 1600 && gs.w === 1600 }]);
  out.push(['C errs', host.errs.concat(g.errs)]);
  await host.context().close(); await g.context().close();
}
// ---- D: live host, React guest
{
  const host = await page(b, { w: 1180, h: 820, mobile: false, rooms });
  await host.goto(LIVE_URL + '?demo'); await host.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await host.evaluate(() => { MC.setEdition('basic'); }); await sleep(500);
  await host.evaluate(() => MC.duo.host());
  await host.waitForFunction(() => MC.duo.state.code, null, { timeout: 20000 });
  const code = await host.evaluate(() => MC.duo.state.code);
  const g = await page(b, { rooms });
  await g.goto(NEXT_URL + '?demo&duo=' + code); await g.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await g.getByRole('button', { name: /^연결하기$/ }).click();
  await host.waitForFunction(() => MC.duo.state.connected, null, { timeout: 25000 });
  await g.waitForFunction(() => MC.duo.state.active && MC.duo.state.remoteOK, null, { timeout: 20000 });
  await sleep(1500);
  await g.screenshot({ path: '/tmp/react-rw/shots-together/duo-guest-react-connected.png' });
  const guestBtnHidden = await g.evaluate(() => { const b = [...document.querySelectorAll('main button')].find((x) => /촬영 시작/.test(x.textContent)); return !b || b.style.display === 'none'; });
  await host.click('#timerSeg button[data-v="0"]'); await sleep(300);
  await host.click('#shootBtn'); await sleep(600);
  for (let i = 0; i < 40; i++) { const n = await host.evaluate(() => { if (typeof MC.state.manualResolve === 'function') MC.state.manualResolve(); return MC.state.shots.length; }); if (n >= 8) break; await sleep(400); }
  await g.waitForFunction(() => location.hash === '#/select' && MC.state.shots.length === 8, null, { timeout: 25000 }).catch(() => {});
  const hs = await shotsInfo(host), gs = await shotsInfo(g);
  await g.screenshot({ path: '/tmp/react-rw/shots-together/duo-guest-react-select.png' });
  out.push(['D live host + react guest', { code, guestBtnHidden, host: hs, guest: gs, ok: hs.n === 8 && gs.n === 8 && gs.w === 1600 && guestBtnHidden }]);
  out.push(['D errs', host.errs.concat(g.errs)]);
}
console.log(JSON.stringify(out));
await b.close(); process.exit(0);
