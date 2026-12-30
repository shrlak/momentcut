// Draws every screen: node build.mjs [area or screen id …] [--check] [--sheet]
//   ../app/<area file>/<screen>/<iphone|ipad|mac>.webp  the pictures (2x)
//   .build/<area file>.html                             one page per area, the source of the Figma files (figma.mjs)
import { createRequire } from 'node:module';
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const { chromium } = createRequire('/')('playwright');

const here = fileURLToPath(new URL('.', import.meta.url));
const args = process.argv.slice(2), only = args.filter((a) => !a.startsWith('--')), CHECK = args.includes('--check'), SHEET = args.includes('--sheet');
const DEV = { iphone: [402, 874], ipad: [834, 1210], mac: [1280, 832] };
export const FONTS = 'https://fonts.googleapis.com/css2?family=Asta+Sans:wght@400..800&family=Inter:wght@500;600&family=Noto+Sans+Devanagari&family=Noto+Sans+Thai&family=Playfair+Display:ital,wght@1,600&display=swap';
const page = (body, base) => `<!doctype html><html lang="ko"><head><meta charset="utf-8"><base href="${base}"><link rel="stylesheet" href="${FONTS}"><link rel="stylesheet" href="../tokens/tokens.css"><link rel="stylesheet" href="kit.css"><style>body{background:transparent}</style></head><body>${body}</body></html>`;

const areas = [];
for (const f of readdirSync(here + 'screens').filter((n) => n.endsWith('.mjs')).sort()) areas.push((await import(`./screens/${f}`)).default);
mkdirSync(here + '.build', { recursive: true });
const jobs = [];
for (const a of areas) {
  const parts = [];
  for (const s of a.screens) for (const d of Object.keys(DEV)) {
    if (!s[d]) continue;
    // the size words in the stylesheet follow the device class, so every screen is self-contained
    const html = s[d]().replace('<div class="screen', `<div id="${s.id}-${d}" data-name="${s.name}" class="screen`);
    parts.push(html);
    if (!only.length || only.some((o) => a.file.includes(o) || s.id === o)) jobs.push({ a, s, d, html });
  }
  writeFileSync(`${here}.build/${a.file}.html`, page(parts.join('\n'), `file://${here}`));
}

