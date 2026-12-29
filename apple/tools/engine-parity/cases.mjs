// Test cases for run.mjs.
import { loadStudio, studioCases } from './studio-cases.mjs';
/** Whole strips: every frame in the vertical layout with and without photos, a few frames in every layout, every decoration once. */
export async function composeCases(page) {
  await loadStudio(page);
  const strips = await page.evaluate(() => {
    const MC = window.MC, E = window.__E, out = [], LAY = MC.LAYOUTS.map((l) => l.id), fix = (c) => JSON.parse(JSON.stringify(c));
    const add = (name, cfg, o = {}) => out.push({ name, kind: 'compose', cfg: fix(cfg), photos: 4, scale: 1, ...o });
    const cfgOf = (p, ed, layout) => ({ ...E.cfgFromPreset(p.id, ed), layout });
    for (const p of E.PRESETS) { const ed = p.ed || 'basic'; add(`preset-${p.id}-strip`, cfgOf(p, ed, 'strip')); add(`preset-${p.id}-square`, cfgOf(p, ed, 'square'), { photos: 0 }); }
    for (const ed of E.EDS) for (const lay of LAY) { const p = E.PRESETS.find((x) => x.id === E.ED[ed].first); add(`layout-${ed}-${lay}`, cfgOf(p, ed, lay), { photos: MC.layInfo(lay).n, scale: 0.7 }); }
    const base = (ed) => ({ ...E.cfgFromPreset(E.ED[ed].first, ed) });
    for (const ed of Object.keys(E.ED)) {
      for (const t of E.TOPS.filter((x) => (x.ed || 'basic') === ed)) add(`top-${t.id}`, { ...base(ed), top: [t.id], corner: 'none', bottom: 'none' });
      for (const t of E.CORNERS.filter((x) => (x.ed || 'basic') === ed)) add(`corner-${t.id}`, { ...base(ed), top: [], corner: t.id, bottom: 'none' });
      for (const t of E.BOTTOMS.filter((x) => (x.ed || 'basic') === ed)) add(`bottom-${t.id}`, { ...base(ed), top: [], corner: 'none', bottom: t.id });
      for (const t of E.DATE_FMTS.filter((x) => (x.ed || 'basic') === ed)) add(`date-${t.id}`, { ...base(ed), dateOn: true, dateFmt: t.id, titleText: '우리 사진', message: '문구' , bottom: 'none' });
    }
    for (const b of E.BORDERS) { add(`border-${b.id}`, { ...base('xmas'), border: b.id }); add(`border-${b.id}-studio`, { ...base('bday'), border: b.id, slotRadius: 24, slotShadow: 0.6, slotBorder: { w: 6, c: '#8a2433' } }); }
    for (const f of E.TITLE_FONTS) add(`font-${f.id}`, { ...base('val'), titleFont: f.id, titleText: '아주 긴 제목을 넣어도 줄어들어요 Title' });
    for (const c of ['#ffffff', '#101418', '#8a2433']) add(`colour-${c.slice(1)}`, { ...base('basic'), bg: 'custom', bgColor: c });
    const arts = Object.keys(E.ART), emoji = ['❤️', '🎂', '✨'];
    arts.forEach((a, i) => { if (i % 6) return; add(`stickers-${i}`, base('basic'), { stickers: arts.slice(i, i + 6).map((k, j) => ({ x: 0.2 + (j % 2) * 0.55, y: 0.15 + Math.floor(j / 2) * 0.28, s: 130, r: j * 0.2 - 0.4, a: k })) }); });
    add('stickers-text', base('bday'), { stickers: [{ x: 0.5, y: 0.3, s: 60, r: 0.2, t: 'text', e: '생일 축하해', c: '#ffffff' }, { x: 0.4, y: 0.6, s: 48, r: 0, t: 'text', e: 'Hello', c: '#1f1c2b' }, ...emoji.map((e, i) => ({ x: 0.2 + i * 0.3, y: 0.8, s: 80, r: 0, e }))] });
    const O = window.MCOFFICIAL, bgs = O && O.bgs ? O.bgs() : [];
    for (const b of bgs) for (const lay of ['strip', 'square']) add(`official-${b.id}-${lay}`, { ...base('basic'), bg: b.id, layout: lay }, { photos: 4 });
    for (const m of ['solid', 'grad', 'dots', 'stripes', 'check']) add(`studio-bg-${m}`, { ...base('basic'), bg: 'studio', bgFx: { mode: m, c1: '#f7f1e6', c2: '#c98f8f', angle: 35, size: 30, on: true }, bottom: 'none', titleText: '직접 만든 배경' }, { modules: false });
    for (const g of [[0, 0], [40, 0], [20, 30], [10, -30]]) add(`gap-${g.join('_')}`, { ...base('basic'), slotGap: g[0], slotMargin: g[1] });
    return out;
  });
  return [...strips, ...(await studioCases(page))];
}
/** Single drawing helpers: name must be registered in Tools/engine-probe/Helpers*.swift with the same call. `js` is (ctx, E) => … */
import { readdirSync } from 'node:fs';
export const helperCases = [];
for (const f of readdirSync(new URL('.', import.meta.url)).filter((f) => /^helpers.*\.mjs$/.test(f))) helperCases.push(...(await import('./' + f)).default.map((c) => ({ kind: 'fn', fn: c.name, ...c })));
