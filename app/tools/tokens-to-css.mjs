#!/usr/bin/env node
// design/tokens/tokens.json (Tokens Studio for Figma, W3C DTCG-style $value / $type) → app/src/styles/tokens.css.
// Deterministic: the same JSON always gives the same bytes. Run from anywhere:
//   node app/tools/tokens-to-css.mjs           write tokens.css
//   node app/tools/tokens-to-css.mjs --check   exit 1 if tokens.css is not what tokens.json gives (no write)
//   node app/tools/tokens-to-css.mjs --force   overwrite even when tokens.css was edited by hand
// Rules (see design/tokens/README.md):
//   - set "core" → :root. Every set "edition/<id>" → body.ed-<id> (the class App.tsx puts on <body> for that edition).
//   - a token's CSS name is --mc-<its own key> (the groups only sort them in Figma), except in a group whose
//     $extensions["com.momentcut"].cssPrefix says otherwise (the "legacy" aliases: --bg1, --red …).
//   - one CSS comment per group (its $description), tokens wrapped at 120 columns.
//   - "{group.token}" references become var(--mc-token); boxShadow arrays become CSS shadow lists.
//   - Both $value/$type (DTCG) and value/type (Tokens Studio legacy format) are read.
// tokens.css carries a hash of its own body: if someone edits tokens.css by hand, this script stops instead of silently
// throwing the edit away (move the change into tokens.json, or use --force).
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const JSON_PATH = path.resolve(here, '../../design/tokens/tokens.json');
const CSS_PATH = path.resolve(here, '../src/styles/tokens.css');
const WIDTH = 120;

const HEADER = `/* Moment Cut design tokens — GENERATED from design/tokens/tokens.json by app/tools/tokens-to-css.mjs. Do not edit here:
 * change tokens.json (by hand or from Figma with Tokens Studio, see design/tokens/README.md), then \`npm run tokens\`.
 * Every component reads these variables. Edition tints: body.ed-<edition> (set when an edition is picked).
 * The photo strip itself is drawn on canvas by the engine and is NOT styled here. */`;
// fixed comments in front of some edition blocks (Tokens Studio may rewrite $metadata, so they live here)
const SET_NOTES = {
  'edition/ny': 'editions tint the paper and the small accents; the chrome stays ink + claret',
  'edition/basic': '일반 (plain): the untinted paper & ink, no seasonal colour',
};
// CSS properties that are not tokens but belong at the top of :root
const ROOT_PREAMBLE = ['color-scheme:light;'];

const isObj = (x) => x && typeof x === 'object' && !Array.isArray(x);
const valOf = (t) => ('$value' in t ? t.$value : t.value);
const typeOf = (t) => ('$type' in t ? t.$type : typeof t.type === 'string' ? t.type : undefined);
const isToken = (x) => isObj(x) && ('$value' in x || 'value' in x);
const ext = (g) => (g && (g.$extensions || g.extensions) || {})['com.momentcut'] || {};

/** Flattens a set into [{ path, key, group, prefix, token }] in JSON order. */
function flatten(set) {
  const out = [];
  const walk = (node, pathParts, group, prefix, inherited) => {
    for (const [k, v] of Object.entries(node)) {
      if (k.startsWith('$') || !isObj(v)) continue;
      if (isToken(v)) { out.push({ path: [...pathParts, k].join('.'), key: k, group, prefix, token: v, type: typeOf(v) || inherited }); continue; }
      const e = ext(v);
      walk(v, [...pathParts, k], group || { name: k, desc: v.$description || v.description || '' }, e.cssPrefix != null ? e.cssPrefix : prefix, typeOf(v) || inherited);
    }
  };
  walk(set, [], null, '--mc-', undefined);
  return out;
}

function shadowCSS(v) {
  const list = Array.isArray(v) ? v : [v];
  return list.map((s) => {
    if (typeof s === 'string') return s;
    const parts = [s.x ?? 0, s.y ?? 0, s.blur ?? 0].map(String);
    if (s.spread != null && String(s.spread) !== '0') parts.push(String(s.spread));
    return (s.type === 'innerShadow' ? 'inset ' : '') + parts.join(' ') + ' ' + s.color;
  }).join(',');
}