const browser = await chromium.launch();
let notes = 0;
const work = async (dev) => {
  const [width, height] = DEV[dev], p = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 2 });
  const cdp = await p.context().newCDPSession(p); await cdp.send('Emulation.setDefaultBackgroundColorOverride', { color: { r: 0, g: 0, b: 0, a: 0 } });
  for (const j of jobs.filter((x) => x.d === dev)) {
    const file = `${here}.build/one-${j.s.id}-${dev}.html`; writeFileSync(file, page(j.html, `file://${here}`));
    await p.goto('file://' + file, { waitUntil: 'load' }); await p.evaluate(() => document.fonts.ready);
    const out = await p.evaluate(({ min, W, H }) => {
      const out = [], R = (e) => e.getBoundingClientRect(), t = (e) => (e.getAttribute('aria-label') || e.textContent).trim().slice(0, 16);
      for (const im of document.images) if (!im.naturalWidth) out.push('no picture ' + im.getAttribute('src'));
      const top = document.querySelector('.over'), live = (e) => !top || top.contains(e);
      for (const e of document.querySelectorAll('.field,.primary,.seg,.li')) { const r = R(e); if (live(e) && (r.right > W - 10 || r.left < 10) && !e.closest('.glass')) out.push(`too wide "${t(e)}"`); }
      const btn = [...document.querySelectorAll('button')].filter(live);
      for (const e of btn) { const r = R(e); if (e.closest('.seg,.gpair,.tabbar')) continue; if (Math.min(r.width, r.height) < min - .5) out.push(`small "${t(e)}" ${Math.round(r.width)}x${Math.round(r.height)}`); }
      for (let i = 0; i < btn.length; i++) for (let k = i + 1; k < btn.length; k++) { const a = R(btn[i]), c = R(btn[k]), x = Math.min(a.right, c.right) - Math.max(a.left, c.left), y = Math.min(a.bottom, c.bottom) - Math.max(a.top, c.top); if (x > 1 && y > 1 && !btn[i].contains(btn[k])) out.push(`overlap "${t(btn[i])}" / "${t(btn[k])}"`); }
      const lum = (c) => { const v = c.map((x) => { x /= 255; return x <= .03928 ? x / 12.92 : ((x + .055) / 1.055) ** 2.4; }); return .2126 * v[0] + .7152 * v[1] + .0722 * v[2]; }, col = (c) => (c.match(/[\d.]+/g) || [0, 0, 0, 0]).map(Number);
      const it = document.createTreeWalker(document.body, 4); let n;
      while ((n = it.nextNode())) {
        const e = n.parentElement; if (!n.textContent.trim() || e.closest('style') || !live(e)) continue;
        const cs = getComputedStyle(e); if (parseFloat(cs.fontSize) < 11) out.push(`tiny "${t(e)}"`);
        const g = document.createRange(); g.selectNodeContents(n); const rs = [...g.getClientRects()].filter((r) => r.width > 0);
        const inScroll = e.closest('.thumbs,[data-scroll]');
        for (const r of rs) if (!inScroll && (r.right > W || r.left < 0 || r.bottom > H)) out.push(`cut "${t(e)}"`);
        const sheet = e.closest('.over'); if (sheet) for (const r of rs) { const b = R(sheet); if (r.bottom > b.bottom - 8 || r.right > b.right - 8) out.push(`outside the sheet "${t(e)}"`); }
        if (!e.closest('.plans') && e.closest('button') && new Set(rs.map((r) => Math.round(r.top))).size > 1) out.push(`button wraps "${t(e)}"`);
        if (e.closest('.off')) continue;
        let bg = [255, 255, 255]; const ch = []; for (let q = e; q; q = q.parentElement) ch.unshift(q);
        for (const q of ch) { const c = col(getComputedStyle(q).backgroundColor), a = c[3] ?? 1; bg = bg.map((v, k) => v * (1 - a) + c[k] * a); }
        const a = lum(col(cs.color)), c = lum(bg), cr = (Math.max(a, c) + .05) / (Math.min(a, c) + .05); if (cr < 4.5) out.push(`contrast "${t(e)}" ${cr.toFixed(1)}`);
      }
      return [...new Set(out)];
    }, { min: dev === 'mac' ? 28 : 44, W: width, H: height });
    if (out.length) { notes += out.length; console.log(`${j.s.id} ${dev}: ${out.join(' | ')}`); }
    if (CHECK) continue;
    const dir = `${here}../app/${j.a.file}/${j.s.id}`; mkdirSync(dir, { recursive: true });
    const { data } = await cdp.send('Page.captureScreenshot', { format: 'webp', quality: 82 });
    writeFileSync(`${dir}/${dev}.webp`, Buffer.from(data, 'base64'));
  }
  await p.close();
};
await Promise.all(Object.keys(DEV).map(work));
if (SHEET) {
  // one picture with all drawn screens of the run, to look at them together
  const rows = [...new Set(jobs.map((j) => `${j.a.file}/${j.s.id}`))], p = await browser.newPage({ viewport: { width: 1700, height: 900 } });
  writeFileSync(here + '.build/sheet.html', `<style>body{margin:20px;background:#d9dadd;font:15px sans-serif}div{display:flex;gap:20px;margin:6px 0 26px}img{height:480px;border-radius:14px}</style>${rows.map((r) => `${r}<div>${Object.keys(DEV).map((d) => `<img src="file://${here}../app/${r}/${d}.webp" onerror="this.remove()">`).join('')}</div>`).join('')}`);
  await p.goto(`file://${here}.build/sheet.html`, { waitUntil: 'networkidle' }); await p.screenshot({ path: here + '.build/sheet.png', fullPage: true });
}
await browser.close();
console.log(`${jobs.length} pictures, ${notes} notes`);
