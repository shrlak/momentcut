// The website screens that go into the Figma file, in the order of ../../screens.json:
//   id: [who is signed in, what to do after the page is open, { q: address, only: 'phone' }]
// `p` is the page with the helpers below; a step may use everything the site itself offers on window.MC.
const js = (p, fn, a) => p.evaluate(fn, a), wait = (p, ms = 500) => p.waitForTimeout(ms);
// taps the last visible button (or `sel`) whose words match
export async function tap(p, re, sel = 'button') {
  const ok = await js(p, ([s, sel]) => { const re = new RegExp(s), e = [...document.querySelectorAll(sel)].reverse().find((b) => b.getClientRects().length && (re.test((b.getAttribute('aria-label') || '').trim()) || re.test(b.textContent.trim()))); e?.click(); return !!e; }, [re.source, sel]);
  if (!ok) throw new Error('no button ' + re); await wait(p);
}
const home = (p) => p.waitForFunction(() => document.querySelector('.edcards').offsetHeight > 0, null, { timeout: 9000 }).then(() => wait(p, 700));
const start = async (p, ed = 'basic') => { if (await js(p, () => MC.onScreen('s-intro'))) return; await home(p); await js(p, (e) => document.querySelector(`.edcard.${e}`).click(), ed); await wait(p, 600); };
const shots = (p, n = 8) => js(p, async (n) => {
  const pics = await Promise.all([...Array(n)].map(async (_, i) => { const im = new Image(); im.src = `design/source/assets/photos/photo-${i % 8 + 1}.jpg`; await im.decode(); const c = document.createElement('canvas'); c.width = 960; c.height = 720; c.getContext('2d').drawImage(im, 0, 0); return c; }));
  MC.state.shots.length = 0; MC.state.shots.push(...pics); MC.state.selected = []; MC.goSelect();
}, n).then(() => wait(p, 700));
const cam = async (p) => { await start(p); await js(p, () => MC.openCamera(false)); await p.waitForFunction(() => document.querySelector('#video').readyState >= 2, null, { timeout: 9000 }); await wait(p, 900); };
const edit = async (p, tab) => { await start(p); await shots(p); await js(p, () => { MC.state.selected = [0, 1, 2, 3]; MC.goEditor(); }); await wait(p, 1200); if (tab) { await tap(p, tab, '#tabs button'); await wait(p, 400); } };
// a real round of eight pictures, for what needs the short clips of every shot
const shoot = async (p) => { await cam(p); await js(p, () => { MC.state.timer = 1; MC.shootAll(); }); await p.waitForFunction(() => MC.state.shots.length === 8 && !MC.state.shooting, null, { timeout: 40000 }); await wait(p, 1500); await js(p, () => { MC.state.selected = [0, 1, 2, 3]; MC.goEditor(); }); await wait(p, 1200); };
const more = async (p, re) => { await edit(p); await js(p, () => MC.editorMore.open()); await wait(p); if (re) { await tap(p, re); await wait(p, 900); } };
const tab = (t, after) => async (p) => { await start(p); await js(p, (t) => MC.shell.go(t), t); await wait(p, 900); if (after) { await after(p); await wait(p, 900); } };
const pane = (id) => async (p) => { await start(p); await js(p, (id) => MC.shell.openSettings(id), id); await wait(p, 900); };
const acct = (v) => async (p) => { await start(p); await js(p, (v) => MC.account.open(v), v); await wait(p, 1200); };
// two finished strips in the gallery, made by the site's own editor
const saved = async (p) => {
  await edit(p);
  for (const [pick, preset] of [[[0, 1, 2, 3], 'mc_ivory'], [[4, 5, 6, 7], 'mc_claret'], [[2, 5, 0, 7], 'mc_ink'], [[6, 1, 3, 4], 'mc_sky']]) { await js(p, async ([s, pr]) => { MC.state.selected = s; try { MC.applyPreset(pr); } catch {} MC.clearCacheFor?.(); MC.render(); await MC.library.captureNow('save'); }, [pick, preset]); await wait(p, 700); }
};
const myFrames = async (p) => { await start(p); await js(p, () => { const S = MC._studio; for (const [id, name, preset] of [['w1', '우리 프레임', 'mc_ivory'], ['w2', '100일 기념', 'mc_claret'], ['w3', '여름 바다', 'mc_sky']]) S.addFrame({ id, name, at: Date.now(), cfg: S.sanitizeCfg(JSON.parse(JSON.stringify(MC.cfgFromPreset(preset)))) }); }); await wait(p, 300); };
const studio = (group) => async (p) => { await start(p); await js(p, () => MC.shell.go('frame')); await wait(p); await js(p, () => MC.frameTab.open('new')); await wait(p, 1200); if (group) { await js(p, (g) => MC.frameTab._t.setGroup(g), group); await wait(p); } };
const market = (after) => tab('frame', async (p) => { await js(p, () => MC.market.open()); await wait(p, 1500); if (after) await after(p); });

