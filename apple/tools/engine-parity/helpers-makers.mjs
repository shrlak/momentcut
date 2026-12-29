// Things people make from their photos (Sources/MomentEngine/Makers): GIF, QR code, doodle, message plate, moving strip, flipbook, cards,
// scratch card, time capsule, event frames. The same calls are in Tools/engine-probe/HelpersMakers.swift.
// The web modules are loaded a second time with their inner functions reachable; `window` and `MC` are stand-ins, so the page is not touched.
// Bytes and numbers are compared as coloured squares: 400 parts, the colour of each is a hash of the part.
function tools(E) {
  if (window.__makers) return window.__makers;
  const text = (path) => { const r = new XMLHttpRequest(); r.open('GET', path, false); r.send(); if (r.status !== 200) throw new Error(path); return r.responseText; };
  const load = (path, names, mc = {}, edit = (s) => s) => {
    let src = edit(text(path)); const end = src.lastIndexOf('})();');
    src = src.slice(0, end) + `;window.__x={${names.map((n) => `get ${n}(){return ${n}}`).join(',')}};` + src.slice(end);
    const hooks = {}; for (const k of Object.keys(window.MC.hooks)) hooks[k] = Array.isArray(window.MC.hooks[k]) ? [] : null;
    const MC = Object.assign(Object.create(window.MC, Object.fromEntries(['hooks', 'state', 'onReady', 't', 'photofx', 'doodle', 'motion', 'ambience', 'exportCanvas', 'onScreen', 'filtered', 'cards', 'flipbook', 'capsule', 'gift', 'eventkit', 'editorMore', 'getLayout', 'FILTERS', ...Object.keys(mc)].map((k) => [k, { writable: true, value: null }]))), { hooks, state: {}, onReady() {}, t: (s) => s, editorMore: { add() {} }, getLayout: E.getLayout, FILTERS: E.FILTERS, ...mc });
    const w = { MC, MCGif: window.__gif, qrcode: window.qrcode, addEventListener() {}, matchMedia: (q) => matchMedia(q) };
    new Function('window', src)(w);
    if (!w.__x) throw new Error(path + ' did not start');
    return Object.assign(w.__x, { MC, hooks });
  };
  const gifWindow = {}; new Function('window', 'module', text('/lib/gifenc.js'))(gifWindow, undefined); window.__gif = gifWindow.MCGif;
  if (!window.qrcode) (0, eval)(text('/lib/qrcode.js'));
  const show = (ctx, bytes) => {
    const n = bytes.length, part = Math.max(1, Math.ceil(n / 400));
    for (let i = 0; i < 400; i++) {
      let h = 2166136261 ^ n; for (let j = i * part; j < Math.min(n, (i + 1) * part); j++) h = Math.imul(h ^ bytes[j], 16777619) >>> 0;
      ctx.fillStyle = '#' + ((h ^ (h >>> 8)) & 0xffffff).toString(16).padStart(6, '0'); ctx.fillRect(i % 20 * 30, Math.floor(i / 20) * 30, 30, 30);
    }
  };
  const say = (ctx, value) => show(ctx, new TextEncoder().encode(String(value)));
  const frame = (w, h, t, seed) => {   // a moving picture without a canvas
    const R = E.mulberry32(seed), d = new Uint8ClampedArray(w * h * 4);
    for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i += 4) {
      const inside = (x - 20 - t * 3) ** 2 + (y - 25) ** 2 < 300;
      d[i] = inside ? 220 : x * 5 & 255; d[i + 1] = inside ? 60 + t * 4 : y * 7 & 255; d[i + 2] = inside ? Math.floor(R() * 256) : (x + y) * 3 & 255; d[i + 3] = x === 3 ? 20 : 255;
    }
    return d;
  };
  const photo = (i, w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; c.getContext('2d').drawImage(window.__photos[i], 0, 0, w, h); return c; };
  return (window.__makers = { load, show, say, frame, photo });
}
const web = (name, body) => ({ name, js: `(ctx,E)=>{const T=(${tools})(E);(${body})(ctx,E,T);}` });

