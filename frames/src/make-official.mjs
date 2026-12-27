// Builds the official holiday frames (frames/official/*.momentcut-frame.json + *.jpg + frames/official.json) and the
// D1 seed migrations (server/migrations/0008_official_frames.sql, server/migrations-market/0002_official_files.sql)
// from frames/official-art.js (loaded by index.html), drawn inside the real app in headless Chromium.
// Run (dev machine, Playwright + Chromium): SHOOT=/path/to/shoot.mjs node frames/src/make-official.mjs
// shoot.mjs must export open(viewport) → {b, p} with the app served at http://app.local/ (see the content agent's notes).
import fs from 'fs'; import path from 'path'; import { fileURLToPath } from 'url';
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const { open } = await import(process.env.SHOOT || '/tmp/design/br/shoot.mjs');
const CREATED = '2026-12-27T00:00:00.000Z', T0 = Date.parse(CREATED);
const { b, p } = await open({ width: 1280, height: 900 }, {});
const errs = []; p.on('console', (m) => { if (m.type() === 'error') errs.push(m.text().slice(0, 200)); });
await p.goto('http://app.local/index.html?demo', { waitUntil: 'load' });
await p.waitForFunction(() => window.MC && MC._ready && MC._studio, null, { timeout: 30000 });
await p.evaluate(() => document.fonts && document.fonts.ready);
const out = await p.evaluate(async (CREATED) => {
  const S = MC._studio, res = [];
  const samples = (MC.frameTab && MC.frameTab._t && MC.frameTab._t.sampleImages && MC.frameTab._t.sampleImages()) || [];
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const jpeg = async (c, max) => { for (const q of [0.86, 0.8, 0.72, 0.64]) { const d = c.toDataURL('image/jpeg', q); if (d.length * 0.75 <= max) return d; } return c.toDataURL('image/jpeg', 0.55); };
  for (const sp of window.MCOFFICIAL.SPECS) {
    const base = MC.cfgFromPreset(MC.ED[sp.ed].first);
    let cfg = Object.assign({}, base, sp.text, { preset: '', bg: sp.bg, top: [], corner: 'none', bottom: 'none', mood: sp.mood, layout: 'strip', edition: sp.ed, dateOn: true, dateFmt: 'dot', brandOn: true });
    cfg = S.sanitizeCfg(cfg); delete cfg._stDark; delete cfg.bgFx;
    if (cfg.bg !== sp.bg) throw new Error('background not registered: ' + sp.bg);
    const shots = {};
    for (const lay of ['strip', 'wide', 'square', 'grid6', 'grid9']) { const c = document.createElement('canvas'); S.renderPreview(c, cfg, { scale: lay === 'strip' ? 0.5 : 0.36, layout: lay, images: samples }); shots[lay] = lay === 'strip' ? await jpeg(c, 110 * 1024) : c.toDataURL('image/jpeg', 0.85); }
    const file = { kind: 'momentcut-frame', v: 2, name: sp.name, edition: sp.ed, created: CREATED, cfg };
    res.push({ id: sp.id, file: JSON.stringify(file), shots, meta: { id: sp.id, country: sp.country, edition: sp.ed, mood: sp.mood, name: sp.name, nameEn: sp.nameEn, when: sp.when, whenEn: sp.whenEn, desc: sp.desc, descEn: sp.descEn, tags: sp.tags } });
  }
  return res;
}, CREATED);
await b.close();
if (errs.length) console.log('console errors', JSON.stringify(errs.slice(0, 5)));

const dir = path.join(ROOT, 'frames/official'); fs.mkdirSync(dir, { recursive: true });
const shotDir = process.env.SHOTS || '';
const manifest = { kind: 'momentcut-official', v: 1, seller: 'Moment Cut', price: 0, updated: CREATED.slice(0, 10), items: [] };
const b64 = (d) => d.split(',')[1];
for (const r of out) {
  fs.writeFileSync(path.join(dir, r.id + '.momentcut-frame.json'), r.file);
  fs.writeFileSync(path.join(dir, r.id + '.jpg'), Buffer.from(b64(r.shots.strip), 'base64'));
  if (shotDir) for (const k of Object.keys(r.shots)) fs.writeFileSync(path.join(shotDir, `official-${r.id}-${k}.jpg`), Buffer.from(b64(r.shots[k]), 'base64'));
  manifest.items.push(Object.assign({}, r.meta, { layout: 'strip', file: 'frames/official/' + r.id + '.momentcut-frame.json', thumb: 'frames/official/' + r.id + '.jpg', bytes: r.file.length }));
}
fs.writeFileSync(path.join(ROOT, 'frames/official.json'), JSON.stringify(manifest, null, 1) + '\n');

