// Generates src/engine/extras/gen/*.js from the live editor/camera extension modules (../js/*.js) and the
// "page snow" section of ../index.html. The live files are only READ (run again after the live app changes).
//
// Each live module is an IIFE: an engine part (data, canvas drawing, hooks, export) and a DOM UI part. The engine part is
// copied VERBATIM (so canvas output, storage keys, hook behaviour and timing stay the live app's); the DOM UI is not
// copied — it is rewritten in React under src/screens/extras/. Where kept code calls a UI function (status line, button
// sync, the camera's #shootBtn …), the generator puts a small stub there that calls the module's React bridge `UI`.
// Every gen file exports install(B): B = { ui, t, onCam, cam, press, MP_BASE, snowCanvas } (see src/engine/extras/index.ts).
//
//   node tools/extract-extras.mjs        (from app/; MC_ROOT=… to read another copy of the live app)
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const APP = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const ROOT = process.env.MC_ROOT || path.resolve(APP, '..');
const OUT = path.join(APP, 'src/engine/extras/gen');
fs.mkdirSync(OUT, { recursive: true });
const read = (p) => fs.readFileSync(path.join(ROOT, p), 'utf8');

/* ---------- a tiny JS scanner: matching brackets, skipping strings, templates, regexes and comments ---------- */
function matchBracket(src, i) {
  const open = src[i], close = { '(': ')', '[': ']', '{': '}' }[open]; if (!close) throw new Error('not a bracket at ' + i);
  const stack = [close]; let j = i + 1, prev = open;
  const regexOk = (p) => !p || /[(,=:[!&|?{};+\-*%<>~^\n]/.test(p);
  while (j < src.length) {
    const c = src[j];
    if (c === '/' && src[j + 1] === '/') { while (j < src.length && src[j] !== '\n') j++; continue; }
    if (c === '/' && src[j + 1] === '*') { j = src.indexOf('*/', j + 2) + 2; continue; }
    if (c === '"' || c === "'") { j++; while (src[j] !== c) { if (src[j] === '\\') j++; j++; } j++; prev = c; continue; }
    if (c === '`') { j = skipTemplate(src, j); prev = '`'; continue; }
    if (c === '/' && regexOk(prev)) {   // regex literal
      j++; let cls = false;
      while (j < src.length) { const d = src[j]; if (d === '\\') { j += 2; continue; } if (d === '[') cls = true; else if (d === ']') cls = false; else if (d === '/' && !cls) break; j++; }
      j++; while (/[a-z]/i.test(src[j])) j++; prev = 'r'; continue;
    }
    if (c === '(' || c === '[' || c === '{') stack.push({ '(': ')', '[': ']', '{': '}' }[c]);
    else if (c === ')' || c === ']' || c === '}') { if (stack.pop() !== c) throw new Error('bracket mismatch at ' + j); if (!stack.length) return j; }
    if (!/\s/.test(c)) prev = c;
    j++;
  }
  throw new Error('unclosed bracket from ' + i);
}
function skipTemplate(src, j) {   // src[j] === '`' → index after the closing backtick
  j++;
  while (j < src.length) {
    const c = src[j];
    if (c === '\\') { j += 2; continue; }
    if (c === '`') return j + 1;
    if (c === '$' && src[j + 1] === '{') { j = matchBracket(src, j + 1) + 1; continue; }
    j++;
  }
  throw new Error('unclosed template');
}
/** Source of a function declaration `function name(` (first one at line start + indent), through its closing brace. */
function fnRange(src, name) {
  const re = new RegExp('(^|\\n)([ \\t]*)(async )?function ' + name.replace(/\$/g, '\\$') + '\\(', 'g');
  const m = re.exec(src); if (!m) throw new Error('function not found: ' + name);
  const start = m.index + m[1].length;
  const paren = src.indexOf('(', start + m[2].length);
  const close = matchBracket(src, paren);
  const brace = src.indexOf('{', close);
  const end = matchBracket(src, brace) + 1;
  return [start, end];
}
const fnSrc = (src, name) => { const [a, b] = fnRange(src, name); return src.slice(a, b); };
function dropFns(src, names) { for (const n of names) { const [a, b] = fnRange(src, n); src = src.slice(0, a) + `/* (${n}: rewritten in React) */` + src.slice(b); } return src; }
/** Lines from the first line containing `from` (inclusive) to the first later line containing `to` (exclusive; null = end). */
function range(src, from, to) {
  const L = src.split('\n');
  const a = L.findIndex((l) => l.includes(from)); if (a < 0) throw new Error('range start not found: ' + from);
  let b = L.length;
  if (to != null) { b = L.findIndex((l, i) => i > a && l.includes(to)); if (b < 0) throw new Error('range end not found: ' + to); }
  return L.slice(a, b).join('\n');
}
function replaceAll(src, pairs, file) {
  for (const [a, b] of pairs) {
    if (typeof a === 'string') { if (!src.includes(a)) throw new Error(file + ': replace target not found: ' + a.slice(0, 80)); src = src.split(a).join(b); }
    else { if (!a.test(src)) throw new Error(file + ': replace regex not found: ' + a); src = src.replace(a, b); }
  }
  return src;
}
// the modules' own toast(): translate first (the live app's DOM pass translates toasts; React shows text as given)
const TOAST = [["MC.toast(t);", "MC.toast(B.t(t));"]];

function gen(name, file, parts, { replace = [], drop = [], head = '', foot = '' } = {}) {
  const src = read(file);
  let body = parts.map((p) => typeof p === 'string' ? p : p.fn ? fnSrc(src, p.fn) : range(src, p[0], p[1])).join('\n');
  body = dropFns(body, drop);
  body = replaceAll(body, [...TOAST.filter(([a]) => body.includes(a)), ...replace], file);
  const out = `// @ts-nocheck\n/* GENERATED by tools/extract-extras.mjs from ${file} — do not edit by hand; edit the generator or the live file.\n` +
    `   Engine part verbatim; the DOM UI is rewritten in React (src/screens/extras/). */\n` +
    `export function install(B) {\n  const UI = B.ui;\n${head}\n${body}\n  /* ---- bridge (extract-extras.mjs) ---- */\n${foot}\n}\n`;
  fs.writeFileSync(path.join(OUT, name + '.gen.js'), out);
  fs.writeFileSync(path.join(OUT, name + '.gen.d.ts'), '/* GENERATED by tools/extract-extras.mjs */\nexport function install(B: any): any;\n');
  console.log('wrote', name + '.gen.js', out.length, 'bytes');
}

/* ================= 낙서 (js/doodle.js) ================= */
gen('doodle', 'js/doodle.js', [
  ["'use strict';", '/* ---------------- data'],
  ['/* ---------------- data', '/* ---------------- UI'],
  { fn: 'setTool' }, { fn: 'setColor' }, { fn: 'setSize' },
  ["document.addEventListener('keydown'", '/* ---------------- hooks'],
], {
  drop: ['leave'],
  replace: [
    [/\n  const CSS = `[\s\S]*?`;\n/, '\n'],
    ["document.body.classList.toggle('dd-on', mode);", "document.body.classList.toggle('dd-on', mode); UI.sync && UI.sync();"],
  ],
  head: `  let quick = null;   // the quick bar under the picture is React (DoodleQuick)
  function syncButtons() { UI.sync && UI.sync(); }
  function leave() { UI.leave && UI.leave(); }`,
  foot: `  // React's overlay canvas: lies over #out in the same box (same listeners as buildTab)
  function attach(c) {
    if (ov === c) return; ov = c; ovx = c ? c.getContext('2d') : null; if (!c) return;
    ov.addEventListener('pointerdown', onDown); ov.addEventListener('pointermove', onMove);
    ov.addEventListener('pointerup', onUp); ov.addEventListener('pointercancel', onUp);
    ov.addEventListener('contextmenu', (e) => { if (mode) e.preventDefault(); });
    ov.hidden = !mode;
    if (mode) { place(); paintOverlay(true); }
  }
  function relayout(force) { layerCache.clear(); if (mode && place()) paintOverlay(!!force); }
  MC.hooks.onReset.push(resetAll);
  MC.hooks.onShow.push((id) => { if (id !== 's-edit') setMode(false); });
  MC.hooks.onEditor.push(() => { setMode(!!(UI.tabOn && UI.tabOn())); });
  MC.onReady(() => {
    try { MC.state.doodle = D; } catch (e) { /* ignore */ }
    new MutationObserver(() => { if (framegen() && UI.tabOn && UI.tabOn()) leave(); else if (framegen()) setMode(false); })
      .observe(document.body, { attributes: true, attributeFilter: ['class'] });
  });
  MC.doodle = {
    sig: () => 'dd' + D.ver, has: () => D.strokes.length > 0, strokes: () => D.strokes.slice(),
    undo, redo, clear, setTool, setColor, setSize,
    open() { UI.open && UI.open(); },
    _t: { D, drawStroke, layer, eligible, addStroke, resetAll, setMode, mode: () => mode, HAS_TOP, onDown, onMove, onUp, prefs: () => ({ tool, color, size }) }
  };
  return { D, TOOLS, COLORS, SIZES, attach, relayout, setMode, mode: () => mode, prefs: () => ({ tool, color, size }), undo, redo, clear, setTool, setColor, setSize };`,
});

/* ================= 보정 · 배경 바꾸기 (js/photofx.js) ================= */
gen('photofx', 'js/photofx.js', [
  ["'use strict';", '/* ================= UI (editor 사진 tab)'],
  { fn: 'tileThumb' },
  ['MC.hooks.onReset.push(() => { reset(false);', "MC.hooks.onEditor.push(onEditor);"],
], {
  replace: [["base: 'lib/mediapipe/',", 'base: B.MP_BASE,']],
  head: `  let ST = { kind: '', text: '' };   // the status line under 배경 바꾸기 (React shows it)
  function status(kind, text) { ST = { kind: kind || '', text: text || '' }; UI.sync && UI.sync(); }
  function markTiles() { UI.sync && UI.sync(); }
  function syncSliders() { UI.sync && UI.sync(); }`,
  foot: `  // port of onEditor(): photos no longer in the 4-cut leave the cache; the panel re-reads the selection (buildPicker)
  function onEditor() {
    const keep = new Set(selectedShots());
    for (const i of [...cache.keys()]) if (!keep.has(i)) cache.delete(i);
    if (FX.target !== 'all' && FX.target >= keep.size) FX.target = 'all';
    if (!seg && !segP) status('', segFail ? '' : '처음 한 번 배경 바꾸기 도구(약 4MB)를 받아요.');
    UI.sync && UI.sync();
  }
  MC.hooks.onEditor.push(onEditor);
  MC.onReady(() => { ensureLooks(); });
  // port of onFile(): a picture of their own as the new background
  function useUpload(f) {
    if (!f) return;
    if (!/^image\\//.test(f.type || 'image/')) { toast('사진 파일을 골라 주세요'); return; }
    const url = URL.createObjectURL(f), im = new Image();
    im.onload = () => {
      const s = Math.min(1, 2000 / Math.max(im.naturalWidth, im.naturalHeight)), c = canvas(im.naturalWidth * s, im.naturalHeight * s);
      ctx2d(c).drawImage(im, 0, 0, c.width, c.height); URL.revokeObjectURL(url);
      FX.upload = c; FX.uploadVer++;
      cache.forEach((e) => { if (e.comp && e.comp.key.startsWith('upload')) e.comp = null; });
      setBg('upload');
    };
    im.onerror = () => { URL.revokeObjectURL(url); toast('이 사진은 열 수 없어요'); };
    im.src = url;
  }
  MC.photofx = {
    sig, state: () => JSON.parse(JSON.stringify({ bg: FX.bg, skin: FX.skin, bright: FX.bright, contrast: FX.contrast, target: FX.target, upload: !!FX.upload })),
    setBg, setAdjust, reset, backgrounds, motionFrame, loadSegmenter, patched: PATCHED,
    _t: { FX, cache, process, refineMask, blurF, boxBlurRGB, skinPrep, applyAdjust, bcLUT, composite, backdrop, sceneCanvas, SCENES, EXTRA_FILTERS, ensureLooks, simdOK,
      setSeg: (s) => { seg = s; segP = s ? Promise.resolve(s) : null; }, ensureMasks }
  };
  return { FX, status: () => ST, setBg, setAdjust, reset, backgrounds, tileThumb, targets, selectedShots, setTarget: (t) => { FX.target = t; markTiles(); },
    useUpload, drawCover, canvas, ctx2d, ready: () => !!seg, sig };`,
});

/* ================= 움직이는 네컷 (js/motion.js) ================= */
gen('motion', 'js/motion.js', [
  ["'use strict';", '/* ---------------- UI ----'],
], {
  head: `  function syncChecks() { UI.sync && UI.sync(); }`,
  foot: `  const hasFilesHook = () => Array.isArray(MC.hooks.files) && MC.hooks.files.length > 0;
  MC.onReady(() => { M.timer = setInterval(tick, 1000 / FPS); });
  MC.motion = {
    on: () => M.on, setOn, available, clipsFor, makeGif, makeVideo, canVideo, open: () => { UI.open && UI.open(); },
    _t: { M, setLimit: (n) => { GIF_LIMIT = n; }, tick, grab, finalize, finishPending, renderer, seqOf, sig, applyFilter, gifScale, LEN, AT, FW, FH }
  };
  return { M, on: () => M.on, setOn, available, whyNot, renderer, seqOf, makeGif, makeVideo, canVideo, sig, hasFilesHook, LEN, AT, FPS };`,
});

/* ================= 플립북 (js/flipbook.js) — the 더 만들기 sheet (MC.editorMore) is React (slots.ts) ================= */
gen('flipbook', 'js/flipbook.js', [
  ["'use strict';", '/* ====================================================================='],
  ['const MAXP = 64;', '/* ---------- UI ---------- */'],
], {
  foot: `  MC.onReady(() => {
    if (MC.editorMore) MC.editorMore.add({ id: 'flipbook', icon: '📖', title: '플립북', desc: '찍은 장면을 종이 만화처럼 넘기는 영상', order: 10, when: whyNot, onClick: () => { UI.open && UI.open(); } });
  });
  MC.flipbook = { open: () => { UI.open && UI.open(); }, available, pages, makeVideo, makeGif, canVideo,
    _t: { buildScene, paper, palette, sig, FB, FL, setLimit: (n) => { GIF_LIMIT = n; }, whyNot } };
  return { FB, buildScene, whyNot, makeVideo, makeGif, canVideo, sig };`,
});

/* ================= 입체 보기 (js/tilt.js) ================= */
gen('tilt', 'js/tilt.js', [
  ["'use strict';", '/* ---------------- viewer'],
], {
  foot: `  const hasOrient = () => typeof window.DeviceOrientationEvent !== 'undefined' && (MC.IS_TOUCH || ('ontouchstart' in window));
  const tok = { saved: null };
  MC.hooks.onReset.push(() => { tok.saved = null; });
  MC.onReady(() => {
    const n = () => (typeof MC.photoCount === 'function' ? MC.photoCount() : 4);
    const o = { id: 'tilt', icon: '🌀', title: '입체 보기', desc: '폰을 기울이면 사진이 입체처럼 움직여요', order: 20,
      when: () => (MC.state && MC.state.selected && MC.state.selected.length === n()) ? true : '먼저 사진을 ' + n() + '장 골라 주세요.', onClick: () => { UI.open && UI.open(); } };
    if (MC.editorMore) MC.editorMore.add(o);
  });
  MC.tilt = { open: () => { UI.open && UI.open(); }, layers, draw, makeLoop, _t: { drawStickers, pathAt, HAS_LAYER, canVideo } };
  return { layers, draw, makeLoop, canVideo, hasOrient, clamp, reduceMotion, tok };`,
});

/* ================= 날짜·날씨 도장 (js/stamp.js) ================= */
gen('stamp', 'js/stamp.js', [
  ["'use strict';", '/* ---------------- UI ----'],
  { fn: 'set' },
], {
  head: `  let lastStatus = { t: '', err: false };
  function setStatus(t, err) { lastStatus = { t, err: !!err }; UI.sync && UI.sync(); }
  function rerender() {
    UI.sync && UI.sync();
    try { if (MC.onScreen && MC.onScreen('s-edit')) MC.render(); } catch (e) { /* ignore */ }
  }`,
  foot: `  // the inputs of buildControls (same storage rules)
  function setCity(v) { P.city = String(v).replace(/[\\x00-\\x1f<>]/g, '').slice(0, 20); save(); cacheC.clear(); rerender(); }
  function setTemp(v) { v = String(v).trim(); P.temp = v === '' || !Number.isFinite(+v) ? '' : String(Math.round(clamp(+v, -60, 60))); save(); cacheC.clear(); rerender(); }
  MC.onReady(() => {
    if (GUEST) return;
    const o = { id: 'stamp', icon: '📍', title: '날짜·날씨 도장', desc: P.on ? '켜져 있어요 · 날짜, 도시, 날씨' : '그날 날짜, 도시, 날씨를 도장으로 찍어요', order: 40, onClick: () => { UI.open && UI.open(); } };
    if (MC.editorMore) MC.editorMore.add({ ...o, desc: () => (P.on ? '켜져 있어요 · 눌러서 바꿔요' : '그날 날짜, 도시, 날씨를 도장으로 찍어요') });
  });
  MC.stamp2 = {
    on: () => P.on, setOn: (v) => set({ on: !!v }), prefs: () => JSON.parse(JSON.stringify(P)), set, refresh, data, draw, open: () => { UI.open && UI.open(); },
    _t: { fromMet, fromWmo, placeFor, stampCanvas, providers, statusText, WX, POS, reload: () => { P = load(); AUTO = loadAuto(); cacheC.clear(); } }
  };
  return { P: () => P, set, setCity, setTemp, refresh, busy: () => !!busy, status: () => lastStatus, statusText, data, stampCanvas, inkFor, glyph, WX, POS, GUEST };`,
});

/* ================= 반려동물 모드 (js/pet.js) ================= */
gen('pet', 'js/pet.js', [
  ["'use strict';", '/* ---------------- editor sticker row'],
  { fn: 'addSticker' }, { fn: 'usesPet' },
], {
  drop: ['watchCount'],
  head: `  // port of watchCount(): the live app watched #count with a MutationObserver; here the camera's countdown text
  function watchCount() {
    B.onCam((cam) => {
      if (!P.on || !MC.state || !MC.state.shooting) { lastCue = ''; return; }
      const t = (cam.count || '').trim();
      const timer = +MC.state.timer || 0;
      let cue = '';
      if (t === '1' && timer >= 1) cue = 'n';
      else if (timer === 0 && t && !/^\\d+$/.test(t)) cue = 'm';
      if (!cue) return;
      const k = cue + ':' + shotN;
      if (k === lastCue) return;
      lastCue = k; play();
    });
  }`,
  foot: `  function setOn(v) { P.on = !!v; save(); if (P.on) ac(); UI.sync && UI.sync(); }
  function setSound(id) { if (id && SOUNDS.some((s) => s.id === id)) { P.sound = id; save(); UI.sync && UI.sync(); } return P.sound; }
  function setVol(v) { P.vol = clamp(+v, 0.2, 1); save(); }
  MC.onReady(() => { installArt(); watchCount(); });
  MC.pet = {
    on: () => P.on, setOn, sound: setSound, play, addFrames, frames, ART, open: () => { UI.open && UI.open(); },
    _t: { SYN, SOUNDS, FRAMES, frameCfg, installArt, addSticker, usesPet, reload: () => { P = load(); } }
  };
  return { P: () => P, setOn, setSound, setVol, play, addFrames, ART, ART_NAMES, SOUNDS, ROT, rot: () => rot, addSticker, usesPet, installArt, GUEST };`,
});

/* ================= 옷 색 맞춤 (js/outfit.js) ================= */
gen('outfit', 'js/outfit.js', [
  ["'use strict';", '/* ---------------- UI ----'],
  'const NAMES = [[0, 0.12, \'검정\'], [0.88, 1.01, \'흰색\']];', { fn: 'colorName' },
  ['MC.hooks.onReset.push(() => { cache = null;', 'MC.onReady(() => {'],
], {
  head: `  function close() { UI.close && UI.close(); }`,
  foot: `  MC.onReady(() => {
    if (MC.editorMore) MC.editorMore.add({ id: 'outfit', icon: '🎨', title: '옷 색 맞춤', desc: '옷 색에 어울리는 프레임 색 추천', order: 30,
      when: () => selectedShots().length ? true : '먼저 사진을 골라 주세요.', onClick: () => { UI.open && UI.open(); } });
  });
  MC.outfit = { open: () => { UI.open && UI.open(); }, analyse, schemes, apply, undo, _t: { kmeans, tidy, isSkin, rgbHsl, hsl, contrast, ensure, samplePixels, cfgWith, colorName, reset: () => { cache = null; undoCfg = null; applied = ''; } } };
  return { analyse, schemes, apply, undo, cfgWith, colorName, selectedShots, applied: () => applied, canUndo: () => !!undoCfg, base: () => undoCfg };`,
});

/* ================= 포즈 가이드 · 포즈 미션 (js/pose.js) ================= */
gen('pose', 'js/pose.js', [
  ["'use strict';", '/* ---------------- overlay ----'],
  "MC.hooks.onReset.push(() => { shuffled = null; mshuf = null; M.rec = []; M.done = new Set(); hide(); renderMissionBox(); });",
  { fn: 'cheer' }, { fn: 'rr' },
  ['if (Array.isArray(MC.hooks.layer)) MC.hooks.layer.push(', '/* ---------------- settings UI'],
], {
  head: `  function syncUI() { UI.sync && UI.sync(); }
  function update() { UI.sync && UI.sync(); }
  function hide() { UI.hide && UI.hide(); }
  function renderMissionBox() { UI.sync && UI.sync(); }`,
  foot: `  const homeDesc = () => P.mission ? '켜져 있어요 · 눌러서 설정을 바꿔요' : '컷마다 깜짝 미션! 놀이처럼 찍어요';
  MC.pose = {
    on: () => P.on, setOn, order: () => P.order, setOrder, list, forShot, svg,
    mission: () => P.mission, setMission, missions, missionFor, results, markDone, sticker: () => P.stick, setSticker,
    _t: { update, POSES, SEQ, MISSIONS, M, renderMissionBox }
  };
  return { P: () => P, setOn, setOrder, setMission, setSticker, list, forShot, svg, missions, missionFor, results, markDone, missionIcon, cheer, poseEd,
    POSES, SEQ, MISSIONS, M, onScreen, reduceMotion, homeDesc };`,
});

/* ================= 동작 셔터 (js/gesture.js) ================= */
gen('gesture', 'js/gesture.js', [
  ["'use strict';", '/* ---------------- settings UI'],
], {
  drop: ['ensureChip', 'chip', 'refreshChip'],
  replace: [
    ["const LIB = 'lib/mediapipe/';", 'const LIB = B.MP_BASE;'],
    ["const b = $('#shootBtn');\n    if (!b || b.disabled) return 'busy';\n    b.click();", "if (!B.canPress()) return 'busy';\n    B.press();"],
    ["!document.querySelector('.modal:not([hidden])')", "!document.querySelector('.modal:not([hidden]), [role=\"dialog\"][aria-modal=\"true\"]')"],
    ["else { const c = ensureChip(); if (c && !c.classList.contains('done')) c.hidden = true; }", "else if (CH.kind !== 'done') setChip({ ...CH, hidden: true });"],
  ],
  head: `  // the feedback chip on the camera preview is React (GestureChip); chip()/refreshChip() keep the live timing
  let CH = { kind: '', text: '', p: 0, hidden: true };
  function setChip(o) { CH = o; UI.sync && UI.sync(); }
  function syncUI() { UI.sync && UI.sync(); }`,
  foot: `  function chip(src, kind, text, p) {
    clearTimeout(chipT);
    if (kind === 'done') {
      if (live) live.textContent = text;
      setChip({ kind: 'done', text, p: 0, hidden: false }); UI.announce && UI.announce(text);
      doneUntil = Date.now() + 1300;
      chipT = setTimeout(() => { doneUntil = 0; refreshChip(); }, 1300);
      return;
    }
    if (kind === 'hold') { doneUntil = 0; setChip({ kind: 'hold', text, p: Math.max(0, Math.min(1, p || 0)), hidden: false }); return; }
    refreshChip();
  }
  function refreshChip() {
    if (Date.now() < doneUntil) return;   // keep the "찰칵!" feedback up for a moment
    const t = (on('hand') || on('voice')) && onScreen('s-cam') && !countingDown() ? idleText() : '';
    setChip({ kind: '', text: t ? t + '로 찍어요' : '', p: 0, hidden: !t });
  }
  MC.onReady(() => { B.onCam(() => update()); syncUI(); update(); });
  MC.gesture = {
    on, setOn, available, press,
    state: () => ({ hand: H.state, voice: V.running ? 'listening' : 'off' }),
    _t: { H, V, P, feed, onSpeech, update, loadHand, SUPPORT, WORDS, best, refreshChip }
  };
  return { P, on, setOn, available, loadHand, chip: () => CH, update };`,
});

/* ================= page snow (index.html "page snow": snow, petals, hearts, confetti) ================= */
{
  const html = read('index.html');
  const sec = range(html, '/* ================= page snow ================= */', '/* ================= audio ================= */');
  const helpers = ['clamp', 'rgbHex', 'ambMix', 'heartPath', 'star'].map((n) => {
    const m = new RegExp('^(?:function ' + n + '\\(|const ' + n + '=)', 'm').exec(html); if (!m) throw new Error('index.html helper not found: ' + n);
    if (m[0].startsWith('const')) { const e = html.indexOf('\n', m.index); return html.slice(m.index, e); }
    return fnSrc(html, n);
  });
  let body = replaceAll(sec, [["const c=$('#snow')", 'const c=B.snowCanvas()']], 'index.html');
  const out = `// @ts-nocheck\n/* GENERATED by tools/extract-extras.mjs from index.html ("page snow" + the helpers it uses) — do not edit by hand. */\n` +
    `import { state, amb, MC } from '../../legacy/core.js';\n` +
    `export function install(B) {\n// ambTintStep / hexRgb are the core's own (not exported; MC.ambience._t has them)\nconst { ambTintStep, hexRgb } = MC.ambience._t;\n${helpers.join('\n')}\n${body}\n}\n`;
  fs.writeFileSync(path.join(OUT, 'snow.gen.js'), out);
  fs.writeFileSync(path.join(OUT, 'snow.gen.d.ts'), '/* GENERATED by tools/extract-extras.mjs */\nexport function install(B: any): void;\n');
  console.log('wrote snow.gen.js', out.length, 'bytes');
}

/* ---------- gen/index.ts ---------- */
{
  const names = ['doodle', 'photofx', 'motion', 'flipbook', 'tilt', 'stamp', 'pet', 'outfit', 'pose', 'gesture', 'snow'];
  fs.writeFileSync(path.join(OUT, 'index.ts'), '/* GENERATED by tools/extract-extras.mjs */\n' +
    names.map((n) => `export { install as ${n} } from './${n}.gen.js';`).join('\n') + '\n');
}
