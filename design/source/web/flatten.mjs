// Turns what the browser shows into plain HTML that a design tool can read: absolutely placed boxes, real text, pictures as
// data: addresses, icons as inline SVG. Positions come from the browser's own layout (DOMSnapshot), so nothing is laid out again.
const STYLES = ['display', 'visibility', 'opacity', 'position', 'overflow-x', 'overflow-y', 'background-color', 'background-image', 'background-size', 'box-shadow', 'transform', 'mask-image',
  'color', 'font-family', 'font-size', 'font-weight', 'font-style', 'line-height', 'letter-spacing', 'text-align', 'text-decoration-line', 'text-shadow', 'justify-content', 'clip-path', 'padding-left', 'content',
  ...['top', 'right', 'bottom', 'left'].flatMap((s) => [`border-${s}-width`, `border-${s}-color`, `border-${s}-style`]), ...['top-left', 'top-right', 'bottom-right', 'bottom-left'].map((c) => `border-${c}-radius`)];
const KOREAN = ['IBM Plex Sans KR', 'Song Myung', 'Gaegu', 'Jua', 'Nanum Brush Script'], LATIN = ['Playfair Display', 'Dancing Script', 'Mountains of Christmas'];
const WEIGHTS = { 'IBM Plex Sans KR': [400, 500, 600], 'Playfair Display': [600, 700], 'Dancing Script': [700], Gaegu: [700], 'Mountains of Christmas': [700] };
const GRAIN = /url\("data:image\/svg\+xml[^"]*feTurbulence[^"]*"\),?/g;
// signs that the site's fonts do not have: drawn as icons, so that they look the same everywhere
const STROKE = 'fill="none" stroke="C" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"', SIGNS = { '✕': `<path ${STROKE} d="M4 4 12 12M12 4 4 12"/>`, '↶': `<path ${STROKE} d="M6 3 3 6 6 9M3 6h6.5a3.5 3.5 0 0 1 0 7H7"/>`, '↷': `<path ${STROKE} d="M10 3 13 6 10 9M13 6H6.5a3.5 3.5 0 0 0 0 7H9"/>`, '▾': '<path fill="C" d="M4 6h8L8 11z"/>', '✦': '<path fill="C" d="M8 1.5 9.8 6.2 14.5 8 9.8 9.8 8 14.5 6.2 9.8 1.5 8 6.2 6.2z"/>' };
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;'), r2 = (n) => Math.round(n * 100) / 100, clear = (c) => !c || c === 'transparent' || /^rgba\(.*, 0\)$/.test(c);