const STROKES = [
  { t: 'pen', c: '#e0344a', s: 6, p: [50, 60, 1, 120, 200, 1, 300, 90, 1, 420, 300, 1], lw: 600, lh: 1800 },
  { t: 'pen', c: '#3d5afe', s: 11, p: [80, 400, 0.6, 200, 420, 0.9, 310, 520, 1.4, 500, 470, 0.4], lw: 600, lh: 1800 },
  { t: 'brush', c: '#1b1b22', s: 9.5, p: [30, 700, 0.5, 200, 640, 1.2], lw: 600, lh: 1800 },
  { t: 'hl', c: '#ffe14d', s: 11, p: [60, 150, 1, 300, 160, 1, 520, 140, 1], lw: 600, lh: 1800 },
  { t: 'eraser', c: '#000000', s: 6, p: [250, 0, 1, 260, 300, 1, 240, 800, 1], lw: 600, lh: 1800 },
  { t: 'pen', c: '#3fb27f', s: 11, p: [300, 900, 1.3], lw: 600, lh: 1800 },
  { t: 'hl', c: '#ff8fb1', s: 6, p: [100, 100, 1, 900, 500, 1], lw: 1800, lh: 600 }];

const out = [
  web('makers-gif', (ctx, E, T) => {
    const f = [0, 1, 2, 2, 5].map((t) => T.frame(90, 70, t, 5 + t)), pal = window.__gif.palette([f[0], f[2], f[4]], 255);
    const e = new window.__gif.Encoder(90, 70, { palette: pal, loop: 0, tolerance: 8 }); f.forEach((x) => e.addFrame(x, { delay: 100 })); T.show(ctx, e.finish());
  }),
  web('makers-gif-few-colours', (ctx, E, T) => {
    const f = [0, 9].map((t) => T.frame(333, 210, t, 3)), pal = window.__gif.palette(f, 20);
    const e = new window.__gif.Encoder(333, 210, { palette: pal, loop: false, tolerance: 0 }); f.forEach((x) => e.addFrame(x, { delay: 83 })); T.show(ctx, e.finish());
  }),
  web('makers-gif-noise', (ctx, E, T) => {
    const R = E.mulberry32(9), f = [0, 1].map(() => { const d = new Uint8ClampedArray(400 * 350 * 4); for (let i = 0; i < d.length; i++) d[i] = i % 4 === 3 ? 255 : Math.floor(R() * 256); return d; });
    const pal = window.__gif.palette(f, 255), e = new window.__gif.Encoder(400, 350, { palette: pal, loop: 2 }); f.forEach((x) => e.addFrame(x, {})); T.show(ctx, e.finish());
  }),
  web('makers-gif-one-colour', (ctx, E, T) => {
    const f = new Uint8ClampedArray(700 * 500 * 4).fill(255), e = new window.__gif.Encoder(700, 500, { palette: window.__gif.palette([new Uint8ClampedArray(8)], 255) }); e.addFrame(f, {}); e.addFrame(f, {}); T.show(ctx, e.finish());
  }),
  web('makers-qr', (ctx, E, T) => {
    let s = ''; for (const l of ['L', 'M', 'Q', 'H']) for (const n of [1, 17, 40, 90, 130, 200, 300, 480, 900]) { const q = window.qrcode(0, l); q.addData('https://shrlak.github.io/momentcut/?msg=abcDEF0123456789~'.repeat(20).slice(0, n)); q.make(); const c = q.getModuleCount(); s += c; for (let r = 0; r < c; r++) for (let k = 0; k < c; k++) s += q.isDark(r, k) ? '1' : '0'; }
    T.say(ctx, s);
  }),
  ...[['strip', false, 150, 'voice'], ['wide', true, 200, 'video'], ['square', false, 200, 'video']].map(([lay, left, side, kind]) => web(`makers-plate-${lay}`, `(ctx,E,T)=>{
    const m=T.load('/js/message.js',['drawQRPlate','prefs']); m.prefs.pos='${left ? 'left' : 'right'}'; m.prefs.size='${side === 200 ? 'large' : 'normal'}';
    const L=E.getLayout('${lay}'); ctx.canvas.width=L.W; ctx.canvas.height=L.H; m.drawQRPlate(ctx,L,'https://shrlak.github.io/momentcut/?msg=Ab3dE6gH9jK2mN5pQ8sT1v','${kind}');}`)),
  ...['strip', 'wide', 'square'].map((lay) => web(`makers-doodle-${lay}`, `(ctx,E,T)=>{
    const m=T.load('/js/doodle.js',['D','layer']); m.D.strokes=${JSON.stringify(STROKES)}; const L=E.getLayout('${lay}'),W=Math.round(L.W*0.7),H=Math.round(L.H*0.7); ctx.canvas.width=W; ctx.canvas.height=H; ctx.drawImage(m.layer(W,H,L),0,0);}`)),
  web('makers-doodle-points', (ctx, E, T) => {
    const m = T.load('/js/doodle.js', ['addPoint', 'set'], {}, (s) => s.replace('function addPoint(ev) {', 'const set = (o, l) => { ov = o; live = l; };\n  function addPoint(ev) {'));
    const R = E.mulberry32(4); let s = '';
    for (const tool of ['pen', 'brush', 'hl', 'eraser']) for (const kind of ['touch', 'pen']) for (const lay of ['strip', 'wide']) {
      const L = E.getLayout(lay), live = { last: null, st: { t: tool, c: '#e0344a', s: Math.round(7 * (L.k || 1) * 10) / 10, p: [], lw: L.W, lh: L.H } };
      m.set({ getBoundingClientRect: () => ({ left: 0, top: 0, width: 1, height: 1 }) }, live);
      let t = 1000; for (let i = 0; i < 60; i++) { t += R() * 30; const x = R() * 0.1 + i / 70, y = 0.4 + R() * (i % 9 ? 0.01 : 0.2), pressure = i % 13 ? R() : 0; m.addPoint({ clientX: x, clientY: y, timeStamp: t, pointerType: kind, pressure }); }
      s += [live.st.s, ...live.st.p].join(',') + ';';
    }
    T.say(ctx, s);
  }),
  web('makers-doodle-undo', (ctx, E, T) => {
    const m = T.load('/js/doodle.js', ['D', 'addStroke', 'undo', 'redo', 'clear']); let s = ''; let n = 0;
    for (const c of 'aaauuarruccuuauraacuurrrraucr') { if (c === 'a') m.addStroke({ t: 'pen', c: '#' + n++, s: 1, p: [1, 1, 1], lw: 1, lh: 1 }); else if (c === 'u') m.undo(); else if (c === 'r') m.redo(); else m.clear(); s += m.D.strokes.map((x) => x.c).join('') + (m.D.undo.length > 0) + (m.D.redo.length > 0) + ';'; }
    T.say(ctx, s);
  })
];

