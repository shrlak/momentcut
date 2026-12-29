#!/usr/bin/env node
// Builds the folder that is served at shrlak.github.io/momentcut/: the React build (app/dist, base /momentcut/) plus the
// repo-root files that must stay (static pages, lib/ with MediaPipe, frames/, icons/, site/, the js/ files those pages load,
// robots / sitemap / og-image / manifest). Used by .github/workflows/pages.yml and by the local go-live test, so they can't drift.
// Never copies server/, mobile/, store/, design/, firebase/, app/ sources, dist/ docs, the old vanilla index.html or sw.js.
//
//   node app/tools/assemble-site.mjs --out _site                     (dist = app/dist, built with `npm run build:root`)
//   node app/tools/assemble-site.mjs --dist app/dist-app --out mobile/www --native   (the iOS app's www, see app/README.md)
// --native: no service worker, robots, sitemap or og-image (the app is served from capacitor://localhost/).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { writeSW } from './sw-build.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(here, '../..');                       // the repo root (christmas-4cut)

function args() {
  const a = process.argv.slice(2); const o = { dist: path.join(ROOT, 'app/dist'), out: null, native: false, clean: true };
  for (let i = 0; i < a.length; i++) {
    if (a[i] === '--dist') o.dist = path.resolve(a[++i]);
    else if (a[i] === '--out') o.out = path.resolve(a[++i]);
    else if (a[i] === '--native') o.native = true;
    else if (a[i] === '--root') o.root = path.resolve(a[++i]);
    else throw new Error('unknown argument ' + a[i]);
  }
  if (!o.out) throw new Error('--out <folder> is required');
  return o;
}

// Repo-root files that stay on the site. Pages first (their js/ dependencies are read from them below).
export const PAGES = ['about.html', 'photos.html', 'pricing.html', 'privacy.html', 'terms.html', 'support.html'];
export const DIRS = ['lib', 'frames', 'icons', 'site'];
export const WEB_ONLY = ['robots.txt', 'sitemap.xml', 'og-image.png'];
export const FILES = ['manifest.webmanifest'];
const SKIP = (rel) => /(^|\/)\.(git|DS_Store)/.test(rel) || /^frames\/src(\/|$)/.test(rel) || /(^|\/)API\.md$/.test(rel);

/** The js/*.js files the static pages load (pagelang, i18n, config, pricing …): everything else in js/ is the old app. */
export function pageScripts(root) {
  const set = new Set();
  for (const p of PAGES) {
    const f = path.join(root, p); if (!fs.existsSync(f)) continue;
    for (const m of fs.readFileSync(f, 'utf8').matchAll(/<script[^>]+src="(js\/[^"?#]+\.js)"/g)) set.add(m[1]);
  }
  return [...set].sort();
}

function copy(from, to, rel = '') {
  const st = fs.statSync(from);
  if (st.isDirectory()) {
    for (const e of fs.readdirSync(from).sort()) { const r = rel ? rel + '/' + e : e; if (!SKIP(r)) copy(path.join(from, e), path.join(to, e), r); }
    return;
  }
  fs.mkdirSync(path.dirname(to), { recursive: true });
  fs.copyFileSync(from, to);
}

export function assemble({ dist, out, native = false, root = ROOT }) {
  const idx = path.join(dist, 'index.html');
  if (!fs.existsSync(idx)) throw new Error(`no ${idx}: build the app first (npm run ${native ? 'build:app' : 'build:root'} in app/)`);
  const html = fs.readFileSync(idx, 'utf8');
  if (/React preview|name="robots" content="noindex"/.test(html)) throw new Error(`${idx} is the /next/ preview build; use npm run ${native ? 'build:app' : 'build:root'}`);
  if (native !== /capacitor\.js/.test(html)) throw new Error(native ? 'dist has no capacitor.js tag: build with npm run build:app' : 'dist is the iOS app build (capacitor.js): use npm run build:root');
  if (!native && !/src="\/momentcut\/assets\//.test(html)) throw new Error('dist was not built for /momentcut/ (MC_BASE=/momentcut/)');
  fs.rmSync(out, { recursive: true, force: true });
  fs.mkdirSync(out, { recursive: true });
  copy(dist, out);
  fs.rmSync(path.join(out, 'sw.js'), { force: true });           // rewritten below, with the static files in its list
  const items = [...PAGES, ...DIRS, ...FILES, ...(native ? [] : WEB_ONLY), ...pageScripts(root)];
  const missing = [];
  for (const it of items) { const f = path.join(root, it); if (fs.existsSync(f)) copy(f, path.join(out, it), it); else missing.push(it); }
  if (missing.length) throw new Error('missing in the repo root: ' + missing.join(', '));
  let sw = null;
  if (!native) { sw = writeSW(out); fs.writeFileSync(path.join(out, '.nojekyll'), ''); }
  return { out, items: items.length, sw };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try { const r = assemble(args()); console.log('site:', r.out, '·', r.items, 'root items', r.sw ? `· sw ${r.sw.version} (${r.sw.required} required + ${r.sw.optional} optional)` : ''); }
  catch (e) { console.error('assemble-site:', e.message); process.exit(1); }
}
