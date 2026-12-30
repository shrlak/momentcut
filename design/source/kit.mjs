// The parts every screen is made of. A part is a function that returns HTML; its look is in kit.css.
// A screen is { id, name, note, iphone(), ipad(), mac() }; see screens/*.mjs and README.md.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url));
const cache = {};
const own = { strip: '<rect x="7" y="2.75" width="10" height="18.5" rx="1.6"/><path d="M7 7.4h10M7 12h10M7 16.6h10"/>' };
/** An icon. In the app the same places use SF Symbols (names in icons.json). `small` is the size beside text. */
export const icon = (name, small = false) => {
  cache[name] ??= own[name] ?? readFileSync(`${here}icons/${name}.svg`, 'utf8').replace(/<!--[\s\S]*?-->/g, '').replace(/^[\s\S]*?<svg[^>]*>|<\/svg>\s*$/g, '').replace(/\s*\n\s*/g, '');
  return `<svg class="i${small ? ' s' : ''}" viewBox="0 0 24 24" aria-hidden="true">${cache[name]}</svg>`;
};

/* ---------- pictures ---------- */
export const FRAMES = [['ivory', '아이보리'], ['ink', '잉크'], ['claret', '클라렛'], ['sage', '세이지'], ['sky', '스카이'], ['white', '화이트'], ['black', '블랙'], ['blush', '블러시'], ['butter', '버터']];
/** A real strip, drawn by the app's own engine: assets/strips/<name>.png. Give the height, the width follows. */
export const strip = (name, height, cls = 'strip') => `<img class="${cls}" src="assets/strips/${name}.jpg" alt="네컷 사진" style="height:${height}px;width:${Math.round(height * ratioOf(name) * 100) / 100}px">`;
/** width / height of the real picture, read from the JPEG file */
const ratios = {};
export const ratioOf = (name) => {
  if (ratios[name]) return ratios[name];
  const b = readFileSync(`${here}assets/strips/${name}.jpg`);
  for (let i = 2; i < b.length; i += 2 + b.readUInt16BE(i + 2)) if (b[i + 1] >= 0xc0 && b[i + 1] <= 0xc3) return (ratios[name] = b.readUInt16BE(i + 7) / b.readUInt16BE(i + 5));
  throw new Error(`no size in ${name}.jpg`);
};
/** The place and the size of the strip never change between home, editor and finish. `pad`: iPad, upright; `padTask` where more controls stand under it. */
export const STRIP = { iphone: 476, tray: 408, wide: 680, pad: 748, padTask: 640 };
/** The strip in the main way (home, editor, finish), and on a page with more controls. */
export const mainStrip = (dev) => ({ iphone: STRIP.iphone, ipad: STRIP.pad, mac: STRIP.wide })[dev];
export const taskStrip = (dev) => ({ iphone: STRIP.tray, ipad: STRIP.padTask, mac: STRIP.wide })[dev];
export const photo = (n, width, height, cls = 'shot') => `<img class="${cls}" src="assets/photos/${typeof n === 'number' ? `photo-${n}.jpg` : n}" alt="" style="width:${width}px;height:${height}px;object-fit:cover">`;
/** Frames to choose from. `on` is the index of the chosen one. */
export const thumbs = (height, { on = 0, list = FRAMES.map((f) => `strip-${f[0]}`), gap = 10, wrap = false } = {}) => `<div class="thumbs" style="gap:${gap}px${wrap ? ';flex-wrap:wrap' : ''}">${list.map((n, i) => `<button class="cell${i === on ? ' on' : ''}" aria-label="프레임">${strip(n, height, 'thumb')}</button>`).join('')}</div>`;