/* the moving strip */
out.push(web('makers-motion-recorder', (ctx, E, T) => {
  let n = 0, cam = true, s = ''; const mc = { photoCount: () => 4, onScreen: () => true, __frame: () => (cam ? ++n : null) };
  const m = T.load('/js/motion.js', ['M', 'tick', 'clipsFor', 'seqOf'], mc, (x) => x.replace('function grab() {', 'function grab() { if (1) return window.MC.__frame();'));
  const st = m.MC.state, shots = []; st.shots = shots; m.M.on = true;
  const tick = (k) => { for (let i = 0; i < k; i++) m.tick(); }, shoot = (i) => { shots[i] = {}; m.hooks.afterShot[0](i, shots[i]); };
  const say = (sel) => { st.selected = sel; const c = m.clipsFor(); s += (c ? c.map((x) => x.id + ':' + x.frames.join(',')).join('|') : 'none') + ';'; };
  st.shooting = true; tick(5); shoot(0); tick(30); shoot(1); tick(3); shoot(2); cam = false; tick(2); cam = true; tick(20); shoot(3); say([0, 1, 2, 3]);
  shoot(1); tick(2); shoot(1); st.shooting = false; tick(12); say([3, 1, 0, 2]); tick(3); cam = false; shoot(2); say([0, 1, 2, 3]); cam = true; shoot(2); say([2, 2, 0, 1]); shots[0] = {}; say([0, 1, 2, 3]);
  T.say(ctx, s + m.seqOf().join());
}));
for (const [name, w, h, mirror] of [['wide', 1280, 720, true], ['tall', 480, 640, false]]) out.push(web('makers-motion-grab-' + name, `(ctx,E,T)=>{
  const v=T.photo(2,${w},${h}); v.readyState=4; v.videoWidth=${w}; v.videoHeight=${h}; const m=T.load('/js/motion.js',['grab','grabCtx'],{__video:v},(x)=>x.replace("const v = $('#video');",'const v = window.MC.__video;'));
  m.MC.state.mirror=${mirror}; m.grab(); ctx.drawImage(m.grabCtx().canvas,0,0);}`));
