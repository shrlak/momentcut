// Puts the website as it is online into a Figma file: node web.mjs [screen id …] [--keep] [--look]
//   ../figma/10-web.fig   one page: every screen is a row, the phone (393 × 852) and the computer (1440 × 900) beside each other
// The browser opens the real site against a local server (web/site.mjs), walks to each screen (web/screens.mjs), and what it
// shows is written down as plain boxes, texts and pictures (web/flatten.mjs) for the import into Figma's format.
//   [screen id …]  walks to these screens again and keeps the others from the last run (.build/web/)
//   --keep         no walking at all, only the import
//   --look         also pictures of the Figma frames (.b.png) beside those of the website (.a.png), in .build/web/look/
// Needs the OpenPencil command line tool 0.19: OPENPENCIL="node <path>/openpencil.js" node web.mjs
import { execFile } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { CSS, FONTS, flatten } from './web/flatten.mjs';
import SCREENS from './web/screens.mjs';
import { open, start, stop } from './web/site.mjs';

const run = promisify(execFile), here = fileURLToPath(new URL('.', import.meta.url)), dir = here + '.build/web/', out = here + '../figma/10-web.fig';
const args = process.argv.slice(2), only = args.filter((a) => !a.startsWith('--')), KEEP = args.includes('--keep'), LOOK = args.includes('--look');
const [cmd, ...pre] = (process.env.OPENPENCIL || 'openpencil').split(' ');
const op = (...a) => run(cmd, [...pre, ...a], { maxBuffer: 1 << 28 }).then((r) => r.stdout, (e) => { throw new Error(`${a[0]}: ${e.stderr || e.message}`); });
const SIZE = { phone: [393, 852], computer: [1440, 900] }, WORD = { phone: '휴대폰', computer: '컴퓨터' }, LEFT = { phone: 0, computer: 560 };
const list = JSON.parse(readFileSync(here + '../screens.json', 'utf8')).filter((s) => SCREENS[s.id]), frames = list.flatMap((s, row) => Object.keys(SIZE).filter((d) => (SCREENS[s.id][2]?.only || d) === d).map((d) => ({ s, d, row, key: `${s.id}-${d}` })));
mkdirSync(dir + 'look', { recursive: true });

/* ---- the browser: one fresh visit per screen, four at a time ---- */
const jobs = KEEP ? [] : frames.filter((f) => !only.length || only.includes(f.s.id)), failed = [];
if (jobs.length) {
  await start();
  await Promise.all([0, 1, 2, 3].map(async () => {
    for (let f; (f = jobs.shift());) for (let turn = 1; turn < 3; turn++) {
      const [who, steps, o = {}] = SCREENS[f.s.id], p = await open(who, SIZE[f.d], f.d === 'phone');
      try { await p.go(o.q); await steps(p); const html = await flatten(p, f.key, SIZE[f.d], `${dir}look/${f.key}.a.png`); writeFileSync(`${dir}${f.key}.html`, html); console.log(f.key, Math.round(html.length / 1024) + ' KB'); turn = 3; } catch (e) { if (turn === 2) { failed.push(f.key); console.log('FAILED', f.key, e.message.split('\n')[0]); } }
      await p.context().close();
    }
  }));
  await stop();
}

/* ---- the import ---- */
const there = frames.filter((f) => existsSync(`${dir}${f.key}.html`)), spots = Object.fromEntries(there.map((f) => [f.key, [LEFT[f.d], f.row * 1060, `${f.s.title_ko} · ${WORD[f.d]}`]]));
writeFileSync(dir + 'all.html', `<!doctype html><html lang="ko"><head><meta charset="utf-8"><link rel="stylesheet" href="${FONTS}"><style>${CSS}</style></head><body>${there.map((f) => readFileSync(`${dir}${f.key}.html`, 'utf8')).join('\n')}</body></html>`);
await op('import', dir + 'all.html', '--pageName', '웹사이트', '--no-icon-names', '-o', dir + 'raw.fig', '--json');
// Texts come in a wrapper of their own, which goes away; nothing keeps an automatic layout, so every layer moves freely.
// Texts with emoji are laid out once more: only then does the file say which emoji it is, and Figma draws its own.
const done = JSON.parse(await op('eval', dir + 'raw.fig', '-c', `
  const spots = ${JSON.stringify(spots)}, page = figma.currentPage, lost = [];
  for (const f of [...page.children]) {
    const s = spots[f.name]; if (!s) { lost.push(f.name); continue; }
    for (const n of f.findAll((n) => n.type === 'FRAME' && n.layoutMode !== 'NONE')) n.layoutMode = 'NONE'; f.layoutMode = 'NONE';
    for (const t of f.findAll((n) => n.type === 'TEXT')) { const w = t.parent; if (w === f || w.name !== 't') continue; const up = w.parent, x = w.x, y = w.y; if (t.textAlignHorizontal !== 'LEFT') { t.textAutoResize = 'HEIGHT'; t.resize(w.width, t.height); } else if (/\\p{Extended_Pictographic}|[\\u{1F1E6}-\\u{1F1FF}]/u.test(t.characters)) { t.textAutoResize = 'NONE'; t.textAutoResize = 'WIDTH_AND_HEIGHT'; } up.insertChild(up.children.indexOf(w), t); t.x = x; t.y = y; w.remove(); }
    // Figma only follows the size of a shadow on frames that cut off what sticks out
    for (const n of f.findAll((n) => n.type === 'FRAME' && !n.clipsContent && n.effects.some((e) => e.spread))) if (n.children.every((c) => c.x >= 0 && c.y >= 0 && c.x + c.width <= n.width + .5 && c.y + c.height <= n.height + .5)) n.clipsContent = true;
    [f.x, f.y, f.name] = s;
  }
  const all = page.findAll(() => true); return { page: page.name, frames: page.children.length, layers: all.length, texts: all.filter((n) => n.type === 'TEXT').length, pictures: all.filter((n) => Array.isArray(n.fills) && n.fills.some((x) => x.type === 'IMAGE')).length, lost, ids: page.children.map((n) => [n.name, n.id]) };`, '-o', out, '--json'));
const ids = done.ids; delete done.ids; console.log(JSON.stringify(done), (statSync(out).size / 1048576).toFixed(1) + ' MB', failed.length ? 'not reached: ' + failed.join(' ') : '');
if (LOOK) { const q = there.filter((x) => !only.length || only.includes(x.s.id)); await Promise.all([0, 1, 2, 3, 4].map(async () => { for (let f; (f = q.shift());) await op('export', out, '--node', ids.find(([n]) => n === spots[f.key][2])[1], '-o', `${dir}look/${f.key}.b.png`); })); }