export function generate(json) {
  const sets = Object.keys(json).filter((k) => !k.startsWith('$'));
  const order = (json.$metadata && json.$metadata.tokenSetOrder) || sets;
  if (!json.core) throw new Error('tokens.json has no "core" set');
  const core = flatten(json.core);
  const byPath = new Map(core.map((t) => [t.path, t]));
  const cssName = (t) => t.prefix + t.key;
  const resolveRefs = (s, ctx) => String(s).replace(/\{([^{}]+)\}/g, (m, p) => {
    const hit = ctx.get(p) || byPath.get(p);
    if (!hit) throw new Error('unknown reference ' + m);
    return `var(${cssName(hit)})`;
  });
  const valueCSS = (t, ctx) => {
    const v = valOf(t.token); const ty = t.type;
    if (ty === 'boxShadow' && typeof v !== 'string') return resolveRefs(shadowCSS(v), ctx);
    if (isObj(v) || Array.isArray(v)) throw new Error(`token ${t.path}: unsupported value ${JSON.stringify(v)}`);
    return resolveRefs(v, ctx);
  };
  const lines = (decls, indent = '  ') => {
    const out = []; let cur = '';
    for (const d of decls) {
      if (cur && indent.length + cur.length + 1 + d.length > WIDTH) { out.push(indent + cur); cur = d; }
      else cur = cur ? cur + ' ' + d : d;
    }
    if (cur) out.push(indent + cur);
    return out;
  };
  const block = (sel, list, ctx, preamble = [], comments = true) => {
    const out = [sel + '{', ...preamble.map((p) => '  ' + p)];
    const groups = [];
    for (const t of list) { const g = t.group ? t.group.name : ''; if (!groups.length || groups[groups.length - 1].name !== g) groups.push({ name: g, desc: t.group ? t.group.desc : '', items: [] }); groups[groups.length - 1].items.push(t); }
    for (const g of groups) {
      if (comments && g.desc) out.push(`  /* ${g.desc} */`);
      out.push(...lines(g.items.map((t) => `${cssName(t)}:${valueCSS(t, ctx)};`)));
    }
    out.push('}');
    return out;
  };
  const body = [];
  body.push(...block(':root', core, byPath, ROOT_PREAMBLE));
  for (const name of order) {
    if (name === 'core' || !json[name]) continue;
    const m = name.match(/^edition\/([\w-]+)$/);
    if (!m) throw new Error(`set "${name}": only "core" and "edition/<id>" sets are supported`);
    const list = flatten(json[name]);
    for (const t of list) { const base = byPath.get(t.path); if (!base) throw new Error(`${name}: ${t.path} is not a core token`); t.prefix = base.prefix; }
    const ctx = new Map(list.map((t) => [t.path, t]));
    if (SET_NOTES[name]) body.push(`/* ${SET_NOTES[name]} */`);
    body.push(...block(`body.ed-${m[1]}`, list, ctx, [], false));
  }
  const text = body.join('\n') + '\n';
  const hash = crypto.createHash('sha256').update(text).digest('hex').slice(0, 16);
  return `${HEADER}\n/* body-sha256: ${hash} */\n${text}`;
}

function bodyHashOK(css) {
  const m = css.match(/\/\* body-sha256: ([0-9a-f]{16}) \*\/\n([\s\S]*)$/);
  if (!m) return false;
  return crypto.createHash('sha256').update(m[2]).digest('hex').slice(0, 16) === m[1];
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = new Set(process.argv.slice(2));
  const json = JSON.parse(fs.readFileSync(JSON_PATH, 'utf8'));
  const css = generate(json);
  const cur = fs.existsSync(CSS_PATH) ? fs.readFileSync(CSS_PATH, 'utf8') : '';
  if (args.has('--check')) {
    if (cur === css) { console.log('tokens.css matches tokens.json'); process.exit(0); }
    console.error('tokens.css is out of date with design/tokens/tokens.json' + (cur && !bodyHashOK(cur) ? ' (and it was edited by hand)' : '') + ' — run `npm run tokens` in app/');
    process.exit(1);
  }
  if (cur === css) { console.log('tokens.css already up to date'); process.exit(0); }
  if (cur && !bodyHashOK(cur) && !args.has('--force')) {
    console.error('app/src/styles/tokens.css was edited by hand (its body no longer matches its hash). Move the change into ' +
      'design/tokens/tokens.json, or run with --force to overwrite it.');
    process.exit(2);
  }
  fs.writeFileSync(CSS_PATH, css);
  console.log('wrote', path.relative(process.cwd(), CSS_PATH));
}
