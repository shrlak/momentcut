// Sample photos for the design files: two illustrated friends, drawn by code (SVG), sharp at any size. No real person appears in them.
// photoSVG(i, w, h) one of 8 pictures (4:3) · personSVG(who, pose, w, h) one friend, transparent · backdropSVG(name, w, h) shared backgrounds
// ---------- maths ----------
const f = (n) => { const v = Math.round(n * 10) / 10; return v === 0 ? 0 : v; };
const lerp = (a, b, t) => a + (b - a) * t;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const mirror = (pts) => pts.map(([x, y]) => [-x, y]);
const rng = (seed) => { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };
const rgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const mix = (a, b, t) => '#' + rgb(a).map((v, i) => Math.round(lerp(v, rgb(b)[i], t)).toString(16).padStart(2, '0')).join('');
// ---------- curves ----------
const at = (pts, t) => {
  const n = pts.length - 1, x = clamp(t) * n, i = Math.min(n - 1, Math.floor(x)), u = x - i;
  const a = pts[Math.max(0, i - 1)], b = pts[i], c = pts[i + 1], d = pts[Math.min(n, i + 2)];
  return [0, 1].map((k) => 0.5 * (2 * b[k] + (c[k] - a[k]) * u + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * u * u + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * u * u * u));
};
const sample = (pts, n = 16, t0 = 0, t1 = 1) => Array.from({ length: n + 1 }, (_, i) => at(pts, lerp(t0, t1, i / n)));
const segs = (pts, closed) => {
  const n = pts.length, g = (i) => (closed ? pts[(i + n) % n] : pts[clamp(i, 0, n - 1)]);
  let d = '';
  for (let i = 0; i < (closed ? n : n - 1); i++) {
    const a = g(i - 1), b = g(i), c = g(i + 1), e = g(i + 2);
    d += `C${f(b[0] + (c[0] - a[0]) / 6)} ${f(b[1] + (c[1] - a[1]) / 6)} ${f(c[0] - (e[0] - b[0]) / 6)} ${f(c[1] - (e[1] - b[1]) / 6)} ${f(c[0])} ${f(c[1])}`;
  }
  return d;
};
const blob = (pts) => `M${f(pts[0][0])} ${f(pts[0][1])}${segs(pts, true)}Z`;          // smooth closed
const open = (pts) => `M${f(pts[0][0])} ${f(pts[0][1])}${segs(pts, false)}`;           // smooth open
const cut = (...parts) => {                                                             // smooth pieces, corners where they meet
  let d = `M${f(parts[0][0][0])} ${f(parts[0][0][1])}`, last = parts[0][0];
  for (const p of parts) { if (Math.hypot(p[0][0] - last[0], p[0][1] - last[1]) > 0.3) d += `L${f(p[0][0])} ${f(p[0][1])}`; d += segs(p, false); last = p[p.length - 1]; }
  return d + 'Z';
};
const radAt = (r, t) => { const n = r.length - 1, x = clamp(t) * n, i = Math.min(n - 1, Math.floor(x)), u = x - i; return lerp(r[i], r[i + 1], u * u * (3 - 2 * u) * 0.5 + u * 0.5); };
function outline(pts, rad, n = 10, caps = [1, 1]) {
  const P = sample(pts, n), r = P.map((_, i) => radAt(rad, i / n));
  const T = P.map((_, i) => { const a = P[Math.max(0, i - 1)], b = P[Math.min(n, i + 1)], x = b[0] - a[0], y = b[1] - a[1], l = Math.hypot(x, y) || 1; return [x / l, y / l]; });
  const side = (s) => P.map((p, i) => [p[0] + T[i][1] * r[i] * s, p[1] - T[i][0] * r[i] * s]);
  const cap = (i, s) => [0.2, 0.4, 0.6, 0.8].map((q) => { const a = q * Math.PI, N = [T[i][1], -T[i][0]]; return [P[i][0] + s * (N[0] * Math.cos(a) + T[i][0] * Math.sin(a)) * r[i], P[i][1] + s * (N[1] * Math.cos(a) + T[i][1] * Math.sin(a)) * r[i]]; });
  return { L: side(1), R: side(-1).reverse(), end: caps[1] ? cap(n, 1) : [], start: caps[0] ? cap(0, -1) : [] };
}
const taper = (pts, rad, n = 10, caps = [0, 0]) => {
  const o = outline(pts, rad, n, caps);
  if (caps[0] && caps[1]) return blob([...o.L, ...o.end, ...o.R, ...o.start]);
  if (caps[1]) return cut([...o.L, ...o.end, ...o.R]);
  if (caps[0]) return cut([...o.R, ...o.start, ...o.L]);
  return cut(o.L, o.R);
};
const line = (pts, w, n = 10, ends = [0.15, 0.15]) => taper(pts, [w / 2 * ends[0], w / 2 * 0.86, w / 2, w / 2 * 0.86, w / 2 * ends[1]], n);

// ---------- svg pieces ----------
function pen(prefix) {
  let n = 0, defs = ''; const cache = {};
  const id = () => prefix + (n++).toString(36);
  const memo = (key, make) => (cache[key] ||= (() => { const i = id(); defs += make(i); return i; })());
  const S = {
    get defs() { return defs; },
    blur: (s) => `filter="url(#${memo('b' + s, (i) => `<filter id="${i}" filterUnits="userSpaceOnUse" x="-400" y="-400" width="2200" height="1800"><feGaussianBlur stdDeviation="${s}"/></filter>`)})"`,
    clip: (d) => `clip-path="url(#${memo('c' + d, (i) => `<clipPath id="${i}"><path d="${d}"/></clipPath>`)})"`,
    clipAll: (l) => `clip-path="url(#${memo('u' + l.join('|'), (i) => `<clipPath id="${i}">${l.map((d) => `<path d="${d}"/>`).join('')}</clipPath>`)})"`,
    clipOut: (d) => `clip-path="url(#${memo('o' + d, (i) => `<clipPath id="${i}"><path clip-rule="evenodd" d="M-600-600H2400V2000H-600Z${d}"/></clipPath>`)})"`,
    rad: (c, a = 1, mid = 0.5) => `url(#${memo('r' + c + a + mid, (i) => `<radialGradient id="${i}"><stop stop-color="${c}" stop-opacity="${a}"/><stop offset="${mid}" stop-color="${c}" stop-opacity="${f(a * 55) / 100}"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>`)})`,
    lin: (p, q, stops) => `url(#${memo('l' + p + q + JSON.stringify(stops), (i) => `<linearGradient id="${i}" gradientUnits="userSpaceOnUse" x1="${f(p[0])}" y1="${f(p[1])}" x2="${f(q[0])}" y2="${f(q[1])}">${stops.map(([o, c, a = 1]) => `<stop offset="${o}" stop-color="${c}"${a < 1 ? ` stop-opacity="${a}"` : ''}/>`).join('')}</linearGradient>`)})`,
  };
  return S;
}
const P = (d, fill, a = 1, extra = '') => `<path d="${d}" fill="${fill}"${a < 1 ? ` opacity="${a}"` : ''}${extra ? ' ' + extra : ''}/>`;
const G = (inner, extra = '') => `<g${extra ? ' ' + extra : ''}>${inner}</g>`;
const ell = (cx, cy, rx, ry, n = 10) => Array.from({ length: n }, (_, i) => { const a = i / n * 2 * Math.PI; return [cx + Math.cos(a) * rx, cy + Math.sin(a) * ry]; });

// ---------- people ----------
const WHO = [
  {
    skin: { base: '#fbdfcf', light: '#ffeee2', shade: '#f3c6b1', deep: '#e5a990', line: '#bf7a64', blush: '#f2948a', lip: '#dc7174', lipLine: '#ab4650' },
    hair: { base: '#46342f', deep: '#312425', light: '#5f4740', gloss: '#94705f' },
    top: { base: '#f2e7d7', light: '#fbf5eb', shade: '#e0cfb8', deep: '#c9b295', line: '#b39878', tee: '#fffdf9', teeShade: '#eadfd6' },
    face: [[0, -132], [54, -122], [84, -82], [92, -32], [91, 12], [83, 48], [66, 78], [43, 101], [20, 114.5], [0, 118]],
    eye: { x: 40, y: 17, w: 1, h: 1 }, scale: 1, neck: 36
  },
  {
    skin: { base: '#f5d2b9', light: '#fde4d1', shade: '#eabb9f', deep: '#d99c82', line: '#ad6e56', blush: '#ec8f7e', lip: '#cb7c70', lipLine: '#98504a' },
    hair: { base: '#7f5a46', deep: '#614134', light: '#96694f', gloss: '#bd8d6b' },
    top: { base: '#5b6f8a', light: '#7287a1', shade: '#485a74', deep: '#3a4a61', line: '#334257', tee: '#fcf9f4', teeShade: '#e3dcd6' },
    face: [[0, -132], [55, -122], [85, -82], [93, -32], [92.5, 12], [86, 51], [70, 83], [47, 106], [23, 119], [0, 122]],
    eye: { x: 40.5, y: 17, w: 0.95, h: 0.92 }, scale: 1.03, neck: 43
  }
];
// front-view coordinates -> turned, nodded and tilted head
const headMap = ({ yaw = 0, pitch = 0, roll = 0, x = 0, y = 0, s = 1 }) => {
  const R = 108, cy = Math.cos(yaw), sy = Math.sin(yaw), cr = Math.cos(roll), sr = Math.sin(roll), pv = 100;
  return ([px, py]) => {
    const u = px / R, v = py < -30 ? clamp((-30 - py) / 170) : 0;
    const z = Math.abs(u) < 0.96 ? R * Math.sqrt(1 - u * u) * Math.sqrt(1 - v * v) : R * 0.28 * Math.sqrt(1 - v * v) * clamp((1.25 - Math.abs(u)) / 0.29);
    const a = px * cy + z * sy, b = py + z * Math.sin(pitch) * 0.9 - pv;
    return [x + s * (a * cr - b * sr), y + s * (a * sr + b * cr + pv)];
  };
};
const affine = ({ x = 0, y = 0, r = 0, s = 1, m = 1 }) => { const c = Math.cos(r), n = Math.sin(r); const t = ([a, b]) => [x + s * (a * m * c - b * n), y + s * (a * m * n + b * c)]; t.s = s; return t; };

