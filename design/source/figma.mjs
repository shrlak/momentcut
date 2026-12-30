// Makes one Figma file per area from the pages that build.mjs, flow.mjs and web.mjs wrote: node figma.mjs [area …]
//   ../figma/<area file>.fig   one page: every screen is a row, with iPhone, iPad and Mac beside each other
//   ../figma/00-flow.fig       the way of the screens, and the use cases
// Then join.mjs puts them together into ../figma/momentcut.fig, the one file to work in.
// Needs the OpenPencil command line tool 0.19: OPENPENCIL="node <path>/openpencil.js" node figma.mjs
import { execFile } from 'node:child_process';
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';

const run = promisify(execFile), here = fileURLToPath(new URL('.', import.meta.url)), only = process.argv.slice(2);
const [cmd, ...pre] = (process.env.OPENPENCIL || 'openpencil').split(' ');
const op = (...a) => run(cmd, [...pre, ...a], { maxBuffer: 1 << 28 }).then((r) => r.stdout, (e) => { throw new Error(`${a[0]}: ${e.stderr || e.message}`); });
const TYPE = { png: 'png', jpg: 'jpeg', svg: 'svg+xml' }, DEVICES = { iphone: 'iPhone', ipad: 'iPad', mac: 'Mac' };
const css = readFileSync(here + '../tokens/tokens.css', 'utf8') + readFileSync(here + 'kit.css', 'utf8');
mkdirSync(here + '../figma', { recursive: true });

const areas = [];
for (const f of readdirSync(here + 'screens').filter((n) => n.endsWith('.mjs'))) areas.push((await import(`./screens/${f}`)).default);
areas.sort((x, y) => (x.file < y.file ? -1 : 1));
const page = (file) => readFileSync(`${here}.build/${file}.html`, 'utf8'), body = (html) => html.slice(html.indexOf('<body>') + 6, html.lastIndexOf('</body>'));

const make = async (file, name, screens) => {
  // Where each frame goes: page, y, x, name.
  const text = page(file), spots = {}, pages = screens ? [name] : ['사용자 흐름도', '유스케이스'], style = screens ? css : css + text.match(/<style>([\s\S]*?)<\/style>/)[1];
  if (screens) screens.forEach((s, row) => Object.entries(DEVICES).forEach(([d, n], col) => { if (s[d]) spots[`${s.id}-${d}`] = [name, row * 1040, [0, 560, 1930][col], `${s.name} · ${n}`]; }));
else for (const name of pages) {
    // A row for each part of the app, two use cases in a row.
    const all = [...text.matchAll(/class="lane" id="([^"]+)" data-name="([^"]+)" data-row="(\d+)" style="width:(\d+)px;height:(\d+)px"/g)].filter(([, id]) => id.startsWith('use-') === (name === pages[1])); let y = 0;
    for (const row of new Set(all.map((l) => l[3]))) { let x = 0, high = 0; for (const [, id, title, , w, h] of all.filter((l) => l[3] === row)) { spots[id] = [name, y, x, title]; x += +w + 160; high = Math.max(high, +h); } y += high + 240; }
  }
  const html = body(text).replace(/src="(assets\/[^"]+\.(png|jpg|svg))"/g, (_, p, t) => `src="data:image/${TYPE[t]};base64,${readFileSync(here + p).toString('base64')}"`);
  const src = `${here}.build/${file}.figma.html`, raw = `${here}.build/${file}.fig`, out = `${here}../figma/${file}.fig`;
  writeFileSync(src, `<!doctype html><html lang="ko"><head><meta charset="utf-8"><link rel="stylesheet" href="${text.match(/href="(https:[^"]+)"/)[1]}"><style>${style}</style></head><body>${html}</body></html>`);
  await op('import', src, '--pageName', pages[0], '--variables', '--no-icon-names', '-o', raw, '--json');
  const post = `
    const spots = ${JSON.stringify(spots)}, first = figma.currentPage, pages = { [${JSON.stringify(pages[0])}]: first }, lost = [];
    for (const n of ${JSON.stringify(pages.slice(1))}) { const p = figma.createPage(); p.name = n; pages[n] = p; }
    const glass = first.findAll((n) => n.name === 'glass' || / glass|^glass/.test(n.name));
    for (const n of glass) n.effects = [...(n.effects || []), { type: 'BACKGROUND_BLUR', radius: 24, visible: true }];
    for (const f of [...first.children]) {
      const s = spots[f.name]; if (!s) { lost.push(f.name); continue; }
      if (pages[s[0]] !== first) pages[s[0]].appendChild(f);
      f.y = s[1]; f.x = s[2]; f.name = s[3];
    }
    // Laid out once more, the file says which emoji a text is, and Figma draws its own.
    for (const p of figma.root.children) for (const t of p.findAll((x) => x.type === 'TEXT' && /\\p{Extended_Pictographic}/u.test(x.characters))) { const { x, y, textAutoResize: how } = t; t.textAutoResize = how === 'NONE' ? 'HEIGHT' : 'NONE'; t.textAutoResize = 'WIDTH_AND_HEIGHT'; t.x = x; t.y = y; }
    return { pages: figma.root.children.map((p) => [p.name, p.children.length]), glass: glass.length, lost, texts: figma.root.children.reduce((n, p) => n + p.findAll((x) => x.type === 'TEXT').length, 0) };`;
  console.log(file, await op('eval', raw, '-c', post, '-o', out, '--json').then((t) => JSON.stringify(JSON.parse(t))));
};
// Three at a time: one import needs up to a gigabyte.
const all = [['00-flow', '', null], ...areas.map((a) => [a.file, a.area, a.screens])], list = all.filter(([f]) => !only.length || only.some((o) => f.includes(o)));
await Promise.all([0, 1, 2].map(async () => { for (let a; (a = list.shift());) await make(...a); }));