export default {
  '01-home': ['pro', home],
  '02-header-more': ['pro', async (p) => { await home(p); await js(p, () => document.querySelector('header .mcs-more').click()); await wait(p); }, { only: 'phone' }],
  '04-home-signedout': ['out', home],
  '10-intro-basic': ['pro', start],
  '12-framepick': ['pro', async (p) => { await start(p); await js(p, () => document.querySelector('#startBtn').click()); await wait(p, 900); }],
  '20-camera': ['pro', cam],
  '21-camera-options': ['pro', async (p) => { await cam(p); await tap(p, /^옵션$|촬영 옵션/); }, { only: 'phone' }],
  '23-camera-shots': ['pro', async (p) => { await cam(p); await js(p, () => { MC.state.timer = 3; MC.shootAll(); }); await p.waitForFunction(() => MC.state.shots.length === 3 && document.querySelector('#count').textContent === '3', null, { timeout: 25000 }); }],
  '24-shoot-options': ['pro', async (p) => { await cam(p); await js(p, () => MC.shell.openSettings('shoot', { back: 'cam' })); await wait(p, 900); }],
  '26-select-picked': ['pro', async (p) => { await start(p); await shots(p); await js(p, () => document.querySelector('#qFirst').click()); await wait(p); }],
  '30-edit-frame': ['pro', (p) => edit(p)],
  '31-edit-bg': ['pro', (p) => edit(p, /배경/)],
  '32-edit-deco': ['pro', (p) => edit(p, /장식/)],
  '33-edit-text': ['pro', (p) => edit(p, /글자/)],
  '34-edit-photo': ['pro', (p) => edit(p, /^사진/)],
  '35b-edit-sticker-placed': ['pro', async (p) => { await edit(p, /스티커/); for (const i of [0, 9]) { await js(p, (i) => document.querySelectorAll('#stickers button')[i].click(), i); await wait(p, 300); } }],
  '36b-edit-doodle-drawn': ['pro', async (p) => {
    await edit(p, /낙서/); const r = await js(p, () => { const q = document.querySelector('#out').getBoundingClientRect(); return [q.left, q.top, q.width, q.height]; });
    await p.mouse.move(r[0] + r[2] * .2, r[1] + r[3] * .3); await p.mouse.down(); for (let i = 0; i <= 24; i++) await p.mouse.move(r[0] + r[2] * (.2 + i * .025), r[1] + r[3] * (.3 + Math.sin(i / 2) * .03)); await p.mouse.up(); await wait(p);
  }],
  '37-edit-make': ['pro', (p) => edit(p, /만들기/)],
  '38-edit-mine': ['pro', async (p) => { await myFrames(p); await edit(p, /내 프레임/); }],
  '39-edit-more': ['pro', async (p) => { await edit(p); await tap(p, /더 보기/); }, { only: 'phone' }],
  '40-share-qr': ['pro', async (p) => { await edit(p); await js(p, () => MC.openShare()); await wait(p, 1500); }],
  '41-more-makers': ['pro', (p) => more(p)],
  '42-motion-gif': ['pro', async (p) => { await shoot(p); await js(p, () => MC.motion.open()); await wait(p, 900); }],
  '43-cards': ['pro', async (p) => { await edit(p); await js(p, () => MC.cards.open()); await wait(p, 1200); }],
  '44-flipbook': ['pro', async (p) => { await edit(p); await js(p, () => MC.flipbook.open()); await wait(p, 1200); }],
  '45-message-voice': ['pro', async (p) => { await edit(p); await js(p, () => MC.message.open('voice')); await wait(p, 900); }],
  '47-gift-make': ['pro', async (p) => { await edit(p); await js(p, () => MC.gift.open()); await wait(p, 900); }],
  '51-stamp': ['pro', async (p) => { await edit(p); await js(p, () => MC.stamp2.open()); await wait(p, 900); }],
  '60-gallery-empty': ['free', tab('gallery')],
  '61-gallery': ['pro', async (p) => { await saved(p); await js(p, () => MC.shell.go('gallery')); await wait(p, 1200); }],
  '62-gallery-viewer': ['pro', async (p) => { await saved(p); await js(p, () => MC.shell.go('gallery')); await wait(p, 1200); await js(p, () => document.querySelector('#s-library button:has(img)').click()); await wait(p, 900); }],
  '63-our-album': ['pro', async (p) => { await saved(p); await js(p, async () => { const l = await MC.library.list(); for (const [n, e, k] of [['우리', '💕', 4], ['고등학교 친구들', '🎈', 2]]) { const g = MC.ourAlbum.create(n, e); l.slice(0, k).forEach((i) => MC.ourAlbum.tag(i.id, g, true)); } MC.ourAlbum.open(); }); await wait(p, 1200); }],
  '63b-our-album-book': ['pro', async (p) => { await saved(p); await js(p, async () => { const l = await MC.library.list(), g = MC.ourAlbum.create('우리', '💕'); l.forEach((i) => MC.ourAlbum.tag(i.id, g, true)); MC.ourAlbum.openBook(g); }); await wait(p, 1500); }],
  '70-together': ['pro', tab('together')],
  '71-duo': ['pro', tab('together', (p) => tap(p, /같이 찍기/))],
  '71a-duo-host': ['pro', tab('together', async (p) => { await tap(p, /같이 찍기/); await tap(p, /방 만들기/); await wait(p, 1800); })],
  '72-relay': ['pro', tab('together', (p) => js(p, () => MC.relay.open()))],
  '74-guest-phones': ['pro', tab('together', (p) => js(p, () => MC.gallery.open()).then(() => wait(p, 1500)))],
  '75-event-mode': ['pro', tab('together', (p) => tap(p, /행사 모드/))],
  '76-eventkit': ['pro', tab('together', (p) => js(p, () => MC.eventkit.open()))],
  '80-guest-get': ['out', (p) => wait(p, 1200), { q: '?get=demopeer0000&ed=basic' }],
  '81-guest-join': ['out', (p) => wait(p, 1200), { q: '?join=demopeer0001&ed=basic' }],
  '82-guest-remote': ['out', (p) => wait(p, 1200), { q: '?remote=mc0123456789abcdef0123456789abcdef' }],
  '85-guest-gift': ['out', async (p) => {   // a real gift, made and opened on the local server
    await edit(p); await js(p, () => MC.gift.open()); await wait(p, 900); await js(p, () => { const m = [...document.querySelectorAll('[role=dialog]')].pop(), i = m.querySelector('input'), t = m.querySelector('textarea'); for (const [e, v] of [[i, '준호'], [t, '오늘 정말 즐거웠어! 다음에 또 찍자']]) if (e) { e.value = v; e.dispatchEvent(new Event('input', { bubbles: true })); } });
    await tap(p, /선물 링크 만들기/); const l = await p.waitForSelector('.mcgf-link', { timeout: 9000 }).then((e) => e.textContent()); await js(p, () => { MC.state.shots.length = 0; }); await p.go(l.slice(l.indexOf('?'))); await wait(p, 1500);
  }],
  '90-frametab-empty': ['free', tab('frame')],
  '91-frame-editor': ['pro', studio()],
  '91d-frame-editor-3': ['pro', studio('text')],
  '92-frame-layers': ['pro', async (p) => { await studio('text')(p); if (!(await js(p, () => document.getElementById('ftLayT')?.offsetHeight))) await tap(p, /레이어/); }],
  '94-frametab-mine': ['pro', async (p) => { await myFrames(p); await js(p, () => MC.shell.go('frame')); await wait(p, 1200); }],
  '96-share-code': ['pro', tab('frame', (p) => tap(p, /공유 코드/))],
  '97-market': ['pro', market()],
  '98-market-item': ['pro', market((p) => tap(p, /커플 100일/))],
  '100-market-upload': ['pro', async (p) => { await myFrames(p); await js(p, () => MC.market.openUpload()); await wait(p, 1500); }],
  '110-settings': ['pro', tab('settings')],
  '116-set-save': ['pro', pane('save')],
  '119-set-x9': ['pro', async (p) => { await home(p); await js(p, () => MC.shell.go('settings')); await wait(p); await tap(p, /언어/); await wait(p); }],
  '130-acct-profile': ['pro', acct('profile')],
  '131-acct-profile-empty': ['new', async (p) => { await acct('profile')(p); await tap(p, /건너뛰기/); await wait(p, 600); }],
  '134-acct-wallet': ['pro', acct('wallet')],
  '135-acct-perks': ['pro', acct('perks')],
  '139-login-sheet': ['out', async (p) => { await home(p); await js(p, () => MC.auth.open()); await wait(p, 700); }],
  '143-delete-account': ['pro', async (p) => { await start(p); await js(p, () => MC.shell.openSettings('account')); await wait(p, 900); await tap(p, /계정 관리/); await wait(p); await tap(p, /계정 삭제/, 'button,a'); }],
  '140-paywall': ['free', async (p) => { await start(p); js(p, () => { MC.requirePro('duo'); }); await wait(p, 1500); }],
  '144-set-pricing-free': ['free', pane('pricing')],
  '150-page-about': ['out', (p) => wait(p, 500), { q: 'about.html' }],
  '152-page-pricing': ['out', (p) => wait(p, 1200), { q: 'pricing.html' }],
};