function eyes(S, W, H, e, who) {
  const c = W.skin, h = W.hair, E = W.eye, ink = who ? '#43291f' : '#35211f';
  const kind = e.eyes || ['open', 'open'], [gx, gy] = e.look || [0, 0];
  let out = '';
  [-1, 1].forEach((side, i) => {
    const Q = (u, v) => H([side * (E.x + u * E.w), E.y + v * E.h]), q = (l) => l.map(([u, v]) => Q(u, v)), k = kind[i], lift = (e.brow || 0) + (k === 'laugh' ? -1.5 : 0);
    if (k === 'open' || k === 'smile') {
      const cx = 0.6 + gx * side, cy = gy + (k === 'smile' ? -1 : 0);
      const up = [[-14, 4], [-9, -4.4], [0, -9.4], [9, -7], [16, 0]], lo = k === 'open' ? [[16, 0], [10, 7.4], [1, 10], [-8, 8.6], [-14, 4]] : [[16, 0], [10, 4.6], [1, 6.2], [-8, 6.2], [-14, 4]];
      const w = cut(q(up), q(lo));
      out += P(w, mix('#ffffff', c.base, 0.35)) + G(P(blob(q(ell(cx, cy, 8.8, 10.4, 12))), ink) + P(blob(q(ell(cx, cy + 5.6, 6, 4.4))), '#8d5c4c', 0.7) + P(blob(q(ell(cx - 3 * side, cy - 4, 2.7, 2.9))), '#fff'), S.clip(w));
      out += P(taper(q([...up, [who ? 18 : 20, who ? -1.4 : -4.6]]), who ? [0.6, 1.4, 1.9, 2, 1.7, 0] : [0.6, 1.6, 2.2, 2.6, 2.2, 0], 14), ink);
      if (k === 'smile') out += P(line(q([[-9, 9.4], [1, 10.4], [11, 7.6]]), 1.6), c.deep, 0.8);
    } else if (k === 'laugh') {
      out += P(taper(q([[-15, 6], [-8.5, -1.6], [0.5, -4.8], [9.5, -1.8], [16, 5.4]]), [0.7, 1.9, 2.3, 2.2, 0.7], 12), ink);
      if (!who) out += P(taper(q([[12.5, 0.8], [17, -1.4], [20.5, -5]]), [1.5, 1, 0]), ink);
    } else {
      out += P(taper(q([[-14, -1], [-7.5, 4.6], [0.5, 6.4], [9, 4], [15.5, -2.4]]), [0.6, 1.7, 2.1, 2.1, 0.8], 12), ink);
      for (const [a, b, l] of who ? [] : [[8, 5, 5], [12.4, 2, 5.6]]) out += P(taper(q([[a, b], [a + l * 0.5, b + l * 0.6], [a + l, b + l * 0.75]]), [1.3, 0.9, 0]), ink);
    }
    const b = who ? [[-17, -24], [-4, -29], [10, -29], [23, -22.5]] : [[-15, -26], [-4, -30.5], [9, -30.5], [20, -24.5]];
    out += P(taper(q(b.map(([u, v]) => [u, v + lift])), who ? [2.2, 3.1, 2.8, 0.6] : [1.4, 2.2, 1.9, 0.5]), mix(h.base, c.base, 0.12), 0.85);
  });
  return out;
}
function mouth(S, W, H, e, who) {
  const c = W.skin, y0 = who ? 74 : 71, q = (l) => l.map(([u, v]) => H([u, y0 + v])), k = e.mouth || 'smile';
  if (k === 'smile' || k === 'smirk') {
    const l = k === 'smile' ? [[-15, -3], [-8, 2.6], [0, 4.4], [8, 2.6], [15, -3]] : [[-12, 1], [-6, 3.6], [2, 4], [10, 0.6], [16, -5.4]];
    return P(cut(q([[-9, 3], [0, 4.4], [9, 3]]), q([[9, 3], [5, 9.4], [0, 10.6], [-5, 9.4], [-9, 3]])), c.lip, who ? 0.4 : 0.6) + P(line(q(l), who ? 2.7 : 2.9, 12, [0.3, 0.3]), c.lipLine, 0.95);
  }
  const big = k === 'laugh', w = big ? 23 : 18, d = big ? 27 : 18;
  const top = [[-w, -4], [-w * 0.5, -1], [0, 0], [w * 0.5, -1], [w, -4]], bot = [[w, -4], [w * 0.84, d * 0.45], [w * 0.45, d * 0.87], [0, d], [-w * 0.45, d * 0.87], [-w * 0.84, d * 0.45], [-w, -4]], m = cut(q(top), q(bot));
  return P(m, '#a53d47') + G(P(blob(q(ell(0, d * 1.02, w * 0.62, d * 0.42))), '#ef8f8b') + P(cut(q([[-w, -7], [w, -7]]), q([[w, -4], [w * 0.7, d * 0.2], [0, d * 0.32], [-w * 0.7, d * 0.2], [-w, -4]])), '#fffaf5'), S.clip(m)) +
    P(line(q([[-w - 1.6, -5.6], ...top.slice(1, 4), [w + 1.6, -5.6]]), 2.2, 12, [0.4, 0.4]), c.lipLine, 0.9);
}
const sec = (q, a, b) => ({ d: cut(q(a), q([a[a.length - 1], ...(b.tip || []), b[b.length - 1]]), q([...b].reverse())), flow: (u) => a.map((p, i) => [lerp(p[0], b[i][0], u), lerp(p[1], b[i][1], u)]) });
const strandOn = (q, s, u, t0, t1, w, col, a = 1) => P(taper(q(sample(s.flow(u), 10, t0, t1)), [0, w * 0.36, w * 0.5, w * 0.42, 0], 14), col, a);

