// 행사 맞춤 / 행사 앨범 / 공유 앨범 / 행사 모드 (React), with the frame drawing compared to the live app pixel for pixel.
import { startPeer, browser, page, seed, sleep, LIVE_URL, NEXT_URL } from './h.mjs';
await startPeer(); seed();
const b = await browser(); const out = [];
const SPEC = { type: 'wedding', name: '민지 ♥ 준호', date: '2027-05-01', phrase: '오래오래 행복하게', hashtag: '민준', monogram: 'M & J', logo: '', bg: '#f8f3e9', accent: '#a9843a' };
const ov = (p) => p.evaluate((sp) => ['strip', 'wide', 'square', 'grid6', 'grid9'].map((ty) => MC.eventkit._t.overlayCanvas(ty, sp, MC.eventkit._t.buildCfg(sp, null), 2).toDataURL()), SPEC);
const live = await page(b, { w: 1180, h: 820, mobile: false });
await live.goto(LIVE_URL + '?demo'); await live.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
await live.evaluate(() => MC.setEdition('basic'));
const p = await page(b, { w: 1180, h: 820, mobile: false });
await p.goto(NEXT_URL + '?demo#/eventkit'); await p.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
await p.evaluate(() => { location.hash = '#/start'; }); await sleep(300);
await p.evaluate(() => { const E = MC; E.state.edition = 'basic'; }); await p.evaluate(() => { location.hash = '#/eventkit'; }); await sleep(2500);
const a = await ov(live), c = await ov(p);
out.push(['frame overlay pixels (strip wide square grid6 grid9) identical', a.map((x, i) => x === c[i])]);
await p.screenshot({ path: '/tmp/react-rw/shots-together/eventkit-react.png', fullPage: true });
await p.fill('#mcekName', SPEC.name);
await p.getByRole('button', { name: /^프레임 만들기$/ }).click();
await p.waitForFunction(() => MC.eventkit.events().length === 1, null, { timeout: 15000 });
const ev = await p.evaluate(() => MC.eventkit.events()[0]);
const frameOk = await p.evaluate((id) => !!(MC._studio && MC._studio.loadFrames().find((f) => f.id === id)), ev.frameId);
await sleep(600); await p.screenshot({ path: '/tmp/react-rw/shots-together/eventkit-react-made.png', fullPage: true });
out.push(['event made', { name: ev.name, collect: ev.collect, frameOk }]);
// collect: a finished 4-cut goes to the album
await p.getByRole('button', { name: /^이 프레임으로 찍기$/ }).click(); await sleep(800);
await p.evaluate(() => { const mk = (i) => { const c = document.createElement('canvas'); c.width = 1200; c.height = 900; const x = c.getContext('2d'); x.fillStyle = `hsl(${i * 45},60%,55%)`; x.fillRect(0, 0, 1200, 900); return c; };
  MC.state.shots = Array.from({ length: 8 }, (_, i) => mk(i)); MC.state.selected = [0, 1, 2, 3]; MC.goEditor(); });
await sleep(3500);
const n = await p.evaluate(async (id) => (await MC.library.list('ev:' + id)).length, ev.id);
await p.evaluate((id) => MC.eventkit.openAlbum(id), ev.id); await sleep(1500);
await p.screenshot({ path: '/tmp/react-rw/shots-together/evalbum-react.png', fullPage: true });
await p.getByRole('button', { name: /^온라인 앨범 만들기$/ }).click();
await p.waitForFunction(() => MC.eventkit.events()[0].album && Object.keys(MC.eventkit.events()[0].uploaded).length === 1, null, { timeout: 20000 }).catch(() => {});
const ev2 = await p.evaluate(() => MC.eventkit.events()[0]);
await sleep(800); await p.screenshot({ path: '/tmp/react-rw/shots-together/evalbum-react-online.png', fullPage: true });
out.push(['album', { collected: n, album: !!ev2.album, uploaded: Object.keys(ev2.uploaded || {}).length }]);
if (ev2.album) {
  const gl = await page(b, { signedOut: true }); await gl.goto(LIVE_URL + '?album=' + ev2.album.id); await sleep(3500);
  const gr = await page(b, { signedOut: true }); await gr.goto(NEXT_URL + '?album=' + ev2.album.id); await sleep(3500);
  await gr.screenshot({ path: '/tmp/react-rw/shots-together/shared-album-react.png' });
  out.push(['shared album guest', { live: await gl.evaluate(() => document.querySelectorAll('#s-album .mcek-grid img').length), react: await gr.evaluate(() => document.querySelectorAll('main img').length), errs: gl.errs.concat(gr.errs) }]);
}
// 행사 모드
await p.evaluate(() => { location.hash = '#/start'; }); await sleep(500);
await p.evaluate(() => MC.event.open()); await sleep(600);
await p.fill('#mcevP1', '1234'); await p.fill('#mcevP2', '1234');
await p.screenshot({ path: '/tmp/react-rw/shots-together/event-setup-react.png' });
await p.getByRole('button', { name: /^행사 모드 켜기$/ }).click(); await sleep(800);
const on = await p.evaluate(() => ({ on: MC.event.isOn(), cls: document.body.classList.contains('mc-event'), nav: getComputedStyle(document.querySelector('.app > nav') || document.body).display, stored: !!JSON.parse(localStorage.getItem('momentcut:event')).hash }));
await p.screenshot({ path: '/tmp/react-rw/shots-together/event-on-react.png' });
await p.evaluate(() => { location.hash = '#/settings'; }); await sleep(500);
const blocked = await p.evaluate(() => location.hash);
await p.evaluate(() => { location.hash = '#/frame'; }); await sleep(300); await p.evaluate(() => { location.hash = '#/edit'; }); await sleep(500);
await p.evaluate(() => { location.hash = '#/'; }); await sleep(600);
const pinAsked = await p.evaluate(() => /처음 화면으로 갈까요/.test(document.body.textContent));
await p.screenshot({ path: '/tmp/react-rw/shots-together/event-pin-react.png' });
await p.locator('input[type=password]').fill('1234'); await p.getByRole('button', { name: /^확인$/ }).click(); await sleep(800);
const after = await p.evaluate(() => ({ hash: location.hash, shots: MC.state.shots.length }));
// a live tab reads the same 'momentcut:event' and accepts the same PIN
const pinCompat = await p.evaluate(async () => MC.event._t.checkPin('1234'));
out.push(['event mode', { ...on, blocked, pinAsked, after, pinCompat }]);
out.push(['errs', p.errs.concat(live.errs)]);
console.log(JSON.stringify(out));
await b.close(); process.exit(0);
