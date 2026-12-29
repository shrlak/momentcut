// 📲 손님 폰으로 찍기 — port of js/gallery.js without the DOM. Same wire protocol (JSON strings + 64 KB ArrayBuffer chunks,
// serialization 'raw' from the guest), the same QR (<app>?join=<room code or peer id>&ed=<edition>), so live-app guests can
// send to a React-app host and the other way round:
//   host → guest  {t:'cfg', edition, cfg}  or  {t:'cfg', edition, size} …chunks… {t:'end'}   ·  {t:'ok'} photo received
//   guest → host  {t:'photo', name, size, type} …chunks… {t:'end'}
import { MC, state, store, toast, newPeer, rooms, roomMessage, appBase, requirePro, screenNow, navigate, sleep, core, bump, download, exportCanvas, t, onRoute } from './common';
import { setEdition } from '../index';

const CH = 64000, MAX_BUF = 4e6, INLINE_CFG = 48000, MAX_PHOTO = 40e6, MAX_CFG = 3e6, BIG_STR = 400000, BG_MAX = 1400;
const sizeOf = (d: any) => (d == null ? 0 : d.byteLength != null ? d.byteLength : (d.size || 0));
const once = (o: any, ev: string, f: any) => (typeof o.once === 'function' ? o.once(ev, f) : o.on(ev, f));
const off = (o: any, ev: string, f: any) => { try { if (typeof o.off === 'function') o.off(ev, f); } catch (e) { /* ignore */ } };
const okEd = (ed: any) => core.edOk(ed);
const err = (type: string) => Object.assign(new Error(type), { type });
const stamp = () => { try { return core.stamp(); } catch (e) { return String(Date.now()); } };

function waitFor(obj: any, ev: string, ms: number, errSrc?: any) {
  return new Promise((res, rej) => {
    let done = false;
    const fin = (fn: any, v?: any) => { if (done) return; done = true; clearTimeout(tm); off(obj, ev, onOk); if (errSrc) off(errSrc, 'error', onErr); fn(v); };
    const onOk = (v: any) => fin(res, v);
    const onErr = (e: any) => fin(rej, e || err('error'));
    const tm = setTimeout(() => fin(rej, err('timeout')), ms);
    once(obj, ev, onOk); if (errSrc) once(errSrc, 'error', onErr);
  });
}
function makeInbox(onDone: (m: any, parts: any[]) => void) {
  const ib: any = { meta: null, parts: [], got: 0, ended: false };
  ib.start = (meta: any, limit: number) => { ib.meta = meta && meta.size > 0 && meta.size <= limit ? meta : null; ib.parts = []; ib.got = 0; ib.ended = false; return !!ib.meta; };
  ib.chunk = (d: any) => { if (!ib.meta) return; ib.parts.push(d); ib.got += sizeOf(d); if (ib.got > ib.meta.size + CH) { ib.meta = null; ib.parts = []; ib.got = 0; return; } ib.check(); };
  ib.end = () => { if (ib.meta) { ib.ended = true; ib.check(); } };
  ib.check = () => { if (!ib.meta || !ib.ended || ib.got < ib.meta.size) return; const m = ib.meta, parts = ib.parts; ib.meta = null; ib.parts = []; ib.got = 0; ib.ended = false; onDone(m, parts); };
  return ib;
}
async function pushBytes(conn: any, buf: ArrayBuffer, onProgress?: (p: number) => void) {
  let alive = true; const onClose = () => { alive = false; };
  conn.on('close', onClose);
  try {
    for (let o = 0; o < buf.byteLength; o += CH) {
      if (!alive || conn.open === false) throw err('dropped');
      while (conn.dataChannel && conn.dataChannel.bufferedAmount > MAX_BUF) { await sleep(25); if (!alive) throw err('dropped'); }
      conn.send(buf.slice(o, o + CH));
      if (onProgress) onProgress(Math.min(1, (o + CH) / buf.byteLength));
    }
    if (!alive) throw err('dropped');
  } finally { off(conn, 'close', onClose); }
}

