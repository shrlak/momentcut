/* Moment Cut · 공식 프레임 (the official holiday frames of 프레임 마켓 / frames/official.json).
 * Original drawings made only with canvas shapes and the app's own fonts (no characters, logos or photos).
 * Load BEFORE the core script in index.html: <script src="frames/official-art.js"></script>
 * window.MCOFFICIAL = {
 *   SPECS            the frames (id = market id, country, ed, mood, names, dates, texts, colours, draw),
 *   bgs()            core background entries 'off_<slug>' (listed:false = not in the background pickers; free, every edition),
 *   lights()         ids of the light ones (core LIGHT_BGS),
 *   over(ctx, L, cfg) the decorations, drawn by the core over the photos when cfg.bg is an official background,
 *   spec(bgId) }
 * A frame file is a normal momentcut-frame whose cfg.bg is 'off_<slug>', so it is small, works in every layout
 * (4·6·9컷) and needs no frame pictures. Without this file the background falls back to the edition's own (no art). */
(() => {
'use strict';
const TAU = Math.PI * 2;
function rng(seed) { let a = seed | 0; return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
const P = (ctx, fn) => { ctx.save(); try { fn(); } finally { ctx.restore(); } };
function rr(ctx, x, y, w, h, r) { r = Math.min(r, w / 2, h / 2); ctx.beginPath(); ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r); ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath(); }

/* ---------------- motifs (centre x,y; size s) ---------------- */
function star(ctx, x, y, r, col, n = 5, inner = 0.45, rot = -Math.PI / 2) {
  ctx.beginPath(); for (let i = 0; i < n * 2; i++) { const a = rot + i * Math.PI / n, rr_ = i % 2 ? r * inner : r; ctx.lineTo(x + Math.cos(a) * rr_, y + Math.sin(a) * rr_); }
  ctx.closePath(); ctx.fillStyle = col; ctx.fill();
}
function sparkle(ctx, x, y, r, col) {
  ctx.beginPath(); ctx.moveTo(x, y - r); ctx.quadraticCurveTo(x, y, x + r, y); ctx.quadraticCurveTo(x, y, x, y + r); ctx.quadraticCurveTo(x, y, x - r, y); ctx.quadraticCurveTo(x, y, x, y - r);
  ctx.fillStyle = col; ctx.fill();
}
function dot(ctx, x, y, r, col) { ctx.beginPath(); ctx.arc(x, y, r, 0, TAU); ctx.fillStyle = col; ctx.fill(); }
function heart(ctx, x, y, s, col) {
  const h = s / 2; ctx.beginPath(); ctx.moveTo(x, y + h * 0.9);
  ctx.bezierCurveTo(x - h * 1.9, y - h * 0.2, x - h * 0.9, y - h * 1.5, x, y - h * 0.45);
  ctx.bezierCurveTo(x + h * 0.9, y - h * 1.5, x + h * 1.9, y - h * 0.2, x, y + h * 0.9); ctx.fillStyle = col; ctx.fill();
}
function leafOval(ctx, x, y, len, wid, ang, col, vein) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(ang); ctx.beginPath(); ctx.moveTo(0, 0); ctx.quadraticCurveTo(len * 0.5, -wid, len, 0); ctx.quadraticCurveTo(len * 0.5, wid, 0, 0);
    ctx.fillStyle = col; ctx.fill(); if (vein) { ctx.strokeStyle = vein; ctx.lineWidth = Math.max(1, wid * 0.12); ctx.beginPath(); ctx.moveTo(len * 0.08, 0); ctx.lineTo(len * 0.85, 0); ctx.stroke(); } });
}
function flower(ctx, x, y, r, petal, center, n = 5, rot = 0, petalW = 0.62) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); for (let i = 0; i < n; i++) { ctx.rotate(TAU / n); ctx.beginPath(); ctx.ellipse(0, -r * 0.55, r * petalW * 0.62, r * 0.55, 0, 0, TAU); ctx.fillStyle = petal; ctx.fill(); }
    dot(ctx, 0, 0, r * 0.24, center); });
}
// 무궁화 (rose of Sharon): five broad petals, a deep red heart with fine rays, a pale stamen
function mugunghwa(ctx, x, y, r, rot = 0, petal = '#f4b6c8') {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot);
    for (let i = 0; i < 5; i++) { ctx.rotate(TAU / 5); ctx.beginPath(); ctx.moveTo(0, 0); ctx.bezierCurveTo(-r * 0.75, -r * 0.35, -r * 0.6, -r * 1.05, 0, -r); ctx.bezierCurveTo(r * 0.6, -r * 1.05, r * 0.75, -r * 0.35, 0, 0); ctx.fillStyle = petal; ctx.fill(); }
    const g = ctx.createRadialGradient(0, 0, 0, 0, 0, r * 0.45); g.addColorStop(0, '#9e1638'); g.addColorStop(0.75, 'rgba(178,30,70,.85)'); g.addColorStop(1, 'rgba(178,30,70,0)');
    ctx.fillStyle = g; ctx.beginPath(); ctx.arc(0, 0, r * 0.45, 0, TAU); ctx.fill();
    ctx.strokeStyle = '#fff3c4'; ctx.lineWidth = r * 0.05; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(r * 0.12, -r * 0.42); ctx.stroke(); dot(ctx, r * 0.13, -r * 0.45, r * 0.06, '#fff3c4'); });
}
// carnation: a ruffled bloom on a green calyx
function carnation(ctx, x, y, s, col = '#d8344f', hi = '#f27a8c', rot = 0) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot);
    ctx.strokeStyle = '#4f7a46'; ctx.lineWidth = s * 0.06; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(0, s * 0.15); ctx.quadraticCurveTo(-s * 0.06, s * 0.6, s * 0.02, s * 0.95); ctx.stroke();
    leafOval(ctx, 0, s * 0.62, s * 0.34, s * 0.06, -0.7, '#5d8a52'); leafOval(ctx, 0, s * 0.72, s * 0.3, s * 0.05, Math.PI + 0.6, '#5d8a52');
    ctx.beginPath(); ctx.moveTo(-s * 0.13, s * 0.02); ctx.lineTo(s * 0.13, s * 0.02); ctx.lineTo(s * 0.07, s * 0.24); ctx.lineTo(-s * 0.07, s * 0.24); ctx.closePath(); ctx.fillStyle = '#5d8a52'; ctx.fill();
    const ruff = (cx, cy, rad, c) => { ctx.beginPath(); for (let i = 0; i <= 28; i++) { const a = Math.PI + i / 28 * Math.PI, rr_ = rad * (i % 2 ? 0.86 : 1); ctx.lineTo(cx + Math.cos(a) * rr_, cy + Math.sin(a) * rr_ * 0.8); } ctx.closePath(); ctx.fillStyle = c; ctx.fill(); };
    ruff(0, s * 0.02, s * 0.34, col); ruff(-s * 0.1, -s * 0.06, s * 0.2, hi); ruff(s * 0.11, -s * 0.05, s * 0.2, hi); ruff(0, -s * 0.12, s * 0.2, col); });
}
function moon(ctx, x, y, r, col = '#fff1c9', glow = 'rgba(255,228,160,.35)') {
  const g = ctx.createRadialGradient(x, y, r * 0.8, x, y, r * 2.2); g.addColorStop(0, glow); g.addColorStop(1, 'rgba(255,228,160,0)');
  ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, r * 2.2, 0, TAU); ctx.fill(); dot(ctx, x, y, r, col);
  ctx.globalAlpha = 0.12; dot(ctx, x - r * 0.3, y - r * 0.2, r * 0.22, '#b48a3c'); dot(ctx, x + r * 0.35, y + r * 0.25, r * 0.15, '#b48a3c'); ctx.globalAlpha = 1;
}
function crescent(ctx, x, y, r, col) { P(ctx, () => { ctx.beginPath(); ctx.arc(x, y, r, 0, TAU); ctx.arc(x + r * 0.45, y - r * 0.2, r * 0.85, 0, TAU, true); ctx.fillStyle = col; ctx.fill('evenodd'); }); }
function songpyeon(ctx, x, y, s, col, rot = 0) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); ctx.beginPath(); ctx.moveTo(-s * 0.5, s * 0.15); ctx.bezierCurveTo(-s * 0.45, -s * 0.42, s * 0.45, -s * 0.42, s * 0.5, s * 0.15); ctx.quadraticCurveTo(0, s * 0.3, -s * 0.5, s * 0.15); ctx.closePath();
    ctx.fillStyle = col; ctx.fill(); ctx.globalAlpha = 0.35; ctx.beginPath(); ctx.ellipse(-s * 0.12, -s * 0.1, s * 0.16, s * 0.06, -0.3, 0, TAU); ctx.fillStyle = '#fff'; ctx.fill(); ctx.globalAlpha = 1;
    ctx.strokeStyle = 'rgba(0,0,0,.12)'; ctx.lineWidth = s * 0.03; ctx.beginPath(); ctx.moveTo(-s * 0.42, s * 0.12); ctx.quadraticCurveTo(0, s * 0.24, s * 0.42, s * 0.12); ctx.stroke(); });
}
function persimmon(ctx, x, y, r) {
  const g = ctx.createRadialGradient(x - r * 0.3, y - r * 0.3, r * 0.1, x, y, r); g.addColorStop(0, '#ffb15c'); g.addColorStop(1, '#e0651e');
  ctx.fillStyle = g; ctx.beginPath(); ctx.ellipse(x, y, r, r * 0.86, 0, 0, TAU); ctx.fill();
  for (let i = 0; i < 4; i++) leafOval(ctx, x, y - r * 0.78, r * 0.55, r * 0.2, -Math.PI / 2 + (i - 1.5) * 0.9, '#4e7a3a');
  ctx.strokeStyle = '#5b3a1f'; ctx.lineWidth = r * 0.12; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(x, y - r * 0.8); ctx.lineTo(x + r * 0.08, y - r * 1.05); ctx.stroke();
}
// maple-like leaf (7 points)
function maple(ctx, x, y, s, rot, col) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); ctx.beginPath();
    const pts = [[0, -1], [0.18, -0.55], [0.55, -0.72], [0.42, -0.3], [0.95, -0.2], [0.5, 0.05], [0.62, 0.45], [0.1, 0.3], [0.05, 0.7], [-0.05, 0.7], [-0.1, 0.3], [-0.62, 0.45], [-0.5, 0.05], [-0.95, -0.2], [-0.42, -0.3], [-0.55, -0.72], [-0.18, -0.55]];
    pts.forEach(([a, b], i) => (i ? ctx.lineTo : ctx.moveTo).call(ctx, a * s * 0.5, b * s * 0.5)); ctx.closePath(); ctx.fillStyle = col; ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,.16)'; ctx.lineWidth = s * 0.025; ctx.beginPath(); ctx.moveTo(0, s * 0.35); ctx.lineTo(0, -s * 0.38); ctx.moveTo(0, 0); ctx.lineTo(s * 0.32, -s * 0.12); ctx.moveTo(0, 0); ctx.lineTo(-s * 0.32, -s * 0.12); ctx.stroke(); });
}
function pumpkin(ctx, x, y, s, col = '#ef8a2c', face) {
  P(ctx, () => { ctx.translate(x, y); const w = s * 0.5, h = s * 0.4;
    for (const [dx, sc, c] of [[-0.42, 0.62, '#d9721c'], [0.42, 0.62, '#d9721c'], [0, 0.7, col]]) { ctx.beginPath(); ctx.ellipse(dx * w, 0, w * sc, h, 0, 0, TAU); ctx.fillStyle = c; ctx.fill(); }
    ctx.fillStyle = '#5b7a2e'; rr(ctx, -s * 0.04, -h - s * 0.14, s * 0.08, s * 0.17, s * 0.03); ctx.fill();
    leafOval(ctx, s * 0.02, -h - s * 0.04, s * 0.22, s * 0.07, -0.5, '#6f9a3a');
    if (face) { ctx.fillStyle = '#3a1d0b'; ctx.beginPath(); ctx.moveTo(-w * 0.42, -h * 0.25); ctx.lineTo(-w * 0.18, -h * 0.25); ctx.lineTo(-w * 0.3, -h * 0.55); ctx.closePath(); ctx.fill();
      ctx.beginPath(); ctx.moveTo(w * 0.42, -h * 0.25); ctx.lineTo(w * 0.18, -h * 0.25); ctx.lineTo(w * 0.3, -h * 0.55); ctx.closePath(); ctx.fill();
      ctx.beginPath(); ctx.moveTo(-w * 0.45, h * 0.15); ctx.quadraticCurveTo(0, h * 0.7, w * 0.45, h * 0.15); ctx.quadraticCurveTo(0, h * 0.4, -w * 0.45, h * 0.15); ctx.fill(); } });
}
function bat(ctx, x, y, s, col = '#2a1838', rot = 0) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); ctx.fillStyle = col;
    for (const d of [-1, 1]) { ctx.beginPath(); ctx.moveTo(0, -s * 0.06); ctx.quadraticCurveTo(d * s * 0.22, -s * 0.34, d * s * 0.5, -s * 0.24);
      ctx.quadraticCurveTo(d * s * 0.42, -s * 0.04, d * s * 0.36, s * 0.08); ctx.quadraticCurveTo(d * s * 0.3, -s * 0.02, d * s * 0.22, s * 0.06);
      ctx.quadraticCurveTo(d * s * 0.16, -s * 0.02, d * s * 0.08, s * 0.08); ctx.lineTo(0, s * 0.06); ctx.closePath(); ctx.fill(); }
    ctx.beginPath(); ctx.ellipse(0, 0, s * 0.09, s * 0.14, 0, 0, TAU); ctx.fill();
    ctx.beginPath(); ctx.moveTo(-s * 0.07, -s * 0.08); ctx.lineTo(-s * 0.06, -s * 0.2); ctx.lineTo(-s * 0.02, -s * 0.11); ctx.lineTo(s * 0.02, -s * 0.11); ctx.lineTo(s * 0.06, -s * 0.2); ctx.lineTo(s * 0.07, -s * 0.08); ctx.fill();
    dot(ctx, -s * 0.03, -s * 0.05, s * 0.018, '#ffb35c'); dot(ctx, s * 0.03, -s * 0.05, s * 0.018, '#ffb35c'); });
}
function ghost(ctx, x, y, s, rot = 0) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); const w = s * 0.36, h = s * 0.5; ctx.beginPath(); ctx.moveTo(-w, 0); ctx.arc(0, -h * 0.25, w, Math.PI, 0); ctx.lineTo(w, h * 0.55);
    for (let i = 0; i < 4; i++) { const x1 = w - (i + 0.5) * w / 2, x2 = w - (i + 1) * w / 2; ctx.quadraticCurveTo(x1, h * (i % 2 ? 0.75 : 0.38), x2, h * 0.55); }
    ctx.closePath(); ctx.fillStyle = '#fbf6ec'; ctx.fill(); ctx.strokeStyle = 'rgba(31,28,43,.25)'; ctx.lineWidth = s * 0.02; ctx.stroke();
    dot(ctx, -w * 0.35, -h * 0.25, s * 0.045, '#2a1838'); dot(ctx, w * 0.35, -h * 0.25, s * 0.045, '#2a1838'); ctx.globalAlpha = 0.5; dot(ctx, -w * 0.62, -h * 0.05, s * 0.04, '#f49ab0'); dot(ctx, w * 0.62, -h * 0.05, s * 0.04, '#f49ab0'); ctx.globalAlpha = 1; });
}
function shamrock(ctx, x, y, s, col = '#3f9a52', rot = 0) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot);
    ctx.strokeStyle = col; ctx.lineWidth = s * 0.07; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.quadraticCurveTo(s * 0.08, s * 0.3, s * 0.02, s * 0.5); ctx.stroke();
    for (let i = 0; i < 3; i++) P(ctx, () => { ctx.rotate(-Math.PI / 2 + (i - 1) * 2.1 + Math.PI / 2); heart(ctx, 0, -s * 0.2, s * 0.42, col); }); });
}
function coin(ctx, x, y, r) { dot(ctx, x, y, r, '#d6a92e'); dot(ctx, x, y, r * 0.78, '#f2cf5b'); ctx.globalAlpha = 0.5; sparkle(ctx, x - r * 0.25, y - r * 0.25, r * 0.35, '#fff'); ctx.globalAlpha = 1; }
function egg(ctx, x, y, s, base, a, b, rot = 0, pat = 0) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); ctx.beginPath(); ctx.moveTo(0, -s * 0.5); ctx.bezierCurveTo(s * 0.42, -s * 0.5, s * 0.42, s * 0.42, 0, s * 0.42); ctx.bezierCurveTo(-s * 0.42, s * 0.42, -s * 0.42, -s * 0.5, 0, -s * 0.5);
    ctx.fillStyle = base; ctx.fill(); ctx.clip();
    if (pat === 0) { ctx.fillStyle = a; ctx.fillRect(-s, -s * 0.06, s * 2, s * 0.14); ctx.fillStyle = b; for (let i = -3; i <= 3; i++) dot(ctx, i * s * 0.14, -s * 0.24, s * 0.04, b); }
    else if (pat === 1) { ctx.strokeStyle = a; ctx.lineWidth = s * 0.06; ctx.beginPath(); for (let i = -4; i <= 4; i++) ctx.lineTo(i * s * 0.1, (i % 2 ? 0.05 : -0.05) * s); ctx.stroke(); ctx.fillStyle = b; ctx.fillRect(-s, s * 0.16, s * 2, s * 0.06); }
    else { ctx.fillStyle = a; for (let yy = -0.35; yy < 0.4; yy += 0.18) for (let xx = -0.35; xx < 0.4; xx += 0.18) dot(ctx, xx * s, yy * s, s * 0.035, a); ctx.fillStyle = b; ctx.fillRect(-s, s * 0.1, s * 2, s * 0.05); } });
}
function tulip(ctx, x, y, s, col, rot = 0) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); ctx.strokeStyle = '#5d8a52'; ctx.lineWidth = s * 0.06; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, s * 0.9); ctx.stroke();
    leafOval(ctx, 0, s * 0.85, s * 0.45, s * 0.1, -1.2, '#6c9a5c');
    ctx.beginPath(); ctx.moveTo(-s * 0.22, -s * 0.28); ctx.lineTo(-s * 0.11, -s * 0.12); ctx.lineTo(0, -s * 0.3); ctx.lineTo(s * 0.11, -s * 0.12); ctx.lineTo(s * 0.22, -s * 0.28); ctx.quadraticCurveTo(s * 0.26, s * 0.12, 0, s * 0.12); ctx.quadraticCurveTo(-s * 0.26, s * 0.12, -s * 0.22, -s * 0.28);
    ctx.fillStyle = col; ctx.fill(); });
}
function bunny(ctx, x, y, s, col = '#fbf6ec') {   // a sitting bunny seen from behind
  P(ctx, () => { ctx.translate(x, y); ctx.fillStyle = col; ctx.strokeStyle = 'rgba(31,28,43,.18)'; ctx.lineWidth = s * 0.02;
    const shape = (f) => { f(); ctx.fill(); ctx.stroke(); };
    shape(() => { ctx.beginPath(); ctx.ellipse(-s * 0.09, -s * 0.42, s * 0.06, s * 0.17, -0.15, 0, TAU); });
    shape(() => { ctx.beginPath(); ctx.ellipse(s * 0.09, -s * 0.42, s * 0.06, s * 0.17, 0.15, 0, TAU); });
    shape(() => { ctx.beginPath(); ctx.ellipse(0, s * 0.1, s * 0.27, s * 0.3, 0, 0, TAU); });
    shape(() => { ctx.beginPath(); ctx.arc(0, -s * 0.2, s * 0.17, 0, TAU); });
    dot(ctx, 0, s * 0.33, s * 0.07, '#fff'); ctx.globalAlpha = 0.6; ctx.beginPath(); ctx.ellipse(-s * 0.09, -s * 0.42, s * 0.025, s * 0.11, -0.15, 0, TAU); ctx.fillStyle = '#f4b3c2'; ctx.fill();
    ctx.beginPath(); ctx.ellipse(s * 0.09, -s * 0.42, s * 0.025, s * 0.11, 0.15, 0, TAU); ctx.fill(); ctx.globalAlpha = 1; });
}
function firework(ctx, x, y, r, col, n = 14, seed = 1) {
  const R = rng(seed); P(ctx, () => { ctx.strokeStyle = col; ctx.fillStyle = col; ctx.lineCap = 'round'; ctx.lineWidth = Math.max(1.2, r * 0.05);
    for (let i = 0; i < n; i++) { const a = i / n * TAU + R() * 0.1, r1 = r * (0.3 + R() * 0.1), r2 = r * (0.82 + R() * 0.18); ctx.beginPath(); ctx.moveTo(x + Math.cos(a) * r1, y + Math.sin(a) * r1); ctx.lineTo(x + Math.cos(a) * r2, y + Math.sin(a) * r2); ctx.stroke(); dot(ctx, x + Math.cos(a) * (r2 + r * 0.1), y + Math.sin(a) * (r2 + r * 0.1), r * 0.04, col); }
    dot(ctx, x, y, r * 0.08, col); });
}
function tie(ctx, x, y, s, col = '#2f4f8a', stripe = '#c9a14a', rot = 0) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); ctx.beginPath(); ctx.moveTo(-s * 0.1, -s * 0.5); ctx.lineTo(s * 0.1, -s * 0.5); ctx.lineTo(s * 0.06, -s * 0.36); ctx.lineTo(-s * 0.06, -s * 0.36); ctx.closePath(); ctx.fillStyle = col; ctx.fill();
    ctx.beginPath(); ctx.moveTo(-s * 0.06, -s * 0.34); ctx.lineTo(s * 0.06, -s * 0.34); ctx.lineTo(s * 0.16, s * 0.32); ctx.lineTo(0, s * 0.5); ctx.lineTo(-s * 0.16, s * 0.32); ctx.closePath(); ctx.fill(); ctx.save(); ctx.clip();
    ctx.strokeStyle = stripe; ctx.lineWidth = s * 0.04; for (let i = -6; i < 6; i++) { ctx.beginPath(); ctx.moveTo(-s * 0.3, i * s * 0.12); ctx.lineTo(s * 0.3, i * s * 0.12 - s * 0.2); ctx.stroke(); } ctx.restore(); });
}
function pinwheel(ctx, x, y, s, cols, rot = 0) {
  P(ctx, () => { ctx.strokeStyle = '#8a6a44'; ctx.lineWidth = s * 0.05; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x, y + s * 0.9); ctx.stroke(); ctx.translate(x, y); ctx.rotate(rot);
    for (let i = 0; i < 4; i++) { ctx.rotate(Math.PI / 2); ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(s * 0.42, -s * 0.42); ctx.lineTo(0, -s * 0.48); ctx.closePath(); ctx.fillStyle = cols[i % cols.length]; ctx.fill(); }
    dot(ctx, 0, 0, s * 0.05, '#fff'); });
}
function balloon(ctx, x, y, s, col) {
  P(ctx, () => { ctx.strokeStyle = 'rgba(80,70,90,.55)'; ctx.lineWidth = Math.max(1, s * 0.02); ctx.beginPath(); ctx.moveTo(x, y + s * 0.42); ctx.bezierCurveTo(x - s * 0.1, y + s * 0.7, x + s * 0.1, y + s * 0.85, x, y + s * 1.1); ctx.stroke();
    ctx.beginPath(); ctx.ellipse(x, y, s * 0.32, s * 0.4, 0, 0, TAU); ctx.fillStyle = col; ctx.fill(); ctx.beginPath(); ctx.moveTo(x - s * 0.05, y + s * 0.44); ctx.lineTo(x + s * 0.05, y + s * 0.44); ctx.lineTo(x, y + s * 0.38); ctx.fill();
    ctx.globalAlpha = 0.4; ctx.beginPath(); ctx.ellipse(x - s * 0.12, y - s * 0.16, s * 0.06, s * 0.12, 0.4, 0, TAU); ctx.fillStyle = '#fff'; ctx.fill(); ctx.globalAlpha = 1; });
}
function pine(ctx, x, y, len, ang, col = '#2f5d43') {   // a pine sprig: a stem with needle pairs
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(ang); ctx.strokeStyle = '#6b4a2a'; ctx.lineWidth = len * 0.03; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(len, 0); ctx.stroke();
    ctx.strokeStyle = col; ctx.lineWidth = len * 0.022; for (let t = 0.08; t < 1; t += 0.07) { const px = len * t, n = len * 0.22 * (1 - t * 0.45); ctx.beginPath(); ctx.moveTo(px, 0); ctx.lineTo(px + n * 0.6, -n); ctx.moveTo(px, 0); ctx.lineTo(px + n * 0.6, n); ctx.stroke(); } });
}
function berries(ctx, x, y, r, col = '#b3263a') { dot(ctx, x, y, r, col); dot(ctx, x + r * 1.6, y + r * 0.4, r * 0.9, col); dot(ctx, x + r * 0.6, y + r * 1.5, r * 0.85, col); ctx.globalAlpha = 0.5; dot(ctx, x - r * 0.3, y - r * 0.3, r * 0.3, '#fff'); ctx.globalAlpha = 1; }
function ornament(ctx, x, y, r, col, band = '#f2d27a') {
  P(ctx, () => { ctx.strokeStyle = '#b99560'; ctx.lineWidth = Math.max(1, r * 0.06); ctx.beginPath(); ctx.moveTo(x, y - r * 1.1); ctx.lineTo(x, y - r * 2.4); ctx.stroke();
    ctx.fillStyle = '#c9a85c'; rr(ctx, x - r * 0.25, y - r * 1.22, r * 0.5, r * 0.3, r * 0.06); ctx.fill(); dot(ctx, x, y, r, col);
    ctx.save(); ctx.beginPath(); ctx.arc(x, y, r, 0, TAU); ctx.clip(); ctx.fillStyle = band; ctx.fillRect(x - r, y - r * 0.12, r * 2, r * 0.24); ctx.restore();
    ctx.globalAlpha = 0.35; dot(ctx, x - r * 0.35, y - r * 0.4, r * 0.22, '#fff'); ctx.globalAlpha = 1; });
}
function bow(ctx, x, y, s, col) {
  P(ctx, () => { ctx.translate(x, y); ctx.fillStyle = col;
    ctx.beginPath(); ctx.moveTo(0, 0); ctx.bezierCurveTo(-s * 0.45, -s * 0.35, -s * 0.55, s * 0.25, 0, 0); ctx.fill(); ctx.beginPath(); ctx.moveTo(0, 0); ctx.bezierCurveTo(s * 0.45, -s * 0.35, s * 0.55, s * 0.25, 0, 0); ctx.fill();
    ctx.beginPath(); ctx.moveTo(-s * 0.03, 0); ctx.lineTo(-s * 0.22, s * 0.45); ctx.lineTo(-s * 0.12, s * 0.42); ctx.lineTo(0, s * 0.05); ctx.lineTo(s * 0.12, s * 0.42); ctx.lineTo(s * 0.22, s * 0.45); ctx.lineTo(s * 0.03, 0); ctx.fill();
    dot(ctx, 0, 0, s * 0.07, col); });
}
function nut(ctx, x, y, s, kind, rot = 0) {   // 부럼: walnut, peanut, chestnut
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot);
    if (kind === 0) { ctx.beginPath(); ctx.ellipse(0, 0, s * 0.42, s * 0.36, 0, 0, TAU); ctx.fillStyle = '#b88a56'; ctx.fill(); ctx.strokeStyle = '#7d5730'; ctx.lineWidth = s * 0.05; ctx.beginPath(); ctx.moveTo(0, -s * 0.36); ctx.bezierCurveTo(s * 0.1, -s * 0.1, -s * 0.1, s * 0.1, 0, s * 0.36); ctx.stroke(); ctx.beginPath(); ctx.arc(-s * 0.18, -s * 0.05, s * 0.1, 0.5, 2.5); ctx.stroke(); ctx.beginPath(); ctx.arc(s * 0.18, s * 0.05, s * 0.1, 3.6, 5.6); ctx.stroke(); }
    else if (kind === 1) { ctx.fillStyle = '#d9b27a'; ctx.beginPath(); ctx.ellipse(-s * 0.18, 0, s * 0.22, s * 0.2, 0, 0, TAU); ctx.ellipse(s * 0.18, 0, s * 0.22, s * 0.2, 0, 0, TAU); ctx.fill(); ctx.fillStyle = '#bf9459'; for (let i = -2; i <= 2; i++) dot(ctx, i * s * 0.12, 0, s * 0.03, '#bf9459'); }
    else { ctx.beginPath(); ctx.moveTo(0, -s * 0.4); ctx.quadraticCurveTo(s * 0.45, -s * 0.05, s * 0.32, s * 0.3); ctx.quadraticCurveTo(0, s * 0.42, -s * 0.32, s * 0.3); ctx.quadraticCurveTo(-s * 0.45, -s * 0.05, 0, -s * 0.4); ctx.fillStyle = '#7a3f1d'; ctx.fill(); ctx.fillStyle = '#d9b98a'; ctx.beginPath(); ctx.ellipse(0, s * 0.27, s * 0.3, s * 0.1, 0, 0, TAU); ctx.fill(); ctx.globalAlpha = 0.35; dot(ctx, -s * 0.1, -s * 0.12, s * 0.07, '#fff'); ctx.globalAlpha = 1; } });
}
function irisLeaves(ctx, x, y, h, col = '#3f7a4a', flip = 1) {   // 창포 blades
  P(ctx, () => { ctx.translate(x, y); ctx.scale(flip, 1); ctx.fillStyle = col;
    for (const [dx, a, l] of [[0, -0.12, 1], [h * 0.06, 0.05, 0.85], [-h * 0.05, -0.28, 0.75], [h * 0.12, 0.2, 0.65]]) { ctx.save(); ctx.translate(dx, 0); ctx.rotate(a); ctx.beginPath(); ctx.moveTo(-h * 0.025, 0); ctx.quadraticCurveTo(-h * 0.03, -h * l * 0.6, 0, -h * l); ctx.quadraticCurveTo(h * 0.03, -h * l * 0.6, h * 0.025, 0); ctx.closePath(); ctx.fill(); ctx.restore(); } });
}
function swing(ctx, x, y, h, col = '#c8202f') {   // 그네 with a skirt figure kept abstract: ropes + seat + ribbon
  P(ctx, () => { ctx.strokeStyle = '#7a5a3a'; ctx.lineWidth = h * 0.02; ctx.beginPath(); ctx.moveTo(x - h * 0.15, y - h * 0.5); ctx.lineTo(x - h * 0.1, y + h * 0.3); ctx.moveTo(x + h * 0.15, y - h * 0.5); ctx.lineTo(x + h * 0.1, y + h * 0.3); ctx.stroke();
    ctx.fillStyle = '#8a5a2b'; rr(ctx, x - h * 0.15, y + h * 0.28, h * 0.3, h * 0.05, h * 0.02); ctx.fill(); bow(ctx, x - h * 0.13, y - h * 0.05, h * 0.18, col); bow(ctx, x + h * 0.13, y - h * 0.05, h * 0.18, '#2f6fd0'); });
}
function wheelCake(ctx, x, y, r) {   // 수리취떡: a round rice cake with a wheel stamp
  dot(ctx, x, y, r, '#5f8a4a'); P(ctx, () => { ctx.strokeStyle = 'rgba(255,255,255,.45)'; ctx.lineWidth = r * 0.08; ctx.beginPath(); ctx.arc(x, y, r * 0.62, 0, TAU); ctx.stroke(); for (let i = 0; i < 8; i++) { const a = i / 8 * TAU; ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + Math.cos(a) * r * 0.62, y + Math.sin(a) * r * 0.62); ctx.stroke(); } });
}
function apple(ctx, x, y, s) {
  P(ctx, () => { ctx.translate(x, y); ctx.beginPath(); ctx.moveTo(0, -s * 0.28); ctx.bezierCurveTo(s * 0.5, -s * 0.5, s * 0.55, s * 0.3, s * 0.1, s * 0.42); ctx.quadraticCurveTo(0, s * 0.38, -s * 0.1, s * 0.42); ctx.bezierCurveTo(-s * 0.55, s * 0.3, -s * 0.5, -s * 0.5, 0, -s * 0.28);
    ctx.fillStyle = '#c8303a'; ctx.fill(); ctx.strokeStyle = '#5b3a1f'; ctx.lineWidth = s * 0.05; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(0, -s * 0.28); ctx.lineTo(s * 0.04, -s * 0.46); ctx.stroke();
    leafOval(ctx, s * 0.04, -s * 0.4, s * 0.26, s * 0.08, -0.4, '#5d8a52'); ctx.globalAlpha = 0.35; ctx.beginPath(); ctx.ellipse(-s * 0.18, -s * 0.08, s * 0.06, s * 0.12, 0.3, 0, TAU); ctx.fillStyle = '#fff'; ctx.fill(); ctx.globalAlpha = 1; });
}
function wheat(ctx, x, y, h, ang, col = '#c9a14a') {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(ang); ctx.strokeStyle = col; ctx.lineWidth = h * 0.025; ctx.lineCap = 'round'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, -h); ctx.stroke();
    for (let i = 0; i < 6; i++) { const yy = -h * (0.45 + i * 0.09); leafOval(ctx, 0, yy, h * 0.15, h * 0.045, -2.3, col); leafOval(ctx, 0, yy, h * 0.15, h * 0.045, -0.85, col); } leafOval(ctx, 0, -h, h * 0.13, h * 0.04, -Math.PI / 2, col); });
}
function jamo(ctx, x, y, s, ch, col, rot = 0, alpha = 1) {
  P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); ctx.globalAlpha = alpha; ctx.font = `${Math.round(s)}px 'Song Myung', 'Nanum Brush Script', serif`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillStyle = col; ctx.fillText(ch, 0, 0); });
}
function lace(ctx, x0, x1, y, r, col) {   // a scalloped lace edge
  P(ctx, () => { ctx.fillStyle = col; ctx.beginPath(); ctx.moveTo(x0, y); for (let x = x0; x < x1; x += r * 2) ctx.arc(x + r, y, r, Math.PI, 0, true); ctx.lineTo(x1, y - r * 0.1); ctx.lineTo(x0, y - r * 0.1); ctx.closePath(); ctx.fill();
    ctx.globalCompositeOperation = 'destination-out'; for (let x = x0; x < x1; x += r * 2) dot(ctx, x + r, y + r * 0.45, r * 0.22, '#000'); });
}
function stripes(ctx, x, y, w, h, a, b, n) { for (let i = 0; i < n; i++) { ctx.fillStyle = i % 2 ? b : a; ctx.fillRect(x, y + i * h / n, w, h / n + 0.5); } }
function cloudKR(ctx, x, y, s, col) {   // 구름무늬: a spiral cloud
  P(ctx, () => { ctx.strokeStyle = col; ctx.lineWidth = s * 0.07; ctx.lineCap = 'round'; ctx.beginPath(); ctx.arc(x, y, s * 0.22, Math.PI * 0.2, Math.PI * 2); ctx.arc(x - s * 0.06, y + s * 0.02, s * 0.12, 0, Math.PI * 1.6); ctx.stroke();
    ctx.beginPath(); ctx.arc(x + s * 0.32, y + s * 0.06, s * 0.16, Math.PI, Math.PI * 2.4); ctx.stroke(); ctx.beginPath(); ctx.moveTo(x - s * 0.45, y + s * 0.22); ctx.lineTo(x + s * 0.5, y + s * 0.22); ctx.stroke(); });
}
const ART = (name, ctx, x, y, s, rot = 0) => { const A = window.MC && window.MC.ART; if (!A || !A[name]) return; P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); A[name](ctx, s); }); };

