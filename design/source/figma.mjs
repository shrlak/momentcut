// Makes one Figma file per area from the pages that build.mjs wrote: node figma.mjs [area …]
//   ../figma/<area file>.fig   three pages (iPhone, iPad, Mac), every screen a frame with its Korean name
// Needs the OpenPencil command line tool 0.19: OPENPENCIL="node <path>/openpencil.js" node figma.mjs
import { execFile } from 'node:child_process';
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';

const run = promisify(execFile), here = fileURLToPath(new URL('.', import.meta.url)), only = process.argv.slice(2);
const [cmd, ...pre] = (process.env.OPENPENCIL || 'openpencil').split(' ');
const op = (...a) => run(cmd, [...pre, ...a], { maxBuffer: 1 << 28 }).then((r) => r.stdout, (e) => { throw new Error(`${a[0]}: ${e.stderr || e.message}`); });
const TYPE = { png: 'png', jpg: 'jpeg', svg: 'svg+xml' };
const css = readFileSync(here + '../tokens/tokens.css', 'utf8') + readFileSync(here + 'kit.css', 'utf8');
mkdirSync(here + '../figma', { recursive: true });

const areas = [];
for (const f of readdirSync(here + 'screens').filter((n) => n.endsWith('.mjs'))) areas.push((await import(`./screens/${f}`)).default);
const make = async (a) => {
  const names = {}; for (const s of a.screens) for (const d of ['iphone', 'ipad', 'mac']) if (s[d]) names[`${s.id}-${d}`] = s.name;
  let html = readFileSync(`${here}.build/${a.file}.html`, 'utf8');
  const fonts = html.match(/href="(https:[^"]+)"/)[1], body = html.slice(html.indexOf('<body>') + 6, html.lastIndexOf('</body>'))
    .replace(/src="(assets\/[^"]+\.(png|jpg|svg))"/g, (_, p, t) => `src="data:image/${TYPE[t]};base64,${readFileSync(here + p).toString('base64')}"`);
  const src = `${here}.build/${a.file}.figma.html`, raw = `${here}.build/${a.file}.fig`, out = `${here}../figma/${a.file}.fig`;
  writeFileSync(src, `<!doctype html><html lang="ko"><head><meta charset="utf-8"><link rel="stylesheet" href="${fonts}"><style>${css}</style></head><body>${body}</body></html>`);
  await op('import', src, '--pageName', 'iPhone', '--variables', '--no-icon-names', '-o', raw, '--json');
  const post = `
    const names = ${JSON.stringify(names)}, first = figma.currentPage, pages = { iphone: first };
    for (const [d, n] of [['ipad', 'iPad'], ['mac', 'Mac']]) { const p = figma.createPage(); p.name = n; pages[d] = p; }
    const glass = first.findAll((n) => n.name === 'glass' || / glass|^glass/.test(n.name));
    for (const n of glass) n.effects = [...(n.effects || []), { type: 'BACKGROUND_BLUR', radius: 24, visible: true }];
    const at = { iphone: [0, 0, 0], ipad: [0, 0, 0], mac: [0, 0, 0] }, PER = { iphone: 6, ipad: 4, mac: 4 }, lost = [];
    for (const f of [...first.children]) {
      const d = f.name.split('-').pop(), c = at[d]; if (!c || !names[f.name]) { lost.push(f.name); continue; }
      const name = names[f.name]; if (d !== 'iphone') pages[d].appendChild(f);
      f.x = (c[0] % PER[d]) * (f.width + 100); f.y = Math.floor(c[0] / PER[d]) * (f.height + 140); f.name = name; c[0]++;
    }
    return { pages: figma.root.children.map((p) => [p.name, p.children.length]), glass: glass.length, lost, images: figma.root.children.reduce((s, p) => s + p.findAll((n) => Array.isArray(n.fills) && n.fills.some((x) => x.type === 'IMAGE')).length, 0), variables: (await figma.variables.getLocalVariablesAsync()).length };`;
  const r = JSON.parse(await op('eval', raw, '-c', post, '-o', out, '--json'));
  console.log(a.file, JSON.stringify(r));
};
// two at a time: one import needs up to a gigabyte
const list = areas.filter((a) => !only.length || only.some((o) => a.file.includes(o))).sort((x, y) => (x.file < y.file ? -1 : 1));
await Promise.all([0, 1].map(async () => { for (let a; (a = list.shift());) await make(a); }));