const CFG = '{"layout":"strip","bg":"mcb_ivory","titleText":"우리 사진","message":"오늘","dateOn":true,"dateFmt":"dot","brandOn":true,"brandText":"MOMENT CUT","filter":"none","titleFont":"serif","titleColor":"#8a2433","textColor":"#444444","top":[],"corner":"none","bottom":"none","border":"none","borderColor":"#ffffff","bgColor":"#2a4d7a","edition":"basic","preset":"","mood":""}';
for (const lay of ['strip', 'wide']) out.push(web('makers-motion-strip-' + lay, `(ctx,E,T)=>{
  const cfg=JSON.parse('${CFG}'); cfg.layout='${lay}'; const shots=[{},{},{},{}], keep=window.MC.hooks;
  const m=T.load('/js/motion.js',['M','renderer','gifScale'],{photoCount:()=>4,compose:(...a)=>{const k=keep.compose,l=keep.layer;keep.compose=[];keep.layer=[];try{E.compose(...a);}finally{keep.compose=k;keep.layer=l;}}});
  m.MC.state={cfg,shots,selected:[0,1,2,3],stickers:[{x:.5,y:.2,s:60,r:.2,t:'text',e:'안녕',c:'#ffffff'}]};
  m.M.clips=shots.map((shot,k)=>({id:k+1,shot,frames:Array.from({length:20},(_,t)=>T.photo((k+t)%12,288,216).getContext('2d').getImageData(0,0,288,216))}));
  const L=E.getLayout('${lay}',cfg), R=m.renderer(m.gifScale(L,.8)); R.draw(5,ctx.canvas);}`));
const sync = (x) => x.replace('async function makeGif', 'function makeGif').replace(/await yieldUI\(\);/g, ';').replace("new Blob([bytes], { type: 'image/gif' })", 'bytes');
out.push({ ...web('makers-motion-gif', `(ctx,E,T)=>{
  const sync=${sync}, cfg=JSON.parse('${CFG}'), shots=[{},{},{},{}]; let log='';
  for (const limit of [90000, 1e9]) {
    const m=T.load('/js/motion.js',['M','makeGif','setLimit'],{photoCount:()=>4,__px:(R,t)=>T.frame(R.w,R.h,t,5+t)},(x)=>sync(x).replace('rgba(R.draw(t, tgt))','window.MC.__px(R,t)').replace('const R = renderer(gifScale(L, shrink));','const R = renderer(gifScale(L, shrink) * 0.15);').replace('const yieldUI =','const setLimit = (n) => { GIF_LIMIT = n; }; const yieldUI ='));
    m.MC.state={cfg,shots,selected:[0,1,2,3]}; m.M.clips=shots.map((shot,k)=>({id:k,shot,frames:[]})); m.setLimit(limit);
    const b=m.makeGif((p,a)=>{log+=a+':'+p+' ';}); log+=Array.from(b).join(',');
  } T.say(ctx,log);}`) });