/* ---------------- layout helpers ---------------- */
function rule(ctx, L, col, inset, w) {
  const k = L.k, i = (inset || 13) * k; ctx.strokeStyle = col; ctx.lineWidth = (w || 1.4) * k;
  ctx.strokeRect(i, i, L.W - 2 * i, L.H - 2 * i); ctx.lineWidth = (w || 1.4) * k * 0.6; ctx.strokeRect(i + 4.5 * k, i + 4.5 * k, L.W - 2 * i - 9 * k, L.H - 2 * i - 9 * k);
}
// free spots in the margins: not on a photo, not on the footer text
function freeSpots(L, n, seed, pad) {
  const R = rng(seed), out = [], f = L.footer, pd = pad || 6, tx = L.W * 0.2;
  for (let t = 0; t < n * 60 && out.length < n; t++) {
    const x = R() * L.W, y = R() * L.H;
    if (x < 10 || y < 10 || x > L.W - 10 || y > L.H - 10) continue;
    if (L.slots.some((s) => x > s.x - pd && x < s.x + s.w + pd && y > s.y - pd && y < s.y + s.h + pd)) continue;
    if (y > f.y && x > tx && x < L.W - tx) continue;
    if (out.some((p) => Math.hypot(p[0] - x, p[1] - y) < 26 * L.k)) continue;
    out.push([x, y]);
  }
  return out;
}
const S0 = (L) => L.slots[0], SN = (L) => L.slots[L.slots.length - 1];
// footer side spots: left and right of the centred text
function feet(L) { const f = L.footer, k = L.k, wide = L.type === 'wide'; const xs = wide ? [L.W * 0.06, L.W * 0.12, L.W * 0.88, L.W * 0.94] : [L.W * 0.1, L.W * 0.9];
  return { xs, y: f.y + f.h * 0.5, s: Math.min(f.h * (L.type === 'square' ? 0.42 : 0.62), (wide ? 92 : L.type === 'square' ? 120 : 74) * k) }; }

