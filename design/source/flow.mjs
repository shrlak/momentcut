// Draws how the screens belong together, for the project board and for Figma: node flow.mjs
//   ../flow/<name>.webp        one picture per way through the app and per use case; what they show is in flows/
//   ../user-flow.md, ../use-cases.md   the same in words
//   .build/card-*.md           the two cards of the project board
//   .build/00-flow.html        the same as a page, the source of the Figma files (figma.mjs)
// The small screens are the drawn ones of ../app, so run build.mjs first when a screen has changed.
import { createRequire } from 'node:module';
import { mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const { chromium } = createRequire('/')('playwright');

const here = fileURLToPath(new URL('.', import.meta.url));
const FONTS = 'https://fonts.googleapis.com/css2?family=Asta+Sans:wght@400..800&display=swap';
const names = {}, places = {};
for (const f of readdirSync(here + 'screens').filter((n) => n.endsWith('.mjs'))) { const a = (await import(`./screens/${f}`)).default; for (const s of a.screens) { names[s.id] = s.name; places[s.id] = `${here}../app/${a.file}/${s.id}/iphone.webp`; } }

// One file of ./flows for each part of the app: the ways get numbers in this order, and their pictures the number in the name.
const parts = [], cases = [];
for (const f of readdirSync(here + 'flows').filter((n) => /^\d.*\.mjs$/.test(n)).sort()) { const m = await import(`./flows/${f}`); if (m.ways) parts.push({ name: m.name, about: m.about || '', cover: m.cover, ways: m.ways }); cases.push(...(m.cases || [])); }
const order = parts.flatMap((p) => p.ways.map((w) => w.id)), numberOf = (id) => { const n = order.indexOf(id) + 1; if (!n) throw new Error('no way ' + id); return n; }, fileOf = (id) => `${String(numberOf(id)).padStart(3, '0')}-${id}`;
if (new Set(order).size < order.length) throw new Error('two ways with the same id');

/* ---------- drawing ---------- */
const W = 170, H = Math.round(W * 874 / 402), GAP = 188, SIDE = 64, TOP = 148, NAME = 60, NEXT = 44, RED = '#8A2433', GREY = '#67676D';
const pic = {}, T = (x, y, w, text, css) => `<p style="left:${x}px;top:${y}px;width:${w}px;${css}">${text}</p>`;
const titles = Object.fromEntries(parts.flatMap((p) => p.ways.map((w, i) => [w.id, w.name])));
const across = (x1, x2, y, c) => `<i style="left:${x1}px;top:${y - 1}px;width:${x2 - x1}px;height:2px;background:${c}"></i>`, down = (x, y1, y2, c) => `<i style="left:${x - 1}px;top:${y1}px;width:2px;height:${y2 - y1}px;background:${c}"></i>`;
const head = (x, y, c) => `<svg style="left:${x - 18}px;top:${y - 11}px" width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="${c}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 5l6 6-6 6"/></svg>`;
const LEGEND = (w) => `<b style="left:${w - 372}px;top:62px;width:12px;height:12px;border-radius:6px;background:${RED}"></b>${T(w - 352, 53, 90, '누르면', 'font:500 18px/30px var(--f)')}<b style="left:${w - 276}px;top:62px;width:12px;height:12px;border-radius:6px;background:${GREY}"></b>${T(w - 256, 53, 200, '저절로, 또는 이럴 때', 'font:500 18px/30px var(--f)')}`;
const lane = (way) => {
  // The first way on stays in the line, each further one begins a line below, as high up as the columns to its right leave room.
  const nodes = [], links = [], low = [], up = (n) => (n.screen ? H / 2 : 52), under = (n) => (n.screen ? H / 2 + NAME : 38);
  const place = (n, col) => {
    const line = []; for (let m = n; m; m = m.ways?.[0]?.to) line.push({ ...m, col: col + line.length });
    const mid = Math.max(...line.map((m) => (low[m.col] === undefined ? TOP : low[m.col] + NEXT) + up(m)));
    line.forEach((m, i) => { m.mid = mid; low[m.col] = mid + under(m); nodes.push(m); if (i) links.push([line[i - 1], m, line[i - 1].ways[0]]); });
    for (const m of [...line].reverse()) for (const v of (m.ways || []).slice(1)) links.push([m, place(v.to, m.col + 1), v]);
    return line[0];
  };
  place(way.tree, 0);
  const X = (n) => SIDE + n.col * (W + GAP), M = (n) => n.mid, cols = low.length, y = Math.max(...low) + NEXT, w = Math.max(2 * SIDE + cols * W + (cols - 1) * GAP, 1050), out = [];
  out.push(T(SIDE, 40, w - 460, `${numberOf(way.id)}. ${way.name}`, 'font:700 36px/48px var(--f)'), LEGEND(w));
  for (const n of nodes) {
    const x = X(n), m = M(n);
    if (n.screen) out.push(`<img src="${pic[n.screen]}" alt="" style="left:${x}px;top:${m - H / 2}px;width:${W}px;height:${H}px">`, T(x - 24, m + H / 2 + 10, W + 48, names[n.screen], 'font:600 19px/25px var(--f);text-align:center'));
    else out.push(`<b style="left:${x}px;top:${m - 38}px;width:${W}px;height:76px;border-radius:${n.go ? 38 : 16}px;background:${n.go ? '#8A243314' : '#F1F1F3'}"></b>`, T(x + 10, m - 38, W - 20, n.go ? `${numberOf(n.go)}. ${titles[n.go]}` : n.text, `height:76px;display:flex;align-items:center;justify-content:center;font:500 17px/23px var(--f);text-align:center${n.go ? `;color:${RED}` : ''}`));
  }
  const bus = new Map();
  for (const [a, b, v] of links) {
    const c = v.auto ? GREY : RED, x1 = X(a) + W + 12, x2 = X(b) - 10, y1 = M(a), y2 = M(b), turn = x1 + 14;
    if (y1 === y2) out.push(across(x1, x2 - 4, y2, c)); else { bus.set(a, [turn, y1, Math.max(y2, bus.get(a)?.[2] ?? 0)]); out.push(across(turn, x2 - 4, y2, c)); }
    out.push(head(x2, y2, c), T(turn + 6, y2 - 62, GAP - 48, v.label, `height:54px;display:flex;align-items:flex-end;justify-content:center;font:500 17px/23px var(--f);text-align:center;color:${c}`));
  }
  for (const [x, a, b] of bus.values()) out.unshift(down(x, a, b, '#C9C9CE'));
  return { id: fileOf(way.id), name: `${numberOf(way.id)}. ${way.name}`, w, h: y - NEXT + 36, html: out.join('') };
};

/** All ways on one page: a column for each part, under the screen it begins with. */
const index = () => {
  const CW = 300, STEP = 34, first = (n) => (n.screen ? n.screen : (n.ways || []).map((v) => first(v.to)).find(Boolean)), out = [T(SIDE, 40, 900, '한눈에 보기', 'font:700 36px/48px var(--f)')], w = 2 * SIDE + parts.length * CW - 40, h = TOP + H + 100 + Math.max(...parts.map((g) => g.ways.length)) * STEP + 40;
  parts.forEach((g, i) => {
    const x = SIDE + i * CW, y = TOP + H + 24;
    out.push(`<img src="${pic[g.cover || first(g.ways[0].tree)]}" alt="" style="left:${x}px;top:${TOP}px;width:${W}px;height:${H}px">`, T(x, y, CW - 40, g.name, 'font:700 24px/34px var(--f)'));
    g.ways.forEach((v, k) => out.push(T(x, y + 52 + k * STEP, 34, String(numberOf(v.id)), `font:600 16px/24px var(--f);color:${RED}`), T(x + 38, y + 52 + k * STEP, CW - 58, v.name, 'font:500 16px/24px var(--f)')));
  });
  return { id: '000-index', name: '한눈에 보기', w, h, html: out.join('') };
};

/** Who does what: people at the sides, what they do in the middle. */
const useCase = (u, k) => {
  const w = 1600, X = 400, BW = 800, OW = 480, OH = 76, STEP = 92, y0 = 214, h = y0 + u.what.length * STEP + 84, cx = X + BW / 2, out = [], links = [];
  const spots = (list, x) => list.map((p, i) => [x, y0 + (u.what.length * STEP * (2 * i + 1)) / (2 * list.length), p]), people = [...spots(u.left, 206), ...spots(u.right, w - 206)];
  out.push(T(SIDE, 40, 1200, `유스케이스 ${k + 1}. ${u.name}`, 'font:700 36px/48px var(--f)'), `<b style="left:${X}px;top:124px;width:${BW}px;height:${h - 124 - 44}px;border-radius:28px;background:#F6F6F7"></b>`, T(X, 148, BW, u.system, `font:600 21px/30px var(--f);text-align:center;color:${GREY}`));
  u.what.forEach(({ who }, i) => { const y = y0 + i * STEP + OH / 2; for (const p of who) { const [x, m] = people[p], left = x < cx; links.push(`M${x + (left ? 62 : -62)} ${m}L${cx + (left ? -1 : 1) * (OW / 2 + 6)} ${y}`); } });
  out.push(`<svg style="left:0px;top:0px" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" fill="none" stroke="${RED}" stroke-width="1.8" stroke-linecap="round"><path d="${links.join('')}"/></svg>`);
  u.what.forEach(({ text, plan = '', also = '' }, i) => { const y = y0 + i * STEP, note = [plan && `<span style="color:${RED}">${plan}</span>`, also].filter(Boolean).join(' · '); out.push(`<b style="left:${cx - OW / 2}px;top:${y}px;width:${OW}px;height:${OH}px;border-radius:${OH / 2}px;background:#fff"></b>`, T(cx - OW / 2 + 16, y + (note ? 11 : 23), OW - 32, text, 'font:600 21px/30px var(--f);text-align:center')); if (note) out.push(T(cx - OW / 2 + 16, y + 42, OW - 32, note, `font:500 16px/22px var(--f);text-align:center;color:${GREY}`)); });
  for (const [x, y, [name, note]] of people) out.push(`<svg style="left:${x - 34}px;top:${y - 84}px" width="68" height="112" viewBox="0 0 68 112" fill="none" stroke="#141416" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><circle cx="34" cy="18" r="15"/><path d="M34 33v42M8 48h52M34 75l-22 34M34 75l22 34"/></svg>`, T(x - 150, y + 40, 300, name, 'font:600 23px/32px var(--f);text-align:center'), T(x - 150, y + 73, 300, note, `font:400 18px/26px var(--f);text-align:center;color:${GREY}`));
  return { id: u.id, name: `유스케이스 ${k + 1}. ${u.name}`, w, h, html: out.join('') };
};

/* ---------- files ---------- */
const browser = await chromium.launch(), p = await browser.newPage({ deviceScaleFactor: 1 });
const used = new Set(parts.map((g) => g.cover).filter(Boolean)), walk = (n) => { if (n.screen) used.add(n.screen); (n.ways || []).forEach((v) => walk(v.to)); }; for (const g of parts) for (const w of g.ways) walk(w.tree);
for (const id of used) {
  if (!places[id]) throw new Error('no screen ' + id);
  // small, with the round corners and the thin edge of a phone
  pic[id] = await p.evaluate(async ([src, w, h]) => {
    const im = new Image(); im.src = src; await im.decode();
    const c = Object.assign(document.createElement('canvas'), { width: w * 2, height: h * 2 }), g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.scale(2, 2); g.fillStyle = '#fff'; g.fillRect(0, 0, w, h);
    g.beginPath(); g.roundRect(1, 1, w - 2, h - 2, 26); g.save(); g.clip(); g.drawImage(im, 0, 0, w, h); g.restore(); g.lineWidth = 1.5; g.strokeStyle = '#D9D9DD'; g.stroke();
    return c.toDataURL('image/jpeg', .86);
  }, ['data:image/webp;base64,' + readFileSync(places[id]).toString('base64'), W, H]);
}
const CSS = `.lane{--f:'Asta Sans',sans-serif}.lane,.lane *{margin:0;box-sizing:border-box;word-break:keep-all;text-wrap:balance}.lane{position:relative;background:#fff;color:#141416;overflow:hidden}.lane>*{position:absolute}`;
const page = (list) => `<!doctype html><html lang="ko"><head><meta charset="utf-8"><link rel="stylesheet" href="${FONTS}"><style>${CSS}</style></head><body>${list.map((l) => `<div class="lane" id="${l.id}" data-name="${l.name}" data-row="${l.row}" style="width:${l.w}px;height:${l.h}px">${l.html}</div>`).join('')}</body></html>`;
// The same in words: one table a way, for the board and for searching.
const words = (w) => {
  const rows = [], name = (n) => (n.screen ? `**${names[n.screen]}**` : n.go ? `[${numberOf(n.go)}. ${titles[n.go]}](#${fileOf(n.go)})` : n.text);
  const go = (n) => (n.ways || []).forEach((v) => { rows.push(`| ${name(n)} | ${v.auto ? `_${v.label}_` : v.label} | ${name(v.to)} |`); go(v.to); });
  go(w.tree); return `| 화면 | 누르면, _이럴 때_ | 다음 |\n|---|---|---|\n${rows.join('\n')}`;
};
const intro = '**빨간 화살표**는 눌러서 가는 길, **회색 화살표**는 저절로 가거나 그럴 때만 가는 길이에요. **분홍 칸**은 그 번호의 흐름으로 이어지고, **회색 칸**은 따로 그린 화면이 없는 일이에요. 화면 이름은 Figma의 프레임 이름과 같아요.';
const map = (g) => { // how the ways of one part lead to each other and to other parts
  const own = new Set(g.ways.map((w) => w.id)), seen = new Set(), ends = (n) => [n.go, ...(n.ways || []).flatMap((v) => ends(v.to))].filter(Boolean), box = (id) => `w${numberOf(id)}`, far = new Set(), lines = [];
  for (const w of g.ways) for (const to of new Set(ends(w.tree))) { if (to === w.id || seen.has(w.id + to)) continue; seen.add(w.id + to); if (!own.has(to)) far.add(to); lines.push(`  ${box(w.id)} --> ${box(to)}`); }
  return `\`\`\`mermaid\nflowchart LR\n${g.ways.map((w) => `  ${box(w.id)}["${numberOf(w.id)}. ${w.name}"]`).join('\n')}\n${[...far].map((id) => `  ${box(id)}(["${numberOf(id)}. ${titles[id]}"])`).join('\n')}${far.size ? '\n' : ''}${lines.join('\n')}\n\`\`\``;
};
const overview = readFileSync(here + 'flows/overview.mmd', 'utf8').trim();
const REPO = 'https://github.com/shrlak/momentcut', RAW = 'https://raw.githubusercontent.com/shrlak/momentcut/main/design/flow/', FOOT = '\n\n---\n_Generated by [Claude Code](https://claude.ai/code)_\n', FIG = `**Figma 파일:** [momentcut.fig 받기](${REPO}/raw/main/design/figma/momentcut.fig)`;
const picture = (id, name, wide) => `<img src="${RAW}${id}.webp" width="${wide}" alt="${name}">`;
writeFileSync(here + '../user-flow.md', `# 사용자 흐름도

화면이 어떤 순서로 이어지는지 ${order.length}개로 나눴어요. ${intro}

Figma에서는 [momentcut.fig](figma/momentcut.fig)의 **사용자 흐름도** 페이지예요. 누가 무엇을 하려고 쓰는지는 [유스케이스](use-cases.md)에 있어요.

\`\`\`mermaid
${overview}
\`\`\`

<img src="flow/000-index.webp" width="820" alt="한눈에 보기">

${parts.map((g) => `- **${g.name}:** ${g.ways.map((w) => `[${numberOf(w.id)}. ${w.name}](#${fileOf(w.id)})`).join(' · ')}`).join('\n')}

${parts.map((g) => `## ${g.name}\n\n${g.about}\n\n${map(g)}\n\n${g.ways.map((w) => `<a name="${fileOf(w.id)}"></a>\n### ${numberOf(w.id)}. ${w.name}\n\n<img src="flow/${fileOf(w.id)}.webp" width="820" alt="${w.name}">\n\n${words(w)}`).join('\n\n')}`).join('\n\n')}
`);
const title = (u) => `${cases.indexOf(u) + 1}. ${u.name}`, line = (list) => list.map(([n, t]) => `**${n}** (${t})`).join(', ');
const table = (u, isShort) => { const by = u.rows.some((r) => r.by); return `${line([...u.left, ...u.right])}\n\n${u.before ? u.before + '\n\n' : ''}| 하고 싶은 일 |${by ? ' 누가 |' : ''} 순서 |${isShort ? '' : ' 다른 경우 |'} 끝나면 |\n|---|${by ? '---|' : ''}---|${isShort ? '' : '---|'}---|\n${u.rows.map((r) => { const plan = u.what.find((x) => x.text === r.do)?.plan; return `| **${r.do}**${plan ? `<br>_${plan}_` : ''} |${by ? ` ${r.by} |` : ''} ${r.steps} |${isShort ? '' : ` ${r.other} |`} ${r.end} |`; }).join('\n')}`; };
const LEVELS = '빨간 작은 글자는 필요한 요금제예요. **베이직 ⊂ 행사 7일 ⊂ 프로** 순서로 더 많이 열려요. 회색 작은 글자는 가장 중요한 다른 경우예요.', app = cases.filter((u) => u.id !== 'use-designer'), own = cases.find((u) => u.id === 'use-designer');
writeFileSync(here + '../use-cases.md', `# 유스케이스

누가 무엇을 하려고 앱을 쓰는지 ${cases.length}개로 정리했어요. 1~${app.length}은 앱을 쓰는 사람, ${cases.length}은 디자인을 맡은 친구의 일이에요. 화면이 이어지는 순서는 [사용자 흐름도](user-flow.md)에 있어요.

${LEVELS}

${cases.map((u) => `- [${title(u)}](#${u.id})`).join('\n')}

${cases.map((u) => `<a name="${u.id}"></a>\n## ${title(u)}\n\n<img src="flow/${u.id}.webp" width="820" alt="유스케이스 ${title(u)}">\n\n${table(u)}`).join('\n\n')}
`);
// The cards of the board: the pictures with their maps; the tables of the ways stay in user-flow.md, a card has room for 65,000 letters.
mkdirSync(here + '.build', { recursive: true });
writeFileSync(here + '.build/card-flow.md', `앱의 화면이 어떤 순서로 이어지는지 ${order.length}개로 나눠서 보여 줘요. ${intro}

${FIG} · 페이지 **사용자 흐름도** · 단계를 글로 보기: [user-flow.md](${REPO}/blob/main/design/user-flow.md) · 누가 무엇을 하는지: [유스케이스](${REPO}/issues/15)

## 한눈에 보기

\`\`\`mermaid
${overview}
\`\`\`

${picture('000-index', '한눈에 보기', 820)}

## 자세히

${parts.map((g) => `<details><summary><b>${g.name}</b> (${g.ways.length}): ${g.ways.map((w) => `${numberOf(w.id)}. ${w.name}`).join(' · ')}</summary>\n\n${g.about}\n\n${map(g)}\n\n${g.ways.map((w) => `### ${numberOf(w.id)}. ${w.name}\n\n${picture(fileOf(w.id), w.name, 820)}\n\n[단계를 글로 보기](${REPO}/blob/main/design/user-flow.md#user-content-${fileOf(w.id)})`).join('\n\n')}\n\n</details>`).join('\n\n')}${FOOT}`);
writeFileSync(here + '.build/card-cases.md', `누가 무엇을 하려고 쓰는지 ${cases.length}개로 나눴어요. **${cases.length}번이 디자인을 맡은 친구의 일**이라 맨 앞에 있고, 1~${app.length}번은 앱을 쓰는 사람이에요.

${FIG} · 페이지 **유스케이스** · 문서로 보기: [use-cases.md](${REPO}/blob/main/design/use-cases.md) · 화면이 이어지는 순서: [사용자 흐름도](${REPO}/issues/14)

## ${title(own)}

${picture(own.id, own.name, 760)}

${table(own)}

---

## 앱을 쓰는 사람

${LEVELS}

${app.map((u) => `<details><summary><b>${title(u)}</b></summary>\n\n${picture(u.id, u.name, 760)}\n\n${table(u, true)}\n\n[다른 경우까지 모두 보기](${REPO}/blob/main/design/use-cases.md#user-content-${u.id})\n\n</details>`).join('\n\n')}${FOOT}`);
for (const f of ['card-flow', 'card-cases']) { const n = readFileSync(`${here}.build/${f}.md`, 'utf8').length; if (n > 65000) console.log(`${f} is too long for a card: ${n}`); }
const all = [{ ...index(), row: 0 }, ...parts.flatMap((g, row) => g.ways.map((w) => ({ ...lane(w), row: row + 1 }))), ...cases.map((u, k) => ({ ...useCase(u, k), row: Math.floor(k / 2) }))], left = Object.keys(names).filter((id) => !used.has(id));
if (left.length) console.log('screens in no way:', left.join(', '));
rmSync(here + '../flow', { recursive: true, force: true }); mkdirSync(here + '../flow', { recursive: true }); mkdirSync(here + '.build', { recursive: true });
writeFileSync(here + '.build/00-flow.html', page(all));
await p.setViewportSize({ width: 2000, height: 1200 });
await p.goto(`file://${here}.build/00-flow.html`, { waitUntil: 'load' }); await p.evaluate(() => document.fonts.ready);
const wrong = await p.evaluate(() => [...document.querySelectorAll('.lane p')].filter((e) => e.scrollWidth > e.clientWidth + 1 || e.scrollHeight > Math.max(e.clientHeight, 1) + 1).map((e) => e.textContent));
if (wrong.length) console.log('does not fit:', wrong.join(' | '));
const cdp = await p.context().newCDPSession(p);
for (const l of all) {
  const box = await p.locator('#' + CSS_ID(l.id)).boundingBox();
  const { data } = await cdp.send('Page.captureScreenshot', { format: 'webp', quality: 86, captureBeyondViewport: true, clip: { ...box, scale: 1 } });
  writeFileSync(`${here}../flow/${l.id}.webp`, Buffer.from(data, 'base64'));
}
function CSS_ID(id) { return id.replace(/^\d/, (d) => `\\3${d} `); }
await browser.close();
console.log(all.map((l) => `${l.id} ${l.w}x${l.h}`).join(', '));