// in the page: numbers every element, shortens cut-off texts, and collects what only the page can give (pictures, icons, names)
function collect({ W, H, KOREAN, LATIN, signs }) {
  const GRAIN = /url\("data:image\/svg\+xml[^"]*feTurbulence[^"]*"\),?/g;   // the paper noise behind everything is left out
  const st = document.createElement('style'); st.textContent = `html.fx-iso *,html.fx-iso *::before,html.fx-iso *::after{visibility:hidden!important} html.fx-iso,html.fx-iso body{background:none!important}
    html.fx-iso [data-fx].fx-on,html.fx-iso [data-fx].fx-before::before,html.fx-iso [data-fx].fx-after::after{visibility:visible!important}`; document.head.append(st);
  // a sign of its own gets an element of its own, so the layout tells where it is
  const walker = document.createTreeWalker(document.body, 4), found = []; while (walker.nextNode()) { const n = walker.currentNode; if ([...signs].some((q) => n.data.includes(q)) && !/^(SCRIPT|STYLE|TEXTAREA|OPTION)$/.test(n.parentElement.tagName) && !n.parentElement.ownerSVGElement) found.push(n); }
  for (const n of found) { const box = document.createElement('fx-t'); for (const t of n.data.split(new RegExp(`([${signs}])`)).filter(Boolean)) { if (signs.includes(t)) { const g = document.createElement('fx-g'); g.textContent = t; box.append(g); } else box.append(t); } n.replaceWith(box); }
  const tilted = (e) => { for (; e; e = e.parentElement) { const m = getComputedStyle(e).transform.match(/^matrix\([^,]+, ([^,]+)/); if (m && Math.abs(m[1]) > .002) return true; } return false; };
  const info = {}, raster = [], seen = (e) => { const r = e.getBoundingClientRect(); return r.width > 0 && r.height > 0 && r.bottom > 0 && r.right > 0 && r.top < H && r.left < W; };
  const all = [...document.body.querySelectorAll('*')].filter((e) => !(e.ownerSVGElement) && !/^(SCRIPT|STYLE|BR|OPTION)$/.test(e.tagName));
  for (const e of all) {   // text-overflow: ellipsis and line-clamp → the shortened text itself
    const c = getComputedStyle(e), clamp = c.webkitLineClamp !== 'none' && c.webkitLineClamp !== '';
    if (!seen(e) || (c.textOverflow !== 'ellipsis' && !clamp) || (clamp ? e.scrollHeight <= e.clientHeight + 2 : e.scrollWidth <= e.clientWidth)) continue;
    const w = document.createTreeWalker(e, 4), t = []; while (w.nextNode()) t.push(w.currentNode);
    const n = t.pop(); if (!n || t.some((x) => x.data.trim())) continue; const full = n.data.trim(); let a = 0, b = full.length, box = [e.clientWidth, e.clientHeight];
    e.style.width = e.getBoundingClientRect().width + 'px'; e.style.flex = 'none';
    while (a < b) { const m = (a + b + 1) >> 1; n.data = full.slice(0, m).trimEnd() + '…'; if (clamp ? e.scrollHeight <= box[1] + 2 : e.scrollWidth <= box[0]) a = m; else b = m - 1; }
    n.data = full.slice(0, a).trimEnd() + '…';
  }
  const label = (e) => (e.getAttribute('aria-label') || e.innerText || e.title || '').trim().replace(/\s+/g, ' ').slice(0, 28);
  const nameOf = (e) => {
    const t = e.tagName, role = e.getAttribute('role') || '', l = label(e);
    if (t === 'HEADER') return '머리 줄'; if (t === 'NAV') return '탭 바'; if (/dialog/.test(role) || e.ariaModal === 'true') return '창 ' + (e.getAttribute('aria-label') || e.querySelector('h1,h2,h3')?.innerText || '').slice(0, 24);
    if (t === 'BUTTON' || role === 'button') return '버튼 ' + l; if (t === 'A') return '링크 ' + l; if (t === 'INPUT' || t === 'TEXTAREA') return '입력칸 ' + (e.getAttribute('aria-label') || e.placeholder || ''); if (t === 'SELECT') return '고르기';
    if (t === 'LABEL') return '줄 ' + l; if (t === 'LI') return '줄 ' + l; if (t === 'CANVAS' || t === 'IMG') return e.alt ? '사진 ' + e.alt.slice(0, 20) : '사진'; if (t === 'VIDEO') return '카메라 화면'; if (t.toLowerCase() === 'svg') return '아이콘'; if (t === 'SECTION' || t === 'MAIN') return '묶음 ' + (e.querySelector('h1,h2,h3')?.innerText || '').slice(0, 20); return '상자';
  };
  const picture = (e, c) => {   // canvas, video or img as the page shows it (object-fit, mirrored, CSS filter)
    const pl = parseFloat(c.paddingLeft) || 0, w = e.clientWidth - pl * 2, h = e.clientHeight - pl * 2, sw = e.videoWidth || e.naturalWidth || e.width, sh = e.videoHeight || e.naturalHeight || e.height; if (!w || !h || !sw || !sh) return null;
    const vec = e.tagName === 'IMG' && /svg/.test(e.currentSrc.slice(0, 30) + e.currentSrc.slice(-4)), k = vec ? 3 : Math.min(2, Math.max(sw / w, sh / h)), o = document.createElement('canvas'); o.width = Math.max(1, Math.round(w * k)); o.height = Math.max(1, Math.round(h * k)); const g = o.getContext('2d'); g.imageSmoothingQuality = 'high';
    let [x, y, dw, dh] = [0, 0, o.width, o.height]; if (c.objectFit === 'cover' || c.objectFit === 'contain') { const s = Math[c.objectFit === 'cover' ? 'max' : 'min'](o.width / sw, o.height / sh); dw = sw * s; dh = sh * s; x = (o.width - dw) / 2; y = (o.height - dh) / 2; }
    if (/^matrix\(-/.test(c.transform)) { g.translate(o.width, 0); g.scale(-1, 1); } if (c.filter !== 'none' && !/drop-shadow|url/.test(c.filter)) g.filter = c.filter;
    try { g.drawImage(e, x, y, dw, dh); const d = g.getImageData(0, 0, o.width, o.height).data; let solid = true; for (let i = 3; i < d.length; i += 4 * 37) if (d[i] < 250) { solid = false; break; } return solid ? o.toDataURL('image/jpeg', .86) : o.toDataURL('image/png'); } catch { return null; }
  };
  const icon = (e) => {   // inline SVG with <use> opened up and every colour written out
    const copy = e.cloneNode(true), from = [e, ...e.querySelectorAll('*')], to = [copy, ...copy.querySelectorAll('*')], P = ['fill', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray', 'opacity', 'fill-rule', 'fill-opacity', 'stroke-opacity'];
    const paint = (a, b) => { const c = getComputedStyle(a); for (const k of P) { const v = c.getPropertyValue(k); if (v && !/^url/.test(v) && !(k === 'stroke-dasharray' && v === 'none')) b.setAttribute(k, v.replace(/px/g, '')); } b.removeAttribute('class'); b.removeAttribute('style'); };
    from.forEach((a, i) => { if (/^(defs|symbol|title|desc)$/.test(a.tagName)) return; paint(a, to[i]); });
    for (const u of [...copy.querySelectorAll('use')]) {
      const s = document.querySelector(u.getAttribute('href')); if (!s) continue; const live = from[to.indexOf(u)], g = document.createElementNS('http://www.w3.org/2000/svg', 'g'), box = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), c = getComputedStyle(live);
      box.innerHTML = s.innerHTML; for (const k of [...P.slice(0, 5)]) { const a = s.getAttribute(k); g.setAttribute(k, a && a !== 'currentColor' ? a : c.getPropertyValue(k).replace('px', '')); } if (s.getAttribute('fill') === 'currentColor') g.setAttribute('fill', c.color); if (s.getAttribute('stroke') === 'currentColor') g.setAttribute('stroke', c.color);
      for (const k of s.querySelectorAll('[fill=currentColor],[stroke=currentColor]')) void k; g.innerHTML = box.innerHTML.replaceAll('currentColor', c.color); u.replaceWith(g); if (!copy.getAttribute('viewBox') && s.getAttribute('viewBox')) copy.setAttribute('viewBox', s.getAttribute('viewBox'));
    }
    if (!copy.getAttribute('viewBox')) copy.setAttribute('viewBox', `0 0 ${e.width.baseVal.value || e.clientWidth} ${e.height.baseVal.value || e.clientHeight}`); copy.removeAttribute('width'); copy.removeAttribute('height'); copy.removeAttribute('id'); copy.querySelectorAll('title,desc').forEach((t) => t.remove());
    return copy.outerHTML.replaceAll('currentColor', getComputedStyle(e).color);
  };
  const hard = (c) => { const bg = c.backgroundImage.replace(GRAIN, '').trim(); return c.maskImage !== 'none' || /url\(/.test(bg) || (/gradient/.test(bg) && /\dpx|%/.test(c.backgroundSize)); };
  all.forEach((e, i) => {
    e.setAttribute('data-fx', i); if (!seen(e)) return; const c = getComputedStyle(e), t = e.tagName.toLowerCase(), o = info[i] = { tag: t, name: nameOf(e), keep: /^(button|a|li|label|header|nav|section|input|select|textarea)$/.test(t) || !!e.getAttribute('role') };
    const r = e.getBoundingClientRect(), shot = (kind, pad = 0) => raster.push({ fx: i, kind, x: r.x - pad, y: r.y - pad, w: r.width + pad * 2, h: r.height + pad * 2 });
    if (t === 'svg') { o.svg = icon(e); o.pad = ['Left', 'Top', 'Right', 'Bottom'].map((k) => parseFloat(c['padding' + k]) + parseFloat(c[`border${k}Width`])); }
    else if (hard(c) || /^(canvas|video|img)$/.test(t) && tilted(e)) { o.shot = true; shot('on', /drop-shadow/.test(c.filter) || c.boxShadow !== 'none' ? 24 : 0); if (/^(canvas|video|img)$/.test(t)) o.whole = true; }
    else if (/^(canvas|video|img)$/.test(t)) { o.img = picture(e, c); if (!o.img && e.naturalWidth) { o.whole = o.shot = true; shot('on'); }   // a picture of another host
      const m = c.filter.match(/drop-shadow\((rgba?\([^)]+\)) ([\d.-]+px [\d.-]+px [\d.]+px)\)/); if (m) o.shadow = `${m[2].replace(/([\d.]+)px$/, (_, b) => b * 2 + 'px')} ${m[1]}`; }
    if (t === 'input') { o.type = e.type; o.on = e.checked; o.accent = c.accentColor; o.native = c.appearance !== 'none'; if (e.type === 'range') o.at = (e.value - (e.min || 0)) / ((e.max || 100) - (e.min || 0)); }
    if (t === 'select') { o.native = c.appearance !== 'none'; o.field = { t: e.selectedOptions[0]?.textContent.trim() || '', c: c.color }; }
    if (t === 'textarea' || (t === 'input' && !/checkbox|radio|range|color|file|hidden|button|submit/.test(e.type))) { const v = e.type === 'password' ? '•'.repeat(e.value.length) : e.type === 'date' ? e.value.replace(/-/g, '. ') || '연도. 월. 일.' : e.value; o.field = { t: v || e.placeholder, c: v ? c.color : getComputedStyle(e, '::placeholder').color }; }
    if (t === 'input' && e.type === 'color') o.color = e.value;
    if (o.field) Object.assign(o.field, { l: parseFloat(c.paddingLeft) + parseFloat(c.borderLeftWidth), r: parseFloat(c.paddingRight) + parseFloat(c.borderRightWidth), y: parseFloat(c.paddingTop) + parseFloat(c.borderTopWidth), many: t === 'textarea' });
    if (o.field && t !== 'textarea') { const q = document.createElement('canvas').getContext('2d'), room = r.width - o.field.l - o.field.r; q.font = `${c.fontWeight} ${c.fontSize} ${c.fontFamily}`; if (c.letterSpacing !== 'normal') q.letterSpacing = c.letterSpacing; while (o.field.t.length > 1 && q.measureText(o.field.t).width > room + 1) o.field.t = o.field.t.slice(0, -1); o.field.w = q.measureText(o.field.t).width; }
    for (const k of ['before', 'after']) { const q = getComputedStyle(e, '::' + k); if (q.content !== 'none' && q.content !== 'normal' && q.display !== 'none' && (hard(q) || /matrix/.test(q.transform) && !/^matrix\(1, 0, 0, 1/.test(q.transform))) { o[k] = true; shot(k, 10); } }
  });
  const g = document.createElement('canvas').getContext('2d'), fonts = {};
  for (const f of [...KOREAN, ...LATIN]) { g.font = `100px '${f}'`; const m = g.measureText('가M'); fonts[f] = [m.fontBoundingBoxAscent / 100, m.fontBoundingBoxDescent / 100, g.measureText(' ').width / 100]; }
  return { info, raster, fonts };
}

export async function flatten(p, id, [W, H], picture) {
  // every font first: the site draws its previews again when one arrives, and the measurements below need them
  await p.evaluate((l) => Promise.all(l.map((f) => document.fonts.load(`100px '${f}'`, '가M ')).concat(document.fonts.load("italic 700 100px 'Playfair Display'", 'M'))).then(() => document.fonts.ready), [...KOREAN, ...LATIN]); await p.waitForTimeout(500);
  await p.addStyleTag({ content: '*{outline:none!important;caret-color:transparent!important}' }); await p.evaluate(() => document.activeElement?.blur()); await p.mouse.move(W - 1, H - 1); await p.waitForTimeout(150);
  await p.evaluate(() => { window.__still = true; document.querySelectorAll('video').forEach((v) => v.pause()); });
  if (picture) await p.screenshot({ path: picture, scale: 'css', animations: 'disabled' });
  const { info, raster, fonts } = await p.evaluate(collect, { W, H, KOREAN, LATIN, signs: Object.keys(SIGNS).join('') });
  // the page's own background as the browser shows it: a gradient through five sampled colours
  await p.evaluate(() => { const st = document.createElement('style'); st.id = 'fx-paper'; st.textContent = 'body *{visibility:hidden!important}'; document.head.append(st); });
  const paper = await p.evaluate(async (u) => {
    document.getElementById('fx-paper').remove(); const im = new Image(); im.src = u; await im.decode(); const out = [], f = document.createElement('canvas'); f.width = im.width; f.height = im.height; const q = f.getContext('2d'); q.drawImage(im, 0, 0);
    for (let i = 0; i < 5; i++) { const y = Math.min(im.height - 24, Math.round(i / 4 * im.height)), d = q.getImageData(0, y, im.width, 24).data, m = [0, 0, 0]; for (let k = 0; k < d.length; k += 4) for (let j = 0; j < 3; j++) m[j] += d[k + j]; out.push(`rgb(${m.map((v) => Math.round(v / (d.length / 4))).join(',')})`); } return out;
  }, 'data:image/png;base64,' + (await p.screenshot({ scale: 'css', animations: 'disabled' })).toString('base64'));
  const cdp = await p.context().newCDPSession(p), snap = await cdp.send('DOMSnapshot.captureSnapshot', { computedStyles: STYLES, includePaintOrder: true });
  const shots = {}; await p.evaluate(() => document.documentElement.classList.add('fx-iso'));
  for (const s of raster) {   // parts that only a browser can draw (masks, patterns): a small transparent picture
    const x = Math.max(0, s.x), y = Math.max(0, s.y), clip = { x, y, width: Math.min(W, s.x + s.w) - x, height: Math.min(H, s.y + s.h) - y }; if (clip.width < 1 || clip.height < 1) continue;
    await p.evaluate(([fx, k]) => document.querySelector(`[data-fx="${fx}"]`).classList.add('fx-' + k), [s.fx, s.kind]);
    shots[s.fx + s.kind] = { ...clip, src: 'data:image/png;base64,' + (await p.screenshot({ clip, omitBackground: true, animations: 'disabled' })).toString('base64') };
    await p.evaluate(([fx, k]) => document.querySelector(`[data-fx="${fx}"]`).classList.remove('fx-' + k), [s.fx, s.kind]);
  }

  /* ---- the layout tree ---- */
  const d = snap.documents[0], T = snap.strings, N = d.nodes, L = d.layout, at = new Map(), kids = new Map(), nodes = [];
  const pseudo = new Map(N.pseudoType.index.map((k, i) => [k, T[N.pseudoType.value[i]]])), sy = d.scrollOffsetY || 0, sx = d.scrollOffsetX || 0;
  const attr = (n, k) => { const a = N.attributes[n] || []; for (let i = 0; i < a.length; i += 2) if (T[a[i]] === k) return T[a[i + 1]]; };
  L.nodeIndex.forEach((n, i) => {
    const [x, y, w, h] = L.bounds[i], s = {}; STYLES.forEach((k, j) => { s[k] = T[L.styles[i]?.[j]] ?? ''; });
    const o = { i, n, x: x - sx, y: y - sy, w, h, s, order: L.paintOrders[i], kids: [], tb: [], tag: T[N.nodeName[n]].toLowerCase(), pseudo: pseudo.get(n), fx: attr(n, 'data-fx') };
    if (L.text[i] >= 0) o.text = T[L.text[i]]; if (o.fx) o.info = info[o.fx]; nodes[i] = o;
    if (at.has(n)) { if (o.text) { o.pseudo = ''; o.up = at.get(n); o.up.kids.push(o); } }   // the text of a pseudo element
    else { at.set(n, o); let q = N.parentIndex[n]; while (q >= 0 && !at.has(q)) q = N.parentIndex[q]; if (q >= 0) { o.up = at.get(q); at.get(q).kids.push(o); } }
  });
  d.textBoxes.layoutIndex.forEach((i, k) => { const [x, y, w, h] = d.textBoxes.bounds[k], o = nodes[i]; if (w > 0 && h > 0) o.tb.push({ x: x - sx, y: y - sy, w, h, t: [...o.text].join('').substr(d.textBoxes.start[k], d.textBoxes.length[k]) }); });

  /* ---- boxes ---- */
  const num = (s, k) => parseFloat(s[k]) || 0, side = (s, k) => (s[`border-${k}-style`] === 'none' || clear(s[`border-${k}-color`]) ? 0 : num(s, `border-${k}-width`));
  const deco = (o) => { const s = o.s; return !clear(s['background-color']) || s['background-image'] !== 'none' || s['box-shadow'] !== 'none' || ['top', 'right', 'bottom', 'left'].some((k) => side(s, k)); };
  // box-shadow without blur is a ring: a box of its own, since Figma draws several rings on one layer over each other
  const cast = (s) => (s['box-shadow'] === 'none' ? [] : s['box-shadow'].split(/,(?![^(]*\))/).map((t) => t.trim())), isRing = (t) => /\) 0px 0px 0px [\d.]+px$/.test(t);
  const reach = (o) => (o.s['box-shadow'] && o.s['box-shadow'] !== 'none' ? Math.max(0, ...cast(o.s).filter(isRing).map((t) => parseFloat(t.split(' ').pop()))) : 0);
  const corners = (o) => { const m = Math.min(o.w, o.h) / 2; return ['top-left', 'top-right', 'bottom-right', 'bottom-left'].map((k) => { const v = o.s[`border-${k}-radius`]; return Math.min(m, /%/.test(v) ? parseFloat(v) / 100 * Math.min(o.w, o.h) : parseFloat(v) || 0); }); };
  const rings = (o, X, Y) => { let last = 0; return cast(o.s).filter(isRing).map((t) => { const q = parseFloat(t.split(' ').pop()), c = t.slice(0, t.indexOf(')') + 1), w = q - last; last = Math.max(q, last); return w > 0 && !clear(c) ? `<div id="테두리" style="left:${r2(o.x - q - X)}px;top:${r2(o.y - q - Y)}px;width:${r2(o.w + 2 * q)}px;height:${r2(o.h + 2 * q)}px;border:${r2(w)}px solid ${c};border-radius:${corners(o).map((v) => (v ? r2(v + q) : 0) + 'px').join(' ')}"></div>` : ''; }).filter(Boolean); };
  const look = (o) => {
    const s = o.s, c = []; if (!clear(s['background-color'])) c.push(`background-color:${s['background-color']}`); const bg = s['background-image'].replace(GRAIN, '').trim(); if (/gradient/.test(bg) && !o.info?.shot && !/url\(/.test(bg)) c.push(`background-image:${bg}`);
    for (const k of ['top', 'right', 'bottom', 'left']) if (side(s, k)) c.push(`border-${k}:${side(s, k)}px ${s[`border-${k}-style`]} ${s[`border-${k}-color`]}`);
    let cs = cast(s).filter((t) => !isRing(t)); const bare = clear(s['background-color']) && !c.length;
    if (bare) cs = cs.filter((t) => { const q = t.match(/^(.*\)) 0px (-?[\d.]+)px 0px 0px inset$/); if (q) c.push(`border-${+q[2] < 0 ? 'bottom' : 'top'}:${Math.abs(q[2])}px solid ${q[1]}`); return !q; });   // a line inside the edge is a border here: Figma would paint it over the text
    const rad = corners(o); if (cs.length) c.push(`box-shadow:${cs.join(',')}`); if (rad.some(Boolean)) c.push(`border-radius:${rad.map((v) => r2(v) + 'px').join(' ')}`);
    return c.join(';');
  };

  /* ---- text ---- */
  const inline = (o) => o.text != null ? true : o.s.display === 'inline' && !o.pseudo && !deco(o) && +o.s.opacity === 1 && num(o.s, 'padding-left') === 0 && !/^(svg|img|canvas|video|button|input|select|textarea)$/.test(o.tag) && o.kids.every(inline);
  const family = (s, t) => { const f = s['font-family'].split(',').map((x) => x.trim().replace(/^["']|["']$/g, '')).filter((x) => KOREAN.includes(x) || LATIN.includes(x)); if (!f.length) f.push('IBM Plex Sans KR'); return /[가-힣ㄱ-ㅎ]/.test(t) ? f.find((x) => KOREAN.includes(x)) || 'IBM Plex Sans KR' : f[0]; };
  const font = (s, f, under) => { const w = parseInt(s['font-weight'], 10) || 400, ws = WEIGHTS[f] || [400], best = ws.reduce((a, b) => (Math.abs(b - w) < Math.abs(a - w) ? b : a)); return `font-family:'${f}';font-weight:${best};font-size:${r2(num(s, 'font-size'))}px;color:${s.color}${s['font-style'] === 'italic' && f === 'Playfair Display' ? ';font-style:italic' : ''}${num(s, 'letter-spacing') ? `;letter-spacing:${r2(num(s, 'letter-spacing'))}px` : ''}${under ? ';text-decoration:underline' : ''}`; };
  function textOut(list, box, X, Y) {   // list: text nodes in reading order; box: the element that aligns them
    const runs = []; for (const o of list) for (const b of o.tb) runs.push({ ...b, s: o.up ? o.up.s : box.s, under: o.under, own: o }); if (!runs.length) return [];
    const icons = []; for (const q of runs.filter((q) => SIGNS[q.t.trim()])) { const fs = num(q.s, 'font-size'); icons.push(`<svg id="아이콘" viewBox="0 0 16 16" style="left:${r2(q.x + q.w / 2 - fs / 2 - X)}px;top:${r2(q.y + q.h / 2 - fs / 2 - Y)}px;width:${r2(fs)}px;height:${r2(fs)}px">${SIGNS[q.t.trim()].replaceAll('"C"', `"${q.s.color}"`)}</svg>`); runs.splice(runs.indexOf(q), 1); }
    if (runs.length === 1 && runs[0].t.trim() === '•') { const q = runs[0], z = num(q.s, 'font-size') * .36; return [...icons, `<div id="점" style="left:${r2(q.x + (q.w - z) / 2 - X)}px;top:${r2(q.y + (q.h - z) / 2 - Y)}px;width:${r2(z)}px;height:${r2(z)}px;border-radius:${r2(z / 2)}px;background-color:${q.s.color}"></div>`]; }
    const lines = []; for (const r of runs) { const l = lines.at(-1), mid = r.y + r.h / 2; if (!l || Math.abs(mid - l.mid) > r.h * .55 || r.x < l.x1 - 3) lines.push({ mid, x0: r.x, x1: r.x + r.w, runs: [r] }); else { const gap = r.x - l.x1, sp = fonts[family(r.s, 'M')][2] * num(r.s, 'font-size') + num(r.s, 'letter-spacing'); if (gap > 2.5) r.t = '\u00a0'.repeat(Math.max(1, Math.round(gap / sp))) + r.t; l.runs.push(r); l.x1 = Math.max(l.x1, r.x + r.w); if (r.h > l.h) l.mid = mid; } }
    const a = box.s['text-align'], jc = box.s.display.includes('flex') ? box.s['justify-content'] : '', align = /center/.test(a) || /center/.test(jc) ? 'center' : /right|end/.test(a) || /end/.test(jc) ? 'right' : 'left';
    const same = (k) => lines.every((l) => Math.abs(k(l) - k(lines[0])) < 2.5), ok = lines.length === 1 || (align === 'center' ? same((l) => l.x0 + l.x1) || box.block : align === 'right' ? same((l) => l.x1) : same((l) => l.x0));
    return [...icons, ...(ok ? [one(lines, align, X, Y)] : lines.map((l) => one([l], align, X, Y)))].filter(Boolean);
  }
  function one(lines, align, X, Y) {
    for (const l of lines) for (const [r, k] of [[l.runs[0], 'x0'], [l.runs.at(-1), 'x1']]) { const t = k === 'x0' ? r.t.trimStart() : r.t.trimEnd(), gap = (r.t.length - t.length) * fonts[family(r.s, 'M')][2] * num(r.s, 'font-size'); r.t = t; l[k] += k === 'x0' ? gap : -gap; } lines = lines.filter((l) => l.runs.some((r) => r.t.trim())); if (!lines.length) return '';
    const big = lines[0].runs.reduce((m, r) => (num(r.s, 'font-size') > num(m.s, 'font-size') ? r : m)), fs = num(big.s, 'font-size'), f = family(big.s, big.t), first = family(big.s, 'M'), [A, D] = fonts[f], base = big.y + big.h * fonts[first][0] / (fonts[first][0] + fonts[first][1]);
    const lh = lines.length > 1 ? (lines.at(-1).mid - lines[0].mid) / (lines.length - 1) : num(big.s, 'line-height') || big.h, top = base - (lh - (A + D) * fs) / 2 - A * fs;
    if (align === 'center' && lines.length === 1 && num(big.s, 'letter-spacing') > 1.5) align = 'left';   // wide letters: programs do not agree on their middle
    const x0 = Math.min(...lines.map((l) => l.x0)), x1 = Math.max(...lines.map((l) => l.x1)), room = Math.max(4, (x1 - x0) * .07), left = align === 'center' ? x0 - room / 2 : align === 'right' ? x0 - room : x0;
    // one text with <br> between the lines; words in another font, weight or colour are spans
    const main = font(big.s, f, big.under), html = lines.map((l) => l.runs.map((r) => (family(r.s, r.t) !== family(r.s, 'M') ? r.t.split(/([가-힣ㄱ-ㅎ]+(?:[\s.,?!·]+[가-힣ㄱ-ㅎ]+)*)/) : [r.t]).filter(Boolean).map((t) => { const c = font(r.s, family(r.s, t), r.under); return c === main ? esc(t) : `<span style="${esc(c)}">${esc(t)}</span>`; }).join('')).join('')).join('<br>');
    return `<div class="t" style="left:${r2(left - X)}px;top:${r2(top - Y)}px;width:${r2(x1 - x0 + room)}px;height:${r2(lh * lines.length)}px;line-height:${r2(lh)}px;text-align:${align};white-space:nowrap;${esc(main)}${big.s['text-shadow'] !== 'none' ? `;text-shadow:${big.s['text-shadow']}` : ''}">${html}</div>`;
  }

  /* ---- walking the tree ---- */
  const top = [], place = (o, X, Y) => `left:${r2(o.x - X)}px;top:${r2(o.y - Y)}px;width:${r2(o.w)}px;height:${r2(o.h)}px`, texts = (o) => (o.text != null ? [o] : o.kids.flatMap(texts));
  const hit = (o, c) => o.x < c[2] && o.y < c[3] && o.x + o.w > c[0] && o.y + o.h > c[1];
  function walk(o, X, Y, clip, under) {   // → [html, …] of what is visible in and under this node
    const s = o.s, m = o.info || {}, I = m.tag; if (s.display === 'none' || +s.opacity === 0 || /inset\(50%/.test(s['clip-path']) || o.tag === '::backdrop') return [];
    if (o.text != null) { o.under = under; const v = o.tb.filter((b) => hit(b, clip)); if (s.visibility === 'hidden' || !v.length) return []; o.tb = v; return textOut([o], o.box || o.up || o, X, Y); }
    if (o.w <= 1 && o.h <= 1 && s['overflow-x'] !== 'visible') return [];
    const fixed = s.position === 'fixed'; if (fixed && !o.top) { o.top = true; top.push(o); return []; } if (fixed) clip = [0, 0, W, H];
    const shown = s.visibility !== 'hidden' && hit(o, clip), host = o.pseudo ? o.up : o, pic = o.pseudo ? shots[host.fx + o.pseudo] : null;
    const img = (q, name, extra = '') => `<img id="${esc(name)}" src="${q.src}" style="left:${r2(q.x - X)}px;top:${r2(q.y - Y)}px;width:${r2(q.width)}px;height:${r2(q.height)}px${extra}">`;
    if (pic) return shown ? [img(pic, '그림')] : [];
    if (m.whole) return shown && shots[o.fx + 'on'] ? [img(shots[o.fx + 'on'], m.name)] : [];
    if (m.svg) return shown && o.w > 1 ? [m.svg.replace('<svg', `<svg id="아이콘" style="${place({ x: o.x + m.pad[0], y: o.y + m.pad[1], w: o.w - m.pad[0] - m.pad[2], h: o.h - m.pad[1] - m.pad[3] }, X, Y)}${+s.opacity < 1 ? `;opacity:${s.opacity}` : ''}"`)] : [];
    if (I === 'canvas' || I === 'video' || I === 'img') {
      if (!shown || !m.img) return []; const l = side(s, 'left'), t = side(s, 'top'), pad = num(s, 'padding-left'), css = look(o) + (m.shadow ? `;box-shadow:${m.shadow}` : '') + (+s.opacity < 1 ? `;opacity:${s.opacity}` : ''), whole = !l && !t && !pad;
      return [...rings(o, X, Y), whole && clear(s['background-color']) || whole && /jpeg/.test(m.img.slice(0, 20)) ? `<img id="${esc(m.name)}" src="${m.img}" style="${place(o, X, Y)};${css.replace(/background-color:[^;]*;?/, '')}">` : `<div id="${esc(m.name)}" style="${place(o, X, Y)};overflow:hidden;${css}"><img src="${m.img}" style="left:${pad}px;top:${pad}px;width:${r2(o.w - 2 * (l + pad))}px;height:${r2(o.h - 2 * (t + pad))}px"></div>`];
    }
    if (I === 'input' && m.native && /checkbox|radio/.test(m.type)) return shown ? [`<div id="${m.type === 'radio' ? '동그라미 칸' : '체크 칸'}" style="${place(o, X, Y)};border-radius:${m.type === 'radio' ? '50%' : '3px'};${m.on ? `background-color:${/rgb/.test(m.accent) ? m.accent : '#1f1c2b'}` : 'background-color:#fff;border:1px solid #767676'}">${m.on ? `<svg viewBox="0 0 16 16" style="left:${o.w * .04}px;top:${o.h * .04}px;width:${o.w * .92}px;height:${o.h * .92}px" fill="none" stroke="#fff" stroke-width="2.4"><path d="M2.5 8.4 6.3 12 13.5 4.2"/></svg>` : ''}</div>`] : [];
    if (I === 'input' && m.native && m.type === 'range') { const a = /rgb/.test(m.accent) ? m.accent : '#1f1c2b', y = o.h / 2 - 4, x = (o.w - 16) * m.at; return shown ? [`<div id="밀기" style="${place(o, X, Y)}"><div id="길" style="left:0px;top:${y}px;width:${r2(o.w)}px;height:8px;border-radius:4px;background-color:#efefef;border:1px solid #b2b2b2"></div><div id="채움" style="left:0px;top:${y}px;width:${r2(x + 8)}px;height:8px;border-radius:4px;background-color:${a}"></div><div id="손잡이" style="left:${r2(x)}px;top:${o.h / 2 - 8}px;width:16px;height:16px;border-radius:8px;background-color:${a}"></div></div>`] : []; }

    const line = under && !/inline-(block|flex)/.test(s.display) || /underline/.test(s['text-decoration-line']), cuts = s['overflow-x'] !== 'visible' && !/^(body|html)$/.test(o.tag), inner = cuts ? [Math.max(clip[0], o.x), Math.max(clip[1], o.y), Math.min(clip[2], o.x + o.w), Math.min(clip[3], o.y + o.h)] : clip;
    if (cuts && (inner[2] - inner[0] < 1 || inner[3] - inner[1] < 1)) return [];
    const box = !/^(body|html)$/.test(o.tag) && (shown && deco(o) || m.shot && shots[o.fx + 'on']), out = [];
    // where the children are measured from: this box, if it stays
    const cutting = cuts && o.kids.some(function far(k) { return k.x - reach(k) < o.x - 1 || k.y - reach(k) < o.y - 1 || k.x + k.w + reach(k) > o.x + o.w + 1 || k.y + k.h + reach(k) > o.y + o.h + 1 || k.kids.some(far); }) || cuts && num(s, 'border-top-left-radius') > 0 && o.kids.some(function pic(k) { return k.info?.img || k.kids.some(pic); }), faded = +s.opacity < 1, stay = box || cutting || faded || m.keep;
    const [CX, CY] = stay ? [o.x + side(s, 'left'), o.y + side(s, 'top')] : [X, Y];
    const block = o.kids.length && o.kids.every(inline) && (o.kids.length > 1 || o.kids[0].text == null);
    if (block) { const t = texts(o); (function mark(k, u) { u = u || /underline/.test(k.s['text-decoration-line']); if (k.text != null) k.under = u; k.kids.forEach((q) => mark(q, u)); })(o, line); for (const k of t) k.tb = k.s.visibility === 'hidden' ? [] : k.tb.filter((b) => hit(b, inner)); out.push(...textOut(t, { s, block: true }, CX, CY)); }
    else for (const k of [...o.kids].sort((a, b) => a.order - b.order)) { let e = o; while (e.s.display === 'inline' && e.up) e = e.up; k.box = { s: o.pseudo ? { ...s, 'text-align': 'center' } : e.s, block: o.kids.length === 1 }; out.push(...walk(k, CX, CY, inner, line)); }
    if (I === 'select' && m.native) out.push(`<svg id="아이콘" viewBox="0 0 12 12" style="left:${r2(o.w - 20)}px;top:${r2(o.h / 2 - 6)}px;width:12px;height:12px" fill="none" stroke="${s.color}" stroke-width="1.6"><path d="M2 4.2 6 8.2 10 4.2"/></svg>`);
    if (m.field?.t && shown && !clear(m.field.c)) {
      const q = m.field, fm = family(s, q.t), lh = num(s, 'line-height') || num(s, 'font-size') * 1.45, wide = num(s, 'letter-spacing') > 1.5, mid = /center/.test(s['text-align']), a = mid && !wide ? 'center' : 'left', w = mid && wide ? q.w : o.w - q.l - q.r; if (mid && wide) q.l += (o.w - q.l - q.r - w) / 2;
      out.push(`<div class="t" style="left:${r2(o.x + q.l - CX)}px;top:${r2((q.many ? o.y + q.y : o.y + (o.h - lh) / 2) - CY)}px;width:${r2(w)}px;height:${r2(lh)}px;line-height:${r2(lh)}px;text-align:${a}${q.many ? '' : ';white-space:nowrap'};${esc(font({ ...s, color: q.c }, fm))}">${esc(q.t)}</div>`);
    }
    if (m.color && shown) out.push(`<div id="색" style="left:${r2(num(s, 'padding-left') + 2)}px;top:${r2(num(s, 'padding-left') + 2)}px;width:${r2(o.w - 2 * num(s, 'padding-left') - 6)}px;height:${r2(o.h - 2 * num(s, 'padding-left') - 6)}px;background-color:${m.color};border-radius:3px"></div>`);
    const live = out.filter(Boolean); if (m.shot && shots[o.fx + 'on']) { const q = shots[o.fx + 'on']; live.unshift(`<img id="무늬" src="${q.src}" style="left:${r2(q.x - CX)}px;top:${r2(q.y - CY)}px;width:${r2(q.width)}px;height:${r2(q.height)}px">`); }
    if (!stay || (!box && !live.length) || (!box && !cutting && !faded && live.length < 2)) return stay && !box && live.length ? walkAgain(live, CX - X, CY - Y) : live;
    return [...(shown ? rings(o, X, Y) : []), `<div id="${esc((m.name || (o.pseudo ? '그림' : '상자')).trim())}" style="${place(o, X, Y)};${look(o)}${cutting ? ';overflow:hidden' : ''}${faded ? `;opacity:${s.opacity}` : ''}">${live.join('')}</div>`];
  }
  // a wrapper that is not worth a layer goes away: its children move to its parent
  const walkAgain = (live, dx, dy) => live.map((h) => h.replace(/left:(-?[\d.]+)px;top:(-?[\d.]+)px/, (_, a, b) => `left:${r2(+a + dx)}px;top:${r2(+b + dy)}px`));

  const root = nodes.find((o) => o.tag === 'body') || nodes[0], parts = [{ order: root.order, h: walk(root, 0, 0, [0, 0, W, H]) }];
  for (let k = 0; k < top.length; k++) parts.push({ order: top[k].order, h: walk(top[k], 0, 0, [0, 0, W, H]) });
  const bg = new Set(paper).size === 1 ? `background-color:${paper[0]}` : `background-image:linear-gradient(180deg,${paper.map((c, i) => `${c} ${i * 25}%`).join(',')})`;
  return `<div id="${id}" class="screen" style="width:${W}px;height:${H}px;${bg}">${parts.sort((a, b) => a.order - b.order).map((q) => q.h.join('')).join('')}</div>`;
}
export const CSS = `*{box-sizing:border-box}body{margin:0}.screen{position:relative;overflow:hidden}.screen div,.screen img,.screen>svg,.screen div>svg{position:absolute}`;
export const FONTS = 'https://fonts.googleapis.com/css2?family=Dancing+Script:wght@700&family=Gaegu:wght@700&family=IBM+Plex+Sans+KR:wght@400;500;600&family=Jua&family=Mountains+of+Christmas:wght@700&family=Playfair+Display:ital,wght@0,600;0,700;1,600;1,700&family=Nanum+Brush+Script&family=Song+Myung&display=swap';