/* ---------- system bars ---------- */
const SIGNAL = '<svg width="19" height="12.5" viewBox="0 0 19 12.5"><rect y="8" width="3.2" height="4.5" rx=".8"/><rect x="5.2" y="5.6" width="3.2" height="6.9" rx=".8"/><rect x="10.4" y="2.9" width="3.2" height="9.6" rx=".8"/><rect x="15.6" width="3.2" height="12.5" rx=".8"/></svg>';
const WIFI = '<svg width="17" height="12.3" viewBox="0 0 17.14 12.33"><path d="M8.571 2.466c2.487 0 4.879.922 6.682 2.576a.36.36 0 0 0 .486-.004l1.298-1.263a.35.35 0 0 0-.003-.494C12.303-1.094 4.839-1.094.108 3.281a.35.35 0 0 0-.003.494l1.298 1.263c.133.13.35.132.486.004a9.85 9.85 0 0 1 6.682-2.576zm-.003 4.22a5.4 5.4 0 0 1 3.672 1.436c.136.131.35.128.483-.006l1.288-1.323a.37.37 0 0 0-.006-.52 7.93 7.93 0 0 0-10.872 0 .37.37 0 0 0-.005.52l1.287 1.323c.133.134.347.137.483.006a5.4 5.4 0 0 1 3.67-1.436zm2.524 2.794a.39.39 0 0 1-.102.281l-2.177 2.455a.32.32 0 0 1-.483 0L6.154 9.761a.39.39 0 0 1 .01-.557 3.53 3.53 0 0 1 4.815 0c.07.071.111.17.113.276z"/></svg>';
const BATTERY = '<svg width="27" height="13" viewBox="0 0 27.33 13"><rect x=".5" y=".5" width="24" height="12" rx="3.8" fill="none" stroke="currentColor" opacity=".35"/><path d="M26 4.78v4.076a2.21 2.21 0 0 0 0-4.076z" opacity=".4"/><rect x="2" y="2" width="21" height="9" rx="2.5"/></svg>';
export const status = (dev) => dev === 'iphone'
  ? `<header class="status"><span class="clock">9:41</span><i class="island"></i><span class="sys">${SIGNAL}${WIFI}${BATTERY}</span></header>`
  : dev === 'ipad' ? `<header class="status"><span class="clock"><span>9:41</span><span>12월 29일 화요일</span></span><span class="sys">${WIFI}${BATTERY}</span></header>` : '';

export const SECTIONS = [['camera', '촬영'], ['strip', '프레임'], ['images', '갤러리'], ['users-round', '함께'], ['settings', '설정']];
export const TOOLS = [['strip', '프레임'], ['image', '사진'], ['type', '글자'], ['sticker', '스티커'], ['pencil-line', '낙서']];
/** The bar of five on iPhone (bottom, icon and word) and iPad (top centre, words). */
export const tabbar = (dev, items, on) => `<nav class="tabbar glass">${items.map(([i, t], k) => `<button${k === on ? ' class="on"' : ''}>${dev === 'iphone' ? icon(i) : ''}<span>${t}</span></button>`).join('')}</nav>`;
export const sidebar = (items, on) => `<aside class="side"><div class="lights"><i></i><i></i><i></i></div><nav>${items.map(([i, t], k) => `<button${k === on ? ' class="on"' : ''}>${icon(i)}<span>${t}</span></button>`).join('')}</nav></aside>`;

/* ---------- controls ---------- */
/** Round or worded button on glass: `gbtn('x', { label: '닫기' })`, `gbtn('', { text: '완료', prime: true })` */
export const gbtn = (name, { text = '', label = '', prime = false } = {}) => `<button class="gbtn glass${text ? ' txt' : ''}${prime ? ' prime' : ''}"${label ? ` aria-label="${label}"` : ''}>${name ? icon(name) : ''}${text ? `<span>${text}</span>` : ''}</button>`;
export const undo = (canRedo = false) => `<div class="gpair glass"><button aria-label="되돌리기">${icon('undo-2')}</button><button aria-label="다시 하기"${canRedo ? '' : ' class="off"'}>${icon('redo-2')}</button></div>`;
export const primary = (text, kind = '') => `<button class="primary ${kind}"><span>${text}</span></button>`;
export const quiet = (text, name = '') => `<button class="quiet">${name ? icon(name) : ''}<span>${text}</span></button>`;
export const menu = (text) => `<button class="menu"><span>${text}</span>${icon('chevron-down')}</button>`;
/** 2 to 4 values, one is on. */
export const seg = (items, on = 0, full = false) => `<div class="seg${full ? ' full' : ''}">${items.map((t, k) => `<button${k === on ? ' class="on"' : ''}><span>${t}</span></button>`).join('')}</div>`;
export const toggle = (on) => `<span class="toggle${on ? ' on' : ''}"><i></i></span>`;
export const field = (value, hint = '', name = '') => `<div class="field">${name ? icon(name) : ''}<span class="grow${value ? '' : ' hint'}">${value || hint}</span></div>`;
/** A name at the left and its control at the right. */
export const row = (label, control) => `<div class="between" style="min-height:44px;gap:16px"><span>${label}</span>${control}</div>`;
/** A value you set by sliding, 0…1. */
export const slider = (label, v) => `<div class="row" style="gap:16px;height:44px"><span style="width:76px;flex:none">${label}</span><div class="row grow" style="height:28px"><i style="height:6px;border-radius:3px;background:var(--accent);flex:${v} 1 0"></i><i style="width:28px;height:28px;border-radius:14px;background:#fff;box-shadow:0 0 0 .5px rgba(20,20,22,.12),0 2px 6px rgba(20,20,22,.18);flex:none"></i><i style="height:6px;border-radius:3px;background:var(--fill);flex:${1 - v} 1 0"></i></div></div>`;
/** Round colours to choose from. */
export const colours = (list, on = 0) => `<div class="row between">${list.map((c, k) => `<button aria-label="색" style="width:44px;height:44px;justify-content:center;border-radius:22px;border:2px solid ${k === on ? 'var(--accent)' : 'transparent'}"><i style="width:32px;height:32px;border-radius:16px;background:${c};box-shadow:0 0 0 .5px rgba(20,20,22,.2)"></i></button>`).join('')}</div>`;
/** One row: icon, name, second line, value or control at the right, arrow. */
export const li = (text, { name = '', lead = '', sub = '', value = '', control = '', arrow = false, pick = false, on = false, cls = '' } = {}) => `<div class="li${pick ? ' pickable' : ''}${on ? ' on' : ''} ${cls}">${lead}${name ? icon(name) : ''}<span class="txt"><span>${text}</span>${sub ? `<span class="t-small second">${sub}</span>` : ''}</span>${value || arrow ? `<span class="val">${value ? `<span>${value}</span>` : ''}${arrow ? icon('chevron-right') : ''}</span>` : ''}${control}</div>`;
export const group = (title, rows) => `<section class="group">${title ? `<h2 class="name">${title}</h2>` : ''}<div class="list">${rows.join('')}</div></section>`;
export const face = (size, picture = 'person-1-v.png') => `<span class="face" style="width:${size}px;height:${size}px"><img src="assets/photos/${picture}" alt="" style="width:${size * 1.7}px;height:${size * 2.12}px;object-fit:cover;flex:none;margin-top:${size * 0.5}px"></span>`;
export const title = (text, side = '') => `<div class="titleline"><h1 class="t-title">${text}</h1>${side}</div>`;
export const empty = (head, text, action = '') => `<div class="empty"><h2 class="t-head">${head}</h2><p>${text}</p>${action ? primary(action) : ''}</div>`;
export const toast = (text, bottom, name = 'check', width = 200) => `<div class="toast glass" style="bottom:${bottom}px;width:${width}px;margin-left:-${width / 2}px;justify-content:center">${icon(name, true)}<span>${text}</span></div>`;

