// Lists texts of the app that have no English yet: node apple/tools/strings/check.mjs
import { readFileSync, readdirSync } from 'node:fs';
const app = new URL('../../', import.meta.url), english = JSON.parse(readFileSync(new URL('MomentKit/Sources/MomentServices/Resources/en.json', app), 'utf8'));
const missing = new Set();
for (const folder of ['MomentCut', 'MomentKit/Sources']) for (const file of readdirSync(new URL(folder, app), { recursive: true })) {
  if (!file.endsWith('.swift')) continue;
  for (const [, text] of readFileSync(new URL(`${folder}/${file}`, app), 'utf8').matchAll(/\bL\("((?:[^"\\]|\\.)*)"/g)) {
    const plain = JSON.parse(`"${text.replace(/\\\(/g, '(')}"`);
    if (/[가-힣]/.test(plain) && !(plain in english)) missing.add(plain);
  }
}
console.log(missing.size ? [...missing].map((t) => JSON.stringify(t)).join('\n') : 'Every text has English.');
process.exitCode = missing.size ? 1 : 0;
