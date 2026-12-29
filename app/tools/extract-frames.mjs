// Frames area: copies the live frame-studio engine and the official frames into the React app (the live files are only READ).
//   ../js/studio.js            → public/legacy-frames/studio.js   (verbatim: frame data model, sanitising, storage
//                                  'momentcut:myframes' + IndexedDB 'momentcut-studio', canvas hooks for logo / overlay /
//                                  texts / pinned stickers / layers / custom background, PNG iTXt frame files, share codes,
//                                  and the edit ops on any target — MC._studio). Its DOM parts (the old editor tabs) stay
//                                  inert because their host elements do not exist in the React app.
//   ../frames/official.json    → public/legacy-frames/frames/official.json   (공식 프레임 list)
//   ../frames/official/*       → public/legacy-frames/frames/official/*      (frame files + thumbnails)
// Run: node tools/extract-frames.mjs   (again after the live studio.js or the official frames change)
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const APP = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const ROOT = process.env.MC_ROOT || path.resolve(APP, '..');
const OUT = path.join(APP, 'public/legacy-frames');
fs.mkdirSync(path.join(OUT, 'frames/official'), { recursive: true });

const studio = fs.readFileSync(path.join(ROOT, 'js/studio.js'), 'utf8');
fs.writeFileSync(path.join(OUT, 'studio.js'), '/* COPIED by app/tools/extract-frames.mjs from js/studio.js — do not edit here. */\n' + studio);

fs.copyFileSync(path.join(ROOT, 'frames/official.json'), path.join(OUT, 'frames/official.json'));
let n = 0;
const dir = path.join(ROOT, 'frames/official');
for (const f of fs.readdirSync(dir)) {
  if (!/^[A-Za-z0-9_-]{1,40}\.(jpg|momentcut-frame\.json)$/.test(f)) continue;
  fs.copyFileSync(path.join(dir, f), path.join(OUT, 'frames/official', f)); n++;
}
console.log('extract-frames: studio.js (%d bytes), official.json, %d official files', studio.length, n);