/* ---------- whole screens ---------- */
/** iPhone: status bar, body, and the bar of five when `tabs` is given. */
export const phone = (body, { tabs = null, items = SECTIONS, film = false, dark = false, over = '' } = {}) => `<div class="screen iphone${film ? ' film' : ''}${dark ? ' dark' : ''}">${status('iphone')}${body}${tabs === null ? '' : tabbar('iphone', items, tabs)}<i class="homebar"></i>${over}</div>`;
/** iPad: the bar stands in the top row between leading and trailing things. */
export const pad = (body, { tabs = null, items = SECTIONS, lead = '', mid = '', trail = '', film = false, dark = false, over = '' } = {}) => `<div class="screen ipad${film ? ' film' : ''}${dark ? ' dark' : ''}">${status('ipad')}<div class="top"><div class="lead">${lead}</div>${tabs === null ? mid : tabbar('ipad', items, tabs)}<div class="trail">${trail}</div></div>${body}<i class="homebar"></i>${over}</div>`;
/** Mac: sidebar at the left, a toolbar row above the content. Without `tabs` there is no sidebar (camera, studio). */
export const mac = (body, { tabs = null, items = SECTIONS, lead = '', trail = '', film = false, dark = false, over = '' } = {}) => `<div class="screen mac${film ? ' film' : ''}${dark ? ' dark' : ''}">${tabs === null ? '' : sidebar(items, tabs)}<div class="main"><div class="top"${tabs === null ? ' style="padding-left:20px"' : ''}><div class="lead">${tabs === null ? '<div class="lights" style="padding:0;margin-right:10px"><i></i><i></i><i></i></div>' : ''}${lead}</div><div class="trail">${trail}</div></div>${body}</div>${over}</div>`;
/** Title left, strip in the middle, controls right. The strip has this place and size on every wide screen. */
export const sheet3 = (a, b, c) => `<main class="sheet3"><section class="a">${a}</section><section class="b">${b}</section><section class="c">${c}</section></main>`;
/** iPad: title (and something beside it), what you look at, and the controls under it. */
export const tall = (head, middle, controls, side = '') => `<main class="tall">${title(head, side)}<div class="b">${middle}</div><div class="c">${controls}</div></main>`;
export const sheet2 = (a, c) => `<main class="sheet2"><section class="a">${a}</section><section class="c">${c}</section></main>`;
/** A sheet over the screen behind it. `width` and `height` are for iPad and Mac; `full` covers an iPhone up to the status bar. */
export const sheet = (dev, { head = '', left = '', right = gbtn('x', { label: '닫기' }), width = 520, height = 560, full = false }, body) => `<div class="dim"></div><section class="over${full ? ' full' : ''}"${dev === 'iphone' ? '' : ` style="width:${width}px;height:${height}px;margin-left:-${width / 2}px;margin-top:-${height / 2}px"`}>${dev === 'iphone' ? '<i class="grab"></i>' : ''}${head || right || left ? `<div class="sheethead"><div>${left}</div><b>${head}</b><div>${right}</div></div>` : ''}${body}</section>`;
/** A question before something that cannot be undone, or that costs money. */
export const ask = (dev, head, text, yes, { risk = false, no = '취소' } = {}) => `<div class="dim"></div><section class="over"${dev === 'iphone' ? '' : ' style="width:400px;margin-left:-200px;margin-top:-130px"'}><div class="ask"><h2 class="t-head">${head}</h2><p class="second">${text}</p></div><div class="col" style="gap:8px">${primary(yes, risk ? 'risk' : '')}${primary(no, 'plain')}</div></section>`;
/** Things in rows of `per`, with one gap. */
export const rows = (items, per, gap, line = gap) => { const out = []; for (let i = 0; i < items.length; i += per) out.push(`<div class="row" style="gap:${gap}px;align-items:flex-start">${items.slice(i, i + per).join('')}</div>`); return `<div class="col" style="gap:${line}px">${out.join('')}</div>`; };
/** A strip with a name (and a second line) under it, for lists of frames and for albums. */
export const named = (name, height, text, sub = '', { on = false, width = 0 } = {}) => `<div class="col" style="gap:8px;flex:none${width ? `;width:${width}px` : ''}"><button class="cell${on ? ' on' : ''}" style="padding:0;border:0;align-self:flex-start">${strip(name, height, 'thumb')}</button><div class="col"><span class="t-label" style="white-space:nowrap">${text}</span>${sub ? `<span class="t-small second" style="white-space:nowrap">${sub}</span>` : ''}</div></div>`;
/** Put something on top of a picture: at(x, y, html), numbers in px from the top left of the nearest `stack`. */
export const at = (x, y, html, extra = '') => `<div style="position:absolute;left:${x}px;top:${y}px;${extra}">${html}</div>`;
export const stack = (width, height, inner, style = '') => `<div style="position:relative;flex:none;width:${width}px;height:${height}px;${style}">${inner}</div>`;
/** A section of the app: title, something beside it, content under it. */
export const section = (dev, { head, side = '', tabs, trail = '', lead = '', over = '', items = SECTIONS, dark = false }, body) => dev === 'iphone'
  ? phone(`${lead ? `<div class="top"><div class="lead">${lead}</div><div class="trail">${trail}</div></div>` : ''}${title(head, side + (lead ? '' : trail))}<main class="page">${body}</main>`, { tabs, over, items, dark })
  : shell[dev](`<main class="page">${title(head, side)}<div class="col grow" style="padding-top:24px">${body}</div></main>`, { tabs, over, items, lead, trail, dark });