/* flipbook */
out.push(web('makers-flipbook-grain', (ctx, E, T) => { let px; T.load('/js/flipbook.js', ['paper'], { __keep: (im) => { px = im.data; } }, (x) => x.replace('x.putImageData(im, 0, 0);', 'window.MC.__keep(im);')).paper(); T.show(ctx, px); }));
const FLIP = [['cover', 720, 18, 0.2, 'stills', 5], ['turn-cover', 720, 18, 1.3, 'stills', 5], ['turn-start', 720, 18, 1.97, 'stills', 5], ['photo', 500, 18, 3.0, 'stills', 5], ['turn-late', 360, 12, 2.17, 'stills', 5], ['motion', 360, 12, 3.33, 'motion', 64], ['last', 288, 12, 99.5, 'motion', 7], ['final', 720, 18, 5.1, 'stills', 4]];
FLIP.forEach(([name, side, strips, t, kind, n], i) => out.push(web('makers-flipbook-' + name, `(ctx,E,T)=>{
  const cfg=JSON.parse('${CFG}'); ${i % 2 ? "cfg.bg='studio'; cfg.bgFx={mode:'solid',c1:'#a04060',c2:'#ffffff',angle:0,size:20,on:true}; cfg.titleText=' 아주 긴 제목을 넣어도 줄어들어요 정말로 길어요 '; cfg.message='';" : ''}
  const m=T.load('/js/flipbook.js',['buildScene'],{exportCanvas:()=>T.photo(3,${i % 3 ? '300,900' : '900,300'}),${i > 3 ? "ambience:{current:()=>({top:'#f4e8d2',bottom:'#d0c0e0'})}," : ''}__pages:{kind:'${kind}',list:Array.from({length:${n}},(_,i)=>window.__photos[i%12])}},(x)=>x.replace('x.putImageData(im, 0, 0);','').replace('const P = pages(); if (!P || P.list','const P = window.MC.__pages; if (!P || P.list'));
  m.MC.state={cfg}; const s=m.buildScene(${side},{strips:${strips}${name === 'last' ? ',final:false' : ''}}); ctx.canvas.width=ctx.canvas.height=${side}; s.draw(ctx,${t});}`)));
out.push(web('makers-flipbook-pages', (ctx, E, T) => { let s = ''; for (const n of [1, 20, 64, 65, 80, 120, 180]) { const m = T.load('/js/flipbook.js', ['pages'], { motion: { on: () => true, clipsFor: () => [{ frames: Array.from({ length: n }, (_, i) => ({ i, width: 1, height: 1 })) }] } }, (x) => x.replace("const c = document.createElement('canvas'); c.width = im.width; c.height = im.height;", 'return im.i;')); m.MC.state = { shots: [1], cfg: {} }; s += m.pages().list.join() + ';'; } T.say(ctx, s); }));
out.push(web('makers-flipbook-gif', `(ctx,E,T)=>{
  const sync=${sync}; let log='';
  for (const [limit,dur] of [[150000,1.53],[1e9,1.1]]) {
    const m=T.load('/js/flipbook.js',['makeGif','setLimit'],{__scene:(S)=>({W:S,H:S,dur,free(){}}),__px:(S,t)=>{log+=t+' ';return T.frame(S,S,Math.round(t*20),7);}},(x)=>sync(x).replace('const sc = buildScene(size, { strips: 12 });','const sc = window.MC.__scene(Math.round(size/4));').replace('sc.draw(x, Math.min(sc.dur - 0.001, j / fps)); return x.getImageData(0, 0, sc.W, sc.H).data;','return window.MC.__px(sc.W, Math.min(sc.dur - 0.001, j / fps));').replace('let GIF_LIMIT','const setLimit = (n) => { GIF_LIMIT = n; }; let GIF_LIMIT'));
    m.MC.state={}; m.setLimit(limit); const b=m.makeGif(); log+=b.length+':'+Array.from(b).join(',');
  } T.say(ctx,log);}`));