function hairA(S, W, H) {
  const h = W.hair, q = (l) => l.map(H), p0 = [-27, -85];
  // small side: from the part to behind the ear; big side: sweeps over the forehead and falls to the shoulder
  const L = sec(q, [p0, [-48, -78], [-68, -58], [-82, -32], [-90, -8], [-99, 14]], [[-10, -168], [-58, -157], [-95, -122], [-113, -78], [-119, -34], [-121, 14]]);
  const ro = [[-10, -168], [38, -164], [82, -138], [108, -98], [119, -48], [122, 8], [126, 58], [133, 106], [134, 146], [116, 180], [78, 198]]; ro.tip = [[62, 192]];
  const R = sec(q, [p0, [-2, -88], [26, -77], [51, -54], [70, -22], [80, 12], [86, 48], [90, 86], [89, 122], [80, 154], [57, 178]], ro);
  const bo = [[-119, -34], [-121, 10], [-123, 50], [-128, 92], [-130, 132], [-114, 172], [-74, 196]]; bo.tip = [[-58, 190]];
  const B = sec(q, [[-98, -4], [-99, 30], [-94, 64], [-91, 100], [-86, 134], [-74, 160], [-52, 180]], bo);
  const back = P(blob(q([[0, -160], [60, -148], [104, -106], [116, -40], [118, 40], [122, 120], [104, 176], [60, 186], [0, 180], [-60, 186], [-100, 176], [-120, 120], [-118, 40], [-116, -40], [-104, -106], [-60, -148]])), h.deep);
  const behind = P(B.d, h.base) + strandOn(q, B, 0.6, 0.08, 0.92, 9, h.light) + strandOn(q, B, 0.3, 0.1, 1.02, 4, h.deep) + strandOn(q, B, 0.86, 0.3, 1, 3, h.deep, 0.7);
  let o = P(R.d, h.base) + P(L.d, h.base);
  o += G(P(cut(q(R.flow(0.7)), q([...R.flow(1.3)].reverse())), h.deep, 0.55, S.blur(2)), S.clip(R.d));
  for (const [s, u, a0, a1, w] of [[L, 0.3, 0.1, 0.92, 10], [L, 0.62, 0.12, 0.86, 13], [R, 0.24, 0.07, 0.5, 11], [R, 0.47, 0.06, 0.4, 14], [R, 0.3, 0.56, 0.95, 9], [R, 0.5, 0.5, 0.9, 6]]) o += strandOn(q, s, u, a0, a1, w, h.light);
  for (const [s, u, a0, a1, w] of [[L, 0.32, 0.28, 0.66, 4.5], [L, 0.62, 0.3, 0.66, 7], [R, 0.25, 0.14, 0.34, 5], [R, 0.47, 0.13, 0.3, 7]]) o += strandOn(q, s, u, a0, a1, w, h.gloss, 0.85);
  for (const [s, u, a0, a1, w] of [[R, 0.12, 0.3, 1.02, 4], [R, 0.4, 0.42, 1, 3.4], [R, 0.68, 0.2, 1, 5], [L, 0.46, 0.2, 1, 3]]) o += strandOn(q, s, u, a0, a1, w, h.deep, 0.85);
  o += P(taper(q([p0, [-25, -112], [-19, -142], [-11, -162]]), [1, 2, 1.8, 0]), h.deep, 0.95);
  // the long fringe lock
  const bang = [p0, [4, -85], [37, -65], [60, -33], [72, 4], [79, 36], [93, 62]], bw = [4, 9, 12.5, 13, 11, 7, 0], bd = taper(q(bang), bw, 18);
  o += P(taper(q(bang.map(([x, y], i) => [x + bw[i] * 0.55, y - bw[i] * 0.5])), bw.map((v) => v * 1.02), 18), h.deep, 0.9) + P(bd, h.base) + P(taper(q(sample(bang, 8, 0.1, 0.72)), [0, 3, 4, 2.6, 0], 14), h.light);
  o += P(taper(q([[-24, -84], [-2, -70], [15, -47], [21, -20]]), [2.2, 2.6, 2, 0]), h.base);
  // hair pin
  const pin = [[-60, -80], [-75, -56]], sh = (l, x, y) => l.map((p) => [p[0] + x, p[1] + y]);
  o += P(taper(q(sh(pin, 1.6, 2.2)), [4.6, 4.6], 4, [1, 1]), h.deep, 0.6) + P(taper(q(pin), [4.4, 4.4], 4, [1, 1]), '#a83a49') + P(line(q([[-62.4, -79.4], [-74.6, -60]]), 1.7), '#fff', 0.5);
  return { back: back + behind, front: o, cast: L.d + R.d + bd, sil: [L.d, R.d, B.d] };
}
function hairB(S, W, H) {
  const h = W.hair, q = (l) => l.map(H);
  const s1 = [[-94, 24], [-106, -6], [-116, -48], [-115, -94], [-98, -134], [-66, -162], [-32, -174]], s2 = [[-36, -171], [-8, -184], [32, -184], [66, -169]], s3 = [[60, -171], [93, -146], [112, -102], [117, -52], [107, -8], [94, 24]];
  const cap = cut(q(s1), q(s2), q(s3), q([[94, 24], [91, -8], [84, -44], [60, -66], [0, -72], [-60, -66], [-84, -44], [-91, -8], [-94, 24]]));
  const locks = [ // side, then the fringe from the outside in
    [[[-20, -150], [-66, -122], [-92, -78], [-99, -34], [-91, 8]], [10, 22, 19, 13, 0], 1],
    [[[60, -150], [94, -124], [106, -80], [101, -34], [90, 6]], [10, 18, 17, 12, 0], -1],
    [[[-4, -152], [-40, -120], [-64, -78], [-72, -38], [-58, -4]], [12, 27, 27, 18, 0], 1],
    [[[48, -152], [76, -122], [83, -82], [74, -46], [54, -19]], [10, 20, 20, 13, 0], -1],
    [[[14, -152], [-4, -114], [-24, -74], [-28, -36], [-13, -6]], [12, 27, 27, 18, 0], 1],
    [[[34, -152], [32, -112], [20, -74], [17, -40], [30, -10]], [12, 24, 24, 16, 0], 1]
  ];
  let o = P(cap, h.base), cast = cap;
  o += G(P(cut(q([[80, -190], [97, -130], [101, -70], [95, -10], [94, 30]]), q([[140, 30], [140, -190]])), h.deep, 0.55, S.blur(2)), S.clip(cap));
  locks.forEach(([l, w, dir], i) => {
    const d = taper(q(l), w, 16), wq = (k, m) => l.map(([x, y], j) => [x + k * w[j] + (m || 0), y]); cast += d;
    o += G(P(taper(q(sample(wq(dir * 0.3, dir * 3), 8, 0.24, 1)), w.map((v) => v * 0.98), 16), h.deep, 0.85), S.clip(cap + d)) + P(d, h.base);
    if (i < 1 || i === 2 || i === 4 || i === 5) o += P(taper(q(sample(wq(-0.34), 10, 0.12, 0.86)), [0, 3.4, 5.4, 3.6, 0], 14), h.light) + P(taper(q(sample(wq(-0.34), 8, 0.3, 0.6)), [0, 1.8, 2.8, 1.6, 0], 12), h.gloss, 0.85);
    if (i > 1) o += P(taper(q(sample(wq(0.3 * dir), 8, 0.42, 0.94)), [0, 1.3, 1.6, 1, 0], 12), h.deep, 0.6);
  });
  o += P(taper(q([[44, -168], [70, -152], [90, -124], [98, -92]]), [0, 2.4, 2.8, 0]), h.light, 0.8) + P(taper(q([[-34, -172], [-10, -166], [10, -152]]), [0, 1.6, 0]), h.deep, 0.7) + P(taper(q([[62, -170], [50, -160], [42, -146]]), [0, 1.6, 0]), h.deep, 0.7);
  return { back: '', front: o, cast, sil: [cap] };
}
function head(S, who, e, at) {
  const W = WHO[who], c = W.skin, k = at.s * W.scale, H = headMap({ ...at, s: k });
  const F = blob([...W.face, ...mirror(W.face.slice(1, -1)).reverse()].map(H));
  const hair = (who ? hairB : hairA)(S, W, H), q = (l) => l.map(H);
  let out = '';
  for (const s of who ? [-1, 1] : [-1]) {
    const ear = blob(q((who ? [[88, -4], [100, -10], [108, 0], [106, 20], [98, 37], [89, 40], [84, 20]] : [[86, 0], [97, -6], [104, 3], [102, 21], [95, 35], [87, 37], [82, 20]]).map(([x, y]) => [x * s, y])));
    out += P(ear, s < 0 ? c.base : c.shade) + P(line(q([[95, 3], [101, 4], [100, 16], [95, 25]].map(([x, y]) => [x * s, y])), 2.2), c.deep, 0.8);
    if (!who) out += P(blob(q(ell(-93, 41, 4.4, 4.6))), '#e3b566') + P(blob(q(ell(-94.4, 39.6, 1.5, 1.5))), '#fff', 0.85);
  }
  out += P(F, c.base);
  let inn = P(cut(q([[74, -100], [82, -40], [82, 10], [72, 50], [52, 82], [24, 104], [-6, 118]]), q([[-6, 126], [60, 126], [120, 60], [120, -100]])), c.shade, 0.8, S.blur(5));
  inn += `<g opacity=".62" ${S.blur(1.6)}>${P(hair.cast, c.shade, 1, `transform="translate(${f(4 * k)} ${f(11 * k)})"`)}</g>`;
  for (const s of [-1, 1]) inn += P(blob(q(ell(s * 55, 46, 21, 13.5))), c.blush, who ? 0.32 : 0.42, S.blur(5.5));
  out += G(inn, S.clip(F));
  out += P(line(q(who ? [[-6, 47], [-1, 50.6], [5, 50], [8.6, 46]] : [[-4.6, 46], [0, 49], [5, 48], [7.6, 44.6]]), 2.5, 10, [0.3, 0.3]), c.line, 0.75);
  out += mouth(S, W, H, e, who) + eyes(S, W, H, e, who);
  return { back: hair.back, face: out, front: hair.front, sil: hair.sil, H, F, k };
}

// ---------- body ----------
const LX = 0.8, LY = 0.6; // where the light goes: down to the right
// the torso can turn (t) and one shoulder can drop (k)
const torsoMap = (B, { turn = 0, tilt = 0, thin = 1 }) => { const m = ([x, y]) => { const u = clamp(x / 220, -1, 1), g = x * turn > 0 ? 1 - 0.2 * Math.abs(turn) : 1 + 0.04 * Math.abs(turn), lo = clamp((y + 20) / 90); return B([x * lerp(1, g * thin, lo) + turn * 34 * (1 - u * u) * lo, y + tilt * x * clamp((y + 60) / 120)]); }; m.s = B.s; return m; };
const ribs = (mid, r, n, col, a, w = 1.4) => { let d = ''; for (let i = 1; i < n; i++) { const p = at(mid, i / n), b = at(mid, Math.min(1, i / n + 0.01)), e = at(mid, Math.max(0, i / n - 0.01)), x = b[0] - e[0], y = b[1] - e[1], l = Math.hypot(x, y) || 1, nx = -y / l, ny = x / l; d += `M${f(p[0] - nx * r)} ${f(p[1] - ny * r)}L${f(p[0] + nx * r)} ${f(p[1] + ny * r)}`; } return `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round" opacity="${a}"/>`; };
const shift = (d, x, y, fill, a, extra = '') => P(d, fill, a, `transform="translate(${f(x)} ${f(y)})" ${extra}`);