/* ======================= HOST ======================= */
export interface GPhoto { blob: Blob; url: string; name: string; no: number; at: number; isNew?: boolean; bad?: boolean }
export const gal = store({ status: 'QR을 만드는 중이에요…', photos: [] as GPhoto[], guests: 0, open: false, url: '', lb: -1, slide: { on: false, i: -1 }, saving: false });
const H: any = { peer: null, id: null, conns: new Set(), closing: false, room: null, fails: 0, recT: null, slideT: null, pend: [] as number[], fs: false, wake: null, bgCache: { img: null, data: null } };
let photoNo = 0;
const emit = () => gal.emit();
export const hosting = () => !!H.peer;
export function hostURL() {
  const id = H.room ? H.room.code : H.id;
  return id ? appBase() + '?join=' + encodeURIComponent(id) + '&ed=' + okEd(state.edition) : '';
}
function setStatus(s: string) { gal.status = s; emit(); }
function updateInfo() { let n = 0; H.conns.forEach((c: any) => { if (c.open) n++; }); gal.guests = n; gal.url = hostURL(); emit(); }

export async function openGallery() {
  if (!(await requirePro('gallery'))) return;
  navigate('/guests');
  gal.open = true; updateInfo();
  if (!H.peer) startHostPeer();
}
async function startHostPeer() {
  setStatus('QR을 만드는 중이에요…');
  let p: any;
  const R = rooms();
  if (R && (!H.room || H.room.closed)) {
    try { H.room = await R.create('gallery'); H.id = null; }
    catch (e: any) {
      console.warn('gallery room', e); H.room = null;
      if (H.closing) return;
      if (e && e.code === 'entitlement_required') { setStatus(roomMessage(e, 'host')); navigate('/pricing'); return; }
      setStatus(roomMessage(e, 'host'));
      scheduleRecover(e && e.code === 'rate_limited' ? Math.max(15000, (e.retryAfter || 60) * 1000) : 15000);
      return;
    }
    if (H.closing) { H.room.close(); H.room = null; return; }
  }
  try { p = H.room ? await newPeer(H.room.peerId) : H.id ? await newPeer(H.id) : await newPeer(); }
  catch (e) { console.warn(e); setStatus('이 브라우저에서는 손님 갤러리를 쓸 수 없어요'); return; }
  if (H.closing) { try { p.destroy(); } catch (e) { /* ignore */ } return; }
  H.peer = p;
  p.on('open', (id: string) => { if (H.peer !== p) return; H.id = id; H.fails = 0; setStatus('QR을 찍으면 손님 폰이 연결돼요'); updateInfo(); });
  p.on('connection', (conn: any) => { if (H.peer === p && !H.closing) hostConn(conn); });
  p.on('disconnected', () => {
    if (H.peer !== p || H.closing) return;
    setStatus('연결 서버에 다시 붙는 중이에요…');
    setTimeout(() => { if (H.peer === p && !p.destroyed && p.disconnected && !H.closing) { try { p.reconnect(); } catch (e) { scheduleRecover(); } } }, 1500);
    scheduleRecover(8000);
  });
  p.on('close', () => { if (H.peer === p && !H.closing) scheduleRecover(); });
  p.on('error', (e: any) => {
    console.warn('gallery host', e);
    if (H.peer !== p || H.closing) return;
    const ty = e && e.type;
    if (ty === 'peer-unavailable') return;
    if (ty === 'browser-incompatible') { setStatus('이 브라우저에서는 손님 갤러리를 쓸 수 없어요'); return; }
    if (ty === 'unavailable-id') H.fails++;
    setStatus('연결 서버에 닿지 못했어요. 다시 시도하는 중이에요…');
    scheduleRecover();
  });
  updateInfo();
}
function scheduleRecover(ms?: number) {
  if (H.recT || H.closing) return;
  H.recT = setTimeout(() => {
    H.recT = null; if (H.closing) return;
    const p = H.peer;
    if (p && !p.destroyed && !p.disconnected && p.open !== false) { setStatus('QR을 찍으면 손님 폰이 연결돼요'); return; }
    if (p && !p.destroyed && p.disconnected) { try { p.reconnect(); scheduleRecover(8000); return; } catch (e) { /* rebuild */ } }
    H.fails++;
    try { if (p) p.destroy(); } catch (e) { /* ignore */ }
    H.peer = null;
    if (H.fails > 3 && (H.id || H.room)) { H.id = null; H.fails = 0; if (H.room) { H.room.close(); H.room = null; } toast('QR이 새로 바뀌었어요. 손님은 새 QR을 찍어 주세요'); }
    startHostPeer();
  }, ms || 3000);
}
function bgDataURL() {
  const S = state;
  if (S.cfg.bg !== 'image' || !S.bgImg) return null;
  if (H.bgCache.img === S.bgImg) return H.bgCache.data;
  let data = null;
  try {
    const im: any = S.bgImg, w = im.naturalWidth || im.width, hh = im.naturalHeight || im.height, k = Math.min(1, BG_MAX / Math.max(w, hh));
    const c = document.createElement('canvas'); c.width = Math.max(1, Math.round(w * k)); c.height = Math.max(1, Math.round(hh * k));
    c.getContext('2d')!.drawImage(im, 0, 0, c.width, c.height); data = c.toDataURL('image/jpeg', 0.85);
  } catch (e) { console.warn(e); }
  H.bgCache = { img: S.bgImg, data }; return data;
}
function hostCfg() {
  const json = JSON.stringify(state.cfg, (k, v) => {
    if (typeof v === 'function') return undefined;
    if (typeof v === 'string' && v.length > BIG_STR && k !== 'logo') return undefined;
    if (v && typeof v === 'object' && typeof HTMLElement !== 'undefined' && v instanceof HTMLElement) return undefined;
    return v;
  });
  const cfg = JSON.parse(json || '{}'); const bg = bgDataURL(); if (bg) cfg.bgData = bg; return cfg;
}
async function sendCfg(conn: any) {
  try {
    const edition = okEd(state.edition), cfg = hostCfg();
    const inline = JSON.stringify({ t: 'cfg', edition, cfg });
    if (inline.length <= INLINE_CFG) { conn.send(inline); return; }
    const bytes = new TextEncoder().encode(JSON.stringify(cfg));
    const buf = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
    conn.send(JSON.stringify({ t: 'cfg', edition, size: buf.byteLength }));
    await pushBytes(conn, buf);
    conn.send(JSON.stringify({ t: 'end' }));
  } catch (e) { console.warn('gallery cfg', e); }
}
function hostConn(conn: any) {
  H.conns.add(conn);
  const inbox = makeInbox((m, parts) => {
    const type = /^image\/(png|jpeg|webp)$/.test(m.type || '') ? m.type : 'image/png';
    addPhoto(new Blob(parts, { type }), type);
    try { conn.send(JSON.stringify({ t: 'ok' })); } catch (e) { /* ignore */ }
  });
  const onOpen = () => { updateInfo(); sendCfg(conn); };
  if (conn.open) onOpen(); else conn.on('open', onOpen);
  conn.on('data', (d: any) => {
    if (typeof d === 'string') {
      let m; try { m = JSON.parse(d); } catch (e) { return; }
      if (!m || typeof m !== 'object') return;
      if (m.t === 'photo') inbox.start(m, MAX_PHOTO); else if (m.t === 'end') inbox.end();
      return;
    }
    inbox.chunk(d);
  });
  conn.on('close', () => { H.conns.delete(conn); updateInfo(); });
  conn.on('error', (e: any) => { console.warn('gallery conn', e); });
  updateInfo();
}
function addPhoto(blob: Blob, type: string) {
  photoNo++;
  const ext = type === 'image/jpeg' ? 'jpg' : type === 'image/webp' ? 'webp' : 'png';
  const p: GPhoto = { blob, url: URL.createObjectURL(blob), name: 'momentcut-guest-' + String(photoNo).padStart(3, '0') + '-' + stamp() + '.' + ext, no: photoNo, at: Date.now(), isNew: true };
  gal.photos = [...gal.photos, p];
  const idx = gal.photos.length - 1;
  setTimeout(() => { p.isNew = false; emit(); }, 15000);
  updateInfo(); toast('새 사진이 왔어요');
  if (gal.slide.on) H.pend.push(idx);
}
export function markBad(p: GPhoto) { p.bad = true; emit(); }
/* lightbox */
export function lbOpen(i: number) { if (!gal.photos[i]) return; gal.lb = i; emit(); }
export function lbMove(d: number) { const n = gal.photos.length; if (!n) return; lbOpen((gal.lb + (d > 0 ? 1 : -1) + n) % n); }
export function lbClose() { gal.lb = -1; emit(); }
/* slideshow */
function slideShow(i: number) { if (!gal.photos[i]) return; gal.slide = { on: true, i }; emit(); }
export function slideNext(manual?: boolean) {
  const n = gal.photos.length; if (!n) return;
  const i = H.pend.length ? H.pend.shift() : (gal.slide.i + 1) % n;
  slideShow(i); if (manual) slideTimer();
}
function slideTimer() { clearInterval(H.slideT); H.slideT = setInterval(() => slideNext(false), 5000); }
export function slideStart(el?: HTMLElement | null) {
  if (!gal.photos.length) { toast('아직 받은 사진이 없어요'); return; }
  lbClose(); H.pend = [];
  slideShow(gal.photos.length - 1); slideTimer();
  H.fs = false;
  const rq: any = el && ((el as any).requestFullscreen || (el as any).webkitRequestFullscreen);
  if (rq) { try { const r = rq.call(el); if (r && typeof r.then === 'function') r.then(() => { H.fs = true; }, () => {}); else H.fs = true; } catch (e) { /* ignore */ } }
}
export function slideStop() {
  if (!gal.slide.on) return;
  gal.slide = { on: false, i: -1 }; clearInterval(H.slideT); H.slideT = null; H.pend = [];
  const d: any = document; const fsEl = d.fullscreenElement || d.webkitFullscreenElement;
  if (fsEl) { try { (d.exitFullscreen || d.webkitExitFullscreen).call(d); } catch (e) { /* ignore */ } }
  H.fs = false; emit();
}
const onFs = () => { const d: any = document; if (!(d.fullscreenElement || d.webkitFullscreenElement) && gal.slide.on && H.fs) slideStop(); };
document.addEventListener('fullscreenchange', onFs); document.addEventListener('webkitfullscreenchange', onFs);
export async function saveAll() {
  if (!gal.photos.length) { toast('아직 받은 사진이 없어요'); return; }
  const list = gal.photos.slice(); gal.saving = true; emit();
  toast(list.length + '장을 저장하고 있어요');
  for (let i = 0; i < list.length; i++) { try { download(list[i].blob, list[i].name); } catch (e) { console.warn(e); } if (i < list.length - 1) await sleep(400); }
  gal.saving = false; emit(); toast('모두 저장했어요');
}
export async function copyLink() {
  if (!H.id) { toast('QR을 만드는 중이에요. 잠시만 기다려 주세요'); return; }
  try { await navigator.clipboard.writeText(hostURL()); toast('링크를 복사했어요'); } catch (e) { toast('이 브라우저에서는 복사가 안 돼요'); }
}
export function closeGallery() {
  const n = gal.photos.length;
  const msg = n ? t('갤러리를 닫으면 손님이 더 보낼 수 없고, 받은 사진 ' + n + '장도 지워져요. 먼저 "모두 저장"을 해 주세요. 닫을까요?') : t('갤러리를 닫으면 손님이 더 보낼 수 없어요. 닫을까요?');
  if (!window.confirm(msg)) return;
  H.closing = true; slideStop(); lbClose();
  clearTimeout(H.recT); H.recT = null;
  H.conns.forEach((c: any) => { try { c.close(); } catch (e) { /* ignore */ } }); H.conns.clear();
  try { if (H.peer) H.peer.destroy(); } catch (e) { /* ignore */ }
  H.peer = null; H.id = null; H.fails = 0;
  if (H.room) { H.room.close(); H.room = null; }
  gal.photos.forEach((p) => { try { URL.revokeObjectURL(p.url); } catch (e) { /* ignore */ } });
  gal.photos = []; photoNo = 0; H.closing = false; gal.open = false;
  wakeOff(); updateInfo(); navigate('/start'); toast('손님 갤러리를 닫았어요');
}
async function wakeOn() { try { const n: any = navigator; if (!H.wake && n.wakeLock) { H.wake = await n.wakeLock.request('screen'); if (H.wake && H.wake.addEventListener) H.wake.addEventListener('release', () => { H.wake = null; }); } } catch (e) { H.wake = null; } }
function wakeOff() { try { if (H.wake) H.wake.release(); } catch (e) { /* ignore */ } H.wake = null; }
document.addEventListener('visibilitychange', () => {
  if (document.visibilityState !== 'visible') return;
  const p = H.peer;
  if (p && !p.destroyed && p.disconnected && !H.closing) { try { p.reconnect(); } catch (e) { scheduleRecover(); } }
  if (onRoute('/guests')) wakeOn();
});
addEventListener('beforeunload', (e) => { if (H.peer && gal.photos.length) { e.preventDefault(); (e as any).returnValue = ''; } });

