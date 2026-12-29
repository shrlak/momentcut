// Walk all 134 screens of design/screens.json in the React build: reach each one, check it is there, screenshot,
// and run the fit probe (/tmp/fit-test/probe.js) on it.
// node walk134.mjs <w>x<h> [ko|en] [--mobile 0|1] [--only id,id] [--fit-only]   → /tmp/react-rw/walk134/<tag>.json
import { startPeer, browser, page, seed, sleep, NEXT_URL } from './h.mjs';
import { seedMarket } from './env.mjs';
import fs from 'node:fs';
const A = process.argv.slice(2);
const [W, H] = (A[0] || '393x852').split('x').map(Number);
const LANG = A[1] === 'en' ? 'en' : 'ko';
const arg = (k, d) => { const i = A.indexOf(k); return i >= 0 ? A[i + 1] : d; };
const MOBILE = arg('--mobile', W < 1100 ? '1' : '0') === '1';
const ONLY = arg('--only', '') ? arg('--only', '').split(',') : null;
const TAG = `${W}x${H}-${LANG}`;
const OUT = '/tmp/react-rw/walk134/'; const SH = OUT + 'shots/' + TAG + '/'; fs.mkdirSync(SH, { recursive: true });
const PROBE = fs.readFileSync(fs.existsSync('/tmp/react-rw/integ/probe-react.js') ? '/tmp/react-rw/integ/probe-react.js' : '/tmp/fit-test/probe.js', 'utf8');
const SCREENS = JSON.parse(fs.readFileSync('/mnt/project-files/christmas-4cut/design/screens.json', 'utf8'));
await startPeer(); seed(); try { await seedMarket(); } catch (e) { console.error('seedMarket', e.message); }
const b = await browser();
const res = [];
const cache = {};
async function pg(kind) {   // demo = 프로, fresh = 무료, out = 로그인 전
  if (cache[kind]) return cache[kind];
  const p = await page(b, { w: W, h: H, mobile: MOBILE, lang: LANG, uid: kind === 'fresh' ? 'fresh' : 'demo', signedOut: kind === 'out' });
  p.setDefaultTimeout(5000);
  await p.goto(NEXT_URL + '?demo#/'); await p.waitForFunction(() => window.MC && MC._ready, null, { timeout: 20000 }); await sleep(900);
  cache[kind] = p; return p;
}
const nav = async (p, h) => { await p.evaluate((h) => { location.hash = h; }, h); await sleep(700); };
const txt = (p) => p.evaluate(() => document.body.innerText);
const dlgTxt = (p) => p.evaluate(() => [...document.querySelectorAll('[role=dialog],[role=alertdialog],dialog[open],[aria-modal=true]')].filter((d) => d.getBoundingClientRect().width > 0).map((d) => d.innerText).join('\n'));
const has = async (p, re) => re.test(await txt(p));
const click = async (p, re, scope = 'button') => { const ok = await p.evaluate(([src, fl, sc]) => { const re = new RegExp(src, fl); const el = [...document.querySelectorAll(sc)].reverse().find((b) => b.getBoundingClientRect().width > 0 && (re.test((b.getAttribute('aria-label') || '').trim()) || re.test(b.textContent.trim()))); if (el) { el.click(); return true; } return false; }, [re.source, re.flags, scope]); await sleep(450); return ok; };
async function closeAll(p) {
  for (let i = 0; i < 3; i++) { await p.keyboard.press('Escape').catch(() => {}); await sleep(100); }
  await p.evaluate(() => { for (let k = 0; k < 4; k++) { const o = [...document.querySelectorAll('[role=dialog],dialog[open],[aria-modal=true]')].filter((e) => e.getBoundingClientRect().width > 0); if (!o.length) break; const top = o[o.length - 1]; const x = [...top.querySelectorAll('button')].find((b) => /^(닫기|close|취소|cancel|나중에|×|✕)$/i.test((b.getAttribute('aria-label') || b.textContent || '').trim())); if (x) x.click(); else break; } }).catch(() => {});
  await sleep(200);
}
async function shots(p, n = 8) {   // synthetic shots → 사진 고르기 (as the live fit test does)
  await p.evaluate((n) => { try { MC.cancelShooting(); } catch (e) {} const cols = ['#e9b7b7', '#b7cbe9', '#bfe3c6', '#f2dba6', '#d7c2ea', '#f5c6a5', '#c2e0e6', '#e6d0c2', '#ccc', '#bbb', '#aaa', '#999'];
    MC.state.shots.length = 0; for (let k = 0; k < n; k++) { const c = document.createElement('canvas'); c.width = 640; c.height = 480; const g = c.getContext('2d'); g.fillStyle = cols[k % 12]; g.fillRect(0, 0, 640, 480); g.fillStyle = 'rgba(255,255,255,.6)'; g.beginPath(); g.arc(320, 200, 90, 0, 7); g.fill(); MC.state.shots.push(c); }
    MC.state.selected = []; MC.goSelect(); }, n); await sleep(800);
}
async function editor(p) { if (!(await p.evaluate(() => MC.state.shots.length >= 8))) await shots(p); await p.evaluate(() => { MC.state.selected = [0, 1, 2, 3]; MC.goEditor(); }); await sleep(1100); }
async function edTab(p, re) { await editor(p); await p.evaluate(() => { const b = [...document.querySelectorAll('[role=tab]')][0]; b && b.click(); }); await sleep(200); return click(p, re, '[role=tab]'); }
async function edMore(p) { await editor(p); await click(p, /저장 · 공유 더 보기|More save/); await sleep(300); }
async function moreMaker(p, re) { await edMore(p); await click(p, /더 만들기|Make more/); await sleep(400); return click(p, re); }
async function cam(p) { await nav(p, '#/shoot'); await p.waitForFunction(() => document.querySelector('video') && document.querySelector('video').readyState >= 2, null, { timeout: 15000 }).catch(() => {}); await sleep(500); }
async function guest(q) { const g = await page(b, { w: W, h: H, mobile: MOBILE, lang: LANG, signedOut: true }); g.setDefaultTimeout(5000); await g.goto(NEXT_URL + q); await sleep(2600); return g; }
async function studio(p, what) { await nav(p, '#/frames'); await p.evaluate((w) => MC.frameTab.open(w), what); await sleep(1000); }
const setPane = (id) => async (p) => { await nav(p, '#/settings/' + id); return true; };
// every screen: [user, steps, expect]
const S = {
  '01-home': ['demo', (p) => nav(p, '#/'), async (p) => (await p.locator('[data-ed]').count()) === 2],
  '02-header-more': ['demo', async (p) => { await nav(p, '#/'); if (W > 560) return 'wide'; await p.locator('header button[aria-haspopup=menu]').click(); }, async (p) => W > 560 ? 'n/a ≥561 px: 설정 · 전체 화면 are header buttons' : (await p.locator('[role=menu]').count()) === 1],
  '03-account-button': ['demo', async (p) => { await nav(p, '#/'); await p.locator('header button[aria-label^="내 정보"],header button[aria-label^="My"]').click(); await sleep(600); }, (p) => p.evaluate(() => location.hash.startsWith('#/settings/account'))],
  '04-home-signedout': ['out', (p) => nav(p, '#/'), async (p) => (await p.locator('header button[aria-label="로그인"],header button[aria-label="Sign in"]').count()) === 1],
  '05-home-en': ['en', (p) => nav(p, '#/'), (p) => has(p, /Which 4-cut|Everyday|Birthday/)],
  '06-install-help': ['demo', async (p) => { await nav(p, '#/'); await p.evaluate(() => MC.pwa.showInstallHelp()); await sleep(300); }, async (p) => { const r = await p.evaluate(() => [...document.querySelectorAll('[role=dialog]')].some((d) => /홈 화면에 추가하기|Add to Home Screen/.test(d.innerText))); await p.keyboard.press('Escape'); await sleep(200); return r; }],
  '07-toast': ['demo', async (p) => { await nav(p, '#/start'); await p.evaluate(() => MC.toast('사진을 저장했어요')); await sleep(250); }, (p) => p.evaluate(() => [...document.querySelectorAll('[role=status]')].some((x) => /사진을 저장했어요|Photo saved/.test(x.textContent)))],
  '10-intro-basic': ['demo', async (p) => { await nav(p, '#/'); await p.locator('[data-ed=basic]').click(); await sleep(600); }, async (p) => (await p.evaluate(() => location.hash)) === '#/start' && await has(p, /프레임 고르고 시작하기|Pick a frame/)],
  '11-intro-bday': ['demo', async (p) => { await nav(p, '#/'); await p.locator('[data-ed=bday]').click(); await sleep(600); }, async (p) => (await p.evaluate(() => MC.state.edition)) === 'bday'],
  '12-framepick': ['demo', async (p) => { await nav(p, '#/'); await p.locator('[data-ed=basic]').click(); await sleep(400); await click(p, /프레임 고르고 시작하기|Pick a frame/); }, (p) => has(p, /어떤 프레임으로 찍을까요|Which frame will/)],
  '13-framepick-wide': ['demo', async (p) => { await nav(p, '#/frame'); await click(p, /^\s*(가로|Horizontal|Landscape|Wide)\s*$/); }, (p) => p.evaluate(() => MC.state.cfg.layout === 'wide')],
  '14-framepick-square': ['demo', async (p) => { await nav(p, '#/frame'); await click(p, /^\s*(사각형|Square)\s*$/); }, (p) => p.evaluate(() => MC.state.cfg.layout === 'square')],
  '15-framepick-6': ['demo', async (p) => { await nav(p, '#/frame'); await click(p, /^\s*6(컷| cuts)\s*$/); }, (p) => p.evaluate(() => MC.photoCount() === 6)],
  '16-framepick-9': ['demo', async (p) => { await nav(p, '#/frame'); await click(p, /^\s*9(컷| cuts)\s*$/); }, (p) => p.evaluate(() => MC.photoCount() === 9)],
  '17-framepick-color': ['demo', async (p) => { await nav(p, '#/frame'); await click(p, /^\s*4(컷| cuts)\s*$/); await click(p, /^\s*(세로|Portrait|Strip)\s*$/); await click(p, /클라렛|Claret/); }, (p) => p.evaluate(() => /claret/.test(MC.state.cfg.preset))],
  '18-framepick-bday': ['demo', async (p) => { await nav(p, '#/'); await p.locator('[data-ed=bday]').click(); await sleep(300); await nav(p, '#/frame'); }, async (p) => (await p.evaluate(() => MC.state.edition)) === 'bday' && await has(p, /어떤 프레임|Which frame/)],
  '20-camera': ['demo', async (p) => { await nav(p, '#/'); await p.locator('[data-ed=basic]').click(); await sleep(300); await cam(p); }, (p) => p.evaluate(() => !!document.querySelector('video#video') && [...document.querySelectorAll('button')].some((b) => /촬영 시작|Start shooting/.test(b.textContent)))],
  '21-camera-options': ['demo', async (p) => { await cam(p); await p.getByRole('button', { name: LANG === 'en' ? /Shooting options/ : '촬영 옵션', exact: LANG !== 'en' }).first().click(); await sleep(400); }, async (p) => /거울 모드|Mirror/.test(await dlgTxt(p))],
  '22-camera-countdown': ['demo', async (p) => { await cam(p); await p.evaluate(() => { MC.state.timer = 5; }); await click(p, /촬영 시작|Start shooting/); await sleep(1300); }, (p) => p.evaluate(() => /^[1-5]$/.test(([...document.querySelectorAll('main div')].find((d) => /^[1-5]$/.test(d.textContent.trim()) && d.children.length === 0) || {}).textContent?.trim() || ''))],
  '23-camera-shots': ['demo', async (p) => { await p.keyboard.press('Escape'); await sleep(300); await cam(p); await p.evaluate(() => { MC.state.timer = 0; MC.state.retake = -1; }); await click(p, /촬영 시작|Start shooting/); await sleep(500); for (let i = 0; i < 3; i++) { await p.keyboard.press('Space'); await sleep(700); } }, (p) => p.evaluate(() => MC.state.shots.length >= 2 && document.querySelectorAll('main img').length >= 2)],
  '24-shoot-options': ['demo', async (p) => { await p.keyboard.press('Escape'); await sleep(300); await p.evaluate(() => MC.cancelShooting()); await nav(p, '#/settings/shoot?from=cam'); }, (p) => has(p, /움직이는 네컷|Moving 4-cut/)],
  '25-select': ['demo', (p) => shots(p), (p) => p.evaluate(() => location.hash === '#/select')],
  '26-select-picked': ['demo', async (p) => { await shots(p); await click(p, /앞의 4장|first 4/i); }, (p) => p.evaluate(() => MC.state.selected.length === 4)],
  '30-edit-frame': ['demo', (p) => edTab(p, /^프레임$|^Frame$/), (p) => p.evaluate(() => !!document.querySelector('canvas#out'))],
  '31-edit-bg': ['demo', (p) => edTab(p, /^배경$|^Background$/), (p) => has(p, /내 색으로|My colour/)],
  '32-edit-deco': ['demo', (p) => edTab(p, /^장식$|^Decor/), (p) => has(p, /모서리|Corner/)],
  '33-edit-text': ['demo', (p) => edTab(p, /^글자$|^Text$/), (p) => has(p, /제목 글꼴|Title font/)],
  '34-edit-photo': ['demo', (p) => edTab(p, /^사진$|^Photos?$/), (p) => has(p, /필터|Filter/)],
  '35-edit-sticker': ['demo', (p) => edTab(p, /^스티커$|^Stickers?$/), (p) => has(p, /맨 앞으로|To front/)],
  '35b-edit-sticker-placed': ['demo', async (p) => { await edTab(p, /^스티커$|^Stickers?$/); await click(p, /^(스티커|Stickers?) /, 'button[aria-label]'); }, (p) => p.evaluate(() => MC.state.stickers.length > 0)],
  '36-edit-doodle': ['demo', (p) => edTab(p, /낙서|Doodle/), (p) => has(p, /펜|Pen|형광|지우개|Eraser/)],
  '36b-edit-doodle-drawn': ['demo', async (p) => { await edTab(p, /낙서|Doodle/); const r = await p.evaluate(() => { const c = [...document.querySelectorAll('canvas')].filter((x) => x.id !== 'out' && x.getBoundingClientRect().width > 100).pop() || document.querySelector('#out'); const q = c.getBoundingClientRect(); return [q.left, q.top, q.width, q.height]; }); await p.mouse.move(r[0] + r[2] * .3, r[1] + r[3] * .3); await p.mouse.down(); for (let i = 0; i < 12; i++) await p.mouse.move(r[0] + r[2] * (.3 + i * .03), r[1] + r[3] * (.3 + i * .02)); await p.mouse.up(); await sleep(300); }, (p) => p.evaluate(() => !!(MC.doodle && MC.doodle.count ? MC.doodle.count() : (MC.doodle && MC.doodle.strokes ? MC.doodle.strokes().length : 1)))],
  '37-edit-make': ['demo', async (p) => { await p.keyboard.press('Escape'); await edTab(p, /^만들기$|^Create$/); }, (p) => has(p, /프레임 그림|Frame picture|글자 더 넣기|Add more text/)],
  '38-edit-mine': ['demo', (p) => edTab(p, /^내 프레임$|^My frames$/), (p) => p.evaluate(() => !!document.querySelector('[role=tabpanel]'))],
  '39-edit-more': ['demo', (p) => edMore(p), async (p) => /JPG|PNG/.test(await dlgTxt(p))],
  '40-share-qr': ['demo', async (p) => { await editor(p); await click(p, /QR로 핸드폰에 받기|QR/); await sleep(600); }, async (p) => /핸드폰으로 받기|phone/i.test(await dlgTxt(p))],
  '41-more-makers': ['demo', async (p) => { await edMore(p); await click(p, /더 만들기|Make more/); }, async (p) => /플립북|Flipbook/.test(await dlgTxt(p))],
  '42-motion-gif': ['demo', async (p) => { await edMore(p); await click(p, /움직이는 네컷|Moving/); await sleep(500); }, async (p) => /GIF|움직이는|Moving|영상/.test((await dlgTxt(p)) + (await txt(p)))],
  '43-cards': ['demo', (p) => moreMaker(p, /카드|card/i), async (p) => /엽서|카드|Postcard|card/i.test(await dlgTxt(p))],
  '44-flipbook': ['demo', (p) => moreMaker(p, /플립북|Flipbook/), async (p) => /플립북|Flipbook/.test(await dlgTxt(p))],
  '45-message-voice': ['demo', async (p) => { await editor(p); await p.evaluate(() => MC.message.open('voice')); await sleep(600); }, async (p) => /목소리|voice/i.test(await dlgTxt(p))],
  '46-message-video': ['demo', async (p) => { await closeAll(p); await editor(p); await p.evaluate(() => MC.message.open('video')); await sleep(600); }, async (p) => /영상 편지|video/i.test(await dlgTxt(p))],
  '47-gift-make': ['demo', async (p) => { await edMore(p); await click(p, /선물 링크 만들기|gift link/i); await sleep(500); }, async (p) => /긁어서|Scratch/.test(await dlgTxt(p))],
  '48-capsule-make': ['demo', async (p) => { await edMore(p); await click(p, /1년 뒤에 다시 찍기|in a year/i); await sleep(500); }, async (p) => /1년 뒤|in a year|year/i.test(await dlgTxt(p))],
  '49-tilt': ['demo', (p) => moreMaker(p, /입체 보기|3D/), async (p) => /입체|3D/.test(await dlgTxt(p))],
  '50-outfit': ['demo', (p) => moreMaker(p, /옷 색|outfit/i), async (p) => /옷|outfit/i.test(await dlgTxt(p))],
  '51-stamp': ['demo', (p) => moreMaker(p, /날짜·날씨 도장|stamp/i), async (p) => /도장|stamp/i.test(await dlgTxt(p))],
  '52-pet': ['demo', async (p) => { await closeAll(p); await nav(p, '#/together'); await click(p, /반려동물과 찍기|pet/i); await sleep(500); }, async (p) => /반려동물|pet/i.test(await dlgTxt(p))],
  '53-remote-host': ['demo', async (p) => { await closeAll(p); await cam(p); await click(p, /폰으로 셔터|phone as shutter|Phone shutter/i); await sleep(1200); }, async (p) => /리모컨|remote|QR/i.test(await dlgTxt(p))],
  '54-paywall-watermark': ['fresh', async (p) => { await editor(p); await edMore(p); await click(p, /워터마크 없애기|watermark/i); await sleep(700); }, async (p) => /요금제|plan|Plans/i.test(await dlgTxt(p))],
  '55-edit-free': ['fresh', async (p) => { await closeAll(p); await editor(p); }, (p) => p.evaluate(() => !!document.querySelector('canvas#out') && !MC.billing.noMark())],
  '60-gallery-empty': ['fresh', (p) => nav(p, '#/gallery'), (p) => has(p, /아직|Nothing|No photos|empty/i)],
  '61-gallery': ['demo', async (p) => { await editor(p); await p.evaluate(() => MC.library && MC.library.captureNow && MC.library.captureNow('save')); await sleep(1200); await nav(p, '#/gallery'); await sleep(600); }, (p) => p.evaluate(() => document.querySelectorAll('main img').length > 0)],
  '62-gallery-viewer': ['demo', async (p) => { await nav(p, '#/gallery'); await p.locator('main ul button, main [role=list] button, main button:has(img)').first().click(); await sleep(600); }, async (p) => /지우기|Delete/.test(await dlgTxt(p))],
  '63-our-album': ['demo', async (p) => { await closeAll(p); await p.evaluate(() => MC.ourAlbum.open()); await sleep(600); }, async (p) => /우리 앨범|album/i.test(await dlgTxt(p))],
  '63b-our-album-book': ['demo', async (p) => { await closeAll(p); await p.evaluate(() => { const g = MC.ourAlbum.create('우리', '💕'); const it = (window.__libItems || null); MC.library.list().then((l) => { if (l && l[0]) MC.ourAlbum.tag(l[0].id, g, true); MC.ourAlbum.openBook(g); }); }); await sleep(900); }, async (p) => /PDF|긴 이미지|long image/i.test(await dlgTxt(p))],
  '64-album-tag': ['demo', async (p) => { await closeAll(p); const id = await p.evaluate(async () => { const l = await MC.library.list(); return l && l[0] && l[0].id; }); await p.evaluate((id) => MC.ourAlbum.tagDialog(id), id); await sleep(600); }, async (p) => /앨범|album/i.test(await dlgTxt(p))],
  '70-together': ['demo', async (p) => { await closeAll(p); await nav(p, '#/together'); }, (p) => has(p, /멀리 있는 친구와|faraway friend/i)],
  '70b-together-free': ['fresh', async (p) => { await closeAll(p); await nav(p, '#/together'); }, async (p) => !(await has(p, /멀리 있는 친구와 같이 찍기/)) && await has(p, /행사|Event/)],
  '70c-together-signedout': ['out', (p) => nav(p, '#/together'), async (p) => !(await has(p, /PIN으로 잠그고/))],
  '71-duo': ['demo', async (p) => { await nav(p, '#/together'); await p.evaluate(() => MC.duo.open()); await sleep(600); }, async (p) => /같이 찍기|with a friend/i.test(await dlgTxt(p))],
  '71a-duo-host': ['demo', async (p) => { await closeAll(p); await nav(p, '#/together'); await p.evaluate(() => MC.duo.open()); await sleep(500); await click(p, /^방 만들기|^Create a room/i); await sleep(1800); }, async (p) => /\d{6}|코드|code/i.test(await dlgTxt(p))],
  '71b-duo-join': ['demo', async (p) => { await closeAll(p); await p.evaluate(() => { try { MC.duo.end(); } catch (e) {} MC.duo.open(); }); await sleep(500); await click(p, /코드 입력|코드로|Enter a code|code/i); await sleep(500); }, (p) => p.evaluate(() => !!document.querySelector('[role=dialog] input'))],
  '72-relay': ['demo', async (p) => { await closeAll(p); await p.evaluate(() => { try { MC.duo.end(); } catch (e) {} MC.relay.open(); }); await sleep(800); }, (p) => has(p, /릴레이|Relay/)],
  '73-remote': ['demo', async (p) => { await closeAll(p); await nav(p, '#/together'); await click(p, /폰을 리모컨으로|remote/i); await sleep(800); }, async (p) => /리모컨|remote/i.test((await dlgTxt(p)) + (await txt(p)))],
  '74-guest-phones': ['demo', async (p) => { await closeAll(p); await nav(p, '#/together'); await p.evaluate(() => MC.gallery.open()); await sleep(1500); }, (p) => has(p, /손님|guest/i)],
  '75-event-mode': ['demo', async (p) => { await closeAll(p); await nav(p, '#/start'); await p.evaluate(() => MC.event.open()); await sleep(600); }, (p) => p.evaluate(() => !!document.querySelector('#mcevP1'))],
  '76-eventkit': ['demo', async (p) => { await closeAll(p); await nav(p, '#/eventkit'); }, (p) => has(p, /행사|event/i)],
  '77-pose-mission': ['demo', async (p) => { await nav(p, '#/together'); await click(p, /포즈 미션|Pose mission/i); await sleep(600); }, (p) => p.evaluate(() => !!(MC.pose && MC.pose.P && MC.pose.P().mission) || /settings\/shoot|start/.test(location.hash))],
  '78-pet-mode': ['demo', async (p) => { await closeAll(p); await nav(p, '#/together'); await click(p, /반려동물과 찍기|pet/i); await sleep(500); }, async (p) => /반려동물|pet/i.test(await dlgTxt(p))],
  '80-guest-get': ['guest:?get=testpeer0000&ed=basic', null, (p) => has(p, /받|연결|Receiv|connect/i)],
  '81-guest-join': ['guest:?join=testpeer0001&ed=basic', null, (p) => has(p, /행사 갤러리|event gallery/i)],
  '82-guest-remote': ['guest:?remote=123456', null, (p) => has(p, /리모컨|remote/i)],
  '83-guest-duo': ['guest:?duo=123456', null, (p) => has(p, /같이 찍|together|친구|friend/i)],
  '84-guest-relay': ['guest:?relay=AAAAAAAAAAAAAAAAAAAAAA', null, (p) => has(p, /릴레이|Relay/)],
  '85-guest-gift': ['guest:?gift=bad', null, (p) => has(p, /선물|gift/i)],
  '86-guest-msg': ['guest:?msg=bad', null, (p) => has(p, /메시지|message/i)],
  '90-frametab-empty': ['fresh', async (p) => { await closeAll(p); await nav(p, '#/frames'); }, (p) => has(p, /지금 테마로 만들기|current theme/i)],
  '91-frame-editor': ['demo', async (p) => { await closeAll(p); await nav(p, '#/frames'); await click(p, /지금 테마로 만들기|current theme/i); await sleep(900); }, (p) => p.evaluate(() => location.hash === '#/frames/studio')],
  '91b-frame-editor-1': ['demo', async (p) => { await p.evaluate(() => MC.frameTab._t.setGroup('bg')); await sleep(300); }, (p) => p.evaluate(() => MC.frameTab._t.E.group === 'bg')],
  '91c-frame-editor-2': ['demo', async (p) => { await p.evaluate(() => MC.frameTab._t.setGroup('slot')); await sleep(300); }, (p) => p.evaluate(() => MC.frameTab._t.E.group === 'slot')],
  '91d-frame-editor-3': ['demo', async (p) => { await p.evaluate(() => MC.frameTab._t.setGroup('text')); await sleep(300); }, (p) => p.evaluate(() => MC.frameTab._t.E.group === 'text')],
  '91e-frame-editor-4': ['demo', async (p) => { await p.evaluate(() => MC.frameTab._t.setGroup('sticker')); await sleep(300); }, (p) => p.evaluate(() => MC.frameTab._t.E.group === 'sticker')],
  '91f-frame-editor-5': ['demo', async (p) => { await p.evaluate(() => MC.frameTab._t.setGroup('logo')); await sleep(300); }, (p) => p.evaluate(() => MC.frameTab._t.E.group === 'logo')],
  '91g-frame-editor-6': ['demo', async (p) => { await p.evaluate(() => MC.frameTab._t.setGroup('art')); await sleep(300); }, (p) => p.evaluate(() => MC.frameTab._t.E.group === 'art')],
  '92-frame-layers': ['demo', async (p) => { if (await p.evaluate(() => !!document.getElementById('ftLayT'))) return; await p.locator('button[aria-label="레이어"],button[aria-label="Layers"]').first().click(); await sleep(400); }, (p) => p.evaluate(() => !!document.getElementById('ftLayT'))],
  '93-frame-blank': ['demo', async (p) => { await p.evaluate(() => { MC.frameTab._t.leave && 0; }); await studio(p, 'blank'); }, (p) => p.evaluate(() => location.hash === '#/frames/studio')],
  '94-frametab-mine': ['demo', async (p) => { await p.evaluate(() => { const S = MC._studio; S.addFrame({ id: 'wk1', name: '우리 프레임', at: Date.now(), cfg: S.sanitizeCfg(JSON.parse(JSON.stringify(MC.state.cfg))) }); try { MC.frameTab._t.E && (MC.frameTab._t.E.dirty = false); } catch (e) {} }); await p.goto('about:blank'); await p.goto(NEXT_URL + '?demo#/frames'); await p.waitForFunction(() => window.MC && MC._ready && MC._studio); await sleep(1200); await closeAll(p); }, (p) => has(p, /우리 프레임/)],
  '95-frame-menu': ['demo', async (p) => { await p.locator('main button[aria-haspopup], main button[aria-label*="⋯"], main button[aria-label*="메뉴"], main button[aria-label*="더 보기"]').first().click(); await sleep(400); }, (p) => has(p, /이름 바꾸기|Rename/)],
  '95b-frame-buy': ['fresh', async (p) => { await closeAll(p); await p.evaluate(() => { MC.billing.frames.left = () => 0; }); await studio(p, 'new'); await p.evaluate(() => MC.frameTab._t.save()); await sleep(900); }, (p) => p.evaluate(() => !!document.getElementById('mcpw') || /4,900|4\.99/.test(document.body.innerText))],
  '96-share-code': ['demo', async (p) => { await closeAll(p); await nav(p, '#/frames'); await click(p, /^\s*공유 코드\s*$|Share code/i); await sleep(500); }, async (p) => /공유 코드|share code/i.test(await dlgTxt(p))],
  '97-market': ['demo', async (p) => { await closeAll(p); await nav(p, '#/market'); await sleep(1200); }, (p) => has(p, /공식 프레임|Official/)],
  '98-market-item': ['demo', async (p) => { await nav(p, '#/market'); await sleep(800); await p.locator('main ul button[aria-label*="Moment"], main ul button[aria-label*="무료"]').last().click(); await sleep(900); }, async (p) => /리뷰|review|Moment/i.test(await dlgTxt(p))],
  '98b-market-official': ['demo', async (p) => { await closeAll(p); await p.locator('section ul button').first().click(); await sleep(900); }, async (p) => /공식|Official|무료|Free/i.test(await dlgTxt(p))],
  '99-market-buy': ['demo', async (p) => { await closeAll(p); await nav(p, '#/market'); await sleep(700); const ok = await p.evaluate(() => { const b = [...document.querySelectorAll('main ul button[aria-label]')].find((x) => /1 Moment/.test(x.getAttribute('aria-label')) && !/민지/.test(x.getAttribute('aria-label'))); if (b) b.click(); return !!b; }); await sleep(900); await click(p, /사기|Buy|1 Moment로/i); await sleep(600); }, async (p) => /Moment/.test(await dlgTxt(p))],
  '100-market-upload': ['demo', async (p) => { await closeAll(p); await p.evaluate(() => MC.market.openUpload()); await sleep(1200); }, async (p) => /올리기|Upload|List|가격|price/i.test(await dlgTxt(p))],
  '101-market-owned': ['demo', async (p) => { await closeAll(p); await nav(p, '#/market'); await click(p, /^\s*(받은 프레임|Downloaded frames)/i); await sleep(900); }, (p) => p.evaluate(() => [...document.querySelectorAll('button[aria-pressed=true]')].some((b) => /받은 프레임|Downloaded/i.test(b.textContent)))],
  '102-market-seller-terms': ['fresh', async (p) => { await closeAll(p); await p.evaluate(() => { const S = MC._studio; S.addFrame({ id: 'wkf', name: '내 첫 프레임', at: Date.now(), cfg: S.sanitizeCfg(JSON.parse(JSON.stringify(MC.state.cfg))) }); }); await p.evaluate(() => MC.market.openUpload()); await sleep(1300); }, async (p) => /판매자|seller|약관|terms/i.test(await dlgTxt(p))],
  '110-settings': ['demo', async (p) => { await closeAll(p); await nav(p, '#/settings'); }, async (p) => await has(p, /계정|Account/) && await has(p, /언어|Language/)],
  '111-set-pricing': ['demo', setPane('pricing'), (p) => has(p, /베이직|Basic/)],
  '112-set-event': ['demo', setPane('event'), (p) => has(p, /행사 모드|Event mode/)],
  '113-set-x10': ['demo', setPane('message'), (p) => has(p, /사진 속 메시지|message/i)],
  '114-set-x12': ['demo', setPane('gift'), (p) => has(p, /선물|gift/i)],
  '115-set-x13': ['demo', setPane('capsule'), (p) => has(p, /타임캡슐|capsule/i)],
  '116-set-save': ['demo', setPane('save'), (p) => has(p, /PNG/)],
  '117-set-sound': ['demo', setPane('sound'), (p) => has(p, /카운트다운|countdown/i)],
  '118-set-x11': ['demo', setPane('stamp'), (p) => p.evaluate(() => document.querySelectorAll('main input').length > 0)],
  '119-set-x9': ['demo', setPane('lang'), (p) => has(p, /English/)],
  '120-set-data': ['demo', setPane('data'), (p) => has(p, /데이터|data/i)],
  '121-set-app': ['demo', setPane('app'), (p) => has(p, /이 브라우저에서는 설치 메뉴가 없어요|앱으로 설치|This browser has no install menu|Install as app/)],
  '122-set-info': ['demo', setPane('info'), (p) => has(p, /이용약관|Terms/)],
  '130-acct-profile': ['demo', (p) => nav(p, '#/settings/account'), (p) => has(p, /민지/)],
  '131-acct-profile-empty': ['fresh', (p) => nav(p, '#/settings/account'), (p) => p.evaluate(() => document.querySelectorAll('main input:not([disabled])').length >= 3)],
  '132-lock-confirm': ['fresh', async (p) => { await nav(p, '#/settings/account'); const i = p.locator('main input[type=text]:not([disabled])').first(); await i.fill('테스트'); await click(p, /^\s*저장\s*$|^\s*Save\s*$/); await sleep(600); }, async (p) => /한 번 저장하면|can't be changed|Once saved/i.test(await dlgTxt(p))],
  '133-country-select': ['fresh', async (p) => { await closeAll(p); await nav(p, '#/settings/account'); }, (p) => p.evaluate(() => [...document.querySelectorAll('main select')].some((s) => s.options.length > 150))],
  '134-acct-wallet': ['demo', (p) => nav(p, '#/settings/account?v=wallet'), (p) => has(p, /Moments/)],
  '135-acct-perks': ['demo', (p) => nav(p, '#/settings/account?v=perks'), (p) => has(p, /초대|Invite|프로모|promo/i)],
  '136-acct-owned': ['demo', (p) => nav(p, '#/settings/account?v=owned'), (p) => p.evaluate(() => /v=owned/.test(location.hash))],
  '137-acct-sales': ['demo', (p) => nav(p, '#/settings/account?v=sales'), (p) => has(p, /판매|Sales/)],
  '138-consent-sheet': ['demo', async (p) => { p.evaluate(() => { MC.account.askConsent(); }); await sleep(800); }, async (p) => /소식 받기|news|offers/i.test(await dlgTxt(p))],
  '139-login-sheet': ['out', async (p) => { await nav(p, '#/'); await p.locator('header button[aria-label="로그인"],header button[aria-label="Sign in"]').click(); await sleep(600); }, (p) => has(p, /Google/)],
  '139b-set-account-signedout': ['out', async (p) => { await closeAll(p); await nav(p, '#/settings/account'); }, (p) => has(p, /로그인|Sign in/)],
  '139c-auth-me': ['demo', async (p) => { await closeAll(p); await p.evaluate(() => MC.auth.open()); await sleep(600); }, (p) => has(p, /로그아웃|Sign out|Log out/)],
  '143-delete-account': ['demo', async (p) => { await click(p, /계정 삭제|Delete account/i); await sleep(500); }, (p) => has(p, /삭제|delete/i)],
  '140-paywall': ['fresh', async (p) => { await closeAll(p); await nav(p, '#/start'); p.evaluate(() => MC.requirePro('duo')); await sleep(800); }, async (p) => /요금제|Plans|plan/i.test(await dlgTxt(p))],
  '141-pricing-sheet': ['fresh', async (p) => { await closeAll(p); await nav(p, '#/settings/pricing'); }, (p) => has(p, /프로|Pro/)],
  '142-eu-waiver': ['eu', async (p) => { await nav(p, '#/settings/pricing'); await sleep(800); await click(p, /구독하기|구매하기|Subscribe|Buy/i); await sleep(800); }, async (p) => /14일|14 days|withdraw/i.test(await dlgTxt(p))],
  '144-set-pricing-free': ['fresh', (p) => nav(p, '#/settings/pricing'), (p) => has(p, /무료|Free/)],
  '150-page-about': ['demo', (p) => nav(p, '#/settings/info'), (p) => p.evaluate(() => !!document.querySelector('a[href$="about.html"]'))],
  '151-page-photos': ['demo', (p) => nav(p, '#/settings/info'), (p) => p.evaluate(() => !!document.querySelector('a[href$="photos.html"]'))],
  '152-page-pricing': ['demo', (p) => nav(p, '#/settings/pricing'), async () => 'n/a in React: pricing.html stays the live static page'],
  '153-page-privacy': ['demo', (p) => nav(p, '#/settings/info'), (p) => p.evaluate(() => !!document.querySelector('a[href$="privacy.html"]'))],
  '154-page-terms': ['demo', (p) => nav(p, '#/settings/info'), (p) => p.evaluate(() => !!document.querySelector('a[href$="terms.html"]'))],
  '155-page-support': ['demo', (p) => nav(p, '#/settings/info'), (p) => p.evaluate(() => !!document.querySelector('a[href$="support.html"]'))],
};
const FIT_PAGE = (id) => !/^15\d-page/.test(id);
const RECYCLE = new Set(['20-camera', '30-edit-frame', '60-gallery-empty', '70-together', '90-frametab-empty', '97-market', '110-settings', '130-acct-profile']);
for (const sc of SCREENS) {
  const id = sc.id; if (ONLY && !ONLY.includes(id)) continue;
  if (RECYCLE.has(id)) for (const k of Object.keys(cache)) { try { await cache[k].context().close(); } catch (e) { /* */ } delete cache[k]; }
  const def = S[id]; if (!def) { res.push({ id, reached: false, note: 'no step written' }); continue; }
  const [who, steps, expect] = def;
  let p, note = '', reached = false, probe = null, own = false;
  try {
    if (who.startsWith('guest:')) { p = await guest(who.slice(6)); own = true; }
    else if (who === 'en') { p = await page(b, { w: W, h: H, mobile: MOBILE, lang: 'en' }); await p.goto(NEXT_URL + '?lang=en#/'); await p.waitForFunction(() => window.MC && MC._ready); await sleep(800); own = true; }
    else if (who === 'eu') { p = await page(b, { w: W, h: H, mobile: MOBILE, lang: LANG, uid: 'fresh' }); await p.addInitScript(() => localStorage.setItem('mc_test_currency', 'EUR')); await p.goto(NEXT_URL + '#/'); await p.waitForFunction(() => window.MC && MC._ready); await sleep(800); own = true; }
    else p = await pg(who);
    const e0 = p.errs.length;
    if (steps) await Promise.race([steps(p), sleep(20000).then(() => { throw new Error('steps timeout'); })]);
    await sleep(350);
    const r = await expect(p);
    if (typeof r === 'string') { note = r; reached = /^n\/a/.test(r) ? 'n/a' : false; } else reached = !!r;
    await p.screenshot({ path: SH + id + '.jpg', type: 'jpeg', quality: 55 }).catch(() => {});
    if (FIT_PAGE(id)) { await p.addScriptTag({ content: PROBE }).catch(() => {}); probe = await p.evaluate(() => window.__fitProbe({ fit: false })).catch((e) => ({ problems: [{ kind: 'probe-error', msg: e.message }] })); }
    const errs = p.errs.slice(e0); if (errs.length) note += (note ? ' | ' : '') + 'console: ' + errs.join(' / ').slice(0, 300);
    if (!own && /^(39|4[0-9]|5[0-3]|6[2-4]|7[1-5]|98|99|100|102|132|138|139|140|142|143|95)/.test(id)) await closeAll(p);
  } catch (e) { note += 'ERR ' + String(e.message).split('\n')[0].slice(0, 160); try { await p.screenshot({ path: SH + id + '.jpg', type: 'jpeg', quality: 55 }); } catch (x) { /* */ } }
  if (own && p) await p.close().catch(() => {});
  res.push({ id, title: sc.title_ko, reached, note, problems: probe ? probe.problems : [] });
  console.log((reached === true ? 'OK  ' : reached === 'n/a' ? 'N/A ' : 'MISS') + ' ' + id + (note ? '  — ' + note : '') + (probe && probe.problems.length ? '  [fit ' + probe.problems.length + ': ' + probe.problems.slice(0, 3).map((x) => x.kind + ' ' + x.el + ' ' + x.msg).join(' ; ') + ']' : ''));
}
const misses = new Set(); for (const k of Object.keys(cache)) { try { (await cache[k].evaluate(() => (window.MCI18N ? MCI18N.misses() : []))).filter((x) => /[가-힣]/.test(x)).forEach((x) => misses.add(x)); } catch (e) { /* */ } }
if (LANG === 'en') { fs.writeFileSync(OUT + TAG + '-misses.json', JSON.stringify([...misses], null, 1)); console.log('I18N_MISSES', misses.size); }
fs.writeFileSync(OUT + TAG + '.json', JSON.stringify(res, null, 1));
const n = (f) => res.filter(f).length;
console.log(`SUMMARY ${TAG}: reached ${n((r) => r.reached === true)} / n/a ${n((r) => r.reached === 'n/a')} / missed ${n((r) => r.reached === false)} of ${res.length}; fit problems ${res.reduce((a, r) => a + r.problems.length, 0)}`);
await b.close(); process.exit(0);