function body(S, who, B0, hd, nt, p) {
  const W = WHO[who], c = W.skin, t = W.top, B = torsoMap(B0, p), q = (l) => l.map(B), s = B0.s, n = W.neck * s;
  const nb = B([0, -14]);
  const neck = taper([nt, [lerp(nt[0], nb[0], 0.5), lerp(nt[1], nb[1], 0.5)], nb], [n, n * 0.98, n * 1.08], 6), chest = blob(q([[-W.neck * 1.08, -40], [0, -52], [W.neck * 1.08, -40], [80, -6], [70, 50], [0, 60], [-70, 50], [-80, -6]]));
  const nk = S.clip(neck + chest);
  const sil = [neck];
  let o = P(neck, c.base) + P(chest, c.base) + G(shift(hd.F, 7 * s, 27 * s, c.deep, 0.72, S.blur(1.6)) + P(cut(q([[16, -130], [22, -40], [34, -10], [50, 60]]), q([[140, 60], [140, -130]])), c.shade, 0.75, S.blur(3)), nk);
  o += P(line(q([[-20, 6], [-10, 1], [-5, 6]]), 2), c.deep, 0.7) + P(line(q([[8, 6], [14, 1], [26, 4]]), 2), c.deep, 0.7);
  const sh = who ? [[56, -30], [90, -10], [140, 10], [186, 34], [214, 74], [227, 134], [236, 226], [242, 380]] : [[50, -28], [82, -10], [124, 8], [162, 30], [186, 66], [198, 122], [206, 210], [212, 380]];
  const e0 = who ? 242 : 212;
  const col = who ? [[-56, -30], [-44, 2], [0, 24], [44, 2], [56, -30]] : [[-50, -28], [-40, 4], [0, 24], [40, 4], [50, -28]];
  const garment = (d) => P(d, S.lin(B([-200, -20]), B([200, 300]), [[0, t.light], [0.34, t.base], [0.62, t.base], [1, t.shade]]));
  // where the arm meets the chest: a soft shade shape and a line
  const armpit = (M) => P(cut(M([[who ? 170 : 148, 118], [who ? 180 : 156, 190], [who ? 176 : 152, 280], [who ? 182 : 158, 380]]), M([[who ? 200 : 176, 380], [who ? 192 : 168, 280], [who ? 188 : 164, 190], [who ? 170 : 148, 118]])), t.shade, 1) + P(taper(M([[who ? 170 : 148, 116], [who ? 180 : 156, 190], [who ? 176 : 152, 280], [who ? 182 : 158, 380]]), [0, 1.6, 2, 1.8]), t.deep, 0.95) +
    P(taper(M([[who ? 172 : 150, 128], [who ? 158 : 138, 162], [who ? 136 : 120, 186]]), [0, 3.6, 0]), t.shade, 0.95) + P(taper(M([[who ? 208 : 182, 88], [who ? 214 : 187, 118], [who ? 211 : 185, 150]]), [0, 2.4, 0]), t.shade, 0.95);
  if (!who) {
    const tee = cut(q(col), q([[50, -28], [90, 40], [70, 240]]), q([[70, 240], [-70, 240]]), q([[-70, 240], [-90, 40], [-50, -28]]));
    o += P(tee, t.tee) + G(shift(hd.F, 12 * s, 52 * s, t.teeShade, 0.9, S.blur(2)) + P(cut(q([[14, 0], [20, 60], [8, 180]]), q([[90, 200], [90, -40]])), t.teeShade, 0.9, S.blur(3)), S.clip(tee)) + P(line(q(col.map(([x, y]) => [x * 0.96, y + 10])), 2.2, 14), mix(t.teeShade, t.deep, 0.4));
    const M = (m) => (l) => q(l.map(([x, y]) => [x * m, y])), edge = (m) => [[50, -28], [47, 30], [32, 100], [10, 168], [m > 0 ? -8 : 8, 236], [m > 0 ? -8 : 8, 380]];
    for (const m of [1, -1]) {
      const pan = cut(M(m)(sh), M(m)([[e0, 380], [m > 0 ? -8 : 8, 380]]), M(m)([...edge(m)].reverse()));
      sil.push(pan); o += garment(pan) + G((m > 0 ? P(cut(M(1)([[138, -30], [150, 120], [140, 380]]), M(1)([[260, 380], [260, -30]])), t.shade, 0.5, S.blur(8)) : '') + armpit(M(m)), S.clip(pan));
      const mid = edge(m).map(([x, y], i) => [x + [9, 10, 11, 11, 11, 11][i], y + [2, 3, 5, 4, 0, 0][i]]), bd = taper(M(m)(mid), [9, 10.5, 11.5, 11.5, 11.5, 11.5].map((v) => v * s), 18);
      o += shift(bd, 3 * s, 4 * s, t.shade, 0.8) + P(bd, m > 0 ? mix(t.light, t.base, 0.45) : t.light) + ribs(M(m)(mid), 8.6 * s, 30, t.deep, 0.42, 1.5) + P(line(M(m)(mid.map(([x, y]) => [x + 11.5, y + 3])), 1.8, 18), t.deep, 0.6);
    }
    for (const y of [192, 270]) o += P(blob(q(ell(3.6, y + 2, 7.6, 7.6))), t.deep, 0.8) + P(blob(q(ell(3, y, 7, 7))), '#c29a77') + P(blob(q(ell(1.6, y - 1.4, 4.6, 4.6))), '#d8b693') + P(blob(q(ell(1.4, y, 1, 1, 6))) + blob(q(ell(4.8, y, 1, 1, 6))), '#8b6547');
    return { svg: o, sil: [...sil, tee] };
  }
  const sw = cut(q(col), q(sh), q([[242, 380], [-242, 380]]), q(mirror(sh).reverse()));
  o += P(cut(q([[-52, -38], [-40, -6], [0, 14], [40, -6], [52, -38]]), q([[62, -30], [46, 10], [0, 32], [-46, 10], [-62, -30]])), t.tee) + P(line(q([[4, 14], [26, 8], [42, -8], [51, -30]]), 3), t.teeShade);
  o += garment(sw) + G(shift(hd.F, 20 * s, 78 * s, t.shade, 0.7, S.blur(3)) + P(cut(q([[150, -20], [168, 90], [160, 220], [168, 380]]), q([[300, 380], [300, -20]])), t.shade, 0.55, S.blur(8)) + [1, -1].map((m) => armpit((l) => q(l.map(([x, y]) => [x * m, y])))).join(''), S.clip(sw));
  const rc = col.map(([x, y], i) => [x * 1.13, y + [2, 8, 9, 8, 2][i]]);
  o += P(taper(q(rc), [8, 10, 10.5, 10, 8].map((v) => v * s), 16), mix(t.base, t.light, 0.25)) + ribs(q(rc), 8 * s, 24, t.deep, 0.45, 1.5) + P(line(q(rc.map(([x, y], i) => [x * 1.04, y + [6, 10, 10.5, 10, 6][i]])), 2.2, 16), t.deep, 0.8);
  const hx = 98, hy = 138;
  o += P(cut(q([[hx, hy - 5], [hx + 7, hy - 11], [hx + 13, hy - 4], [hx + 9, hy + 5], [hx, hy + 13]]), q([[hx, hy + 13], [hx - 9, hy + 5], [hx - 13, hy - 4], [hx - 7, hy - 11], [hx, hy - 5]])), '#b04756');
  return { svg: o, sil: [...sil, sw] };
}

