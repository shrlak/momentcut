// Eight demo photos (two illustrated friends on a pastel background), drawn as SVG so they stay sharp at any size.
// They stand in for real camera shots in every captured screen. No real person appears in them.
const SKIN = { fair: '#fbe0cf', light: '#f7d3bb', tan: '#ecc3a1', warm: '#deb294' };
const HAIR = { black: '#1c1a1b', dark: '#33241f', brown: '#4f3022', auburn: '#6f4627' };
const TOP = { wine: '#783a46', gold: '#c78c3c', navy: '#3c5078', purple: '#966eaa', green: '#507a5a', char: '#46464f', coral: '#d2786e', teal: '#5a8c96' };
const BG = [['#f6d2d2', '#faeadc', '#ffe0e0'], ['#cddcf4', '#e9eff9', '#d9e7ff'], ['#d2ead4', '#ecf5e9', '#def7e0'], ['#f7e2ba', '#faf0de', '#ffeec6'],
  ['#e0d2f0', '#f1ebf8', '#eedfff'], ['#fbcab6', '#fbe8de', '#ffd8c6'], ['#c8e6ec', '#e8f4f6', '#d6f4fa'], ['#ebdacb', '#f7f0ea', '#f9e8da']];
// [left person, right person]: [cx, cy(head), hair, skin, top, eyes, wave]
const CAST = [
  [[142, 128, 'dark', 'light', 'wine', 'smile', 0], [296, 140, 'black', 'tan', 'gold', 'smile', 0]],
  [[165, 132, 'brown', 'tan', 'navy', 'open', 0], [318, 135, 'auburn', 'fair', 'purple', 'smile', 0]],
  [[157, 137, 'black', 'fair', 'green', 'smile', 1], [311, 140, 'dark', 'warm', 'char', 'open', 0]],
  [[150, 128, 'auburn', 'warm', 'gold', 'smile', 0], [304, 135, 'brown', 'light', 'coral', 'smile', 0]],
  [[168, 132, 'dark', 'light', 'purple', 'open', 0], [322, 140, 'black', 'tan', 'teal', 'smile', 1]],
  [[154, 137, 'brown', 'tan', 'char', 'smile', 1], [307, 135, 'auburn', 'fair', 'wine', 'open', 0]],
  [[161, 128, 'black', 'fair', 'coral', 'smile', 0], [314, 140, 'dark', 'warm', 'navy', 'smile', 0]],
  [[157, 132, 'auburn', 'warm', 'teal', 'open', 0], [310, 135, 'brown', 'light', 'green', 'smile', 1]]
];
function rng(seed) { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
const f = (n) => +n.toFixed(2);
function person([cx, cy, hair, skin, top, eyes, wave], i) {
  const s = i === 0 ? 1 : 0.95, S = SKIN[skin], H = HAIR[hair], T = TOP[top];
  const X = (v) => f(cx + v * s), Y = (v) => f(cy + v * s), R = (v) => f(v * s);
  const eye = (x) => (eyes === 'open' ? `<circle cx="${X(x)}" cy="${Y(13)}" r="${R(3)}" fill="#231a18"/>`
    : `<path d="M${X(x - 4.5)} ${Y(9)}q${R(4.5)} ${R(-5)} ${R(9)} 0" fill="none" stroke="#3a2a26" stroke-width="${R(1.8)}" stroke-linecap="round"/>`);
  const arm = wave ? `<path d="M${X(44)} ${Y(82)}L${X(61)} ${Y(38)}" stroke="${T}" stroke-width="${R(20)}" stroke-linecap="round"/>` +
    `<path d="M${X(60)} ${Y(26)}L${X(55)} ${Y(4)}M${X(64)} ${Y(26)}L${X(70)} ${Y(5)}" stroke="${S}" stroke-width="${R(7)}" stroke-linecap="round"/><circle cx="${X(62)}" cy="${Y(29)}" r="${R(11)}" fill="${S}"/>` : '';
  return `<g>${arm}<rect x="${X(-11)}" y="${Y(38)}" width="${R(22)}" height="${R(18)}" fill="${S}"/>` +
    `<ellipse cx="${X(0)}" cy="${Y(120)}" rx="${R(55)}" ry="${R(72)}" fill="${T}"/><rect x="${X(-11)}" y="${Y(40)}" width="${R(22)}" height="${R(14)}" fill="${S}"/>` +
    `<path d="M${X(-43)} ${Y(0)}a${R(43)} ${R(43)} 0 0 1 ${R(86)} 0q0 ${R(12)} ${R(-5)} ${R(21)}h${R(-76)}q${R(-5)} ${R(-9)} ${R(-5)} ${R(-21)}z" fill="${H}"/>` +
    `<path d="M${X(-37)} ${Y(-13)}h${R(74)}v${R(18)}a${R(37)} ${R(41)} 0 0 1 ${R(-74)} 0z" fill="${S}"/>` +
    `${eye(-14)}${eye(14)}<ellipse cx="${X(-23)}" cy="${Y(24)}" rx="${R(6.5)}" ry="${R(3.4)}" fill="#ef9f9b" opacity=".75"/><ellipse cx="${X(23)}" cy="${Y(24)}" rx="${R(6.5)}" ry="${R(3.4)}" fill="#ef9f9b" opacity=".75"/>` +
    `<path d="M${X(-8.5)} ${Y(30)}q${R(8.5)} ${R(8.5)} ${R(17)} 0" fill="none" stroke="#a44a3e" stroke-width="${R(2)}" stroke-linecap="round"/></g>`;
}
export function photoSVG(i, w = 1280, h = 960) {
  const n = ((i % 8) + 8) % 8, [a, b, dot] = BG[n], r = rng(n * 97 + 11);
  let dots = '';
  for (let k = 0; k < 18; k++) dots += `<circle cx="${f(r() * 468)}" cy="${f(Math.pow(r(), 1.7) * 190)}" r="${f(10 + r() * 14)}" fill="${dot}" opacity=".85"/>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 468 351" preserveAspectRatio="xMidYMid slice"><defs><linearGradient id="g${n}" x1="0" y1="0" x2="0" y2="1"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient></defs>` +
    `<rect width="468" height="351" fill="url(#g${n})"/>${dots}${CAST[n].map(person).join('')}</svg>`;
}
export const PHOTOS = 8;