/* cards */
const TEXTS = { full: { to: '지우에게', from: '민지', title: '새해 복 많이 받으세요', line: '올해도 잘 부탁해요 언제나 고마워', message: '새해에는 늘 건강하고 좋은 일만 가득하길 바라요.\n\n띄어쓰기없이아주길게이어지는글도칸에맞게나누어져야해요정말로그래요 Thank you so much for everything!', when: '1월 11일 토요일 저녁 6시', where: '우리 집 거실 그리고 옥상까지 전부 다 빌린 아주 넓은 ○○카페 2층', memo: '오는지 1월 5일까지 알려 주세요' }, few: { title: 'Hi 🎉', message: '짧은 글' } };
const CARDS = [['postcard', 'xmas', 'front', 'full', 'strip', 0.4], ['postcard', 'ny', 'front', 'few', 'wide', 0.4], ['postcard', 'love', 'front', 'full', 'square', 0.4], ['postcard', 'daily', 'back', 'full', 'strip', 0.4], ['postcard', 'travel', 'back', 'few', 'wide', 1], ['postcard', 'travel', 'front', 'full', 'strip', 0.3],
  ['invite', 'party', 'cover', 'full', 'strip', 0.4], ['invite', 'gather', 'inside', 'full', 'square', 0.4], ['invite', 'wedding', 'inside', 'few', 'strip', 0.4], ['invite', 'wedding', 'sheet-out', 'full', 'wide', 0.3], ['invite', 'event', 'sheet-in', 'full', 'strip', 0.3], ['thanks', 'thanks', 'cover', 'full', 'strip', 0.4], ['thanks', 'congrats', 'cover', 'few', 'wide', 0.4], ['thanks', 'teacher', 'inside', 'full', 'strip', 0.4], ['thanks', 'family', 'sheet-out', 'few', 'square', 0.3]];
const SIZE = { strip: [600, 1800], wide: [1800, 600], square: [1200, 1200] };
for (const [kind, id, page, texts, lay, scale] of CARDS) out.push(web(`makers-card-${id}-${page}`, `(ctx,E,T)=>{
  const m=T.load('/js/cards.js',['S','render','T'],{exportCanvas:()=>T.photo(4,${SIZE[lay]})}); m.MC.state={cfg:{layout:'${lay}'}}; m.S.kind='${kind}'; m.S.tpl='${id}'; m.S.f={${kind}:${JSON.stringify(TEXTS[texts])}};
  const t=m.T['${kind}'].find((x)=>x.id==='${id}'); ${texts === 'few' ? "t.line='';" : ''} const c=m.render('${page}',{scale:${scale}}); ctx.canvas.width=c.width; ctx.canvas.height=c.height; ctx.drawImage(c,0,0);}`));
out.push(web('makers-card-pdf', (ctx, E, T) => { const j = T.frame(30, 20, 1, 3); T.show(ctx, T.load('/js/cards.js', ['buildPDF']).buildPDF([{ jpeg: new Uint8Array(j), w: 1800, h: 1200, pw: 1800 / 300 * 72, ph: 1200 / 300 * 72 }, { jpeg: new Uint8Array(j.slice(0, 77)), w: 3001, h: 2111, pw: 3001 / 300 * 72, ph: 2111 / 300 * 72 }])); }));

