// Puts the files of figma.mjs together into ../figma/momentcut.fig, one page per area: node join.mjs
// Colours and sizes (Figma's variables) that are the same in several files become one, so a colour is changed once.
// Also writes ../figma/frames.json: the number of each frame, for links straight to a screen (links.mjs).
// OPENPENCIL as for figma.mjs: the code that reads and writes the format comes from there.
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

const figma = fileURLToPath(new URL('../figma/', import.meta.url)), tool = (process.env.OPENPENCIL || '').split(' ').pop();
const base = tool.slice(0, tool.lastIndexOf('/node_modules/') + 14), load = (p) => import(pathToFileURL(base + '@open-pencil/kiwi/dist/' + p));
const { unzipSync, inflateSync, zipSync } = createRequire(base + 'x.js')('fflate');
const zip = await load('fig/container.js'), { compileSchema, decodeBinarySchema } = await load('schema-runtime.js');
await zip.loadFigDataDecompressor(); const compress = await zip.loadFigDataCompressor(12);

const nodes = [], blobs = [], images = {}, shared = new Map(), frames = {}; let schema, format, cover, look, pageAt = 0, varAt = 0;
const isId = (o) => 'sessionID' in o && 'localID' in o, key = (g) => `${g.sessionID}:${g.localID}`;
// Places are texts that sort in order.
const place = (n) => '!' + String.fromCharCode(48 + Math.floor(n / 60)) + String.fromCharCode(48 + (n % 60));
const files = readdirSync(figma).filter((f) => /^\d\d-.*\.fig$/.test(f)).sort((a, b) => ((a < '01') - (b < '01')) || (a < b ? -1 : 1));
files.forEach((file, nth) => {
  const z = unzipSync(readFileSync(figma + file)), [s, data] = zip.parseFigKiwiChunks(z['canvas.fig']);
  if (!format) { schema = s; format = compileSchema(decodeBinarySchema(inflateSync(s))); }
  const m = format.decodeMessage(zip.decompressFigKiwiData(data)), ids = new Map([['0:0', { sessionID: 0, localID: 0 }], ['0:2', { sessionID: 0, localID: 2 }]]), skip = new Set(), offset = blobs.length;
  if (file.startsWith('01')) { cover = z['thumbnail.png']; look = JSON.parse(new TextDecoder().decode(z['meta.json'])); }
  let next = 1; const id = (g) => { const k = key(g); if (!ids.has(k)) ids.set(k, { sessionID: nth + 1, localID: next++ }); return ids.get(k); };
  // The same set, or the same variable with the same value, is taken over from the file before.
  for (const n of m.nodeChanges) {
    if (n.type !== 'VARIABLE' && n.type !== 'VARIABLE_SET') continue;
    const same = JSON.stringify([n.type, n.name, n.variableResolvedType, n.variableDataValues?.entries.map((e) => e.variableData.value)]);
    if (!shared.has(same)) { shared.set(same, { id: id(n.guid), modes: (n.variableSetModes || []).map((x) => id(x.id)) }); continue; }
    const first = shared.get(same); ids.set(key(n.guid), first.id); skip.add(n); (n.variableSetModes || []).forEach((x, i) => ids.set(key(x.id), first.modes[i]));
  }
  const walk = (o) => {
    if (!o || typeof o !== 'object' || o instanceof Uint8Array) return o;
    if (isId(o)) return id(o);
    if (Array.isArray(o)) return o.map(walk);
    const r = {}; for (const k in o) r[k] = typeof o[k] === 'number' && /^(commandsBlob|vectorNetworkBlob|dataBlob)$/.test(k) ? o[k] + offset : walk(o[k]);
    return r;
  };
  const pages = new Map();
  for (const n of m.nodeChanges) {
    if (skip.has(n) || (nth && (key(n.guid) === '0:0' || key(n.guid) === '0:2'))) continue;
    const r = walk(n); delete r.pluginData;
    if (r.type === 'CANVAS' && !r.internalOnly) { pages.set(key(r.guid), r); if (!file.startsWith('00') && !/^\d/.test(r.name)) r.name = `${Number(file.slice(0, 2))} ${r.name}`; r.parentIndex.position = place(pageAt++); }
    if (r.internalOnly) r.parentIndex.position = '~';
    if (/^VARIABLE/.test(r.type)) r.parentIndex.position = place(varAt++);
    nodes.push(r); const page = r.parentIndex && pages.get(key(r.parentIndex.guid)); if (page) (frames[page.name] ??= {})[r.name] = key(r.guid);
  }
  blobs.push(...(m.blobs || [])); for (const k in z) if (k.startsWith('images/')) images[k] = z[k];
});
const data = format.encodeMessage({ type: 'NODE_CHANGES', sessionID: 0, ackID: 0, nodeChanges: nodes, blobs });
const out = { 'canvas.fig': zip.buildFigKiwi(schema, data, undefined, compress), 'thumbnail.png': cover, 'meta.json': new TextEncoder().encode(JSON.stringify({ ...look, file_name: 'Moment Cut' })), ...images };
writeFileSync(figma + 'momentcut.fig', zipSync(out, { level: 0 })); writeFileSync(figma + 'frames.json', JSON.stringify(frames, null, 1) + '\n');
console.log(files.length, 'files,', nodes.length, 'layers,', Object.keys(images).length, 'pictures,', varAt, 'variables,', (statSync(figma + 'momentcut.fig').size / 1048576).toFixed(1), 'MB');
for (const p in frames) console.log(p, Object.keys(frames[p]).length);
