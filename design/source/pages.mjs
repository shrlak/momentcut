// Writes the list of screens with pictures, for ../README.md and for the cards on the project board.
//   node pages.mjs card <area file> <branch>   the body of one card
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url)), [, , mode, file, branch = 'main'] = process.argv;
const DEV = [['iphone', 'iPhone'], ['ipad', 'iPad'], ['mac', 'Mac']], W = { iphone: 120, ipad: 240, mac: 250 };
const areas = [];
for (const f of readdirSync(here + 'screens').filter((n) => n.endsWith('.mjs'))) areas.push((await import(`./screens/${f}`)).default);
areas.sort((a, b) => (a.file < b.file ? -1 : 1));
const raw = (p) => `https://raw.githubusercontent.com/shrlak/momentcut/${branch}/design/${p}`, blob = (p) => `https://github.com/shrlak/momentcut/blob/${branch}/design/${p}`, fig = (a) => `https://github.com/shrlak/momentcut/raw/${branch}/design/figma/${a.file}.fig`;
const table = (a, pic, link, box) => `| ${box ? '' : '화면'} | iPhone | iPad | Mac |\n|---|:---:|:---:|:---:|\n` + a.screens.map((s) => `| **${s.name}**<br>\`${s.id}\` | ${DEV.map(([d, n]) => (s[d] ? `<a href="${link(`app/${a.file}/${s.id}/${d}.webp`)}"><img src="${pic(`app/${a.file}/${s.id}/${d}.webp`)}" width="${W[d]}" alt="${s.name} ${n}"></a>` : '–')).join(' | ')} |`).join('\n');
if (mode === 'card') {
  const a = areas.find((x) => x.file === file);
  console.log(`**Figma 파일:** [${a.file}.fig 받기](${fig(a)}) (Figma 파일 목록 화면 › Import)\n\n여는 법과 돌려주는 법: [design/README.md](${blob('README.md')})\n\n### 화면\n${a.screens.map((s) => `- [ ] ${s.name}`).join('\n')}\n\n### 지금 디자인\n${table(a, raw, blob, true)}`);
} else {
  const p = here + '../README.md', t = readFileSync(p, 'utf8'), A = '<!-- screens -->', B = '<!-- /screens -->';
  const body = areas.map((a) => `### ${a.area} (${a.screens.length})\n\n[\`figma/${a.file}.fig\`](figma/${a.file}.fig)\n\n${table(a, (x) => x, (x) => x)}`).join('\n\n');
  writeFileSync(p, t.slice(0, t.indexOf(A) + A.length) + '\n' + body + '\n' + t.slice(t.indexOf(B)));
  console.log(areas.map((a) => `${a.area} ${a.screens.length}`).join(', '), '=', areas.reduce((n, a) => n + a.screens.length, 0));
}
