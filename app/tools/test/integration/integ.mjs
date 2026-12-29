// Integration checks of the shared-file changes (run from t-together: worker + peer harness). NEXT=/tmp/react-rw/work/dist
import { startPeer, browser, page, seed, sleep, NEXT_URL } from './h.mjs';
await startPeer(); seed();
const b = await browser();
const out = []; const ok = (n, v, x = '') => out.push((v ? 'PASS ' : 'FAIL ') + n + (x !== '' ? ' — ' + (typeof x === 'string' ? x : JSON.stringify(x)) : ''));
const S = '/tmp/react-rw/shots-integ/';
const due = JSON.stringify({ items: [{ id: 'cap1', title: '작년 송년회', due: '2026-01-01', made: '2025-01-01', state: 'sealed', cfg: {}, layout: 'strip' }], redo: null });
for (const [w, h, mobile] of [[393, 852, true], [1440, 900, false]]) {
  // ---- English: dictionary blocks + toasts
  const e = await page(b, { w, h, mobile, lang: 'en' });
  await e.goto(NEXT_URL + '#/start'); await e.waitForFunction(() => window.MC && MC._ready); await sleep(800);
  const tr = await e.evaluate(() => ({ a: MC.t('동의 · {0}', { 0: '2026.12.29' }), b: MCI18N.translate('거부 · 2026.12.29'), c: MCI18N.translate('PNG로 저장'), d: MCI18N.translate('건너뛰기') }));
  ok('later dictionary blocks + their {0} patterns', tr.a === 'Agreed · 2026.12.29' && tr.b === 'Declined · 2026.12.29' && tr.d === 'Skip', tr);
  await e.evaluate(() => MC.toast('사진을 저장했어요')); await sleep(200);
  const toastT = await e.evaluate(() => [...document.querySelectorAll('[role=status][aria-live=polite]')].map((x) => x.textContent).join('|'));
  ok('MC.toast (Korean from a live module) shows English', /Saved|saved/.test(toastT) && !/[가-힣]/.test(toastT), toastT);
  await e.close();

  const p = await page(b, { w, h, mobile, storage: { 'momentcut:capsule:v1': due } });
  await p.goto(NEXT_URL + '?demo#/start'); await p.waitForFunction(() => window.MC && MC._ready && MC._studio); await sleep(1200);
  // ---- requirePro → the React paywall (one requirePro, no #/pricing jump)
  const fr = await page(b, { w, h, mobile, signedOut: true }); await fr.goto(NEXT_URL + '#/start'); await fr.waitForFunction(() => window.MC && MC._ready); await sleep(800);
  const rp = await fr.evaluate(async () => { const r = MC.requirePro('duo'); await new Promise((z) => setTimeout(z, 600)); const dlg = [...document.querySelectorAll('[role=dialog]')].map((d) => d.textContent.slice(0, 40)); return { hash: location.hash, dlg, src: String(MC.requirePro).slice(0, 60) }; });
  ok('MC.requirePro opens the React paywall, stays on the screen', rp.hash === '#/start' && rp.dlg.some((x) => /요금제|Moment Cut/.test(x)), rp);
  await fr.close();
  // ---- Start: capsule banner
  const sb = await p.evaluate(() => document.body.innerText.includes('타임캡슐이 열렸어요'));
  ok('Start shows the 타임캡슐 banner (due capsule)', sb); await p.screenshot({ path: S + `start-${w}.png` });
  // ---- FramePick: 내 프레임 tiles
  await p.evaluate(() => { const S = MC._studio; const c = JSON.parse(JSON.stringify(MC.state.cfg)); c.texts = [{ id: 'tx1', t: '우리', x: .5, y: .9 }]; c.bgFx = { mode: 'stripes', c1: '#112244', c2: '#334466', angle: 45, size: 20, on: true }; c.bg = 'studio'; S.addFrame({ id: 'fr1', name: '내꺼', at: Date.now(), cfg: S.sanitizeCfg(c) }); });
  await p.goto(NEXT_URL + '?demo#/frame'); await sleep(1200);
  const fp = await p.evaluate(() => { const m = document.getElementById('stPreMine'); const btns = [...document.querySelectorAll('button')]; const go = btns.find((x) => /이 프레임으로 촬영하기/.test(x.textContent)); return { mine: !!m, before: !!(m && go && (m.compareDocumentPosition(go) & Node.DOCUMENT_POSITION_FOLLOWING)), tiles: m ? m.querySelectorAll('button').length : 0 }; });
  ok('FramePick: 내 프레임 tiles right above the shoot button', fp.mine && fp.before && fp.tiles === 1, fp);
  await p.screenshot({ path: S + `frame-${w}.png` });
  await p.locator('#stPreMine button').first().click(); await sleep(300);
  const ap = await p.evaluate(() => { const before = JSON.stringify(MC.state.cfg.texts); const P = MC.PRESETS.filter((x) => !x.ed || x.ed === MC.state.edition)[1]; return { before, id: P.id }; });
  // apply a theme through the grid (button aria-label = theme name)
  await p.evaluate((id) => { const nm = MC.PRESETS.find((x) => x.id === id).name; const bt = [...document.querySelectorAll('button[aria-label]')].find((x) => x.getAttribute('aria-label').startsWith(nm)); bt.click(); }, ap.id); await sleep(300);
  const ap2 = await p.evaluate(() => ({ preset: MC.state.cfg.preset, texts: JSON.stringify(MC.state.cfg.texts), bgFx: !!MC.state.cfg.bgFx }));
  ok('theme on top of a custom frame keeps its texts / bgFx (guardPresetTiles)', ap2.preset === ap.id && ap2.texts === ap.before && ap2.bgFx, ap2);
  // ---- Camera: CamPanel / CamStage in place, MC.camShoot, 촬영 옵션 link
  await p.goto(NEXT_URL + '?demo#/shoot'); await p.waitForFunction(() => document.querySelector('video') && document.querySelector('video').readyState >= 2, null, { timeout: 20000 }); await sleep(800);
  const cm = await p.evaluate(() => ({ bridge: document.querySelectorAll('[data-mc-bridge]').length, panel: !!document.querySelector('main [data-mc-together="panel"]'), stage: !!document.querySelector('main [data-mc-together="stage"]'),
    stageAfterVideo: document.querySelector('video')?.nextElementSibling?.getAttribute('data-mc-together'), remoteBtn: [...document.querySelectorAll('main button')].some((x) => /폰으로 셔터/.test(x.textContent)), camShoot: typeof MC.camShoot }));
  ok('Camera renders CamStage after <video> + CamPanel itself (no bridge portal)', cm.bridge === 0 && cm.panel && cm.stage && cm.stageAfterVideo === 'stage' && cm.remoteBtn && cm.camShoot === 'function', cm);
  await p.screenshot({ path: S + `cam-${w}.png` });
  await p.getByRole('button', { name: '촬영 옵션', exact: true }).click(); await sleep(400);
  await p.getByRole('button', { name: '촬영 옵션 더 보기' }).click(); await sleep(800);
  const so = await p.evaluate(() => ({ hash: location.hash, cards: /움직이는 네컷/.test(document.body.innerText) && /동작 셔터/.test(document.body.innerText), back: [...document.querySelectorAll('button')].some((x) => /카메라/.test(x.getAttribute('aria-label') || '')) }));
  ok('촬영 옵션 → #/settings/shoot?from=cam with ShootOptionCards and ‹ 카메라', so.hash === '#/settings/shoot?from=cam' && so.cards && so.back, so);
  await p.screenshot({ path: S + `shootopts-${w}.png` });
  await p.locator('button[aria-label="카메라로 돌아가기"]').click(); await sleep(800);
  ok('‹ 카메라 goes back to the camera', (await p.evaluate(() => location.hash)) === '#/shoot');
  // shoot through MC.camShoot (as the phone remote does): manual timer, Space for each shot
  await p.evaluate(() => { MC.state.timer = 0; }); const sh = p.evaluate(() => MC.camShoot());
  for (let i = 0; i < 8; i++) { await sleep(450); await p.keyboard.press('Space'); }
  await sh; await sleep(800);
  ok('MC.camShoot shoots 8 and goes to 사진 고르기', (await p.evaluate(() => [MC.state.shots.length, location.hash].join())) === '8,#/select');
  await p.getByRole('button', { name: /앞의 4장/ }).click(); await sleep(300);
  await p.getByRole('button', { name: /꾸미러 가기/ }).click(); await sleep(1500);
  // ---- Editor
  const ed = await p.evaluate(() => ({ out: document.querySelectorAll('canvas#out').length }));
  ok('editor strip canvas is #out', ed.out === 1, ed);
  await p.getByRole('button', { name: '저장 · 공유 더 보기' }).click(); await sleep(500);
  const more = await p.evaluate(() => { const d = [...document.querySelectorAll('[role=dialog]')].pop(); const tx = d ? d.innerText : ''; return { msg: /사진 속 메시지/.test(tx), cap: /1년 뒤에 다시 찍기/.test(tx), gift: /선물 링크/.test(tx), again: /처음부터 다시/.test(tx), raw: /원본 \d+장 저장/.test(tx), jpg: /JPG로 저장/.test(tx) }; });
  ok('••• sheet has 💌 메시지 box, ⏳ 타임캡슐, 🎁 선물 링크 (+ 처음부터 다시, 원본, JPG)', Object.values(more).every(Boolean), more);
  await p.screenshot({ path: S + `edit-more-${w}.png` });
  // gift button opens the gift dialog
  await p.getByRole('button', { name: '긁어서 여는 선물 링크 만들기' }).click(); await sleep(700);
  const gd = await p.evaluate(() => [...document.querySelectorAll('[role=dialog]')].map((d) => d.innerText.slice(0, 30)).join('|'));
  ok('🎁 선물 링크 opens the gift maker', /선물/.test(gd), gd); await p.keyboard.press('Escape'); await sleep(400);
  // print → the live 4×6 print (event.js printPhoto)
  const pr = await p.evaluate(() => { let called = 0; const orig = window.print; window.print = () => { called++; }; const r = MC.printImg(); return new Promise((z) => setTimeout(() => { window.print = orig; z({ same: MC.printImg.name, size: r && r.size, w: r && r.canvas.width, called }); }, 400)); });
  ok('MC.printImg = 4×6 print (strip twice side by side)', pr.size === '4in 6in' && pr.w === 1200 * 2 && pr.called === 1, pr);
  // the 인쇄 button calls it
  await p.getByRole('button', { name: '저장 · 공유 더 보기' }).click(); await sleep(400);
  const pb = await p.evaluate(() => new Promise((z) => { const M = MC; const o = M.printImg; let hit = 0; M.printImg = () => { hit++; }; const bt = [...document.querySelectorAll('[role=dialog] button')].find((x) => x.textContent.trim() === '인쇄'); bt && bt.click(); setTimeout(() => { M.printImg = o; z(hit); }, 200); }));
  ok('인쇄 button calls MC.printImg', pb === 1, pb); await p.keyboard.press('Escape'); await sleep(300);
  // save format JPG → the big button says (JPG), the sheet offers PNG로 저장
  await p.evaluate(() => MC.shell.setSaveFormat('jpg')); await p.goto(NEXT_URL + '?demo#/select'); await sleep(300); await p.goto(NEXT_URL + '?demo#/edit'); await sleep(900);
  const big = await p.evaluate(() => [...document.querySelectorAll('main button')].map((x) => x.textContent).filter((x) => /사진 저장하기/.test(x)).join('|'));
  ok('big save button follows 설정 > 저장 (JPG)', /JPG/.test(big), big);
  const dl = p.waitForEvent('download', { timeout: 6000 }).catch(() => null);
  await p.getByRole('button', { name: /사진 저장하기 \(JPG\)/ }).click(); const d = await dl;
  ok('… and saves a .jpg', !!d && /\.jpe?g$/i.test(d.suggestedFilename()), d && d.suggestedFilename());
  await p.evaluate(() => MC.shell.setSaveFormat('png'));
  // 행사 모드: no 처음부터 다시 / 원본 (turned on through its own setup, then a full round through the UI)
  await p.goto(NEXT_URL + '?demo#/start'); await sleep(1200);
  await p.evaluate(() => MC.event.open()); await sleep(600);
  await p.fill('#mcevP1', '1234'); await p.fill('#mcevP2', '1234');
  await p.getByRole('button', { name: /^행사 모드 켜기$/ }).click(); await sleep(900);
  const evOn = await p.evaluate(() => MC.event.isOn());
  await p.getByRole('button', { name: /프레임 고르고 시작하기/ }).click(); await sleep(700);
  await p.getByRole('button', { name: /이 프레임으로 촬영하기/ }).click().catch(() => {}); await sleep(300);
  await p.waitForFunction(() => document.querySelector('video') && document.querySelector('video').readyState >= 2, null, { timeout: 20000 }).catch(() => {}); await sleep(600);
  await p.evaluate(() => { MC.state.timer = 0; }); const sh2 = p.evaluate(() => MC.camShoot()); for (let i = 0; i < 8; i++) { await sleep(400); await p.keyboard.press('Space'); } await sh2; await sleep(700);
  await p.getByRole('button', { name: /앞의 4장/ }).click().catch(() => {}); await sleep(300); await p.getByRole('button', { name: /꾸미러 가기/ }).click().catch(() => {}); await sleep(1300);
  await p.getByRole('button', { name: '저장 · 공유 더 보기' }).click().catch(() => {}); await sleep(500);
  const em = await p.evaluate(() => { const d = [...document.querySelectorAll('[role=dialog]')].pop(); const tx = d ? d.innerText : ''; return { hash: location.hash, again: /처음부터 다시/.test(tx), raw: /원본 \d+장/.test(tx), msg: /사진 속 메시지/.test(tx), cap: /1년 뒤/.test(tx), gift: /선물 링크/.test(tx), print: /인쇄/.test(tx) }; });
  ok('행사 모드: editor hides 처음부터 다시, 원본, 메시지, 타임캡슐, 선물', evOn && em.hash === '#/edit' && !em.again && !em.raw && !em.msg && !em.cap && !em.gift && em.print, { evOn, ...em });
  await p.screenshot({ path: S + `edit-event-${w}.png` });
  await p.keyboard.press('Escape'); await sleep(300);
  // ---- Settings: 날짜·날씨 도장 page has the stamp controls
  await p.evaluate(() => localStorage.removeItem('momentcut:event')); await p.goto(NEXT_URL + '#/settings/stamp'); await sleep(1200);
  const st = await p.evaluate(() => ({ h: [...document.querySelectorAll('h2')].map((x) => x.textContent).join('|'), inputs: document.querySelectorAll('main input').length }));
  ok('설정 > 날짜·날씨 도장 shows the stamp controls', /날짜·날씨 도장/.test(st.h) && st.inputs > 0, st);
  await p.screenshot({ path: S + `stamp-${w}.png` });
  ok('console errors ' + w, p.errs.length === 0, p.errs);
  await p.close();
}
// ---- guest pages through App.tsx (no app chrome)
for (const q of ['?remote=000000', '?relay=AAAAAAAAAAAAAAAAAAAAAA', '?album=AAAAAAAAAAAAAAAAAAAAAA']) {
  const g = await page(b, { signedOut: true }); await g.goto(NEXT_URL + q); await sleep(2500);
  const r = await g.evaluate(() => ({ tabbar: !!document.querySelector('nav[aria-label] a, [class*="TabBar"]'), header: !!document.querySelector('header'), overlay: document.querySelectorAll('#mc-together [class*="guest"]').length, text: document.body.innerText.replace(/\s+/g, ' ').slice(0, 80) }));
  ok('guest page ' + q + ' replaces the app', !r.header && r.overlay === 0, r);
  await g.screenshot({ path: S + 'guest-' + q.slice(1, 6) + '.png' });
  ok('guest ' + q + ' errors', g.errs.length === 0, g.errs);
}
console.log(out.join('\n'));
console.log('FAILS', out.filter((x) => x.startsWith('FAIL')).length, 'of', out.length);
await b.close(); process.exit(0);
