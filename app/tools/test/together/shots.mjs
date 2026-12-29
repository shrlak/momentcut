import { startPeer, browser, page, seed, sleep, LIVE_URL, NEXT_URL } from './h.mjs';
await startPeer(); seed();
const b = await browser(); const errs = [];
for (const [w, h, m] of [[393, 852, true], [1440, 900, false]]) {
  const tag = w + 'x' + h;
  const L = await page(b, { w, h, mobile: m });
  await L.goto(LIVE_URL + '?demo'); await L.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 });
  await L.evaluate(() => { MC.setEdition('basic'); MC.shell.go('together'); }); await sleep(1500);
  await L.screenshot({ path: `/tmp/react-rw/shots-together/live-together-${tag}.png` });
  const liveCards = await L.evaluate(() => [...document.querySelectorAll('#s-together .mcs-hcard')].filter((x) => !x.hidden && x.offsetParent).map((x) => x.dataset.homeCard));
  const R = await page(b, { w, h, mobile: m });
  await R.goto(NEXT_URL + '?demo#/together'); await R.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 }); await sleep(1800);
  await R.screenshot({ path: `/tmp/react-rw/shots-together/react-together-${tag}.png` });
  const reactCards = await R.evaluate(() => [...document.querySelectorAll('[data-home-card]')].map((x) => x.dataset.homeCard));
  console.log(tag, 'live', liveCards.join(','), '| react', reactCards.join(','));
  for (const [route, name] of [['#/relay', 'relay'], ['#/eventkit', 'eventkit'], ['#/eventmode', 'eventmode']]) {
    if (route === '#/relay') { await R.evaluate(() => MC.relay.open()); } else await R.evaluate((r) => { location.hash = r; }, route);
    await sleep(1500); await R.screenshot({ path: `/tmp/react-rw/shots-together/react-${name}-${tag}.png` });
  }
  await R.evaluate(() => { location.hash = '#/together'; }); await sleep(600);
  await R.evaluate(() => MC.duo.open()); await sleep(600); await R.screenshot({ path: `/tmp/react-rw/shots-together/react-duo-choose-${tag}.png` });
  await R.keyboard.press('Escape'); await sleep(300);
  await R.evaluate(() => MC.gallery.open()); await sleep(2000); await R.screenshot({ path: `/tmp/react-rw/shots-together/react-guests-${tag}.png` });
  const P = await page(b, { w, h, mobile: m }); await P.goto(NEXT_URL + '?remote=mcrc' + '0'.repeat(32)); await sleep(2500);
  await P.screenshot({ path: `/tmp/react-rw/shots-together/react-remote-missing-${tag}.png` });
  errs.push(...L.errs, ...R.errs, ...P.errs);
  // English
  const E = await page(b, { w, h, mobile: m, lang: 'en' }); await E.goto(NEXT_URL + '?demo&lang=en#/together'); await sleep(2000);
  await E.screenshot({ path: `/tmp/react-rw/shots-together/react-together-en-${tag}.png` });
  errs.push(...E.errs);
}
console.log('ERRS', JSON.stringify(errs));
await b.close(); process.exit(0);