// ---------- hands ----------
// every hand is drawn in its own space: wrist at 0,0, fingers up, 1 unit = 1 head unit; T puts it into the picture
function handKit(S, who, T) {
  const sil = [], c = WHO[who].skin, s = T.s, q = (l) => l.map(T), rr = (r) => r.map((v) => v * s);
  const edge = (pts, rad, a = 0.06, b = 0.06, w = 2.1, al = 0.72) => { const o = outline(q(pts), rr(rad), 12, [1, 1]), l = [...o.L, ...o.end, ...o.R], n = l.length - 1; return P(line(l.slice(Math.round(a * n), Math.round((1 - b) * n) + 1), w * s, 26, [0.1, 0.1]), c.line, al); };
  return {
    sil,
    // one finger: shade tone, then the lit side on top of it, then a thin line that runs around the tip
    finger: (pts, rad, o = {}) => {
      const p = q(pts), r = rr(rad), d = taper(p, r, 14, [1, 1]), w = Math.max(...r), k = o.k ?? 0.42; sil.push(d);
      return P(d, o.tone || c.shade) + G(P(taper(p.map(([x, y]) => [x - w * k * LX, y - w * k * LY]), r, 14, [1, 1]), o.fill || c.base, 1, S.blur(0.8)), S.clip(d)) + (o.line === false ? '' : edge(pts, rad, ...(o.line || [])));
    },
    palm: (pts, o = {}) => { const d = blob(q(pts)); sil.push(d); return P(d, c.shade) + G(P(d, o.fill || c.base, 1, `transform="translate(${f(-7 * s)} ${f(-5 * s)})" ${S.blur(2)}`), S.clip(d)); },
    fill: (pts, col = c.base, a = 1, b = 0) => P(blob(q(pts)), col, a, b ? S.blur(b) : ''),
    ln: (pts, w = 2.1, a = 0.72, col = c.line) => P(line(q(pts), w * s, 14, [0.15, 0.15]), col, a),
    nail: (x, y, r, w = 5, h = 6.6) => { const n = affine({ x, y, r }); return P(blob(q(ell(0, 0, w, h, 10).map(n))), who ? '#fbe3d5' : '#f0a79f') + P(blob(q(ell(-w * 0.3, -h * 0.3, w * 0.3, h * 0.36, 8).map(n))), '#fff', 0.6); }
  };
}
const HANDS = {
  // V sign, palm to the camera, thumb on the +x side
  v: (h) => h.finger([[-8, -66], [-16, -108], [-24, -146], [-29, -172]], [12.5, 11.8, 10.8, 9.4], { line: [0.1, 0.12] }) + h.finger([[16, -64], [23, -104], [31, -138], [37, -161]], [12, 11.4, 10.4, 9], { line: [0.1, 0.1] }) +
    h.palm([[-22, 8], [-26, -14], [-36, -40], [-41, -66], [-30, -82], [-4, -84], [22, -80], [33, -62], [34, -38], [27, -12], [22, 8]]) +
    h.ln([[-24, 4], [-28, -16], [-38, -42], [-42, -60]]) +
    h.finger([[-37, -66], [-36, -52], [-29, -36]], [9.6, 10.4, 9.4], { line: [0, 0.16] }) + h.finger([[-20, -76], [-19, -56], [-12, -38]], [10.8, 11.6, 10.4], { line: [0, 0.16] }) +
    h.finger([[27, -18], [30, -42], [14, -58], [-12, -57]], [13, 13.4, 11.6, 9.8], { line: [0.3, 0.16] }),
  // finger heart: thumb and index cross at the tips
  heart: (h) => h.palm([[-22, 8], [-26, -14], [-38, -36], [-46, -62], [-36, -84], [-6, -90], [20, -84], [36, -62], [36, -36], [27, -12], [22, 8]]) + h.ln([[-24, 4], [-28, -16], [-40, -38], [-46, -56]]) +
    h.finger([[12, -66], [14, -98], [24, -122], [42, -143]], [12.4, 12, 11, 9.6], { line: [0.14, 0.12] }) +
    h.finger([[-41, -72], [-41, -56], [-32, -40]], [9.8, 10.6, 9.6], { line: [0, 0.14] }) + h.finger([[-25, -84], [-25, -62], [-16, -43]], [11, 11.8, 10.6], { line: [0, 0.14] }) + h.finger([[-6, -87], [-6, -64], [1, -45]], [11.4, 12, 10.8], { line: [0, 0.14] }) +
    h.finger([[24, -16], [38, -50], [40, -92], [21, -137]], [14.4, 13.6, 12, 10], { line: [0.2, 0.08] }),
  // cheek heart (볼하트), in face coordinates: fingers arch over, thumb below, the cheek closes the heart
  cheek: (h) => h.finger([[-166, 46], [-158, -8], [-124, -36], [-88, -14], [-74, 14]], [11, 11.6, 11, 10, 8.6], { fill: mixS(h.c.base, h.c.shade, 0.55), line: [0.06, 0.2] }) +
    h.finger([[-162, 52], [-152, 4], [-121, -21], [-90, -2], [-73, 25]], [11.6, 12, 11.4, 10.4, 9], { fill: mixS(h.c.base, h.c.shade, 0.25), line: [0.06, 0.2] }) +
    h.finger([[-154, 60], [-143, 18], [-117, -3], [-90, 13], [-71, 37]], [12.6, 12.4, 11.6, 10.6, 9.2], { line: [0.12, 0.06] }) +
    h.palm([[-168, 40], [-146, 48], [-138, 72], [-134, 98], [-140, 126], [-146, 160], [-184, 160], [-184, 124], [-180, 84], [-176, 56]]) + h.ln([[-186, 156], [-186, 122], [-181, 82], [-174, 48], [-166, 18]]) +
    h.finger([[-152, 112], [-124, 116], [-94, 108], [-66, 90]], [15, 13.6, 11.8, 9.6], { line: [0.16, 0.2] }),
  // flower (꽃받침), in face coordinates: open hand under the jaw, fingers fanned out along the cheek
  flower: (h) => h.finger([[-60, 112], [-86, 82], [-101, 52], [-107, 24]], [12, 11.8, 10.8, 9.2], { line: [0.16, 0.04] }) + h.finger([[-66, 116], [-101, 90], [-123, 62], [-134, 37]], [12.4, 12, 11, 9.4], { line: [0.16, 0.04] }) +
    h.finger([[-68, 126], [-108, 108], [-136, 85], [-152, 63]], [12.2, 11.8, 10.6, 9.2], { line: [0.16, 0.04] }) + h.finger([[-60, 142], [-100, 134], [-128, 119], [-147, 102]], [11.4, 11, 9.8, 8.6], { line: [0.16, 0.12] }) +
    h.palm([[2, 206], [2, 160], [-10, 122], [-44, 100], [-72, 104], [-84, 120], [-77, 142], [-57, 164], [-44, 188], [-38, 210]]) + h.ln([[-42, 208], [-46, 188], [-59, 164], [-78, 147], [-92, 142]]) + h.ln([[-22, 134], [-40, 148], [-46, 164]], 1.9, 0.45),
  // index finger on the cheek, back of the hand to the camera, thumb on the -x side
  poke: (h) => h.palm([[-22, 8], [-27, -16], [-36, -44], [-34, -70], [-18, -84], [6, -88], [28, -80], [39, -62], [36, -38], [27, -14], [22, 8]]) + h.finger([[-19, -58], [-22, -98], [-20, -132], [-16, -158]], [12.4, 11.8, 10.6, 9], { line: [0.16, 0.18] }) + h.nail(-17.4, -153, 0.12) +
    h.finger([[2, -62], [4, -80]], [12, 11.6], { line: [0.1, 0.2] }) + h.finger([[18, -56], [21, -73]], [11.4, 10.8], { line: [0.2, 0.2] }) + h.finger([[30, -46], [34, -60]], [10.4, 9.6], { line: [0.2, 0] }) +
    h.ln([[24, 4], [29, -14], [38, -38], [43, -56]]) + h.finger([[-26, -20], [-37, -46], [-26, -72], [-8, -76]], [12, 12, 10.6, 9], { line: [0.12, 0.3] }),
  // chin between thumb and index, in face coordinates, back of the hand to the camera; arm comes from the +x side
  check: (h) => h.palm([[60, 214], [64, 186], [58, 158], [40, 140], [4, 134], [-24, 140], [-36, 156], [-28, 176], [-6, 190], [14, 202], [22, 222]]) + h.finger([[6, 178], [-18, 180]], [11.4, 10.4], { line: [0.24, 0.04] }) + h.finger([[2, 162], [-31, 164]], [12, 11], { line: [0.24, 0.1] }) +
    h.finger([[30, 146], [-8, 143], [-44, 126], [-71, 101], [-84, 80]], [13, 12.6, 11.8, 10.8, 9.2], { line: [0.3, 0.12] }) + h.nail(-81.6, 84.5, -0.55) + h.finger([[44, 164], [58, 140], [72, 114], [80, 92]], [14.4, 13.4, 11.6, 9.8], { line: [0.24, 0.14] }) + h.nail(78.6, 97, 0.3) + h.ln([[66, 210], [69, 186], [66, 166]]) + h.ln([[20, 218], [12, 202], [-4, 192]]),
  // relaxed hand, back to the camera, fingers together
  rest: (h) => h.finger([[27, -62], [31, -92], [29, -118]], [10.4, 10, 8.6], { line: [0.2, 0.04] }) + h.finger([[12, -68], [14, -106], [11, -140]], [11.6, 11, 9.4], { line: [0.24, 0.04] }) + h.finger([[-6, -70], [-6, -112], [-9, -149]], [12, 11.4, 9.6], { line: [0.24, 0.04] }) + h.finger([[-23, -64], [-26, -104], [-28, -137]], [11.8, 11.2, 9.4], { line: [0.08, 0.04] }) +
    h.nail(28.8, -115, 0) + h.nail(10.8, -136, -0.05) + h.nail(-9.2, -145, -0.05) + h.nail(-28.2, -133, -0.05) + h.palm([[-22, 8], [-27, -16], [-35, -42], [-36, -66], [-22, -80], [4, -84], [28, -76], [38, -58], [36, -36], [27, -14], [22, 8]]) + h.ln([[24, 4], [29, -14], [38, -38], [41, -58]]) +
    h.finger([[-24, -18], [-44, -44], [-49, -76]], [12, 11.6, 9.4], { line: [0.1, 0.3] }),
  // four fingers over a shoulder, coming from behind
  hold: (h) => [[-33, -4, 0.94], [-11, -12, 1], [11, -14, 1], [32, -8, 0.92]].map(([x, y, k]) => h.finger([[x + 5, y - 6], [x + 2, y + 22], [x - 3, y + 46 * k]], [11.6, 11.4, 9.8], { line: [0.05, 0.05] }) + h.nail(x - 2.5, y + 47 * k - 3, 0.1, 4.8, 5.6)).join('')
};
const mixS = (a, b, t) => mix(a, b, t);
// a sleeve from the elbow to the wrist with a ribbed cuff
function sleeve(S, who, wrist, elbow, o = {}) {
  const t = WHO[who].top, s = o.s || 1, m = o.bow || 0, dx = elbow[0] - wrist[0], dy = elbow[1] - wrist[1], L = Math.hypot(dx, dy), u = [dx / L, dy / L], nrm = [-u[1], u[0]];
  const pt = (k, b = 0) => [wrist[0] + dx * k + nrm[0] * b * s, wrist[1] + dy * k + nrm[1] * b * s], w0 = who ? 27 : 25, R0 = w0 * s, cuff = 27 * s / L;
  const mid = [pt(cuff * 0.7), pt(cuff * 1.7, m * 0.3), pt(0.45, m), pt(0.75, m * 0.7), pt(1.04)], rad = [R0 * 1.1, R0 * 1.4, R0 * 1.58, R0 * 1.75, R0 * 1.95];
  const d = taper(mid, rad, 16, [0, 1]), c0 = pt(0), c1 = pt(cuff), off = (l, x, y) => l.map((p) => [p[0] + x, p[1] + y]), O = outline(mid, rad, 16, [0, 0]);
  const n = nrm[0] * LX + nrm[1] * LY > 0 ? 1 : -1; // which side of the sleeve is away from the light
  let g = P(d, t.base) + G(P(taper(off(mid, -R0 * 0.75 * LX, -R0 * 0.75 * LY), rad, 16, [0, 1]), t.light, 0.8, S.blur(5)) + P(taper(off(mid, R0 * 1.35 * LX, R0 * 1.1 * LY), rad.map((v) => v * 0.9), 16, [0, 1]), t.shade, 0.9, S.blur(2.5)) +
    // folds: above the cuff and towards the elbow
    [[1.35, n, 1.5, 6], [1.6, -n, 1.1, 5], [2.7, n, 1.7, 5], [6.4, n, 2.6, 7], [7.4, -n, 2, 6]].map(([k, sd, len, w]) => { const a = cuff * k, r = radAt(rad, a) / s; return P(taper([pt(a, m * 0.8 + sd * r * 1.02), pt(a + cuff * len * 0.42, m * 0.8 + sd * r * 0.52), pt(a + cuff * len, m * 0.8 + sd * r * 0.02)], [w * 0.3 * s, w * 0.42 * s, 0]), sd === n ? t.deep : t.shade, sd === n ? 0.42 : 0.75, S.blur(1.2)); }).join(''), S.clip(d));
  g += P(line(O.L, 2 * s, 20), t.deep, n < 0 ? 0.6 : 0.3) + P(line(O.R, 2 * s, 20), t.deep, n < 0 ? 0.3 : 0.6);
  const cd = taper([c0, c1], [R0 * 0.98, R0 * 1.06], 6), rb = []; for (let i = -3; i <= 3; i++) rb.push([pt(0, w0 * i * 0.27), pt(cuff, w0 * i * 0.29)]);
  g += P(taper(off([c0, c1], u[0] * 5 * s, u[1] * 5 * s), [R0 * 1.02, R0 * 1.1], 6), t.deep, 0.45) + P(cd, mix(t.base, t.light, 0.5)) + G(P(taper(off([c0, c1], R0 * 1.1 * LX, R0 * 0.6 * LY), [R0, R0], 6), t.shade, 0.8, S.blur(1.5)), S.clip(cd)) +
    `<path d="${rb.map(([a, b]) => `M${f(a[0])} ${f(a[1])}L${f(b[0])} ${f(b[1])}`).join('')}" fill="none" stroke="${t.deep}" stroke-width="${f(1.5 * s)}" opacity=".42"/>`;
  return { svg: g, sil: [d, cd] };
}
// arm = wrist + sleeve + hand; at: wrist and turn in body units, or the hand sits on the face
const ON_FACE = { cheek: [-165, 152], flower: [-19, 200], check: [40, 212] };
function arm(S, who, B, hd, a, s) {
  const m = a.m || (a.side > 0 ? -1 : 1), face = ON_FACE[a.k], c = WHO[who].skin;
  if (a.k === 'none') { const r = sleeve(S, who, B(a.wrist), B(a.e), { s }); return { svg: r.svg, sil: r.sil }; }
  const T = face ? affine({ x: hd.at.x, y: hd.at.y, r: hd.at.roll, s: hd.k, m: a.k === 'check' ? -m : m }) : a.on ? affine({ x: hd.T(a.on)[0], y: hd.T(a.on)[1], r: hd.at.roll + (a.r || 0), s: hd.k * (a.s || 1), m }) : affine({ x: B(a.at)[0], y: B(a.at)[1], r: (a.r || 0), s: s * (a.s || 1), m });
  const h = handKit(S, who, T); h.c = c;
  if (a.k === 'hold') return { svg: HANDS.hold(h), sil: h.sil };
  const w = T(face || [0, 8]), e = B(a.e), L = Math.hypot(e[0] - w[0], e[1] - w[1]), u = [(e[0] - w[0]) / L, (e[1] - w[1]) / L], back = T(face ? [face[0], face[1] - 24] : [0, -18]);
  const wr = taper([back, w, [w[0] + u[0] * 26 * s, w[1] + u[1] * 26 * s]], [21 * s, 20.5 * s, 21 * s], 8), sl = sleeve(S, who, [w[0] + u[0] * 10 * s, w[1] + u[1] * 10 * s], e, { s, bow: (a.bow || 0) * m });
  let hand = P(wr, c.base) + HANDS[a.k](h) + G(P(taper([w, [w[0] + u[0] * 16 * s, w[1] + u[1] * 16 * s]], [26 * s, 26 * s], 4), c.shade, 0.9, S.blur(2)), S.clip(wr));
  if (a.k === 'flower') hand = G(hand + shift(hd.F, 3 * s, 15 * s, c.deep, 0.55, `${S.blur(3)}`).replace('<path', `<path clip-path="none"`), S.clipOut(hd.F));
  return { svg: hand + sl.svg, sil: [wr, ...h.sil, ...sl.sil] };
}

