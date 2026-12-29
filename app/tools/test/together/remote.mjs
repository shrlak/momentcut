// 폰 리모컨 cross test: (A) React camera host + live phone, (B) live camera host + React phone.
import { startPeer, browser, page, seed, sleep, LIVE_URL, NEXT_URL } from './h.mjs';
await startPeer(); seed();
const b = await browser();
const out = [];
async function camReact(p) {
  await p.goto(NEXT_URL + '?demo#/shoot'); await p.waitForFunction(() => document.querySelector('video') && document.querySelector('video').readyState >= 2, null, { timeout: 20000 });
  await sleep(800);
}
// ---- A: React host
{
  const host = await page(b, { w: 1180, h: 820, mobile: false });
  await camReact(host);
  await host.getByRole('button', { name: /폰으로 셔터/ }).click();
  await host.waitForFunction(() => MC.remote._host.state === 'waiting', null, { timeout: 15000 });
  const id = await host.evaluate(() => MC.remote._host.id);
  await host.screenshot({ path: '/tmp/react-rw/shots-together/remote-host-react.png' });
  const ph = await page(b);
  await ph.goto(LIVE_URL + '?remote=' + id);
  await ph.waitForFunction(() => document.querySelector('.mcr-pill') && /연결됨/.test(document.querySelector('.mcr-pill').textContent), null, { timeout: 20000 });
  await sleep(1200);
  await ph.screenshot({ path: '/tmp/react-rw/shots-together/remote-phone-live.png' });
  await ph.click('.mcr-timer button[data-v="0"]'); await sleep(800);
  const timer = await host.evaluate(() => MC.state.timer);
  await ph.click('.mcr-shutter'); await sleep(900);
  for (let i = 0; i < 12; i++) { const n = await host.evaluate(() => MC.state.shots.length); if (n >= 8) break; await ph.waitForFunction(() => !document.querySelector('.mcr-shutter').disabled, null, { timeout: 8000 }).catch(() => {}); await ph.click('.mcr-shutter'); await host.waitForFunction((n) => MC.state.shots.length > n, n, { timeout: 5000 }).catch(() => {}); }
  await sleep(2500);
  const r = await host.evaluate(() => ({ shots: MC.state.shots.length, hash: location.hash }));
  out.push(['A react host ← live phone', { timer, ...r, ok: timer === 0 && r.shots === 8 && r.hash === '#/select' }]);
  out.push(['A errs', host.errs.concat(ph.errs)]);
  await host.context().close(); await ph.context().close();
}
// ---- B: live host
{
  const host = await page(b, { w: 1180, h: 820, mobile: false });
  await host.goto(LIVE_URL + '?demo'); await host.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await host.evaluate(async () => { MC.setEdition('basic'); await MC.openCamera(true); MC.show('s-cam'); });
  await sleep(1000);
  await host.evaluate(() => document.getElementById('mcrCamBtn') ? document.getElementById('mcrCamBtn').click() : MC.remote.open());
  await host.waitForFunction(() => MC.remote._t.H.peer && MC.remote._t.H.state === 'waiting', null, { timeout: 15000 });
  const id = await host.evaluate(() => MC.remote._t.H.id);
  const ph = await page(b);
  await ph.goto(NEXT_URL + '?remote=' + id);
  await ph.waitForFunction(() => MC.remote && MC.remote._phone.conn && MC.remote._phone.st, null, { timeout: 20000 });
  await sleep(1000);
  await ph.screenshot({ path: '/tmp/react-rw/shots-together/remote-phone-react.png' });
  await ph.getByRole('button', { name: '수동' }).click(); await sleep(800);
  const timer = await host.evaluate(() => MC.state.timer);
  const sh = ph.getByRole('button', { name: /^셔터/ });
  await sh.click(); await sleep(900);
  for (let i = 0; i < 12; i++) { const n = await host.evaluate(() => MC.state.shots.length); if (n >= 8) break; await ph.waitForFunction(() => MC.remote._phone.st && MC.remote._phone.st.waiting, null, { timeout: 8000 }).catch(() => {}); await sh.click().catch(() => {}); await host.waitForFunction((n) => MC.state.shots.length > n, n, { timeout: 5000 }).catch(() => {}); }
  await sleep(2500);
  const r = await host.evaluate(() => ({ shots: MC.state.shots.length, sel: MC.onScreen('s-select') }));
  const phoneSt = await ph.evaluate(() => MC.remote._phone.st);
  out.push(['B live host ← react phone', { timer, ...r, phone: phoneSt && phoneSt.scr, ok: timer === 0 && r.shots === 8 && r.sel }]);
  out.push(['B errs', host.errs.concat(ph.errs)]);
}
if (process.env.ROOMS) {   // (C) the 6-digit code typed on a React phone (함께 › 폰을 리모컨으로), live camera host with a server room
  const host = await page(b, { w: 1180, h: 820, mobile: false });
  await host.goto(LIVE_URL + '?demo'); await host.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await host.evaluate(async () => { MC.setEdition('basic'); await MC.openCamera(true); MC.show('s-cam'); }); await sleep(800);
  await host.evaluate(() => document.getElementById('mcrCamBtn').click());
  await host.waitForFunction(() => MC.remote._t.H.code && MC.remote._t.H.state === 'waiting', null, { timeout: 15000 });
  const code = await host.evaluate(() => MC.remote._t.H.code);
  const ph = await page(b);
  await ph.goto(NEXT_URL + '#/together'); await ph.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 }); await sleep(1500);
  await ph.getByRole('button', { name: /폰을 리모컨으로/ }).click(); await sleep(800);
  await ph.fill('#mcrCode', code); await ph.getByRole('button', { name: /^연결하기$/ }).click();
  await ph.waitForFunction(() => MC.remote._phone.conn && MC.remote._phone.st, null, { timeout: 20000 }).catch(() => {});
  await ph.screenshot({ path: '/tmp/react-rw/shots-together/remote-phone-code-react.png' });
  out.push(['C code entry react phone → live host', { code, conn: await ph.evaluate(() => MC.remote._phone.conn), hostConnected: await host.evaluate(() => MC.remote.connected()) }]);
  out.push(['C errs', host.errs.concat(ph.errs)]);
}
console.log(JSON.stringify(out, null, 1));
await b.close(); process.exit(0);
