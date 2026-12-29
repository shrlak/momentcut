// Builds the English texts of the app: node apple/tools/strings/make-en.mjs
// Source 1: js/i18n-en.js (the website's texts), so both apps say the same. Source 2: new.json (texts only the new app has); it wins.
import { readFileSync, writeFileSync } from 'node:fs';
const root = new URL('../../../', import.meta.url), here = new URL('./', import.meta.url);
globalThis.window = {};
(0, eval)(readFileSync(new URL('js/i18n-en.js', root), 'utf8'));
const all = { ...window.MC_I18N_EN, ...JSON.parse(readFileSync(new URL('new.json', here), 'utf8')) };
const sorted = Object.fromEntries(Object.keys(all).sort().map((k) => [k, all[k]]));
writeFileSync(new URL('apple/MomentKit/Sources/MomentServices/Resources/en.json', root), JSON.stringify(sorted, null, 0).replace(/","/g, '",\n"') + '\n');
console.log(Object.keys(sorted).length + ' texts');