function figure(S, who, p) {
  const s = p.s || 1, B = affine({ x: p.x, y: p.y, r: p.lean || 0, s });
  const h0 = p.head || {}, piv = B([h0.dx || 0, -85 + (h0.dy || 0)]);
  const k = s * WHO[who].scale, at0 = { ...h0, roll: (h0.roll || 0) + (p.lean || 0), x: piv[0], y: piv[1] - 100 * k, s }, hd = head(S, who, p, at0);
  // headMap turns around the neck; hands that sit on the face use the same turn, without the yaw
  const cr = Math.cos(at0.roll), sr = Math.sin(at0.roll); hd.at = { x: piv[0] + 100 * k * sr, y: piv[1] - 100 * k * cr, roll: at0.roll }; hd.T = affine({ x: hd.at.x, y: hd.at.y, r: at0.roll, s: k });
  const bd = body(S, who, B, hd, piv, p), sil = [...bd.sil, hd.F, ...hd.sil];
  let arms = '', asil = [];
  for (const a of p.arms || []) { const r = arm(S, who, B, hd, a, s); arms += r.svg; asil.push(...r.sil); }
  return { base: hd.back + bd.svg + hd.face + hd.front, sil, arms, asil, s };
}
const SHADOW = '#4b2f33';
const cast = (S, from, onto, x, y, b, a) => (from.length && onto.length ? G(`<g opacity="${a}" transform="translate(${f(x)} ${f(y)})" ${S.blur(b)}>${from.map((d) => P(d, SHADOW)).join('')}</g>`, S.clipAll(onto)) : '');
function group(S, list) { // people in drawing order, all arms on top
  const F = list.map(([who, p]) => figure(S, who, p)); let o = '', done = [];
  F.forEach((g) => { o += cast(S, g.sil, done, 14, 16, 12, 0.2) + g.base; done = [...done, ...g.sil]; });
  F.forEach((g) => { o += cast(S, g.asil, done, 9 * g.s, 13 * g.s, 6, 0.26) + G(g.arms); });
  return { svg: o, sil: [...done, ...F.flatMap((g) => g.asil)] };
}

// ---------- poses: [person 1, person 2] ----------
const both = (f) => [f(-1), f(1)];
export const POSES = ['v', 'heart', 'cheek', 'lean', 'laugh', 'wink', 'flower', 'back'];
const POSE = {
  v: [{ turn: 0.3, lean: 0.03, mouth: 'open', eyes: ['smile', 'smile'], head: { roll: 0.1, yaw: 0.14 }, arms: [{ k: 'v', side: -1, at: [-160, -24], r: -0.12, e: [-200, 340] }] },
    { turn: -0.3, lean: -0.03, head: { roll: -0.09, yaw: -0.14 }, arms: [{ k: 'v', side: 1, at: [174, -34], r: 0.14, e: [218, 340] }] }],
  heart: [{ turn: 0.3, lean: 0.05, head: { roll: 0.05, yaw: 0.16, pitch: 0.03 }, arms: [{ k: 'heart', side: -1, at: [-150, 44], r: 0.02, e: [-204, 360] }] },
    { turn: -0.3, lean: -0.02, mouth: 'open', eyes: ['smile', 'smile'], head: { roll: -0.13, yaw: -0.1 }, arms: [{ k: 'heart', side: 1, at: [166, 12], r: 0.1, e: [220, 350] }] }],
  cheek: [{ turn: 0.25, lean: 0.03, head: { roll: 0.12, yaw: 0.08 }, eyes: ['smile', 'smile'], arms: [{ k: 'cheek', side: -1, e: [-212, 340] }] },
    { turn: -0.25, lean: -0.02, head: { roll: -0.12, yaw: -0.08 }, arms: [{ k: 'cheek', side: 1, e: [222, 340] }] }],
  lean: [{ turn: 0.3, lean: 0.07, eyes: ['soft', 'soft'], head: { roll: 0.17, yaw: 0.06, pitch: 0.05 } }, { turn: -0.2, lean: -0.03, head: { roll: -0.13, yaw: -0.1 } }],
  laugh: [{ turn: 0.35, lean: 0.06, eyes: ['laugh', 'laugh'], mouth: 'laugh', head: { roll: -0.02, yaw: 0.18, pitch: -0.08 }, arms: [{ k: 'rest', side: -1, on: [-104, 206], r: 0.3, e: [-196, 350] }] },
    { turn: -0.35, lean: 0.04, eyes: ['laugh', 'laugh'], mouth: 'laugh', head: { roll: 0.07, yaw: -0.16, pitch: -0.12 } }],
  wink: [{ turn: 0.25, lean: 0.03, eyes: ['open', 'laugh'], mouth: 'open', head: { roll: 0.13, yaw: 0.1 }, arms: [{ k: 'poke', side: -1, on: [-163, 180], r: 0.74, e: [-206, 345] }] },
    { turn: -0.25, eyes: ['laugh', 'open'], mouth: 'smirk', head: { roll: 0.05, yaw: -0.12 }, arms: [{ k: 'check', side: 1, e: [196, 370] }] }],
  flower: [{ lean: 0.02, eyes: ['smile', 'smile'], head: { roll: 0.09, yaw: 0.05 }, arms: both((d) => ({ k: 'flower', side: d, e: [d * 118, 340] })) },
    { lean: -0.02, head: { roll: -0.08, yaw: -0.05 }, eyes: ['laugh', 'laugh'], arms: both((d) => ({ k: 'flower', side: d, e: [d * 128, 340] })) }],
  back: [{ turn: 0.3, lean: 0.06, eyes: ['laugh', 'laugh'], mouth: 'open', head: { roll: 0.12, yaw: 0.12 } },
    { turn: -0.3, lean: -0.05, eyes: ['laugh', 'open'], mouth: 'laugh', head: { roll: -0.1, yaw: -0.12 }, arms: [{ k: 'v', side: 1, at: [172, 10], r: 0.2, e: [218, 350] }] }]
};
// where the two stand in each picture: x, y of the neck and size; order = who is behind
const PLACE = {
  v: [[436, 590, 1.08], [752, 570, 1.08]], heart: [[430, 600, 1.1], [748, 574, 1.08]], cheek: [[440, 588, 1.08], [756, 568, 1.08]], lean: [[452, 600, 1.12], [738, 566, 1.1], 1],
  laugh: [[430, 592, 1.08], [758, 566, 1.08]], wink: [[434, 590, 1.1], [764, 572, 1.08]], flower: [[418, 584, 1.08], [778, 566, 1.06]], back: [[448, 590, 1.08], [748, 572, 1.08], 1]
};
const PAPER = [['#e6cfc7', '#cfb0a8'], ['#ccd6dc', '#a9b8c2'], ['#d2d8c8', '#afb9a3'], ['#ecdfc6', '#d3bf9d'], ['#d9d0d9', '#b9adbb'], ['#efd6c3', '#d8b49c'], ['#c9d8d6', '#a3b7b5'], ['#e2d8cc', '#c4b5a5']];

