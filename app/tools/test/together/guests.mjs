// 손님 폰 촬영 cross test: (E) React host gallery + live guest, (F) live host + React guest. ROOMS=1 → server room code in the QR.
import { startPeer, browser, page, seed, sleep, LIVE_URL, NEXT_URL } from './h.mjs';
const rooms = !!process.env.ROOMS;
await startPeer(); seed();
const b = await browser(); const out = [];
const fakeSession = (p) => p.evaluate(() => {
  const mk = (i) => { const c = document.createElement('canvas'); c.width = 1200; c.height = 900; const x = c.getContext('2d'); x.fillStyle = `hsl(${i * 45},60%,55%)`; x.fillRect(0, 0, 1200, 900); x.fillStyle = '#fff'; x.font = '200px sans-serif'; x.fillText(String(i + 1), 500, 500); return c; };
  MC.state.shots = Array.from({ length: 8 }, (_, i) => mk(i)); MC.state.selected = [0, 1, 2, 3]; MC.goEditor();
});
const joinOf = (url) => new URL(url).search;
// ---- E: React host, live guest
{
  const host = await page(b, { w: 1440, h: 900, mobile: false, rooms });
  await host.goto(NEXT_URL + '?demo#/together'); await host.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 }); await sleep(1200);
  await host.getByRole('button', { name: /손님 폰으로 찍기/ }).click();
  await host.waitForFunction(() => MC.gallery._hostURL(), null, { timeout: 20000 });
  const url = await host.evaluate(() => MC.gallery._hostURL()); await sleep(600);
  await host.screenshot({ path: '/tmp/react-rw/shots-together/guests-host-react.png' });
  const g = await page(b, { rooms });
  await g.goto(LIVE_URL + joinOf(url)); await g.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await g.waitForFunction(() => document.querySelector('.mcg-banner') && /연결됐어요/.test(document.querySelector('.mcg-banner').textContent), null, { timeout: 25000 }).catch(() => {});
  const banner = await g.evaluate(() => (document.querySelector('.mcg-banner') || {}).textContent);
  const cfgOk = await g.evaluate(() => MC.state.edition);
  await fakeSession(g); await sleep(800);
  await g.evaluate(() => document.querySelector('.mcg-gbox button').click());
  await host.waitForFunction(() => MC.gallery._gal.photos.length >= 1, null, { timeout: 25000 }).catch(() => {});
  await g.waitForFunction(() => /보냈어요/.test((document.querySelector('.mcg-gst') || {}).textContent || ''), null, { timeout: 15000 }).catch(() => {});
  const st = await g.evaluate(() => (document.querySelector('.mcg-gst') || {}).textContent);
  const n = await host.evaluate(() => MC.gallery._gal.photos.length); await sleep(500);
  await host.screenshot({ path: '/tmp/react-rw/shots-together/guests-host-react-photo.png' });
  await host.getByRole('button', { name: /슬라이드쇼/ }).click(); await sleep(800);
  const slide = await host.evaluate(() => MC.gallery._gal.slide.on);
  await host.screenshot({ path: '/tmp/react-rw/shots-together/guests-slideshow-react.png' });
  out.push(['E react host + live guest', { url, banner, edition: cfgOk, status: st, photos: n, slide, ok: n === 1 && /보냈어요/.test(st || '') && slide }]);
  out.push(['E errs', host.errs.concat(g.errs)]);
  await host.context().close(); await g.context().close();
}
// ---- F: live host, React guest
{
  const host = await page(b, { w: 1440, h: 900, mobile: false, rooms });
  await host.goto(LIVE_URL + '?demo'); await host.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await host.evaluate(() => { MC.setEdition('basic'); MC.gallery.open(); });
  await host.waitForFunction(() => MC.gallery._host.id, null, { timeout: 20000 }); await sleep(500);
  const url = await host.evaluate(() => { const H = MC.gallery._host; return '?join=' + encodeURIComponent(H.room ? H.room.code : H.id) + '&ed=basic'; });
  const g = await page(b, { rooms });
  await g.goto(NEXT_URL + url + '#/start'); await g.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await g.waitForFunction(() => /연결됐어요/.test(document.body.textContent), null, { timeout: 25000 }).catch(() => {});
  await sleep(500); await g.screenshot({ path: '/tmp/react-rw/shots-together/guests-guest-react-start.png' });
  await fakeSession(g); await sleep(1200);
  await g.screenshot({ path: '/tmp/react-rw/shots-together/guests-guest-react-edit.png' });
  await g.getByRole('button', { name: /행사 갤러리로 보내기/ }).click();
  await host.waitForFunction(() => MC.gallery._host.photos.length >= 1, null, { timeout: 25000 }).catch(() => {});
  await g.waitForFunction(() => /보냈어요/.test(document.body.textContent), null, { timeout: 15000 }).catch(() => {});
  const n = await host.evaluate(() => MC.gallery._host.photos.length);
  const sent = await g.evaluate(() => /보냈어요/.test(document.body.textContent));
  out.push(['F live host + react guest', { url, photos: n, sent, ok: n === 1 && sent }]);
  out.push(['F errs', host.errs.concat(g.errs)]);
}
console.log(JSON.stringify(out));
await b.close(); process.exit(0);