/* scratch card, time capsule, event frames */
for (const [cover, w, h] of [['gold', 600, 1800], ['snow', 1800, 600], ['hanji', 1200, 1200], ['rose', 600, 1800]]) out.push(web('makers-scratch-' + cover, `(ctx,E,T)=>{
  const m=T.load('/js/gift.js',['mountScratch'],{},(x)=>x.replace('win.devicePixelRatio || 1','2')), box=document.createElement('div'); const s=m.mountScratch(box,{w:${w},h:${h},src:'',cover:'${cover}',title:'긁어서 열어 보세요',threshold:2});
  s.scratch({x:20,y:30},{x:20,y:30}); s.scratch({x:20,y:60},{x:130,y:210}); s.scratch({x:140,y:90},{x:-5,y:150}); const c=box.querySelector('canvas'); ctx.canvas.width=c.width; ctx.canvas.height=c.height; ctx.drawImage(c,0,0);
  ctx.fillStyle='#'+Math.round(s.progress()*1e6).toString(16).padStart(6,'0'); ctx.fillRect(0,0,20,20); s.destroy();}`));
out.push(web('makers-confetti', (ctx, E, T) => {
  const src = (() => { const r = new XMLHttpRequest(); r.open('GET', '/js/gift.js', false); r.send(); return r.responseText; })(), a = src.indexOf('var c = fc.getContext'), b = src.indexOf('})();', a);
  const body = src.slice(a, b).replace('fc.getContext(\'2d\')', 'ctx').replace(/var r0 = .*?\n/, 'var ox = 300, oy = 200;\n').replace('(function step() {', 'function step() {').replace('if (t < 1800 && win.requestAnimationFrame) win.requestAnimationFrame(step); else fc.remove();', '') + '}';
  new Function('ctx', 'vw', 'vh', 'Date', 'function rnd(seed) { return function () { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }; }\n' + body + '\nstep(); step(); step(); for (let i = 0; i < 9; i++) step();')(ctx, 600, 600, (() => { let t = 0; return { now: () => (t += 50) - 50 }; })());
}));
for (const [name, a, b, title] of [['tall', [600, 1800], [600, 1800], '첫 여행'], ['mixed', [1800, 600], [1200, 1200], ''], ['wide', [1800, 600], [1500, 1000], '']]) out.push(web('makers-capsule-' + name, `(ctx,E,T)=>{
  const c=T.load('/js/capsule.js',['combine']).combine(T.photo(1,${a}),T.photo(6,${b}),{title:'${title}',created:Date.UTC(2025,11,30,3)}); ctx.canvas.width=c.width; ctx.canvas.height=c.height; ctx.drawImage(c,0,0);}`));
const EVENTS = [['wedding', '민지 ♥ 준호', '#f8f3e9', '#a9843a', 'M & J', '{"slotBorder":{"w":2,"c":"#a9843a"}}'], ['wedding', '밤 결혼식', '#1f2a44', '#d9b873', '민지준호WW', '{}'], ['church', '청년부', '#f7f5ef', '#4a5f8f', '', '{}'], ['church', '성탄', '#20264a', '#e7d9a8', '', '{}'], ['company', '2027 신년회', '#ffffff', '#1f4ea8', '', '{}'], ['birthday', '지우의 열 번째 생일 🎂', '#fff0f4', '#d0457a', '', '{"slotBorder":{"w":3,"c":"#ffffff"}}'], ['birthday', '밤', '#2a1840', '#ffb3d1', '', '{}'], ['club', '사진 동아리', '#eef5ff', '#2a6f9e', '', '{"slotBorder":{"w":2,"c":"#2a6f9e"}}'], ['club', '밤', '#151a3a', '#f2c14e', '', '{}'], ['other', '우리들의 모임', '#1c2147', '#f2c14e', '', '{}']];
EVENTS.forEach(([type, name, bg, accent, monogram, cfg], i) => { for (const lay of i % 2 ? ['wide', 'grid9'] : ['strip', 'square', 'grid6']) out.push(web(`makers-event-${i}-${lay}`, `(ctx,E,T)=>{
  const c=T.load('/js/eventkit.js',['overlayCanvas']).overlayCanvas('${lay}',${JSON.stringify({ type, name, bg, accent, monogram })},JSON.parse('${cfg}'),${i % 3 ? 1 : 2}); ctx.canvas.width=c.width; ctx.canvas.height=c.height; ctx.drawImage(c,0,0);}`)); });
export default out;
