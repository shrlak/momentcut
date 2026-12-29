// React variant of /tmp/fit-test/probe.js: position:sticky bars (header, select bottom bar) count like fixed ones —
// content under them is judged by whether scrolling brings it clear, not as covered.
// In-page layout probe for Moment Cut. window.__fitProbe({fit, inset:{t,r,b,l}, name}) → {problems:[...], info}
window.__fitProbe = function (opt) {
  opt = opt || {};
  const W = innerWidth, H = innerHeight, de = document.documentElement;
  const ins = opt.inset || { t: 0, r: 0, b: 0, l: 0 };
  const out = [];
  const P = (kind, el, msg) => out.push({ kind, el: el ? desc(el) : '', msg: msg || '' });
  function desc(el) {
    if (!el || !el.tagName) return '?';
    let s = el.tagName.toLowerCase();
    if (el.id) s += '#' + el.id;
    else if (typeof el.className === 'string' && el.className.trim()) s += '.' + el.className.trim().split(/\s+/).slice(0, 2).join('.');
    const t = (el.getAttribute('aria-label') || el.textContent || el.value || '').replace(/\s+/g, ' ').trim().slice(0, 24);
    if (t) s += ' "' + t + '"';
    const p = el.parentElement; if (p && !el.id) { s = (p.id ? '#' + p.id : (typeof p.className === 'string' && p.className ? '.' + p.className.trim().split(/\s+/)[0] : p.tagName.toLowerCase())) + ' > ' + s; }
    return s.slice(0, 90);
  }
  const CS = new Map();
  const cs = (e) => { let c = CS.get(e); if (!c) { c = getComputedStyle(e); CS.set(e, c); } return c; };
  function shown(el) {
    let op = 1;
    for (let e = el; e && e !== de; e = e.parentElement) {
      const c = cs(e);
      if (c.display === 'none' || c.visibility === 'hidden' || c.visibility === 'collapse') return false;
      if (e.hasAttribute && (e.hasAttribute('inert') || e.getAttribute('aria-hidden') === 'true')) return false;
      op *= parseFloat(c.opacity);
      if (op < 0.05) return false;
      if (c.contentVisibility === 'hidden') return false;
      if (e.tagName === 'DETAILS' && !e.open && e !== el) { const sm = e.querySelector(':scope > summary'); if (!sm || !sm.contains(el)) return false; }
    }
    return true;
  }
  const scw = Math.max(de.scrollWidth, document.body ? document.body.scrollWidth : 0);
  if (scw > W + 1) {
    // find the culprit: the widest element sticking out
    let worst = null, wr = W;
    document.querySelectorAll('body *').forEach((e) => { const r = e.getBoundingClientRect(); if (r.width && r.right > wr + 1 && shown(e)) { let inScroll = false; for (let a = e.parentElement; a && a !== document.body; a = a.parentElement) { const c = cs(a); if (/(auto|scroll|hidden|clip)/.test(c.overflowX)) { inScroll = true; break; } } if (!inScroll) { worst = e; wr = r.right; } } });
    P('hscroll', worst, 'scrollWidth ' + scw + ' > ' + W);
  }
  const sch = Math.max(de.scrollHeight, document.body ? document.body.scrollHeight : 0);
  if (opt.fit && sch > H + 8) P('vscroll', null, 'scrollHeight ' + sch + ' > ' + H);

  // ---- which layer is on top: a fixed overlay covering most of the screen ----
  function fixedAnc(e) { for (; e && e !== de; e = e.parentElement) { const c = cs(e); if (c.position === 'fixed' || c.position === 'sticky') return e; } return null; }
  function big(e) { const r = e.getBoundingClientRect(); return r.width * r.height >= W * H * 0.35; }
  const INTER = 'button,a[href],input:not([type=hidden]),select,textarea,[role=button],[role=tab],[role=menuitem],[role=switch],[role=checkbox],[role=radio],summary';
  let roots = [document.body];
  const dlg = [...document.querySelectorAll('dialog[open]')].filter(shown).pop();
  if (dlg) roots = [dlg];
  else {
    const cands = [];
    document.querySelectorAll('body *').forEach((e) => { const c = cs(e); if (c.position !== 'fixed') return; if (!big(e) || !shown(e) || c.pointerEvents === 'none') return; if (/snow|flake|grain|confetti/i.test(e.id + ' ' + e.className)) return; cands.push(e); });
    const top = cands.filter((e) => !cands.some((o) => o !== e && o.contains(e) === false && false));
    if (cands.length) {
      // the one hit at the centre (or the highest z) decides
      const hit = document.elementFromPoint(W / 2, H / 2);
      let f = null; for (const c of cands) if (c.contains(hit)) f = c;
      if (!f) f = cands.sort((a, b) => (parseInt(cs(a).zIndex) || 0) - (parseInt(cs(b).zIndex) || 0)).pop();
      const z = parseInt(cs(f).zIndex) || 0;
      roots = cands.filter((c) => c === f || ((parseInt(cs(c).zIndex) || 0) >= z && !c.contains(f) && !f.contains(c)));
      if (!roots.some((r) => r.querySelector(INTER))) {
        // a backdrop sibling: take fixed things above it that hold controls
        const more = []; document.querySelectorAll('body *').forEach((e) => { const c = cs(e); if (c.position === 'fixed' && (parseInt(c.zIndex) || 0) >= z && e.querySelector(INTER) && shown(e)) more.push(e); });
        roots = roots.concat(more);
      }
    }
  }
  const inRoots = (e) => roots.some((r) => r === e || r.contains(e));
  const els = [...document.querySelectorAll(INTER)].filter((e) => inRoots(e));
  const vis = [], deferred = [];
  els.forEach((el) => {
    let r = el.getBoundingClientRect();
    { const rs = el.getClientRects(); if (rs.length > 1 && getComputedStyle(el).display === 'inline') r = [...rs].sort((a, b) => b.width * b.height - a.width * a.height)[0]; }
    if (r.width <= 2 || r.height <= 2) return;
    if (!shown(el)) return;
    const c = cs(el);
    if (c.pointerEvents === 'none') return;
    if (/\bvh\b|sr-only|visually-hidden/.test(el.className) || (c.clip && c.clip !== 'auto' && c.position === 'absolute') || (c.clipPath && /inset\(50%|circle\(0/.test(c.clipPath))) return;
    if (el.tagName === 'INPUT' && /file/.test(el.type)) return;
    if (/\bskip\b/.test(el.className) || r.right < -500) return;
    // visible box: viewport ∩ clipping ancestors
    let L = r.left, T = r.top, R = r.right, B = r.bottom, scrollClip = false, hardClip = null, fixed = false;
    for (let a = el.parentElement; a && a !== de; a = a.parentElement) {
      const ac = cs(a);
      if (ac.position === 'fixed' || ac.position === 'sticky') fixed = true;
      const ox = ac.overflowX, oy = ac.overflowY;
      if (a === document.body) continue;
      if (/(auto|scroll|hidden|clip)/.test(ox + oy)) {
        const q = a.getBoundingClientRect();
        const sc = /(auto|scroll)/.test(ox + oy) || (a.scrollHeight > a.clientHeight + 2 && /hidden/.test(oy) && a.scrollTop > 0);
        const lost = Math.max(q.left - L, T < q.top && /(hidden|clip|auto|scroll)/.test(oy) ? q.top - T : 0, R - q.right, B > q.bottom && /(hidden|clip|auto|scroll)/.test(oy) ? B - q.bottom : 0);
        if (lost > 3) { if (sc) scrollClip = true; else if (!hardClip) hardClip = { a, lost }; }
        if (/(hidden|clip|auto|scroll)/.test(ox)) { L = Math.max(L, q.left); R = Math.min(R, q.right); }
        if (/(hidden|clip|auto|scroll)/.test(oy)) { T = Math.max(T, q.top); B = Math.min(B, q.bottom); }
      }
      if (ac.position === 'fixed') break;
    }
    if (c.position === 'fixed' || c.position === 'sticky') fixed = true;
    const area = r.width * r.height, va = Math.max(0, R - L) * Math.max(0, B - T);
    if (hardClip && !scrollClip && va > 0) { P('clipped', el, 'cut ' + Math.round(hardClip.lost) + 'px by ' + desc(hardClip.a)); return; }
    if (va <= 0 && scrollClip) return;                  // scrolled away inside a panel
    // sideways off screen (never fine) unless inside a sideways scroller that is on screen
    if ((r.right > W + 1.5 || r.left < -1.5) && !scrollClip) { P('offscreen-x', el, Math.round(r.left) + '..' + Math.round(r.right) + ' of ' + W); return; }
    if (!scrollClip && (fixed || opt.fit) && (r.bottom > H + 1.5 || r.top < -1.5)) { P('offscreen-y', el, Math.round(r.top) + '..' + Math.round(r.bottom) + ' of ' + H + (fixed ? ' (fixed)' : '')); return; }
    if (va < area * 0.6) return;                         // partly scrolled away: not judged
    const vL = Math.max(L, 0), vT = Math.max(T, 0), vR = Math.min(R, W), vB = Math.min(B, H);
    if (vR - vL < 2 || vB - vT < 2) return;
    let scroller = null; for (let a = el.parentElement; a && a !== document.body && a !== de; a = a.parentElement) { const ac = cs(a); if (ac.position === 'fixed' || ac.position === 'sticky') break; if (/(auto|scroll)/.test(ac.overflowY) && a.scrollHeight > a.clientHeight + 2) { scroller = a; break; } }
    if (!scroller && !fixed && sch > H + 2) scroller = de;
    vis.push({ el, r, fixed, scroller });
    // covered?
    const cx = (vL + vR) / 2, cy = (vT + vB) / 2;
    const hit = document.elementFromPoint(cx, cy);
    const okHit = hit && (hit === el || el.contains(hit) || (hit.tagName === 'LABEL' && (hit.control === el || hit.contains(el))) || (el.labels && [...el.labels].includes(hit)));
    const me = vis[vis.length - 1];
    if (!okHit && hit && me.scroller && (fixedAnc(hit) || !me.scroller.contains(hit))) { deferred.push(me); }
    else if (!okHit) {
      let why = hit ? desc(hit) : 'nothing';
      if (hit && hit.contains(el)) why = 'own ancestor ' + why;
      P('covered', el, 'by ' + why);
    }
    // safe area (app)
    if (ins.t && vT < ins.t - 1 && vB > 0) P('statusbar', el, 'top ' + Math.round(vT) + ' < ' + ins.t);
    if ((ins.l && vL < ins.l - 1) || (ins.r && vR > W - ins.r + 1)) P('notch', el, Math.round(vL) + '..' + Math.round(vR) + ' insets ' + ins.l + '/' + ins.r);
    if (ins.b && (fixed || opt.fit) && vB > H - ins.b + 1) P('homebar', el, 'bottom ' + Math.round(vB) + ' > ' + (H - ins.b));
    // text sticking out of its own button
    if (/^(BUTTON|A|SUMMARY)$/.test(el.tagName) || /button|tab/.test(el.getAttribute('role') || '')) {
      const pad = 2;
      if (el.scrollWidth > el.clientWidth + pad && c.overflowX === 'visible' && el.clientWidth > 0) {
        // measure the text range itself
        const rg = document.createRange(); rg.selectNodeContents(el); const tr = rg.getBoundingClientRect();
        if (tr.width && tr.width > r.width + 1 && (tr.right > r.right + 2 || tr.left < r.left - 2)) P('textspill', el, 'text ' + Math.round(tr.width) + ' > box ' + Math.round(r.width));
      }
    }
  });
  // overlapping controls (neither inside the other)
  for (let i = 0; i < vis.length; i++) for (let j = i + 1; j < vis.length; j++) {
    const a = vis[i], b = vis[j];
    if (a.el.contains(b.el) || b.el.contains(a.el)) continue;
    const x = Math.min(a.r.right, b.r.right) - Math.max(a.r.left, b.r.left), y = Math.min(a.r.bottom, b.r.bottom) - Math.max(a.r.top, b.r.top);
    if (a.scroller !== b.scroller && (a.scroller || b.scroller)) {
      const outside = (sc, o) => sc === de ? o.fixed : !sc.contains(o.el);
      const inA = a.scroller && outside(a.scroller, b), inB = b.scroller && outside(b.scroller, a);
      if (inA || inB) { if (x > 3 && y > 3) { const s = inA ? a : b; if (!deferred.includes(s)) deferred.push(s); } continue; }
    }
    if (x > 3 && y > 3) {
      const sm = Math.min(a.r.width * a.r.height, b.r.width * b.r.height);
      if (x * y > sm * 0.15) {
        if (a.el.tagName === 'LABEL' || b.el.tagName === 'LABEL') continue;
        if ((a.el.labels && [...a.el.labels].some((l) => l.contains(b.el))) || (b.el.labels && [...b.el.labels].some((l) => l.contains(a.el)))) continue;
        P('overlap', a.el, 'with ' + desc(b.el) + ' ' + Math.round(x) + 'x' + Math.round(y));
      }
    }
  }
  // text cut by overflow:hidden with no ellipsis (leaf-ish text boxes)
  const TXT = new Set(['SPAN', 'B', 'I', 'EM', 'STRONG', 'SMALL', 'BR', 'SUP', 'SUB', 'U', 'S', 'MARK', 'CODE', 'KBD', 'ABBR', 'TIME', 'WBR']);
  roots.forEach((root) => root.querySelectorAll('*').forEach((e) => {
    if (e.tagName === 'svg' || e.closest('svg') || /^(CANVAS|VIDEO|IMG|INPUT|SELECT|TEXTAREA|OPTION|SCRIPT|STYLE)$/.test(e.tagName)) return;
    const c = cs(e);
    const hx = /(hidden|clip)/.test(c.overflowX), hy = /(hidden|clip)/.test(c.overflowY);
    if (!hx && !hy) return;
    let hasText = false, leaf = true;
    for (const n of e.childNodes) { if (n.nodeType === 3 && n.textContent.trim()) hasText = true; else if (n.nodeType === 1) { if (!TXT.has(n.tagName)) leaf = false; } }
    if (!hasText || !leaf) return;
    const r = e.getBoundingClientRect(); if (r.width < 4 || r.height < 4) return;
    if (!shown(e)) return;
    if (r.bottom < 0 || r.top > H || r.right < 0 || r.left > W) return;
    const clamp = c.webkitLineClamp && c.webkitLineClamp !== 'none';
    if (hx && e.scrollWidth > e.clientWidth + 1 && c.textOverflow !== 'ellipsis' && !clamp) P('textclip', e, 'w ' + e.scrollWidth + ' > ' + e.clientWidth);
    else if (hy && e.scrollHeight > e.clientHeight + 3 && !clamp && c.textOverflow !== 'ellipsis' && !/(auto|scroll)/.test(c.overflowY)) P('textclip', e, 'h ' + e.scrollHeight + ' > ' + e.clientHeight);
  }));
  // things that sit under a fixed bar: fine if the scroller can bring the last control clear of it
  const groups = new Map(); deferred.forEach((d) => { if (!groups.has(d.scroller)) groups.set(d.scroller, []); });
  for (const sc of groups.keys()) {
    const isDoc = sc === de; const prev = isDoc ? scrollY : sc.scrollTop;
    if (isDoc) window.scrollTo(0, 1e6); else sc.scrollTop = 1e6;
    let cT = 0, cB = H;
    if (!isDoc) { for (let a = sc; a && a !== de && a !== document.body; a = a.parentElement) { const ac = cs(a); if (a === sc || /(auto|scroll|hidden|clip)/.test(ac.overflowY)) { const q = a.getBoundingClientRect(); cT = Math.max(cT, q.top); cB = Math.min(cB, q.bottom); } if (ac.position === 'fixed') break; } }
    const inside = vis.filter((v) => v.scroller === sc && !v.fixed).map((v) => ({ v, r: v.el.getBoundingClientRect() })).filter((o) => o.r.top >= cT - 1 && o.r.bottom <= cB + 1);
    inside.sort((a, b) => b.r.bottom - a.r.bottom);
    for (const { v, r } of inside.slice(0, 2)) {
      const vT = Math.max(r.top, 0), vB = Math.min(r.bottom, H); if (vB - vT < 2) continue;
      const hit = document.elementFromPoint((Math.max(r.left, 0) + Math.min(r.right, W)) / 2, (vT + vB) / 2);
      const ok = hit && (hit === v.el || v.el.contains(hit) || (hit.tagName === 'LABEL' && hit.contains(v.el)));
      if (!ok) P('unreachable', v.el, 'stays under ' + (hit ? desc(hit) : 'nothing') + ' at the end of ' + (isDoc ? 'the page' : desc(sc)));
    }
    if (isDoc) window.scrollTo(0, prev); else sc.scrollTop = prev;
  }
  // dedupe
  const seen = new Set(); const res = out.filter((p) => { const k = p.kind + '|' + p.el; if (seen.has(k)) return false; seen.add(k); return true; });
  const act = document.querySelector('.screen.active');
  return { problems: res, info: { W, H, scw, sch, screen: act && act.id, roots: roots.map(desc).slice(0, 3), n: vis.length } };
};