const grain = (i, seed, amount) => `<filter id="${i}" filterUnits="userSpaceOnUse" x="0" y="0" width="1200" height="900" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".72" numOctaves="2" seed="${seed}" result="n"/><feColorMatrix in="n" type="matrix" values="${amount} 0 0 0 ${f((1 - amount) * 50) / 100} ${amount} 0 0 0 ${f((1 - amount) * 50) / 100} ${amount} 0 0 0 ${f((1 - amount) * 50) / 100} 0 0 0 0 1" result="g"/><feBlend in="g" in2="SourceGraphic" mode="soft-light" result="b"/><feComposite in="b" in2="SourceAlpha" operator="in"/></filter>`;
const wrap = (w, h, vb, fit, defs, inner) => `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${vb}" preserveAspectRatio="${fit}"><defs>${defs}</defs>${inner}</svg>`;

export const PHOTOS = 8;
export function photoSVG(i, w = 1280, h = 960) {
  const n = ((i % 8) + 8) % 8, name = POSES[n], S = pen(`ph${n}`), [a, b] = PAPER[n], pl = PLACE[name];
  const ppl = POSE[name].map((p, k) => [k, { ...p, x: pl[k][0], y: pl[k][1], s: pl[k][2] }]);
  if (name === 'lean') ppl[1][1] = { ...ppl[1][1], arms: [{ k: 'hold', side: -1, at: [-440, 66], r: -0.42 }] };
  const g = group(S, pl[2] ? [ppl[1], ppl[0]] : ppl);
  const bg = `<rect width="1200" height="900" fill="${S.lin([150, 0], [1050, 900], [[0, mix(a, '#ffffff', 0.12)], [0.45, a], [1, b]])}"/>` + P(blob(ell(360, 230, 460, 330)), S.rad('#ffffff', 0.34));
  const shadow = `<g opacity=".3" transform="translate(40 30)" ${S.blur(26)}>${g.sil.map((d) => P(d, mix(b, '#5a4040', 0.45))).join('')}</g>`;
  return wrap(w, h, '0 0 1200 900', 'xMidYMid slice', S.defs + grain(`gr${n}`, 3 + n, 0.9), G(bg + shadow + g.svg + `<rect width="1200" height="900" fill="${b}" opacity=".05"/>`, `filter="url(#gr${n})"`));
}
export function personSVG(who, pose = 0, w = 720, h = 900) {
  const name = typeof pose === 'number' ? POSES[((pose % 8) + 8) % 8] : pose, k = who ? 1 : 0, S = pen(`pe${k}${name}`);
  const g = group(S, [[k, { ...(POSE[name] || POSE.v)[k], x: 360, y: k ? 572 : 590, s: 1.08 }]]);
  return wrap(w, h, '0 0 720 900', 'xMidYMax meet', S.defs + grain(`gp${k}${name}`, 5, 0.9), G(g.svg, `filter="url(#gp${k}${name})"`));
}