function fill(ctx, L, fx) {
  const W = L.W, H = L.H, k = L.k || 1, c2 = fx.c2 || fx.c1; ctx.fillStyle = fx.c1; ctx.fillRect(0, 0, W, H);
  if (fx.mode === 'grad') { const g = ctx.createLinearGradient(0, 0, 0, H); g.addColorStop(0, fx.c1); g.addColorStop(1, c2); ctx.fillStyle = g; ctx.fillRect(0, 0, W, H); return; }
  const sp = (fx.size || 28) * k; ctx.fillStyle = c2;
  if (fx.mode === 'dots') { for (let y = sp / 2, row = 0; y < H + sp; y += sp * 0.87, row++) for (let x = row % 2 ? sp : sp / 2; x < W + sp; x += sp) dot(ctx, x, y, sp * 0.2, c2); }
  else if (fx.mode === 'stripes') { P(ctx, () => { const D = Math.hypot(W, H) / 2 + sp; ctx.translate(W / 2, H / 2); ctx.rotate((fx.angle || 45) * Math.PI / 180); for (let x = -D; x < D; x += sp) ctx.fillRect(x, -D, sp / 2, 2 * D); }); }
  else if (fx.mode === 'check') { P(ctx, () => { ctx.globalAlpha = 0.42; for (let x = 0; x < W; x += sp) ctx.fillRect(x, 0, sp / 2, H); for (let y = 0; y < H; y += sp) ctx.fillRect(0, y, W, sp / 2); }); }
}
const lumOf = (hex) => { const n = parseInt(String(hex).slice(1), 16) || 0; return (0.299 * (n >> 16 & 255) + 0.587 * (n >> 8 & 255) + 0.114 * (n & 255)) / 255; };