/** One thing you make or change: what it looks like in the middle, its few controls, one main button. */
export const task = (dev, { head, preview, note = '', tray = '', action = '', lead = gbtn('chevron-left', { label: '뒤로' }), trail = '', tabs = null, items = SECTIONS, over = '', film = false, mid = 270, gap = 12 }) => dev === 'iphone'
  ? phone(`<div class="top"><div class="lead">${lead}</div><b class="t-head">${head}</b><div class="trail">${trail}</div></div><div class="row" style="justify-content:center;padding-top:26px">${preview}</div><div class="col" style="position:absolute;left:20px;right:20px;bottom:${tabs === null ? 42 : 98}px;gap:${gap}px">${tray}${action}</div>`, { tabs, items, over, film })
  : dev === 'ipad' ? pad(tall(head, preview, `<div class="col" style="gap:${gap}px;padding-bottom:${tray && action ? gap + 4 : 0}px">${note}${tray}</div>${action}`), { tabs, items, lead, trail, over, film })
  : shell[dev](sheet3(`${title(head)}${note}`, preview, `<div class="col" style="gap:${gap + 4}px;padding-top:4px">${tray}</div>${action}`).replace('class="b"', `class="b" style="width:${mid}px"`), { tabs, items, lead, trail, over, film });
/** The same screen on all three devices with little difference: `each((dev) => …)` */
export const each = (draw) => ({ iphone: () => draw('iphone'), ipad: () => draw('ipad'), mac: () => draw('mac') });
/** The shell of a device, by name. */
export const shell = { iphone: phone, ipad: pad, mac };
