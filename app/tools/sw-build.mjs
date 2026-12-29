// Writes <dir>/sw.js from tools/sw.template.js: the precache list of what is really in <dir> and a VERSION that is a hash
// of all those files (and of the template), so the update prompt appears exactly when something precached changed.
// Used by the Vite build (vite.config.ts → dist/sw.js) and again by tools/assemble-site.mjs once the static pages are in.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const TEMPLATE = path.join(here, 'sw.template.js');

const walk = (dir, base = dir) => {
  if (!fs.existsSync(dir)) return [];
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const p = path.join(dir, e.name);
    return e.isDirectory() ? walk(p, base) : [path.relative(base, p).split(path.sep).join('/')];
  });
};

/** Files the worker precaches. Never lib/mediapipe (≈20 MB, cached on first use), frame pictures or og-image. */
export function precacheLists(dir) {
  const all = walk(dir).sort();
  const has = (f) => all.includes(f);
  const required = ['index.html', ...all.filter((f) => /^assets\//.test(f))];
  const optional = [
    'manifest.webmanifest',
    ...all.filter((f) => /^legacy\/[^/]+\.js$/.test(f)),
    'legacy-frames/studio.js', 'legacy-frames/frames/official.json',
    'icons/icon-192.png', 'icons/icon-512.png', 'icons/maskable-192.png', 'icons/maskable-512.png',
    'icons/apple-touch-icon.png', 'icons/favicon-32.png', 'icons/favicon.svg',
    ...all.filter((f) => /^[^/]+\.html$/.test(f) && f !== 'index.html'),
    'site/site.css', 'site/photos.js',
    ...all.filter((f) => /^js\/[^/]+\.js$/.test(f)),
  ].filter((f, i, a) => has(f) && a.indexOf(f) === i);
  return { required, optional };
}

export function writeSW(dir) {
  if (!fs.existsSync(path.join(dir, 'index.html'))) throw new Error('writeSW: no index.html in ' + dir);
  const { required, optional } = precacheLists(dir);
  const tpl = fs.readFileSync(TEMPLATE, 'utf8');
  const h = crypto.createHash('sha256').update(tpl);
  for (const f of [...required, ...optional]) h.update('\0' + f + '\0').update(fs.readFileSync(path.join(dir, f)));
  const version = h.digest('hex').slice(0, 12);
  const list = (a) => '[\n  ' + a.map((f) => JSON.stringify(f)).join(',\n  ') + '\n]';
  const out = tpl.replace("'__VERSION__'", JSON.stringify(version).replace(/"/g, "'"))
    .replace('__REQUIRED__', list(required)).replace('__OPTIONAL__', list(optional));
  fs.writeFileSync(path.join(dir, 'sw.js'), out);
  return { version, required: required.length, optional: optional.length };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const dir = path.resolve(process.argv[2] || 'dist');
  console.log('sw.js', writeSW(dir));
}