/* ---------------- frames ---------------- */
// Each spec: id (16 chars, market id), country, ed (app edition: music/stickers), mood, name/nameEn, when/whenEn, desc/descEn,
// tags, fx (cfg.bgFx), text (core text fields), draw(ctx, L).
const SPECS = [
/* ===== Korea ===== */
{ id: 'mc-kr-seollal__', country: 'kr', ed: 'ny', mood: 'elegant', name: '설날 · 복주머니', nameEn: 'Seollal · Lucky Pouch', when: '음력 1월 1일', whenEn: 'Lunar New Year',
  desc: '한지빛 바탕에 복주머니와 구름무늬, 금빛 겹선을 두른 설날 프레임이에요.', descEn: 'Hanji paper tones with lucky pouches, cloud swirls and a gold double rule.', tags: ['설날', '새해', '명절', '복주머니'],
  fx: { mode: 'solid', c1: '#f4ead8', c2: '#e9dcc4' }, text: { titleText: '새해 복 많이 받으세요', titleFont: 'brush', titleColor: '#a3242f', textColor: '#5a4632', message: '행복 가득한 한 해', brandText: 'HAPPY LUNAR NEW YEAR', border: 'none' },
  draw(ctx, L) { const k = L.k; rule(ctx, L, 'rgba(176,138,60,.75)'); const s0 = S0(L), sn = SN(L);
    ART('pouch_r', ctx, s0.x + 20 * k, s0.y + 26 * k, 58 * k, -0.2); ART('knot', ctx, sn.x + sn.w - 18 * k, sn.y + sn.h - 30 * k, 54 * k, 0.15);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? ART('pouch_b', ctx, x, F.y, F.s * 0.85, 0.12) : cloudKR(ctx, x, F.y, F.s, 'rgba(176,138,60,.85)')));
    freeSpots(L, 14, 11).forEach(([x, y], i) => (i % 3 ? dot(ctx, x, y, 2.4 * k, 'rgba(163,36,47,.55)') : sparkle(ctx, x, y, 6 * k, 'rgba(176,138,60,.8)'))); } },
{ id: 'mc-kr-boreum___', country: 'kr', ed: 'ny', mood: 'calm', name: '정월대보름 · 둥근 달', nameEn: 'Daeboreum · Full Moon', when: '음력 1월 15일', whenEn: 'First full moon',
  desc: '남빛 밤하늘에 커다란 보름달과 부럼, 청사초롱을 담았어요.', descEn: 'A big full moon over an indigo night with nuts for good health and blue-red lanterns.', tags: ['대보름', '보름달', '부럼', '명절'],
  fx: { mode: 'grad', c1: '#16224a', c2: '#2c2a5c', angle: 180 }, text: { titleText: '보름달처럼 환하게', titleFont: 'myeongjo', titleColor: '#ffe7a8', textColor: '#d6d3ea', message: '소원을 빌어요', brandText: 'JEONGWOL DAEBOREUM', border: 'line', borderColor: '#e8d39a' },
  draw(ctx, L) { const k = L.k; const s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(232,211,154,.55)');
    freeSpots(L, 26, 21, 4).forEach(([x, y], i) => (i % 4 ? dot(ctx, x, y, 1.6 * k, 'rgba(255,255,255,.7)') : sparkle(ctx, x, y, 5 * k, '#ffe7a8')));
    moon(ctx, s0.x + s0.w - 26 * k, s0.y + 26 * k, 34 * k); ART('lantern', ctx, s0.x + 22 * k, s0.y + 40 * k, 60 * k, 0.05);
    const F = feet(L); F.xs.forEach((x, i) => { const s = F.s; nut(ctx, x - s * 0.22, F.y + s * 0.05, s * 0.42, i % 3, -0.3); nut(ctx, x + s * 0.2, F.y + s * 0.12, s * 0.36, (i + 1) % 3, 0.4); nut(ctx, x, F.y - s * 0.22, s * 0.34, (i + 2) % 3, 0.1); });
    ART('kite', ctx, sn.x + sn.w - 20 * k, sn.y + sn.h - 30 * k, 56 * k, 0.25); } },
{ id: 'mc-kr-children_', country: 'kr', ed: 'bday', mood: 'bright', name: '어린이날 · 바람개비', nameEn: "Children's Day · Pinwheels", when: '5월 5일', whenEn: 'May 5',
  desc: '하늘색 바탕에 바람개비와 풍선, 크레용 별이 반짝이는 어린이날 프레임이에요.', descEn: 'Sky blue with pinwheels, balloons and crayon stars.', tags: ['어린이날', '가족', '5월'],
  fx: { mode: 'dots', c1: '#dcecfa', c2: '#ffffff', size: 26 }, text: { titleText: '어린이날 축하해요', titleFont: 'jua', titleColor: '#2f5fb0', textColor: '#45608a', message: '오늘은 너가 주인공', brandText: "HAPPY CHILDREN'S DAY", border: 'white', borderColor: '#ffffff' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L), C = ['#ff6b8b', '#ffd166', '#5cc8a8', '#6f9bff'];
    pinwheel(ctx, s0.x + 16 * k, s0.y + 18 * k, 64 * k, C, 0.3); balloon(ctx, sn.x + sn.w - 22 * k, sn.y + sn.h - 70 * k, 58 * k, '#ff8fab'); balloon(ctx, sn.x + sn.w - 62 * k, sn.y + sn.h - 46 * k, 46 * k, '#ffd166');
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? pinwheel(ctx, x, F.y - F.s * 0.3, F.s * 0.8, [C[3], C[1], C[0], C[2]], 0.8) : balloon(ctx, x, F.y - F.s * 0.35, F.s * 0.7, C[(i / 2 | 0) % 4])));
    freeSpots(L, 16, 31).forEach(([x, y], i) => star(ctx, x, y, 6.5 * k, C[i % 4], 5, 0.5, -Math.PI / 2 + i)); } },
{ id: 'mc-kr-parents__', country: 'kr', ed: 'val', mood: 'elegant', name: '어버이날 · 카네이션', nameEn: "Parents' Day · Carnations", when: '5월 8일', whenEn: 'May 8',
  desc: '크림빛 바탕에 붉은 카네이션을 단정하게 꽂은, 부모님께 드리는 프레임이에요.', descEn: 'Cream paper with neat red carnations, made for thanking parents.', tags: ['어버이날', '카네이션', '부모님', '5월'],
  fx: { mode: 'solid', c1: '#fbf3ea' }, text: { titleText: '사랑하고 감사해요', titleFont: 'myeongjo', titleColor: '#9b2335', textColor: '#6a5246', message: '언제나 고마운 우리 엄마 아빠', brandText: "THANK YOU, MOM & DAD", border: 'card', borderColor: '#ffffff' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(155,35,53,.35)');
    carnation(ctx, s0.x + 14 * k, s0.y + 6 * k, 74 * k, '#d8344f', '#f27a8c', -0.5); carnation(ctx, sn.x + sn.w - 10 * k, sn.y + sn.h - 54 * k, 70 * k, '#e05a78', '#f7a3b3', 0.45);
    const F = feet(L); F.xs.forEach((x, i) => carnation(ctx, x, F.y - F.s * 0.5, F.s * 0.95, i % 2 ? '#e05a78' : '#d8344f', i % 2 ? '#f7a3b3' : '#f27a8c', i % 2 ? 0.15 : -0.15));
    freeSpots(L, 10, 41).forEach(([x, y], i) => heart(ctx, x, y, 9 * k, i % 2 ? 'rgba(216,52,79,.45)' : 'rgba(176,138,60,.5)')); } },
{ id: 'mc-kr-teacher__', country: 'kr', ed: 'grad', mood: 'calm', name: '스승의 날 · 칠판', nameEn: "Teachers' Day · Chalkboard", when: '5월 15일', whenEn: 'May 15',
  desc: '짙은 초록 칠판 위에 분필 선과 카네이션, 사과를 올린 감사 프레임이에요.', descEn: 'A deep green chalkboard with chalk lines, a carnation and an apple.', tags: ['스승의날', '선생님', '감사', '5월'],
  fx: { mode: 'solid', c1: '#24453a' }, text: { titleText: '선생님 감사합니다', titleFont: 'gaegu', titleColor: '#fffbe9', textColor: '#d6e4d8', message: '가르쳐 주셔서 고맙습니다', brandText: "HAPPY TEACHERS' DAY", border: 'line', borderColor: '#f3ecd6' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L);
    P(ctx, () => { ctx.strokeStyle = 'rgba(255,255,255,.55)'; ctx.lineWidth = 2.2 * k; ctx.setLineDash([14 * k, 6 * k, 3 * k, 6 * k]); ctx.strokeRect(13 * k, 13 * k, L.W - 26 * k, L.H - 26 * k); });
    carnation(ctx, s0.x + 16 * k, s0.y + 4 * k, 70 * k, '#e04a62', '#f58da0', -0.45); apple(ctx, sn.x + sn.w - 22 * k, sn.y + sn.h - 18 * k, 56 * k);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? ART('g_pencil', ctx, x, F.y, F.s * 0.9, 0.5) : ART('g_books', ctx, x, F.y, F.s * 0.9)));
    freeSpots(L, 14, 51).forEach(([x, y], i) => (i % 2 ? star(ctx, x, y, 6 * k, 'rgba(255,251,233,.75)') : jamo(ctx, x, y, 18 * k, ['가', '나', '1', '+', 'ㅎ', '♡'][i % 6], 'rgba(255,251,233,.5)', (i % 5 - 2) * 0.15))); } },
{ id: 'mc-kr-dano_____', country: 'kr', ed: 'ny', mood: 'bright', name: '단오 · 창포와 그네', nameEn: 'Dano · Iris & Swing', when: '음력 5월 5일', whenEn: '5th day of the 5th lunar month',
  desc: '연둣빛 바탕에 창포 잎과 그네 리본, 수리취떡을 그린 초여름 명절 프레임이에요.', descEn: 'Fresh green with iris blades, swing ribbons and wheel-stamped rice cakes.', tags: ['단오', '창포', '그네', '명절'],
  fx: { mode: 'grad', c1: '#eef5e4', c2: '#d9ead0', angle: 180 }, text: { titleText: '단오 잘 보내세요', titleFont: 'brush', titleColor: '#2f6a43', textColor: '#4f6a52', message: '시원하고 건강한 여름', brandText: 'HAPPY DANO', border: 'white', borderColor: '#ffffff' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(63,122,74,.45)');
    irisLeaves(ctx, s0.x + 4 * k, s0.y + 78 * k, 96 * k, '#3f7a4a'); ART('fan', ctx, sn.x + sn.w - 26 * k, sn.y + sn.h - 26 * k, 62 * k, 0.4);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? wheelCake(ctx, x, F.y, F.s * 0.36) : swing(ctx, x, F.y, F.s * 1.05, i % 4 ? '#2f6fd0' : '#c8202f')));
    freeSpots(L, 12, 61).forEach(([x, y], i) => leafOval(ctx, x, y, 14 * k, 4 * k, i, i % 2 ? 'rgba(63,122,74,.5)' : 'rgba(200,32,47,.35)')); } },
{ id: 'mc-kr-liberate_', country: 'kr', ed: 'grad', mood: 'elegant', name: '광복절 · 무궁화', nameEn: 'Liberation Day · Rose of Sharon', when: '8월 15일', whenEn: 'August 15',
  desc: '흰 바탕에 무궁화를 피우고 남색과 붉은색 선으로 단정하게 두른 프레임이에요.', descEn: 'White paper with roses of Sharon and a navy-and-red rule.', tags: ['광복절', '무궁화', '8월'],
  fx: { mode: 'solid', c1: '#fbfaf6' }, text: { titleText: '빛을 되찾은 날', titleFont: 'myeongjo', titleColor: '#1f3c7a', textColor: '#4a5068', message: '대한민국 만세', brandText: 'LIBERATION DAY OF KOREA', border: 'line', borderColor: '#1f3c7a' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); P(ctx, () => { ctx.strokeStyle = '#1f3c7a'; ctx.lineWidth = 2 * k; ctx.strokeRect(12 * k, 12 * k, L.W - 24 * k, L.H - 24 * k); ctx.strokeStyle = '#c8202f'; ctx.lineWidth = 1.2 * k; ctx.strokeRect(17 * k, 17 * k, L.W - 34 * k, L.H - 34 * k); });
    mugunghwa(ctx, s0.x + 12 * k, s0.y + 14 * k, 34 * k, 0.2); leafOval(ctx, s0.x + 30 * k, s0.y + 40 * k, 40 * k, 11 * k, 0.6, '#4e7a3a', 'rgba(255,255,255,.4)'); mugunghwa(ctx, s0.x + 50 * k, s0.y + 4 * k, 18 * k, 1);
    mugunghwa(ctx, sn.x + sn.w - 14 * k, sn.y + sn.h - 14 * k, 34 * k, 0.6); leafOval(ctx, sn.x + sn.w - 30 * k, sn.y + sn.h - 40 * k, 40 * k, 11 * k, 3.7, '#4e7a3a', 'rgba(255,255,255,.4)');
    const F = feet(L); F.xs.forEach((x, i) => { mugunghwa(ctx, x, F.y, F.s * 0.38, i); leafOval(ctx, x, F.y, F.s * 0.5, F.s * 0.13, i % 2 ? -2.5 : -0.6, '#4e7a3a'); }); } },
{ id: 'mc-kr-chuseok__', country: 'kr', ed: 'ny', mood: 'cozy', name: '추석 · 한가위 달', nameEn: 'Chuseok · Harvest Moon', when: '음력 8월 15일', whenEn: 'Harvest moon festival',
  desc: '노을빛 바탕에 둥근 한가위 달과 송편, 감을 담은 풍성한 프레임이에요.', descEn: 'Sunset tones with the harvest moon, songpyeon and persimmons.', tags: ['추석', '한가위', '송편', '명절'],
  fx: { mode: 'grad', c1: '#fbe6cc', c2: '#f3c9a6', angle: 180 }, text: { titleText: '풍성한 한가위 보내세요', titleFont: 'brush', titleColor: '#8a3a1c', textColor: '#6b4a32', message: '더도 말고 덜도 말고', brandText: 'HAPPY CHUSEOK', border: 'white', borderColor: '#fffaf2' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(138,58,28,.4)');
    moon(ctx, s0.x + s0.w - 30 * k, s0.y + 22 * k, 36 * k, '#fff6dc', 'rgba(255,240,200,.6)'); persimmon(ctx, s0.x + 20 * k, s0.y + 22 * k, 24 * k);
    const sc = ['#f6f1e6', '#f3a8b9', '#9cc98a', '#f2d27a']; songpyeon(ctx, sn.x + sn.w - 40 * k, sn.y + sn.h - 10 * k, 46 * k, sc[1], 0.2); songpyeon(ctx, sn.x + sn.w - 8 * k, sn.y + sn.h - 34 * k, 42 * k, sc[2], -0.4); songpyeon(ctx, sn.x + sn.w - 18 * k, sn.y + sn.h + 4 * k, 40 * k, sc[0], 0.5);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? persimmon(ctx, x, F.y + F.s * 0.05, F.s * 0.32) : (songpyeon(ctx, x - F.s * 0.18, F.y + F.s * 0.1, F.s * 0.5, sc[3], -0.2), songpyeon(ctx, x + F.s * 0.2, F.y - F.s * 0.06, F.s * 0.44, sc[1], 0.4))));
    freeSpots(L, 12, 71).forEach(([x, y], i) => maple(ctx, x, y, 16 * k, i, i % 2 ? 'rgba(224,101,30,.55)' : 'rgba(176,138,60,.55)')); } },
{ id: 'mc-kr-hangeul__', country: 'kr', ed: 'grad', mood: 'calm', name: '한글날 · 자모', nameEn: 'Hangeul Day · Letters', when: '10월 9일', whenEn: 'October 9',
  desc: '한지 바탕에 먹빛 자모를 흩뿌리고 붉은 낙관 하나를 찍은 한글날 프레임이에요.', descEn: 'Hanji paper with ink-brushed Hangeul letters and one red seal.', tags: ['한글날', '한글', '10월'],
  fx: { mode: 'solid', c1: '#f3ece0' }, text: { titleText: '한글, 우리의 글', titleFont: 'myeongjo', titleColor: '#1f1c2b', textColor: '#57505d', message: '가나다라마바사', brandText: 'HANGEUL DAY', border: 'line', borderColor: '#1f1c2b' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(31,28,43,.55)');
    const J = ['ㄱ', 'ㄴ', 'ㄷ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅅ', 'ㅇ', 'ㅈ', 'ㅎ', 'ㅏ', 'ㅓ', 'ㅗ', 'ㅜ', 'ㅡ', 'ㅣ'];
    freeSpots(L, 22, 81, 2).forEach(([x, y], i) => jamo(ctx, x, y, (16 + (i % 4) * 5) * k, J[i % J.length], '#1f1c2b', ((i % 7) - 3) * 0.12, 0.28 + (i % 3) * 0.14));
    jamo(ctx, s0.x + 22 * k, s0.y + 26 * k, 64 * k, 'ㅎ', '#1f1c2b', -0.12, 0.9); jamo(ctx, sn.x + sn.w - 22 * k, sn.y + sn.h - 24 * k, 60 * k, 'ㄱ', '#1f1c2b', 0.1, 0.9);
    const F = feet(L); F.xs.forEach((x, i) => { if (i % 2) { P(ctx, () => { ctx.fillStyle = '#b3262f'; rr(ctx, x - F.s * 0.24, F.y - F.s * 0.24, F.s * 0.48, F.s * 0.48, F.s * 0.06); ctx.fill(); }); jamo(ctx, x, F.y + F.s * 0.02, F.s * 0.3, '한글', '#fbf6ec'); } else jamo(ctx, x, F.y, F.s * 0.8, 'ㅎ', '#1f1c2b', 0, 0.75); }); } },
{ id: 'mc-kr-christmas', country: 'kr', ed: 'xmas', mood: 'elegant', name: '성탄절 · 솔가지', nameEn: 'Christmas · Pine Sprigs', when: '12월 25일', whenEn: 'December 25',
  desc: '깊은 초록 바탕에 솔가지와 붉은 열매, 금빛 별을 단정하게 놓은 성탄 프레임이에요.', descEn: 'Deep evergreen with pine sprigs, red berries and gold stars.', tags: ['성탄절', '크리스마스', '12월'],
  fx: { mode: 'solid', c1: '#1e3d30' }, text: { titleText: '메리 크리스마스', titleFont: 'myeongjo', titleColor: '#f2d991', textColor: '#d9e6dc', message: '따뜻하고 행복한 성탄', brandText: 'MERRY CHRISTMAS', border: 'line', borderColor: '#e6cf8f' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(230,207,143,.65)');
    pine(ctx, s0.x - 10 * k, s0.y + 4 * k, 90 * k, 0.35, '#3f7a55'); pine(ctx, s0.x + 4 * k, s0.y - 8 * k, 70 * k, 1.0, '#4a8a60'); berries(ctx, s0.x + 18 * k, s0.y + 20 * k, 6 * k);
    pine(ctx, sn.x + sn.w + 10 * k, sn.y + sn.h - 4 * k, 90 * k, Math.PI + 0.35, '#3f7a55'); berries(ctx, sn.x + sn.w - 28 * k, sn.y + sn.h - 24 * k, 6 * k);
    const F = feet(L); F.xs.forEach((x, i) => { star(ctx, x, F.y, F.s * 0.3, '#f2d991'); sparkle(ctx, x + F.s * 0.32 * (i % 2 ? -1 : 1), F.y - F.s * 0.25, F.s * 0.1, '#fff4cf'); });
    freeSpots(L, 18, 91).forEach(([x, y], i) => (i % 3 ? dot(ctx, x, y, 2 * k, 'rgba(255,255,255,.6)') : star(ctx, x, y, 6 * k, 'rgba(242,217,145,.85)'))); } },