/* ---------- D1 seed migrations ---------- */
// D1 limits one SQL statement to 100 KB, so a frame file goes in as chunks into a staging table and is joined there.
const q = (s) => "'" + String(s).replace(/'/g, "''") + "'";
const CH = 60000;   // characters; Korean text can be 3 bytes each, and D1 allows 100 KB per statement
let main = `-- 공식 프레임 (Moment Cut official holiday frames) in 프레임 마켓: ${out.length} free listings by the seller "Moment Cut".
-- Made by frames/src/make-official.mjs. Idempotent (INSERT OR IGNORE): a listing that already exists is left as it is.
-- Their files and thumbnails are in the market database: migrations-market/0002_official_files.sql.
--   npx wrangler d1 migrations apply moment-cut --remote
`;
let files = `-- 공식 프레임 files + thumbnails (frames/src/make-official.mjs). Idempotent: an existing file row is left as it is.
-- D1 allows 100 KB per SQL statement, so each file arrives in ≤ ${CH / 1000} KB chunks and is joined in a staging table.
--   npx wrangler d1 migrations apply moment-cut-market --remote
CREATE TABLE IF NOT EXISTS official_seed (item_id TEXT NOT NULL, part INTEGER NOT NULL, kind TEXT NOT NULL, chunk TEXT NOT NULL, PRIMARY KEY (item_id, kind, part)) WITHOUT ROWID;
`;
const tags = (t) => t.map((x) => String(x).replace(/[^0-9A-Za-z가-힣ㄱ-ㅎㅏ-ㅣ_]/g, '').toLowerCase().slice(0, 12)).filter(Boolean).slice(0, 6).join(',');
out.forEach((r, i) => {
  const m = r.meta, f = JSON.parse(r.file), prev = JSON.parse(JSON.stringify(f.cfg)); delete prev.logo; delete prev.overlay;   // = server/src/market.js preview_cfg
  const t = T0 + i * 1000;   // fixed times: 공식 프레임 keep their order (Korea first, then the US, by date in the year)
  main += `INSERT OR IGNORE INTO market_items (id, seller_id, seller_name, title, description, tags, edition, layout, price, preview_cfg, pictures, status, created_at, updated_at)
  VALUES (${q(m.id)}, 'official:momentcut', 'Moment Cut', ${q(m.name)}, ${q(m.desc)}, ${q(tags(m.tags.concat(['공식', 'momentcut'])))}, ${q(m.edition)}, 'strip', 0, ${q(JSON.stringify(prev))}, 0, 'live', ${t}, ${t});\n`;
  const thumb = b64(r.shots.strip);
  for (const [kind, text] of [['file', r.file], ['thumb', thumb]]) for (let o = 0, n = 0; o < text.length; o += CH, n++) files += `INSERT OR IGNORE INTO official_seed (item_id, part, kind, chunk) VALUES (${q(m.id)}, ${n}, '${kind}', ${q(text.slice(o, o + CH))});\n`;
  files += `INSERT OR IGNORE INTO market_files (item_id, file, file_size, thumb, thumb_size, updated_at)
  SELECT ${q(m.id)}, f.v, length(f.v), t.v, length(t.v), ${t} FROM
    (SELECT group_concat(chunk, '') AS v FROM (SELECT chunk FROM official_seed WHERE item_id = ${q(m.id)} AND kind = 'file' ORDER BY part)) AS f,
    (SELECT group_concat(chunk, '') AS v FROM (SELECT chunk FROM official_seed WHERE item_id = ${q(m.id)} AND kind = 'thumb' ORDER BY part)) AS t
  WHERE length(f.v) = ${r.file.length} AND length(t.v) = ${thumb.length};\n`;
});
files += `DROP TABLE official_seed;
-- keep the storage counter right (the daily cleanup recomputes it too)
INSERT INTO market_counters (k, n) VALUES ('bytes', (SELECT COALESCE(SUM(file_size + thumb_size), 0) FROM market_files)) ON CONFLICT (k) DO UPDATE SET n = excluded.n;
`;
fs.writeFileSync(path.join(ROOT, 'server/migrations/0008_official_frames.sql'), main);
fs.writeFileSync(path.join(ROOT, 'server/migrations-market/0002_official_files.sql'), files);
console.log(out.length, 'frames; files', out.map((r) => Math.round(r.file.length / 1024) + 'K').join(' '), '; seed', Math.round(files.length / 1024) + 'K');