/* ======================= GUEST ======================= */
export const guest = store({ on: false, banner: '행사 갤러리에 연결하는 중이에요…', warn: false, st: '다 꾸몄으면 눌러서 보내 주세요', sending: false, sent: false });
const G: any = { hostId: null, code: null, ed: 'xmas', peer: null, conn: null, connecting: null, hostCfg: null, hostEd: null, cfgKey: '', applying: false, ack: null, lastErr: null };
function banner(s: string, warn?: boolean) { guest.banner = s; guest.warn = !!warn; guest.emit(); }
function gStatus(s: string) { guest.st = s; guest.emit(); }
export function guestStart() {
  banner('행사 갤러리에 연결하는 중이에요…');
  try { setEdition(G.ed); } catch (e) { console.warn(e); }
  // live setEdition() also shows the start screen (s-intro), where the banner is; the React one doesn't navigate
  if (onRoute('/')) navigate('/start', true);
  ensureConn().catch((e) => { banner(connErrText(e), true); });
}
function connErrText(e: any) {
  const ty = (e && e.type) || (G.lastErr && G.lastErr.type);
  if (ty === 'peer-unavailable') return '행사 갤러리를 찾지 못했어요. 호스트 화면에 갤러리가 열려 있는지 확인해 주세요.';
  if (ty === 'rate_limited') return '시도가 너무 많아요. 잠시 뒤 다시 시도해 주세요.';
  if (ty === 'timeout') return '연결이 오래 걸려요. 와이파이나 데이터를 확인하고 다시 시도해 주세요.';
  return '행사 갤러리에 연결하지 못했어요. 사진을 보낼 때 다시 시도해요.';
}
async function ensurePeer() {
  let p = G.peer;
  if (p && !p.destroyed) { if (p.disconnected) { try { p.reconnect(); } catch (e) { /* wait */ } await waitFor(p, 'open', 15000, p); } return p; }
  p = await newPeer(); G.peer = p;
  p.on('error', (e: any) => { console.warn('gallery guest', e); G.lastErr = e; });
  p.on('disconnected', () => { if (G.peer !== p) return; setTimeout(() => { if (G.peer === p && !p.destroyed && p.disconnected) { try { p.reconnect(); } catch (e) { /* ignore */ } } }, 1500); });
  if (!p.open) await waitFor(p, 'open', 15000, p);
  return p;
}
async function connectOnce(p: any) { const c = p.connect(G.hostId, { serialization: 'raw', reliable: true }); bindGuestConn(c); await waitFor(c, 'open', 20000, p); return c; }
function ensureConn(): Promise<any> {
  if (G.conn && G.conn.open) return Promise.resolve(G.conn);
  if (G.connecting) return G.connecting;
  G.connecting = (async () => {
    if (!guest.sending) banner('행사 갤러리에 연결하는 중이에요…');
    if (!G.hostId && G.code) {
      const R = rooms();
      if (!R) throw Object.assign(new Error('rooms unavailable'), { type: 'network' });
      try { G.hostId = (await R.join(G.code, 'gallery')).peerId; }
      catch (e: any) { throw Object.assign(new Error('room-join ' + (e && e.code)), { type: e && e.code === 'not_found' ? 'peer-unavailable' : (e && e.code) || 'network' }); }
    }
    let p = await ensurePeer(); let c;
    try { c = await connectOnce(p); }
    catch (e: any) {
      if (e && e.type === 'peer-unavailable') throw e;
      try { p.destroy(); } catch (_) { /* ignore */ }
      G.peer = null; p = await ensurePeer(); c = await connectOnce(p);
    }
    G.conn = c; banner('행사 갤러리에 연결됐어요. 다 꾸미고 보내 주세요');
    return c;
  })().finally(() => { G.connecting = null; });
  return G.connecting;
}
function bindGuestConn(c: any) {
  const inbox = makeInbox((m, parts) => { new Blob(parts).text().then((txt) => { let cfg; try { cfg = JSON.parse(txt); } catch (e) { return; } if (cfg && typeof cfg === 'object') gotCfg(m.edition, cfg); }).catch((e) => console.warn(e)); });
  c.on('data', (d: any) => {
    if (typeof d === 'string') {
      let m; try { m = JSON.parse(d); } catch (e) { return; }
      if (!m || typeof m !== 'object') return;
      if (m.t === 'cfg') { if (m.cfg && typeof m.cfg === 'object') gotCfg(m.edition, m.cfg); else inbox.start(m, MAX_CFG); }
      else if (m.t === 'end') inbox.end();
      else if (m.t === 'ok') { if (G.ack) { const a = G.ack; G.ack = null; a(); } }
      return;
    }
    inbox.chunk(d);
  });
  c.on('close', () => { if (G.conn !== c) return; G.conn = null; if (!guest.sending) banner('연결이 잠시 끊겼어요. 사진을 보낼 때 다시 연결해요', true); });
  c.on('error', (e: any) => console.warn('gallery guest conn', e));
}
function cleanCfg(cfg: any) {
  const out: any = {};
  for (const k of Object.keys(cfg)) { if (k === '__proto__' || k === 'constructor' || k === 'prototype') continue; const v = cfg[k]; if (v === null || ['string', 'number', 'boolean', 'object'].includes(typeof v)) out[k] = v; }
  return out;
}
function gotCfg(edition: any, cfg: any) {
  const key = JSON.stringify([edition, cfg]); if (key === G.cfgKey) return;
  G.cfgKey = key; G.hostEd = okEd(edition); G.hostCfg = cleanCfg(cfg);
  const busy = ['s-cam', 's-select', 's-edit'].includes(screenNow());
  if (!busy) applyHost(); else toast('호스트가 프레임을 바꿨어요. 다음 촬영부터 적용돼요');
}
function applyHost() {
  if (!G.hostCfg || G.applying) return;
  G.applying = true;
  try {
    const S = state;
    if (G.hostEd && S.edition !== G.hostEd) setEdition(G.hostEd);
    const c = JSON.parse(JSON.stringify(G.hostCfg));
    const bg = typeof c.bgData === 'string' && /^data:image\/(jpeg|png|webp);base64,/.test(c.bgData) ? c.bgData : null;
    delete c.bgData;
    S.cfg = { ...c, edition: S.edition };
    if (!Array.isArray(S.cfg.top)) S.cfg.top = [];
    S.bgImg = null;
    if (S.cfg.bg === 'image') {
      if (bg) { const im = new Image(); im.onload = () => { if (state.cfg.bg === 'image') { state.bgImg = im; bump(); } }; im.src = bg; }
      else { try { const P = core.cfgFromPreset(core.ED[S.edition].first); S.cfg.bg = P.bg; S.cfg.titleColor = P.titleColor; S.cfg.textColor = P.textColor; } catch (e) { /* ignore */ } }
    }
    bump(); banner('행사 갤러리에 연결됐어요. 다 꾸미고 보내 주세요');
  } catch (e) { console.warn('gallery apply', e); }
  finally { G.applying = false; }
}
export async function guestSend() {
  if (guest.sending) return;
  guest.sending = true; gStatus('사진을 만드는 중이에요…');
  try {
    const c = exportCanvas();
    const blob = await new Promise<Blob | null>((r) => c.toBlob(r, 'image/png'));
    if (!blob) throw err('blob');
    const buf = await blob.arrayBuffer();
    let lastErr: any = null;
    for (let attempt = 0; attempt < 2; attempt++) {
      try { gStatus(attempt ? '다시 연결하는 중이에요…' : '행사 갤러리에 연결하는 중이에요…'); const conn = await ensureConn(); await sendPhoto(conn, buf); lastErr = null; break; }
      catch (e: any) { lastErr = e; if (e && (e.type === 'noack' || e.type === 'peer-unavailable')) break; if (G.conn) { const oc = G.conn; G.conn = null; try { oc.close(); } catch (_) { /* ignore */ } } }
    }
    if (lastErr) throw lastErr;
    gStatus('보냈어요 ✓ 다시 꾸며서 또 보낼 수 있어요'); guest.sent = true; toast('행사 갤러리로 보냈어요');
  } catch (e: any) {
    console.warn('gallery send', e);
    const ty = e && e.type;
    gStatus(ty === 'noack' ? '보냈는지 확인하지 못했어요. 호스트 화면을 확인하고 필요하면 다시 보내 주세요'
      : ty === 'blob' ? '사진을 만들지 못했어요. 다시 눌러 주세요'
      : ty === 'peer-unavailable' ? '행사 갤러리를 찾지 못했어요. 호스트 화면에 갤러리가 열려 있는지 확인해 주세요'
      : '보내다가 연결이 끊겼어요. 다시 눌러 주세요');
  } finally { guest.sending = false; guest.emit(); }
}
async function sendPhoto(conn: any, buf: ArrayBuffer) {
  conn.send(JSON.stringify({ t: 'photo', name: 'momentcut-' + stamp() + '.png', size: buf.byteLength, type: 'image/png' }));
  await pushBytes(conn, buf, (p) => gStatus(t('보내는 중이에요… ' + Math.round(p * 100) + '%')));
  gStatus('받았는지 확인하는 중이에요…');
  const acked = new Promise<void>((res, rej) => {
    const fail = () => { if (G.ack === done) G.ack = null; clearTimeout(tm); rej(err('noack')); };
    const tm = setTimeout(fail, 25000);
    const done = () => { clearTimeout(tm); off(conn, 'close', onClose); res(); };
    const onClose = () => { if (G.ack === done) fail(); };
    G.ack = done; conn.on('close', onClose);
  });
  conn.send(JSON.stringify({ t: 'end' }));
  await acked;
}
/** ?join=<code|peer id>&ed= (the host's QR). The normal app runs, with the host's frame and a send button in the editor. */
export function routeJoin(params: URLSearchParams) {
  const id = params.get('join'); if (!id) return false;
  guest.on = true;
  if (/^\d{6}$/.test(id)) { G.code = id; G.hostId = null; } else G.hostId = id;
  G.ed = okEd(params.get('ed'));
  return true;
}
core.MC.hooks.onEditor.push(() => { if (guest.on && !guest.sending) { guest.sent = false; gStatus('다 꾸몄으면 눌러서 보내 주세요'); } });
core.MC.hooks.onShow.push((id: string) => {
  if (guest.on) { if (id === 's-intro' && G.hostCfg && !G.applying) applyHost(); return; }
  if (onRoute('/guests')) { wakeOn(); updateInfo(); } else { wakeOff(); if (gal.slide.on) slideStop(); }
});
export const _host = H, _guest = G;
void MC;
