// Builds the English texts of the app: node apple/tools/strings/make-en.mjs
// Source 1: js/i18n-en.js (the website's texts), so both apps say the same. Source 2: new.json (texts only the new app has); it wins.
// People who write at the same time each put their texts into a file of their own, new-<name>.json. This script moves them into new.json.
import { readFileSync, writeFileSync, readdirSync, unlinkSync } from 'node:fs';
const root = new URL('../../../', import.meta.url), here = new URL('./', import.meta.url);
const read = (name) => JSON.parse(readFileSync(new URL(name, here), 'utf8'));
const sort = (texts) => Object.fromEntries(Object.keys(texts).sort().map((k) => [k, texts[k]]));

const fresh = read('new.json'), parts = readdirSync(here).filter((f) => /^new-.+\.json$/.test(f)).sort();
for (const part of parts) for (const [korean, english] of Object.entries(read(part))) {
  if (fresh[korean] && fresh[korean] !== english) console.log(`${part} changes "${korean}": "${fresh[korean]}" -> "${english}"`);
  fresh[korean] = english;
}
if (parts.length) {
  writeFileSync(new URL('new.json', here), JSON.stringify(sort(fresh), null, 2) + '\n');
  for (const part of parts) unlinkSync(new URL(part, here));
  console.log('moved into new.json: ' + parts.join(', '));
}

globalThis.window = {};
(0, eval)(readFileSync(new URL('js/i18n-en.js', root), 'utf8'));
const all = sort({ ...window.MC_I18N_EN, ...fresh });
writeFileSync(new URL('apple/MomentKit/Sources/MomentServices/Resources/en.json', root), JSON.stringify(all, null, 0).replace(/","/g, '",\n"') + '\n');
console.log(Object.keys(all).length + ' texts');
