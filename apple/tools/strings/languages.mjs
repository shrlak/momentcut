// The languages besides Korean (the source) and English. Each has MomentServices/Resources/<language>.json (Korean text: translation) and
// MomentCut/Resources/<language>.lproj/InfoPlist.strings (what the system says when it asks for a permission).
//   node apple/tools/strings/languages.mjs                   what is missing, left over or broken in each language
//   node apple/tools/strings/languages.mjs todo <language>   prints the texts without a translation: number, Korean, English, with tabs between them
//   node apple/tools/strings/languages.mjs add <language> <list> <file>   takes translations over: the list is what "todo" has printed, the file has
//                                                                         a line for each text with its number in that list and the translation
// A text without a translation is shown in English. A new language also needs a line in AppLanguage (Localizer.swift), CFBundleLocalizations and knownRegions.
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
const app = new URL('../../', import.meta.url), resources = new URL('MomentKit/Sources/MomentServices/Resources/', app);
const text = (path) => readFileSync(new URL(path, app), 'utf8'), korean = /[가-힣]/;
const file = (language) => new URL(`${language}.json`, resources), system = (language) => new URL(`MomentCut/Resources/${language}.lproj/InfoPlist.strings`, app);
const strings = (source) => Object.fromEntries([...source.matchAll(/^"(\w+)" = ("(?:[^"\\]|\\.)*");/gm)].map(([, key, value]) => [key, JSON.parse(value)]));
const plain = (literal) => { try { return JSON.parse(`"${literal.replace(/\\\(/g, '(')}"`); } catch { return ''; } };

/// Every text the app shows: { key, korean, english, place }
function texts() {
  const english = JSON.parse(readFileSync(file('en'), 'utf8')), all = new Map();
  const add = (key, ko, en, place) => { if (ko && en && !all.has(key)) all.set(key, { key, korean: ko, english: en, place }); };
  for (const folder of ['MomentCut', 'MomentKit/Sources']) for (const name of readdirSync(new URL(folder, app), { recursive: true }).sort()) {
    if (!name.endsWith('.swift') || name.startsWith('Show/') || name.endsWith('PartsOverview.swift')) continue;
    const source = text(`${folder}/${name}`).replace(/^\s*\/\/.*$/gm, '');
    for (const [, literal] of source.matchAll(/"((?:[^"\\\n]|\\.)*)"/g)) { const ko = plain(literal); if (korean.test(ko) && ko in english) add(ko, ko, english[ko], name); }
    // The official frames bring their English themselves.
    if (name.endsWith('OfficialFrames.swift')) for (const field of ['name', 'when', 'desc'])
      for (const [, ko, en] of source.matchAll(new RegExp(`\\b${field}: "([^"]+)",\\s*${field}En: "([^"]+)"`, 'g'))) add(ko, ko, en, name);
  }
  const usage = Object.fromEntries([...text('Config/Info.plist').matchAll(/<key>(NS\w+UsageDescription)<\/key>\s*<string>([^<]*)<\/string>/g)].map(([, key, value]) => [key, value]));
  for (const [key, en] of Object.entries(strings(readFileSync(system('en'), 'utf8')))) add(key, usage[key], en, 'questions of the system');
  return [...all.values()];
}
const values = (t) => [...new Set(t.match(/\{\d\}/g))].sort().join();
const isSystem = (key) => /^NS\w+UsageDescription$/.test(key);
const read = (language) => ({ ...(existsSync(file(language)) ? JSON.parse(readFileSync(file(language), 'utf8')) : {}), ...(existsSync(system(language)) ? strings(readFileSync(system(language), 'utf8')) : {}) });
function write(language, done) {
  const sorted = Object.keys(done).sort();
  writeFileSync(file(language), JSON.stringify(Object.fromEntries(sorted.filter((k) => !isSystem(k)).map((k) => [k, done[k]])), null, 0).replace(/","/g, '",\n"') + '\n');
  mkdirSync(new URL('./', system(language)), { recursive: true });
  writeFileSync(system(language), '/* What the system shows when it asks for a permission. The Korean texts are in Config/Info.plist. */\n' + sorted.filter(isSystem).map((k) => `"${k}" = ${JSON.stringify(done[k])};\n`).join(''));
}
/// What is wrong with a translation, or ''.
function fault(one, translation) {
  if (!translation.trim()) return 'empty';
  if (values(one.korean) !== values(translation)) return `values ${values(one.korean)} but ${values(translation)}`;
  if (korean.test(translation)) return 'Korean left';
  if ((one.english.match(/\n/g) ?? []).length !== (translation.match(/\n/g) ?? []).length) return 'other number of lines';
  return '';
}

const [task, language, list, from] = process.argv.slice(2), all = texts();
if (task === 'todo') {
  const done = read(language), show = (t) => t.replace(/\n/g, '\\n');
  let place = '';
  all.forEach((one, i) => {
    if (one.key in done) return;
    if (one.place !== place) console.log(`# ${place = one.place}`);
    console.log([i + 1, show(one.korean), show(one.english)].join('\t'));
  });
} else if (task === 'add') {
  const done = read(language), byKorean = new Map(all.map((one) => [one.korean.replace(/\n/g, '\\n'), one]));
  const numbers = new Map(readFileSync(list, 'utf8').split('\n').map((line) => line.split('\t')).filter((parts) => parts.length > 2).map(([number, ko]) => [number, byKorean.get(ko)]));
  let count = 0;
  for (const line of readFileSync(from, 'utf8').split('\n')) {
    if (!line.trim() || line.startsWith('#')) continue;
    const [number, ...rest] = line.split('\t'), one = numbers.get(number), translation = rest.join(' ').replace(/\\n/g, '\n').trim();
    if (!one) { console.log(`no text ${number} any more`); continue; }
    const wrong = fault(one, translation);
    if (wrong) { console.log(`${number}: ${wrong}: ${line}`); continue; }
    done[one.key] = translation; count++;
  }
  write(language, done);
  console.log(`${count} texts taken over, ${all.filter((one) => !(one.key in done)).length} missing`);
} else {
  const keys = new Set(all.map((one) => one.key));
  console.log(`${all.length} texts`);
  for (const name of readdirSync(resources).filter((f) => f.endsWith('.json') && f !== 'en.json').map((f) => f.slice(0, -5))) {
    const done = read(name), missing = all.filter((one) => !(one.key in done)), broken = all.filter((one) => one.key in done && fault(one, done[one.key]));
    console.log(`${name}: ${missing.length} missing, ${broken.length} broken, ${Object.keys(done).filter((k) => !keys.has(k)).length} left over`);
    for (const one of broken) console.log(`  ${fault(one, done[one.key])}: ${one.korean}`);
    if (missing.length || broken.length) process.exitCode = 1;
  }
}