// ---------- shared backgrounds, like photographs out of focus ----------
const B = {
  sky: (S, stops, y1 = 900) => `<rect x="-100" y="-100" width="1400" height="1100" fill="${S.lin([0, 0], [0, y1], stops)}"/>`,
  box: (x, y, w, h, c, a = 1) => `<rect x="${f(x)}" y="${f(y)}" width="${f(w)}" height="${f(h)}" fill="${c}"${a < 1 ? ` opacity="${a}"` : ''}/>`,
  dot: (x, y, r, c, a = 1) => `<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="${c}"${a < 1 ? ` opacity="${f(a * 100) / 100}"` : ''}/>`,
  soft: (S, b, inner, a = 1) => `<g ${S.blur(b)}${a < 1 ? ` opacity="${a}"` : ''}>${inner}</g>`,
  // out-of-focus light: flat disc with a slightly brighter rim
  bokeh: (x, y, r, c, a) => `<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="${c}" fill-opacity="${f(a * 100) / 100}" stroke="${c}" stroke-opacity="${f(a * 55) / 100}" stroke-width="${f(r * 0.09)}"/>`,
  // clouds, waves, leaves: stretched noise used as a soft mask for one colour
  noise: (id, fx, fy, seed, gain, cut, b, c, a, [x, y, w, h]) => `<filter id="${id}" filterUnits="userSpaceOnUse" x="${x}" y="${y}" width="${w}" height="${h}" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency="${fx} ${fy}" numOctaves="4" seed="${seed}"/><feColorMatrix type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 ${gain} 0 0 0 ${cut}"/><feGaussianBlur stdDeviation="${b}" result="m"/><feFlood flood-color="${c}"/><feComposite in2="m" operator="in"/></filter><rect x="${x}" y="${y}" width="${w}" height="${h}" filter="url(#${id})" opacity="${a}"/>`
};
const SCENE = {
  studio: (S) => B.sky(S, [[0, '#dcd3ca'], [0.62, '#d3c8bd'], [0.74, '#c3b6aa'], [1, '#d8cdc2']]) + B.soft(S, 60, B.dot(300, 220, 330, '#fff8ee', 0.75) + B.dot(1080, 520, 300, '#a99a8e', 0.4)) + B.soft(S, 26, B.box(-100, 640, 1400, 34, '#a89a8d', 0.35)) + B.soft(S, 40, `<ellipse cx="560" cy="860" rx="620" ry="110" fill="#efe6db" opacity=".7"/>`),
  sunset: (S, id) => B.sky(S, [[0, '#7584ab'], [0.24, '#b295b3'], [0.44, '#eba597'], [0.6, '#f9c795'], [0.68, '#fbd8a6']]) + B.noise(id + 'n', 0.0018, 0.011, 8, 3.2, -1.45, 7, '#8f7399', 0.5, [-50, -20, 1300, 420]) + B.noise(id + 'm', 0.0016, 0.014, 21, 3.4, -1.6, 6, '#ffd9b4', 0.75, [-50, 180, 1300, 380]) +
    B.soft(S, 70, B.dot(820, 560, 190, '#ffe2a8', 0.95)) + B.soft(S, 7, B.dot(820, 566, 44, '#fff4d6')) + B.soft(S, 9, P(cut([[-100, 610], [120, 572], [330, 604], [560, 588], [760, 612], [980, 580], [1300, 606]], [[1300, 606], [1300, 760]], [[1300, 760], [-100, 760]]), '#a37a92') + P(cut([[-100, 650], [160, 624], [420, 652], [700, 640], [980, 656], [1300, 628]], [[1300, 628], [1300, 1000]], [[1300, 1000], [-100, 1000]]), '#6d5678')) +
    `<rect x="-100" y="690" width="1400" height="320" fill="${S.lin([0, 690], [0, 900], [[0, '#c98d8c'], [0.5, '#94708c'], [1, '#5c4c6e']])}" ${S.blur(8)}/>` + B.noise(id + 'w', 0.004, 0.05, 4, 4, -2, 3, '#ffd6a6', 0.55, [500, 696, 640, 210]),
  sea: (S, id) => B.sky(S, [[0, '#a9cbdd'], [0.3, '#cfe2e8'], [0.46, '#eef1ec']]) + B.noise(id + 'n', 0.0024, 0.009, 5, 3, -1.35, 9, '#ffffff', 0.85, [-50, 20, 1300, 380]) + `<rect x="-100" y="430" width="1400" height="360" fill="${S.lin([0, 430], [0, 780], [[0, '#6f9fb0'], [0.45, '#83b8bd'], [1, '#b6d9d2']])}" ${S.blur(4)}/>` +
    B.noise(id + 'w', 0.0045, 0.045, 12, 4, -2, 3.5, '#eefaf6', 0.6, [-50, 450, 1300, 330]) + B.noise(id + 'd', 0.003, 0.03, 31, 4, -2.1, 5, '#4f8496', 0.4, [-50, 436, 1300, 240]) + B.soft(S, 12, P(cut([[-100, 770], [200, 742], [520, 776], [820, 752], [1300, 784]], [[1300, 784], [1300, 1000]], [[1300, 1000], [-100, 1000]]), '#f5f5ee') + P(cut([[-100, 806], [220, 786], [540, 812], [860, 796], [1300, 822]], [[1300, 822], [1300, 1000]], [[1300, 1000], [-100, 1000]]), '#dfcbad')),
  blossom: (S, id, r) => { const pinks = ['#f3c3cc', '#f8d8dc', '#eba9b8', '#fbe7e8']; let far = '', near = '', bok = '';
    for (let i = 0; i < 90; i++) { const x = r() * 1300 - 50, y = Math.pow(r(), 1.35) * 760 - 40; far += B.dot(x, y, 34 + r() * 60, pinks[Math.floor(r() * 4)], 0.75); }
    for (let i = 0; i < 70; i++) { const t = r(), side = r() < 0.55, x = side ? r() * 420 - 60 : 780 + r() * 480, y = Math.pow(t, 1.6) * 560 - 50; near += B.dot(x, y, 18 + r() * 30, pinks[Math.floor(r() * 4)], 0.9); }
    for (let i = 0; i < 26; i++) bok += B.bokeh(r() * 1200, r() * 800, 14 + r() * 26, '#fff6f4', 0.2 + r() * 0.25);
    return B.sky(S, [[0, '#cfdfe6'], [0.55, '#eadfde'], [1, '#c9cfae']]) + B.soft(S, 30, far) + B.soft(S, 9, `<path d="M-60 330C160 300 300 210 470 60M120 296C180 220 200 140 190 40M1260 250C1100 230 960 150 860 20M1080 214C1040 290 1010 340 940 372" fill="none" stroke="#7d5d58" stroke-width="20" stroke-linecap="round" opacity=".75"/>`) + B.soft(S, 13, near) + B.soft(S, 2, bok) + B.soft(S, 40, B.box(-100, 780, 1400, 240, '#a9b58c', 0.7)); },
  night: (S, id, r) => { const c = ['#ffd08a', '#ffe7bd', '#ffb067', '#f3f1ff', '#e8707a', '#8fc7e8']; let sky = '', win = '', bk = '';
    for (let x = -60; x < 1260;) { const w = 70 + r() * 110, t = 300 + r() * 260; sky += B.box(x, t, w, 700, mix('#1d2748', '#33406a', r())); for (let k = 0; k < 10; k++) win += B.dot(x + 12 + r() * (w - 24), t + 24 + r() * 380, 4 + r() * 5, c[Math.floor(r() * 4)], 0.8); x += w + r() * 10; }
    for (let i = 0; i < 64; i++) { const y = 470 + r() * 430 - (i % 7 ? 0 : 260); bk += B.bokeh(r() * 1240 - 20, y, 16 + r() * 34, c[Math.floor(Math.pow(r(), 1.5) * 6)], 0.24 + r() * 0.36); }
    return B.sky(S, [[0, '#18203f'], [0.5, '#39406d'], [0.78, '#7a5a78'], [1, '#2c2a48']]) + B.soft(S, 13, sky) + B.soft(S, 5, win) + B.soft(S, 60, B.dot(600, 720, 300, '#ffb877', 0.4)) + B.soft(S, 1.6, bk); },
  forest: (S, id, r) => { const g = ['#6f8f5e', '#8dab6e', '#54754f', '#b1c587', '#466549']; let far = '', tr = '', near = '', bk = '';
    for (let i = 0; i < 70; i++) far += B.dot(r() * 1300 - 50, r() * 640 - 60, 46 + r() * 70, g[Math.floor(r() * 4)], 0.7);
    for (const [x, w, a] of [[70, 58, 0.9], [230, 30, 0.6], [392, 24, 0.5], [560, 20, 0.4], [820, 26, 0.55], [960, 44, 0.75], [1130, 66, 0.95]]) tr += `<path d="M${x} -60C${x + 8} 260 ${x - 10} 520 ${x + 4} 960" stroke="#4d4a3a" stroke-width="${w}" fill="none" opacity="${a}"/>`;
    for (let i = 0; i < 50; i++) near += B.dot(r() < 0.5 ? r() * 300 - 80 : 940 + r() * 320, r() * 900, 26 + r() * 44, g[Math.floor(r() * 5)], 0.85);
    for (let i = 0; i < 40; i++) bk += B.bokeh(240 + r() * 740, r() * 560, 12 + r() * 26, '#f6f5cf', 0.14 + r() * 0.3);
    return B.sky(S, [[0, '#c9d8a4'], [0.5, '#9db77f'], [1, '#5f7a4d']]) + B.soft(S, 30, far) + B.soft(S, 60, B.dot(560, 210, 260, '#fdf9d2', 0.85)) + B.soft(S, 11, tr) + B.soft(S, 18, near) + B.soft(S, 24, `<path d="M420 -60L760 -60L620 960L120 960Z" fill="#fffbd8" opacity=".2"/><ellipse cx="600" cy="900" rx="800" ry="110" fill="#7f9660" opacity=".8"/>`) + B.soft(S, 1.8, bk); },
  snow: (S, id, r) => { let far = '', nr = '', fl = ''; const fir = (x, y, h, c, w) => { let o = ''; for (let k = 0; k < 5; k++) { const t = y - h + h * k * 0.19, q = h * (0.09 + k * 0.062); o += `<path d="M${f(x)} ${f(t)}L${f(x + q)} ${f(t + h * 0.27)}H${f(x - q)}Z" fill="${c}"/><path d="M${f(x)} ${f(t)}L${f(x + q * 0.3)} ${f(t + h * 0.12)}L${f(x - q * 0.86)} ${f(t + h * 0.25)}Z" fill="${w}" opacity=".85"/>`; } return o; };
    for (let i = 0; i < 17; i++) far += fir(i * 78 - 30 + r() * 30, 640 + r() * 20, 230 + r() * 130, '#8ea6b6', '#e3edf2');
    for (const [x, h] of [[40, 560], [214, 430], [1010, 450], [1172, 600]]) nr += fir(x, 760, h, '#5d7a89', '#f1f6f8');
    for (let i = 0; i < 90; i++) fl += B.dot(r() * 1200, r() * 900, 3 + r() * r() * 15, '#ffffff', 0.45 + r() * 0.5);
    return B.sky(S, [[0, '#b9cbd9'], [0.5, '#dde6ec'], [0.72, '#f3f3f1']]) + B.soft(S, 11, far) + B.soft(S, 60, B.dot(400, 330, 240, '#fff6e6', 0.7)) + B.soft(S, 12, nr) + B.soft(S, 14, P(cut([[-100, 690], [260, 660], [600, 694], [940, 664], [1300, 690]], [[1300, 690], [1300, 1000]], [[1300, 1000], [-100, 1000]]), '#f4f7f9') + P(cut([[-100, 800], [340, 770], [760, 812], [1300, 776]], [[1300, 776], [1300, 1000]], [[1300, 1000], [-100, 1000]]), '#dbe5ec')) + B.soft(S, 3, fl); },
  room: (S) => B.sky(S, [[0, '#e3d3c0'], [0.7, '#d8c3ac'], [1, '#c2a88f']]) + B.soft(S, 13, B.box(90, 70, 380, 470, '#fbf6ea') + B.box(108, 88, 164, 434, '#d9e8e6') + B.box(288, 88, 164, 434, '#e6efe6') + B.box(108, 300, 344, 222, '#b9cdb0', 0.6) + B.box(20, 30, 92, 640, '#f4eadc') + B.box(452, 30, 84, 640, '#eee0cd') + B.box(46, 30, 14, 640, '#d9c8b2', 0.8) + B.box(486, 30, 14, 640, '#d3bfa6', 0.8)) +
    B.soft(S, 12, B.box(720, 330, 360, 16, '#a27c5d') + B.box(742, 250, 26, 80, '#8f4450') + B.box(772, 240, 22, 90, '#d9b98c') + B.box(798, 256, 28, 74, '#5f7488') + B.box(832, 246, 20, 84, '#efe5d6') + B.box(700, 110, 120, 96, '#f3eadd') + B.box(714, 124, 92, 68, '#a9b7a4') + B.dot(1000, 296, 34, '#c98f6e') + B.dot(984, 246, 34, '#7e9a72') + B.dot(1022, 252, 32, '#6b8963')) +
    B.soft(S, 60, B.dot(1090, 560, 190, '#ffdf9f', 0.75)) + B.soft(S, 11, `<path d="M1030 470H1150L1184 600H996Z" fill="#fff0cc"/><rect x="1084" y="600" width="12" height="220" fill="#8d6f58"/>`) + B.soft(S, 15, `<path d="M-60 700C200 660 700 660 880 700L900 1000H-60Z" fill="#9a8f86"/><rect x="180" y="640" width="190" height="130" rx="30" fill="#c9a08f"/><rect x="560" y="646" width="180" height="124" rx="30" fill="#e6dccd"/>`) + B.soft(S, 50, `<path d="M120 540L440 540L760 960L260 960Z" fill="#fff6dc" opacity=".35"/>`)
};
export const BACKDROPS = Object.keys(SCENE);
export function backdropSVG(name, w = 1280, h = 960) {
  const n = SCENE[name] ? name : 'studio', S = pen('bd' + n), inner = SCENE[n](S, 'bn' + n, rng(n.length * 131 + n.charCodeAt(1)));
  return wrap(w, h, '0 0 1200 900', 'xMidYMid slice', S.defs + grain('bg' + n, 9, 0.8), G(inner, `filter="url(#bg${n})"`));
}