/* ===== United States ===== */
{ id: 'mc-us-newyear__', country: 'us', ed: 'bday', mood: 'party', name: "New Year's Day · 골드", nameEn: "New Year's Day · Gold", when: '1월 1일', whenEn: 'January 1',
  desc: '잉크빛 밤에 금빛 불꽃과 반짝이를 터뜨린 새해 프레임이에요.', descEn: 'Ink-black night with gold fireworks and sparkles.', tags: ['새해', '신년', 'newyear', '1월'],
  fx: { mode: 'solid', c1: '#17151f' }, text: { titleText: 'Happy New Year', titleFont: 'script', titleColor: '#e7c977', textColor: '#d8d2c4', message: 'Cheers to a new year', brandText: 'HELLO NEW YEAR', border: 'line', borderColor: '#d9b86a' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(217,184,106,.6)');
    firework(ctx, s0.x + 26 * k, s0.y + 20 * k, 40 * k, '#e7c977', 16, 3); firework(ctx, sn.x + sn.w - 26 * k, sn.y + sn.h - 20 * k, 36 * k, '#f3e3b0', 14, 5);
    const F = feet(L); F.xs.forEach((x, i) => firework(ctx, x, F.y, F.s * 0.42, i % 2 ? '#f3e3b0' : '#e7c977', 12, 7 + i));
    freeSpots(L, 26, 101, 4).forEach(([x, y], i) => (i % 3 ? dot(ctx, x, y, 1.8 * k, i % 2 ? '#e7c977' : '#f3e3b0') : sparkle(ctx, x, y, 6 * k, '#f3e3b0'))); } },
{ id: 'mc-us-valentine', country: 'us', ed: 'val', mood: 'elegant', name: "Valentine's Day · 레이스", nameEn: "Valentine's Day · Lace", when: '2월 14일', whenEn: 'February 14',
  desc: '분홍 바탕에 흰 레이스 끝단과 하트를 단 발렌타인 프레임이에요.', descEn: 'Blush pink with a white lace edge and hearts.', tags: ['발렌타인', 'valentine', '커플', '2월'],
  fx: { mode: 'solid', c1: '#f7dde2' }, text: { titleText: 'Be Mine', titleFont: 'script', titleColor: '#a8324e', textColor: '#7a3f50', message: 'With all my heart', brandText: "HAPPY VALENTINE'S DAY", border: 'white', borderColor: '#ffffff' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L), f = L.footer;
    lace(ctx, 0, L.W, f.y + 8 * k, 9 * k, 'rgba(255,255,255,.95)');
    heart(ctx, s0.x + 14 * k, s0.y + 14 * k, 44 * k, '#c43a5c'); heart(ctx, s0.x + 46 * k, s0.y + 2 * k, 22 * k, '#f29ab0');
    heart(ctx, sn.x + sn.w - 14 * k, sn.y + sn.h - 12 * k, 44 * k, '#c43a5c'); heart(ctx, sn.x + sn.w - 46 * k, sn.y + sn.h, 22 * k, '#ffffff');
    const F = feet(L); F.xs.forEach((x, i) => { heart(ctx, x, F.y + F.s * 0.08, F.s * 0.5, i % 2 ? '#c43a5c' : '#e8758f'); heart(ctx, x + F.s * 0.3 * (i % 2 ? -1 : 1), F.y - F.s * 0.22, F.s * 0.22, '#ffffff'); });
    freeSpots(L, 14, 111).forEach(([x, y], i) => heart(ctx, x, y, 10 * k, i % 2 ? 'rgba(196,58,92,.5)' : 'rgba(255,255,255,.85)')); } },
{ id: 'mc-us-stpatrick', country: 'us', ed: 'bday', mood: 'bright', name: "St. Patrick's Day · 클로버", nameEn: "St. Patrick's Day · Shamrocks", when: '3월 17일', whenEn: 'March 17',
  desc: '초록 체크 바탕에 세 잎 클로버와 금화를 흩뿌린 프레임이에요.', descEn: 'Green check with shamrocks and gold coins.', tags: ['stpatricks', '클로버', '3월'],
  fx: { mode: 'check', c1: '#e7f2e4', c2: '#b9dbb5', size: 34 }, text: { titleText: "Happy St. Patrick's", titleFont: 'serif', titleColor: '#1f6a3a', textColor: '#3d5a40', message: 'Luck is on our side', brandText: "ST. PATRICK'S DAY", border: 'white', borderColor: '#ffffff' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(31,106,58,.5)');
    shamrock(ctx, s0.x + 16 * k, s0.y + 16 * k, 60 * k, '#2f8a4a', -0.3); shamrock(ctx, s0.x + 52 * k, s0.y + 2 * k, 30 * k, '#5cae6a', 0.4);
    coin(ctx, sn.x + sn.w - 18 * k, sn.y + sn.h - 16 * k, 18 * k); coin(ctx, sn.x + sn.w - 44 * k, sn.y + sn.h - 4 * k, 13 * k); coin(ctx, sn.x + sn.w - 10 * k, sn.y + sn.h - 44 * k, 11 * k);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? (coin(ctx, x - F.s * 0.12, F.y + F.s * 0.1, F.s * 0.22), coin(ctx, x + F.s * 0.16, F.y - F.s * 0.06, F.s * 0.18)) : shamrock(ctx, x, F.y - F.s * 0.12, F.s * 0.8, '#2f8a4a', 0.2)));
    freeSpots(L, 12, 121).forEach(([x, y], i) => shamrock(ctx, x, y, 15 * k, i % 2 ? 'rgba(47,138,74,.55)' : 'rgba(214,169,46,.7)', i)); } },
{ id: 'mc-us-easter___', country: 'us', ed: 'bday', mood: 'calm', name: 'Easter · 파스텔 달걀', nameEn: 'Easter · Pastel Eggs', when: '봄 (해마다 달라요)', whenEn: 'Spring (date varies)',
  desc: '봄빛 파스텔 바탕에 무늬 달걀과 튤립, 토끼 뒷모습을 그린 프레임이에요.', descEn: 'Spring pastels with patterned eggs, tulips and a bunny seen from behind.', tags: ['easter', '부활절', '봄'],
  fx: { mode: 'grad', c1: '#fdf3df', c2: '#e6f0f7', angle: 180 }, text: { titleText: 'Happy Easter', titleFont: 'script', titleColor: '#7a58a8', textColor: '#5a5a74', message: 'Hello, spring', brandText: 'HAPPY EASTER', border: 'round', borderColor: '#ffffff' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(122,88,168,.35)');
    tulip(ctx, s0.x + 14 * k, s0.y + 6 * k, 54 * k, '#f29ab0', -0.35); tulip(ctx, s0.x + 42 * k, s0.y - 6 * k, 44 * k, '#ffd166', 0.2);
    bunny(ctx, sn.x + sn.w - 24 * k, sn.y + sn.h - 30 * k, 76 * k); egg(ctx, sn.x + sn.w - 64 * k, sn.y + sn.h - 8 * k, 36 * k, '#cfe6ff', '#8fb6e8', '#ffffff', -0.3, 0);
    const F = feet(L), E = [['#ffd6e0', '#f29ab0', '#fff'], ['#fff1b8', '#f2c14e', '#8fb6e8'], ['#d7f0dc', '#7ac08a', '#f29ab0'], ['#e6dcff', '#a58ad8', '#fff']];
    F.xs.forEach((x, i) => { const e = E[i % 4]; egg(ctx, x - F.s * 0.14, F.y + F.s * 0.04, F.s * 0.55, e[0], e[1], e[2], -0.2, i % 3); const e2 = E[(i + 1) % 4]; egg(ctx, x + F.s * 0.2, F.y + F.s * 0.1, F.s * 0.42, e2[0], e2[1], e2[2], 0.3, (i + 1) % 3); });
    freeSpots(L, 12, 131).forEach(([x, y], i) => flower(ctx, x, y, 8 * k, ['#f7b6c6', '#ffe08a', '#b8d8f5', '#cdb8f0'][i % 4], '#fff6d0')); } },
{ id: 'mc-us-mothers__', country: 'us', ed: 'val', mood: 'elegant', name: "Mother's Day · 꽃다발", nameEn: "Mother's Day · Bouquet", when: '5월 둘째 일요일', whenEn: '2nd Sunday of May',
  desc: '복숭앗빛 바탕에 튤립과 작은 꽃을 엮은 엄마께 드리는 프레임이에요.', descEn: 'Peach tones with tulips and small blossoms for Mom.', tags: ['mothersday', '엄마', '5월'],
  fx: { mode: 'solid', c1: '#fbe7dc' }, text: { titleText: "Happy Mother's Day", titleFont: 'serif', titleColor: '#9a3b4f', textColor: '#7a5046', message: 'Thank you, Mom', brandText: 'LOVE YOU, MOM', border: 'card', borderColor: '#fffaf6' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(154,59,79,.35)');
    const bouquet = (x, y, s, rot) => P(ctx, () => { ctx.translate(x, y); ctx.rotate(rot); tulip(ctx, -s * 0.2, -s * 0.1, s * 0.6, '#e8758f', -0.35); tulip(ctx, s * 0.2, -s * 0.12, s * 0.6, '#f6b26b', 0.35); tulip(ctx, 0, -s * 0.28, s * 0.62, '#c94c6a', 0);
      flower(ctx, -s * 0.34, s * 0.12, s * 0.12, '#fff', '#f2c14e'); flower(ctx, s * 0.36, s * 0.1, s * 0.11, '#ffd6e0', '#f2c14e'); bow(ctx, 0, s * 0.4, s * 0.3, '#b99560'); });
    bouquet(s0.x + 20 * k, s0.y + 26 * k, 80 * k, -0.3); bouquet(sn.x + sn.w - 20 * k, sn.y + sn.h - 34 * k, 76 * k, 0.3);
    const F = feet(L); F.xs.forEach((x, i) => bouquet(x, F.y, F.s * 0.9, i % 2 ? 0.15 : -0.15));
    freeSpots(L, 12, 141).forEach(([x, y], i) => flower(ctx, x, y, 8 * k, i % 2 ? '#f7b6c6' : '#ffffff', '#e7b860')); } },
{ id: 'mc-us-fathers__', country: 'us', ed: 'grad', mood: 'calm', name: "Father's Day · 넥타이", nameEn: "Father's Day · Necktie", when: '6월 셋째 일요일', whenEn: '3rd Sunday of June',
  desc: '네이비 바탕에 줄무늬 넥타이와 금빛 별을 단 아빠께 드리는 프레임이에요.', descEn: 'Navy with striped neckties and gold stars for Dad.', tags: ['fathersday', '아빠', '6월'],
  fx: { mode: 'stripes', c1: '#1f2f52', c2: '#243660', angle: 45, size: 22 }, text: { titleText: "Happy Father's Day", titleFont: 'serif', titleColor: '#e8c877', textColor: '#d6dcea', message: 'Best dad ever', brandText: 'THANK YOU, DAD', border: 'line', borderColor: '#e8c877' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(232,200,119,.6)');
    tie(ctx, s0.x + 18 * k, s0.y + 26 * k, 70 * k, '#a8323f', '#e8c877', -0.25); tie(ctx, sn.x + sn.w - 18 * k, sn.y + sn.h - 26 * k, 66 * k, '#4f7ac2', '#ffffff', 0.25);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? tie(ctx, x, F.y, F.s * 0.85, '#a8323f', '#e8c877', 0.1) : star(ctx, x, F.y, F.s * 0.3, '#e8c877')));
    freeSpots(L, 16, 151).forEach(([x, y], i) => star(ctx, x, y, (i % 3 ? 4.5 : 7) * k, 'rgba(232,200,119,.75)')); } },
{ id: 'mc-us-july4th__', country: 'us', ed: 'bday', mood: 'party', name: 'Independence Day · 별과 줄무늬', nameEn: 'Fourth of July · Stars & Stripes', when: '7월 4일', whenEn: 'July 4',
  desc: '흰 바탕에 빨강·남색 줄무늬 띠와 별, 불꽃을 더한 독립기념일 프레임이에요.', descEn: 'White with red-and-navy stripe bands, stars and fireworks.', tags: ['july4th', '독립기념일', '7월'],
  fx: { mode: 'solid', c1: '#fbfaf6' }, text: { titleText: 'Happy 4th of July', titleFont: 'serif', titleColor: '#1f3c7a', textColor: '#a8323f', message: 'Land of the free', brandText: 'INDEPENDENCE DAY', border: 'line', borderColor: '#1f3c7a' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L), f = L.footer;
    stripes(ctx, 0, 0, L.W, 10 * k, '#b22234', '#ffffff', 2); stripes(ctx, 0, L.H - 10 * k, L.W, 10 * k, '#ffffff', '#b22234', 2); ctx.fillStyle = '#1f3c7a'; ctx.fillRect(0, 5 * k, L.W, 2 * k); ctx.fillRect(0, L.H - 7 * k, L.W, 2 * k);
    P(ctx, () => { ctx.fillStyle = '#1f3c7a'; rr(ctx, s0.x - 10 * k, s0.y - 10 * k, 64 * k, 44 * k, 6 * k); ctx.fill(); for (let r = 0; r < 3; r++) for (let c = 0; c < 4; c++) star(ctx, s0.x + c * 13 * k + 2 * k, s0.y + r * 11 * k + 2 * k, 4 * k, '#ffffff'); });
    firework(ctx, sn.x + sn.w - 24 * k, sn.y + sn.h - 20 * k, 34 * k, '#b22234', 14, 9); firework(ctx, sn.x + sn.w - 58 * k, sn.y + sn.h + 4 * k, 22 * k, '#1f3c7a', 12, 11);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? firework(ctx, x, F.y, F.s * 0.4, '#b22234', 12, 13 + i) : (star(ctx, x, F.y, F.s * 0.3, '#1f3c7a'), star(ctx, x + F.s * 0.3, F.y - F.s * 0.25, F.s * 0.12, '#b22234'))));
    freeSpots(L, 14, 161).forEach(([x, y], i) => star(ctx, x, y, 5 * k, i % 2 ? '#b22234' : '#1f3c7a')); } },
{ id: 'mc-us-halloween', country: 'us', ed: 'bday', mood: 'party', name: 'Halloween · 호박과 유령', nameEn: 'Halloween · Pumpkins & Ghosts', when: '10월 31일', whenEn: 'October 31',
  desc: '보랏빛 밤에 웃는 호박과 귀여운 유령, 박쥐가 날아다니는 프레임이에요.', descEn: 'A purple night with grinning pumpkins, cute ghosts and bats.', tags: ['halloween', '할로윈', '10월'],
  fx: { mode: 'grad', c1: '#2a1838', c2: '#40234f', angle: 180 }, text: { titleText: 'Happy Halloween', titleFont: 'xmas', titleColor: '#ff9a3c', textColor: '#e4d6ef', message: 'Trick or treat', brandText: 'SPOOKY SEASON', border: 'line', borderColor: '#ff9a3c' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(255,154,60,.45)');
    crescent(ctx, s0.x + s0.w - 24 * k, s0.y + 14 * k, 22 * k, '#ffe7a8'); ghost(ctx, s0.x + 18 * k, s0.y + 22 * k, 62 * k, -0.2);
    pumpkin(ctx, sn.x + sn.w - 26 * k, sn.y + sn.h - 14 * k, 64 * k, '#ef8a2c', true); pumpkin(ctx, sn.x + sn.w - 72 * k, sn.y + sn.h + 4 * k, 40 * k, '#f6a043', false);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? pumpkin(ctx, x, F.y + F.s * 0.1, F.s * 0.8, '#ef8a2c', true) : ghost(ctx, x, F.y, F.s * 0.85, 0.15)));
    freeSpots(L, 14, 171).forEach(([x, y], i) => (i % 3 ? dot(ctx, x, y, 1.8 * k, 'rgba(255,231,168,.7)') : bat(ctx, x, y, 46 * k, '#0d0714', (i % 5 - 2) * 0.15))); } },
{ id: 'mc-us-thanks___', country: 'us', ed: 'xmas', mood: 'cozy', name: 'Thanksgiving · 가을 잎', nameEn: 'Thanksgiving · Autumn Leaves', when: '11월 넷째 목요일', whenEn: '4th Thursday of November',
  desc: '크림빛 바탕에 단풍잎과 밀 이삭, 작은 호박을 엮은 감사 프레임이에요.', descEn: 'Cream paper with maple leaves, wheat and little pumpkins.', tags: ['thanksgiving', '추수감사절', '11월'],
  fx: { mode: 'solid', c1: '#f6ecdc' }, text: { titleText: 'Happy Thanksgiving', titleFont: 'serif', titleColor: '#8a3a1c', textColor: '#6b4a32', message: 'Grateful together', brandText: 'GIVE THANKS', border: 'card', borderColor: '#fffaf2' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L); rule(ctx, L, 'rgba(138,58,28,.4)'); const LC = ['#c8452a', '#e0782a', '#d6a92e', '#9a4a2a'];
    maple(ctx, s0.x + 14 * k, s0.y + 14 * k, 56 * k, -0.4, LC[0]); maple(ctx, s0.x + 50 * k, s0.y - 2 * k, 38 * k, 0.5, LC[2]); wheat(ctx, s0.x - 6 * k, s0.y + 70 * k, 70 * k, 0.5);
    pumpkin(ctx, sn.x + sn.w - 24 * k, sn.y + sn.h - 12 * k, 56 * k, '#e0782a'); maple(ctx, sn.x + sn.w - 62 * k, sn.y + sn.h + 2 * k, 40 * k, 2.4, LC[3]);
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? (wheat(ctx, x - F.s * 0.1, F.y + F.s * 0.45, F.s * 0.9, -0.25), wheat(ctx, x + F.s * 0.1, F.y + F.s * 0.45, F.s * 0.9, 0.25)) : maple(ctx, x, F.y, F.s * 0.72, i * 0.3 - 0.2, LC[i % 4])));
    freeSpots(L, 14, 181).forEach(([x, y], i) => maple(ctx, x, y, 15 * k, i, LC[i % 4] + 'b0')); } },
{ id: 'mc-us-christmas', country: 'us', ed: 'xmas', mood: 'party', name: 'Christmas · 오너먼트', nameEn: 'Christmas · Ornaments', when: '12월 25일', whenEn: 'December 25',
  desc: '크림 바탕에 빨간 리본과 오너먼트, 캔디 스트라이프 띠를 두른 클래식 크리스마스 프레임이에요.', descEn: 'Classic cream with red bows, ornaments and a candy-stripe band.', tags: ['christmas', '크리스마스', '12월'],
  fx: { mode: 'solid', c1: '#fbf5ea' }, text: { titleText: 'Merry Christmas', titleFont: 'script', titleColor: '#b3263a', textColor: '#2f5d43', message: 'Joy to all', brandText: 'HAPPY HOLIDAYS', border: 'white', borderColor: '#ffffff' },
  draw(ctx, L) { const k = L.k, s0 = S0(L), sn = SN(L);
    P(ctx, () => { const w = 9 * k; ctx.beginPath(); ctx.rect(0, 0, L.W, L.H); ctx.rect(w, w, L.W - 2 * w, L.H - 2 * w); ctx.clip('evenodd'); ctx.fillStyle = '#ffffff'; ctx.fillRect(0, 0, L.W, L.H); ctx.fillStyle = '#c8202f';
      for (let x = -L.H; x < L.W + L.H; x += 22 * k) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x + 11 * k, 0); ctx.lineTo(x + 11 * k + L.H, L.H); ctx.lineTo(x + L.H, L.H); ctx.closePath(); ctx.fill(); } });
    bow(ctx, s0.x + 20 * k, s0.y + 8 * k, 56 * k, '#c8202f'); ornament(ctx, sn.x + sn.w - 22 * k, sn.y + sn.h - 14 * k, 18 * k, '#2f5d43'); ornament(ctx, sn.x + sn.w - 54 * k, sn.y + sn.h - 2 * k, 13 * k, '#c8202f');
    const F = feet(L); F.xs.forEach((x, i) => (i % 2 ? ornament(ctx, x, F.y + F.s * 0.15, F.s * 0.26, i % 4 === 1 ? '#c8202f' : '#2f5d43') : (pine(ctx, x - F.s * 0.5, F.y + F.s * 0.2, F.s, -0.25, '#2f5d43'), berries(ctx, x - F.s * 0.05, F.y, F.s * 0.08))));
    freeSpots(L, 12, 191, 8).forEach(([x, y], i) => star(ctx, x, y, 5 * k, i % 2 ? '#c9a14a' : 'rgba(200,32,47,.6)')); } }
];
SPECS.forEach((s) => { s.id = s.id.padEnd(16, '_'); s.bg = 'off_' + s.id.slice(3).replace(/_+$/, '').replace(/-/g, '_'); });   // market ids are 16 characters
const BY_BG = new Map(SPECS.map((s) => [s.bg, s]));
function over(ctx, L, cfg) {
  const sp = cfg && BY_BG.get(cfg.bg);
  if (!sp || !L || !Array.isArray(L.slots) || !L.slots.length || !L.footer) return;
  ctx.save(); try { sp.draw(ctx, L); } catch (e) { console.warn('[official]', e); } finally { ctx.restore(); }
}
window.MCOFFICIAL = {
  SPECS, over, spec: (bg) => BY_BG.get(bg) || null,
  bgs: () => SPECS.map((sp) => ({ id: sp.bg, name: sp.name, title: sp.text.titleColor, text: sp.text.textColor, listed: false, official: true, draw(ctx, L) { fill(ctx, L, sp.fx); } })),
  lights: () => SPECS.filter((sp) => lumOf(sp.fx.c1) > 0.6).map((sp) => sp.bg)
};
})();
