// 👯 멀리 있는 친구와 같이 찍기 (duo) — port of js/duo.js without the DOM. Same wire format and peer ids, so a live-app
// friend can join a React-app host and the other way round:
//   host peer 'mcduo-<6 digits>' (or the server room's secret id via MC.rooms.create('duo') + room-join for the code)
//   guest calls the host with its camera, host answers with its own; JSON control messages on a data connection:
//   guest → host: hello, ping, bye, got      host → guest: cfg{edition,cfg,timer,mirror}, count{n,small}, flash, label{s},
//   cam, shots{idx,sizes,full,total} + JPEG chunks + shots-done, bg{…} + bg-done, busy, bye, ping
// Composite 4:3 picture: host left, guest right (1600×1200 shots, 960×720 live preview / session video).
import { MC, loadPeer, state, store, toast, isOpen, newPeer, rooms, roomMessage, appBase, requirePro, screenNow, shootBtn, Cam, bump, onEngine, navigate, sleep, isDemo, core, t, openCamera } from './common';
import { setEdition } from '../index';

const PREFIX = 'mcduo-';
const MAX_BPS = 1000000, CHUNK = 64000, BUF_MAX = 4e6;
const LIVE_W = 960, LIVE_H = 720, CAP_W = 1600, CAP_H = 1200;
const PING_MS = 3000, DEAD_MS = 20000;
export const GUEST_IDLE = '친구가 촬영을 시작하면 같이 찍혀요';
const HOST_IDLE = '준비되면 촬영 버튼을 눌러요';
export const WAIT_BTN = '친구를 기다리는 중…';

const fresh = () => ({
  role: null as null | 'host' | 'guest', active: false, connected: false, code: null as null | string, hostId: null as null | string,
  dirty: new Set<number>(), sessionFull: false, sentStream: null as any, lastCfg: '', bgSent: null as any, hostMirror: null as null | boolean,
  rx: null as any, sendQ: Promise.resolve() as Promise<any>, blockedBtn: false, guestRec: false, remoteOK: false,
});
/** UI state (React reads it with useStore(duo)). */
export const duo = store(Object.assign({
  modal: null as null | 'choose' | 'host' | 'guest', hostStatus: '', guestStatus: '', input: '', joinDisabled: false,
}, fresh()));
const D: any = { peer: null, conn: null, call: null, rv: null, live: null, room: null, raf: 0, lastPaint: 0, timers: [] as any[], unsub: null, suppress: 0, lastRx: 0, ending: false, busy: false, hidBtn: null };

const vidOK = (v: any) => !!(v && v.readyState >= 2 && v.videoWidth > 0);
const localV = () => Cam.live.video;
const mirrorOn = () => (duo.role === 'guest' && duo.hostMirror != null ? duo.hostMirror : !!state.mirror);
const clone = (o: any) => JSON.parse(JSON.stringify(o));
const onScreen = (id: string) => screenNow() === id;
function newCode() { let n; try { const a = new Uint32Array(1); crypto.getRandomValues(a); n = a[0]; } catch (e) { n = Math.floor(Math.random() * 4294967295); } return String(100000 + (n % 900000)); }
export const spaced = (c: string) => c.slice(0, 3) + ' ' + c.slice(3);
export const linkFor = (c: string) => appBase() + '?duo=' + c;
function send(o: any) { const c = D.conn; if (!isOpen(c)) return false; try { c.send(typeof o === 'string' ? o : JSON.stringify(o)); return true; } catch (e) { console.warn('duo send', e); return false; } }
function every(ms: number, f: () => void) { D.timers.push(setInterval(f, ms)); }
const emit = () => duo.emit();

/* ---------------- modal ---------------- */
export function openModal(step: 'choose' | 'host' | 'guest', code?: string) {
  if (step === 'guest' && !duo.role) { duo.joinDisabled = false; duo.guestStatus = code ? '친구가 보낸 코드예요. 연결하기를 눌러 주세요.' : ''; if (code) duo.input = code; }
  duo.modal = step; emit();
}
function hideModal() { duo.modal = null; emit(); }
export function closeModal() { hideModal(); if (duo.role === 'guest' && !duo.active) endDuo(null, { keepModal: true }); }
export function setInput(v: string) { duo.input = v.replace(/\D/g, '').slice(0, 6); emit(); }
export async function copyLink() {
  if (!duo.code) return;
  const url = linkFor(duo.code), text = t('같이 네컷 찍어요! 코드 {0}', { 0: duo.code });
  try { if (core.IS_TOUCH && navigator.share) { await navigator.share({ title: 'Moment Cut', text, url }); return; } } catch (e: any) { if (e && e.name === 'AbortError') return; }
  try { await navigator.clipboard.writeText(text + '\n' + url); toast('링크를 복사했어요'); } catch (e) { toast(t('코드 {0}를 친구에게 알려 주세요', { 0: duo.code })); }
}

/* ---------------- composite ---------------- */
function drawHalf(x: CanvasRenderingContext2D, v: any, dx: number, dw: number, H: number, mirror: boolean) {
  if (!vidOK(v)) { x.fillStyle = '#141a2e'; x.fillRect(dx, 0, dw, H); return; }
  const vw = v.videoWidth, vh = v.videoHeight, s = Math.max(dw / vw, H / vh), sw = dw / s, sh = H / s;
  const sx = (vw - sw) / 2, sy = (vh - sh) / 2;
  x.save(); x.beginPath(); x.rect(dx, 0, dw, H); x.clip();
  if (mirror) { x.translate(dx + dw, 0); x.scale(-1, 1); x.drawImage(v, sx, sy, sw, sh, 0, 0, dw, H); }
  else x.drawImage(v, sx, sy, sw, sh, dx, 0, dw, H);
  x.restore();
}
function paint(c: HTMLCanvasElement) {
  const x = c.getContext('2d')!, W = c.width, H = c.height, half = Math.round(W / 2), m = mirrorOn();
  const L = duo.role === 'host' ? localV() : D.rv, R = duo.role === 'host' ? D.rv : localV();
  drawHalf(x, L, 0, half, H, m); drawHalf(x, R, half, W - half, H, m);
  const lw = Math.max(2, Math.round(W / 400));
  x.fillStyle = 'rgba(255,255,255,.6)'; x.fillRect(half - lw / 2, 0, lw, H);
  return c;
}
function capHook() { if (!duo.active) return null; const c = document.createElement('canvas'); c.width = CAP_W; c.height = CAP_H; return paint(c); }
function recHook() { return duo.active && D.live ? D.live : null; }
/** The live preview canvas the camera overlay shows (filled by the paint loop). */
export const liveCanvas = (): HTMLCanvasElement | null => D.live;

function loop(tm?: number) {
  if (!duo.active) return;
  D.raf = requestAnimationFrame(loop);
  enforceButtons(); checkStream();
  const ok = vidOK(D.rv); if (ok !== duo.remoteOK) { duo.remoteOK = ok; emit(); }
  if (!onScreen('s-cam') || document.hidden) return;
  if (tm && tm - D.lastPaint < 30) return;
  D.lastPaint = tm || 0;
  paint(D.live);
  const v = localV(); const vf = (v && v.style.filter) || '';
  if (D.live.style.filter !== vf) D.live.style.filter = vf;
}
function setLabel(s: string) { const l = t(s); if (Cam.live.label !== l) { Cam.live.label = l; bump(); } }
function idleText() { return state.retake >= 0 ? t('{0}번 컷 다시 찍기', { 0: state.retake + 1 }) : t('촬영 시작'); }
// Only the host shoots: the guest's 촬영 시작 is hidden, the host's waits for the friend's camera (like duo.js enforceButtons).
function enforceButtons() {
  const btn = shootBtn();
  if (duo.role === 'guest') {
    if (btn && btn.style.display !== 'none') { btn.style.display = 'none'; D.hidBtn = btn; }
    if (Cam.live.label === t(HOST_IDLE)) setLabel(GUEST_IDLE);
    return;
  }
  if (!btn || duo.role !== 'host' || state.shooting) return;
  if (!vidOK(D.rv)) { if (!btn.disabled) btn.disabled = true; if (!duo.blockedBtn) { duo.blockedBtn = true; emit(); } }
  else if (duo.blockedBtn) { duo.blockedBtn = false; btn.disabled = false; emit(); }
}
function restoreButtons() {
  const btn = shootBtn() || D.hidBtn;
  if (btn) { btn.style.display = ''; if (!state.shooting) btn.disabled = false; }
  D.hidBtn = null;
}

/* ---------------- WebRTC media ---------------- */
function ensureRemoteVideo() {
  if (D.rv) return D.rv;
  const v = document.createElement('video'); v.className = 'duo-rv'; v.autoplay = true; v.muted = true; v.playsInline = true;
  v.setAttribute('playsinline', ''); v.setAttribute('muted', '');
  Object.assign(v.style, { position: 'fixed', left: '0', bottom: '0', width: '2px', height: '2px', opacity: '.01', pointerEvents: 'none', zIndex: '-1' });
  document.body.appendChild(v); return (D.rv = v);
}
function setRemote(stream: MediaStream) {
  const v = ensureRemoteVideo();
  if (v.srcObject !== stream) v.srcObject = stream;
  const p = v.play && v.play(); if (p && p.catch) p.catch(() => { });
  capBitrate(); setTimeout(capBitrate, 1500); emit();
}
function capBitrate() {
  const pc = D.call && D.call.peerConnection; if (!pc || !pc.getSenders) return;
  pc.getSenders().forEach((s: any) => {
    if (!s.track || s.track.kind !== 'video' || !s.getParameters || !s.setParameters) return;
    try {
      const p = s.getParameters(); if (!p.encodings || !p.encodings.length) p.encodings = [{}];
      if (p.encodings[0].maxBitrate === MAX_BPS) return;
      p.encodings[0].maxBitrate = MAX_BPS;
      const r = s.setParameters(p); if (r && r.catch) r.catch((e: any) => console.warn('duo bitrate', e));
    } catch (e) { console.warn('duo bitrate', e); }
  });
}
function checkStream() {
  const s = state.stream;
  if (!D.call || !s || s === duo.sentStream) return;
  duo.sentStream = s;
  const pc = D.call.peerConnection, tr = s.getVideoTracks && s.getVideoTracks()[0];
  if (!pc || !pc.getSenders || !tr) return;
  const snd = pc.getSenders().find((x: any) => x.track && x.track.kind === 'video') || pc.getSenders().find((x: any) => !x.track);
  if (snd && snd.replaceTrack) snd.replaceTrack(tr).then(capBitrate, (e: any) => console.warn('duo replaceTrack', e));
}
function wireCall(call: any) {
  D.call = call;
  call.on('stream', (s: MediaStream) => { if (D.call === call) setRemote(s); });
  call.on('close', () => { if (D.call === call) endDuo('친구와 연결이 끊겼어요'); });
  call.on('error', (e: any) => { console.warn('duo call', e); if (D.call === call) endDuo('친구와 연결이 끊겼어요'); });
}

/* ---------------- start / stop ---------------- */
let lastCount = '', lastSmall = false, lastLabel = '';
function begin(role: 'host' | 'guest') {
  duo.role = role; duo.active = true; D.lastRx = Date.now();
  document.body.classList.add('duo-' + role);
  ensureRemoteVideo();
  D.live = document.createElement('canvas'); D.live.width = LIVE_W; D.live.height = LIVE_H; D.live.className = 'duo-live';
  core.MC.hooks.capture = capHook; core.MC.hooks.recSource = recHook;
  every(PING_MS, () => { if (isOpen(D.conn)) send({ t: 'ping' }); if (duo.connected && Date.now() - D.lastRx > DEAD_MS) endDuo('친구와 연결이 끊겼어요'); });
  if (role === 'host') {
    every(700, () => { if (duo.connected) sendCfg(false); });
    lastCount = Cam.live.count; lastSmall = Cam.live.countSmall; lastLabel = Cam.live.label;
    D.unsub = onEngine(() => {   // the live module watched #count and #shotLabel
      const L = Cam.live;
      if (L.count !== lastCount || L.countSmall !== lastSmall) { lastCount = L.count; lastSmall = L.countSmall; if (duo.connected) send({ t: 'count', n: L.count, small: L.countSmall }); }
      if (L.label !== lastLabel) { lastLabel = L.label; if (/^1 \/ \d+$/.test(L.label)) duo.sessionFull = true; if (duo.connected) send({ t: 'label', s: L.label }); }
    });
  } else setLabel(GUEST_IDLE);
  enforceButtons();
  D.raf = requestAnimationFrame(loop);
  emit();
}
export function endDuo(msg: string | null, opt: { keepModal?: boolean; notify?: boolean } = {}) {
  if (D.ending) return;
  D.ending = true;
  try {
    const wasActive = duo.active || duo.connected, role = duo.role;
    const hostShooting = role === 'host' && state.shooting;
    if (opt.notify !== false) send({ t: 'bye' });
    const conn = D.conn, call = D.call, peer = D.peer;
    D.conn = D.call = D.peer = null;
    const room = D.room; D.room = null; if (room) room.close();
    setTimeout(() => { try { call && call.close(); } catch (e) { } try { conn && conn.close(); } catch (e) { } try { peer && !peer.destroyed && peer.destroy(); } catch (e) { } }, 200);
    D.timers.forEach(clearInterval); D.timers = [];
    if (D.unsub) { D.unsub(); D.unsub = null; }
    cancelAnimationFrame(D.raf);
    if (core.MC.hooks.capture === capHook) core.MC.hooks.capture = null;
    if (core.MC.hooks.recSource === recHook) core.MC.hooks.recSource = null;
    if (D.rv) { try { D.rv.pause && D.rv.pause(); } catch (e) { } D.rv.srcObject = null; }
    D.live = null;
    document.body.classList.remove('duo-host', 'duo-guest');
    if (hostShooting) { try { Cam.cancelShooting(); Cam.resetShots(); } catch (e) { } }
    if (role === 'guest' && duo.guestRec) { try { Cam.stopRec(false); } catch (e) { } }
    restoreButtons();
    if (Cam.live.label === t(GUEST_IDLE) || /^사진 받는 중/.test(Cam.live.label) || Cam.live.label.startsWith(t('사진 받는 중…'))) Cam.live.label = t(HOST_IDLE);
    if (role === 'guest') { Cam.live.count = ''; Cam.live.countSmall = false; }
    Object.assign(duo, fresh());
    if (!opt.keepModal) duo.modal = null;
    if (msg && wasActive) toast(hostShooting ? t(msg) + t('. 다시 찍어 주세요') : msg);
    bump(); emit();
  } finally { D.ending = false; }
}
export const end = () => endDuo('같이 찍기를 끝냈어요');

/* ---------------- host ---------------- */
export async function startHost() {
  if (D.busy || duo.role) return;
  D.busy = true;
  try {
    hideModal();
    if (!(await requirePro('duo'))) return;
    if (!(await loadPeer().catch(() => false))) { openModal('host'); duo.hostStatus = '연결 기능을 불러오지 못했어요. 인터넷 연결을 확인해 주세요.'; emit(); return; }
    if (!state.stream) { if (!(await openCamera(isDemo()))) return; }
    navigate('/shoot');
    duo.code = null; duo.hostStatus = '방을 만드는 중…';
    openModal('host');
    begin('host');
    await openRoom(0);
  } catch (e) {
    console.warn('duo host', e);
    duo.hostStatus = '방을 만들지 못했어요. 잠시 뒤 다시 시도해 주세요.';
    endDuo(null, { keepModal: true });
  } finally { D.busy = false; emit(); }
}
async function openRoom(n: number): Promise<void> {
  let code: string, peerId: string, room: any = null;
  const R = rooms();
  if (R) {
    try { room = await R.create('duo'); }
    catch (e: any) {
      console.warn('duo room', e);
      if (e && e.code === 'entitlement_required') { endDuo(null); navigate('/pricing'); return; }
      duo.hostStatus = roomMessage(e, 'host'); endDuo(null, { keepModal: true }); return;
    }
    if (duo.role !== 'host') { room.close(); return; }
    D.room = room; code = room.code; peerId = room.peerId;
  } else { code = newCode(); peerId = PREFIX + code; }
  const peer = await newPeer(peerId);
  if (duo.role !== 'host') { try { peer.destroy(); } catch (e) { } return; }
  D.peer = peer;
  let opened = false, retryT: any = 0;
  const reconnectSoon = (ms: number) => { clearTimeout(retryT); retryT = setTimeout(() => { if (D.peer === peer && !peer.destroyed && peer.disconnected) { try { peer.reconnect(); } catch (e) { } } }, ms); };
  peer.on('open', () => {
    if (D.peer !== peer) return;
    opened = true; duo.code = code; duo.hostStatus = '친구를 기다리는 중이에요…'; emit();
  });
  peer.on('error', (e: any) => {
    if (D.peer !== peer) return;
    const type = e && e.type;
    if (type === 'unavailable-id' && !opened && n < 5) {
      D.peer = null; try { peer.destroy(); } catch (_) { }
      if (room && D.room === room) { D.room = null; room.close(); }
      openRoom(n + 1); return;
    }
    if (type === 'peer-unavailable') return;
    if (opened) { console.warn('duo peer', e); if (!duo.connected) reconnectSoon(4000); return; }
    duo.hostStatus = '연결 서버에 닿지 못했어요. 잠시 뒤 다시 시도해 주세요.';
    endDuo(null, { keepModal: true });
  });
  peer.on('disconnected', () => { if (D.peer === peer && !peer.destroyed) reconnectSoon(1500); });
  peer.on('connection', onHostConn);
  peer.on('call', onHostCall);
}
function onHostConn(c: any) {
  if (D.conn && (duo.connected || isOpen(D.conn))) {
    c.on('open', () => { try { c.send(JSON.stringify({ t: 'busy' })); } catch (e) { } setTimeout(() => { try { c.close(); } catch (e) { } }, 300); });
    return;
  }
  if (D.conn) { const stale = D.conn; D.conn = null; try { stale.close(); } catch (e) { } }
  D.conn = c;
  c.on('data', (d: any) => { if (D.conn === c) onHostData(d); });
  c.on('close', () => { if (D.conn === c) endDuo('친구와 연결이 끊겼어요'); });
  c.on('error', (e: any) => console.warn('duo conn', e));
}
function onHostCall(call: any) {
  if (!D.conn || call.peer !== D.conn.peer || D.call) { try { call.close(); } catch (e) { } return; }
  wireCall(call); duo.sentStream = state.stream; call.answer(state.stream); setTimeout(capBitrate, 1000);
}
function onHostData(d: any) {
  D.lastRx = Date.now();
  if (typeof d !== 'string') return;
  let m; try { m = JSON.parse(d); } catch (e) { return; }
  if (m.t === 'hello') { duo.connected = true; sendCfg(true); hideModal(); toast('친구가 들어왔어요 👯'); }
  else if (m.t === 'bye') endDuo('친구와 연결이 끊겼어요', { notify: false });
  else if (m.t === 'got') toast('친구에게도 사진이 도착했어요 ✓');
}
function sendCfg(force: boolean) {
  const st = state;
  const j = JSON.stringify({ t: 'cfg', edition: st.edition, cfg: st.cfg, timer: st.timer, mirror: !!st.mirror });
  if (!force && j === duo.lastCfg) return;
  if (send(j)) duo.lastCfg = j;
  if (st.cfg && st.cfg.bg === 'image' && st.bgImg && duo.bgSent !== st.bgImg) {
    duo.bgSent = st.bgImg;
    const im = st.bgImg, iw = im.naturalWidth || im.width || 1, ih = im.naturalHeight || im.height || 1, k = Math.min(1, 1600 / Math.max(iw, ih));
    const c = document.createElement('canvas'); c.width = Math.max(1, Math.round(iw * k)); c.height = Math.max(1, Math.round(ih * k));
    c.getContext('2d')!.drawImage(im, 0, 0, c.width, c.height);
    queueSend('bg', [0], [c], {});
  }
}
const toJpeg = (c: HTMLCanvasElement) => new Promise<Blob>((res, rej) => c.toBlob((b) => (b ? res(b) : rej(new Error('jpeg'))), 'image/jpeg', 0.9));
function queueSend(kind: string, idx: number[], canvases: HTMLCanvasElement[], extra: any) {
  duo.sendQ = duo.sendQ.then(async () => pushBlobs(kind, idx, await Promise.all(canvases.map(toJpeg)), extra)).catch((e) => { console.warn('duo send files', e); return false; });
  return duo.sendQ;
}
async function pushBlobs(kind: string, idx: number[], blobs: Blob[], extra: any) {
  const c = D.conn; if (!isOpen(c)) return false;
  c.send(JSON.stringify(Object.assign({ t: kind, idx, sizes: blobs.map((b) => b.size) }, extra)));
  for (const b of blobs) {
    const buf = await b.arrayBuffer();
    for (let o = 0; o < buf.byteLength; o += CHUNK) {
      if (D.conn !== c || !isOpen(c)) return false;
      while (c.dataChannel && c.dataChannel.bufferedAmount > BUF_MAX) { await sleep(25); if (D.conn !== c) return false; }
      c.send(buf.slice(o, o + CHUNK));
    }
  }
  c.send(JSON.stringify({ t: kind + '-done' }));
  return true;
}
function sendShots() {
  if (!duo.connected || !duo.dirty.size) return;
  const sh = state.shots, idx = [...duo.dirty].filter((i) => sh[i]).sort((a, b) => a - b);
  const full = duo.sessionFull; duo.sessionFull = false; duo.dirty.clear();
  if (!idx.length) return;
  toast('친구에게 사진을 보내고 있어요…');
  return queueSend('shots', idx, idx.map((i) => sh[i]), { full, total: sh.length });
}

/* ---------------- guest ---------------- */
export async function startGuest(raw: string) {
  const code = String(raw || '').replace(/\D/g, '');
  if (code.length !== 6) { duo.guestStatus = '6자리 숫자 코드를 입력해 주세요.'; emit(); return; }
  if (duo.role || D.busy) return;
  D.busy = true; duo.role = 'guest'; duo.hostId = PREFIX + code;
  duo.joinDisabled = true; duo.guestStatus = '친구의 방을 찾는 중…'; emit();
  const R = rooms();
  if (R) {
    try { duo.hostId = (await R.join(code, 'duo')).peerId; }
    catch (e) { console.warn('duo join', e); D.busy = false; failGuest(roomMessage(e, 'guest')); return; }
    if (duo.role !== 'guest') { D.busy = false; return; }
  }
  let peer: any;
  try { peer = await newPeer(); } catch (e) { D.busy = false; failGuest('이 브라우저에서는 같이 찍기를 쓸 수 없어요.'); return; } finally { D.busy = false; }
  if (duo.role !== 'guest') { try { peer.destroy(); } catch (e) { } return; }
  D.peer = peer;
  const slow = setTimeout(() => { if (D.peer === peer && !duo.connected) failGuest('연결이 오래 걸려요. 코드를 확인하고 다시 시도해 주세요.'); }, 20000);
  peer.on('open', () => {
    if (D.peer !== peer) return;
    const c = peer.connect(duo.hostId, { serialization: 'raw', reliable: true });
    D.conn = c;
    c.on('open', () => { if (D.conn !== c) return; clearTimeout(slow); duo.guestStatus = '연결됐어요. 프레임을 받는 중…'; emit(); send({ t: 'hello', v: 1 }); });
    c.on('data', (d: any) => { if (D.conn === c) onGuestData(d); });
    c.on('close', () => { if (D.conn !== c) return; if (duo.active || duo.connected) endDuo('친구와 연결이 끊겼어요'); else failGuest('연결이 끊겼어요. 다시 시도해 주세요.'); });
    c.on('error', (e: any) => console.warn('duo conn', e));
  });
  peer.on('error', (e: any) => {
    if (D.peer !== peer) return;
    if (duo.connected) { console.warn('duo peer', e); return; }
    clearTimeout(slow);
    failGuest(e && e.type === 'peer-unavailable' ? '방을 찾지 못했어요. 코드를 다시 확인해 주세요.' : '연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.');
  });
  peer.on('disconnected', () => { if (D.peer === peer && !peer.destroyed && duo.connected) { try { peer.reconnect(); } catch (e) { } } });
}
function failGuest(text: string) { endDuo(null, { keepModal: true, notify: false }); openModal('guest'); duo.guestStatus = text; duo.joinDisabled = false; emit(); }
function onGuestData(d: any) {
  D.lastRx = Date.now();
  if (typeof d !== 'string') return rxPart(d);
  let m; try { m = JSON.parse(d); } catch (e) { return; }
  switch (m.t) {
    case 'cfg': applyCfg(m); if (!duo.connected) { duo.connected = true; guestJoin(); } break;
    case 'busy': failGuest('이미 다른 친구가 들어와 있어요.'); break;
    case 'count': guestCount(m); break;
    case 'flash': try { core.shutter(); Cam.live.flash++; bump(); } catch (e) { } break;
    case 'label': guestLabel(m.s || ''); break;
    case 'cam': if (duo.active && !onScreen('s-cam') && state.stream) { navigate('/shoot'); toast('친구가 다시 찍으려고 해요 📸'); } break;
    case 'shots': case 'bg':
      duo.rx = { kind: m.t, idx: m.idx || [], sizes: m.sizes || [], full: !!m.full, cur: 0, parts: [], got: 0, blobs: [] };
      if (m.t === 'shots' && onScreen('s-cam')) setLabel(t('사진 받는 중… 0/{0}', { 0: duo.rx.sizes.length }));
      break;
    case 'shots-done': case 'bg-done': { const r = duo.rx; duo.rx = null; if (r && r.blobs.length === r.sizes.length) (r.kind === 'bg' ? applyBg(r) : applyShots(r)); break; }
    case 'bye': endDuo('친구와 연결이 끊겼어요', { notify: false }); break;
  }
}
function rxPart(d: any) {
  const r = duo.rx; if (!r) return;
  const n = d.byteLength != null ? d.byteLength : (d.size || 0);
  r.parts.push(d); r.got += n;
  while (r.cur < r.sizes.length && r.got >= r.sizes[r.cur]) {
    r.blobs.push(new Blob(r.parts, { type: 'image/jpeg' })); r.got -= r.sizes[r.cur]; r.cur++; r.parts = [];
    if (r.kind === 'shots' && onScreen('s-cam')) setLabel(t('사진 받는 중… {0}/{1}', { 0: r.cur, 1: r.sizes.length }));
  }
}
function decode(blob: Blob) {
  return new Promise<HTMLCanvasElement>((res, rej) => {
    const url = URL.createObjectURL(blob), im = new Image();
    im.onload = () => { const c = document.createElement('canvas'); c.width = im.naturalWidth || im.width; c.height = im.naturalHeight || im.height; c.getContext('2d')!.drawImage(im, 0, 0); try { URL.revokeObjectURL(url); } catch (e) { } res(c); };
    im.onerror = () => { try { URL.revokeObjectURL(url); } catch (e) { } rej(new Error('decode')); };
    im.src = url;
  });
}
function applyCfg(m: any) {
  const st = state, wasCam = onScreen('s-cam');
  D.suppress++;
  try {
    if (m.edition && m.edition !== st.edition) setEdition(m.edition);
    if (m.cfg) st.cfg = clone(m.cfg);
    if (!m.cfg || m.cfg.bg !== 'image') st.bgImg = null;
    if (typeof m.timer === 'number') st.timer = m.timer;
    duo.hostMirror = !!m.mirror;
    bump();
    if (wasCam && !onScreen('s-cam')) navigate('/shoot');
  } finally { D.suppress--; }
}
async function guestJoin() {
  duo.guestStatus = '카메라를 켜는 중…'; emit();
  if (!state.stream) await openCamera(isDemo());
  if (!onScreen('s-cam')) navigate('/shoot');
  if (duo.role !== 'guest' || !D.conn) return;
  if (!state.stream) { endDuo(null); return; }
  begin('guest');
  const call = D.peer && D.peer.call(duo.hostId, state.stream);
  if (!call) { endDuo('친구와 연결하지 못했어요'); return; }
  duo.sentStream = state.stream; wireCall(call); setTimeout(capBitrate, 1000);
  hideModal(); toast('친구와 연결됐어요 👯');
}
function guestCount(m: any) {
  const n = String(m.n == null ? '' : m.n);
  Cam.live.countSmall = !!m.small;
  if (m.small) { Cam.live.count = t('친구가 화면을 누르면 찍혀요'); bump(); return; }
  Cam.live.count = n; bump();
  if (/^\d+$/.test(n)) { try { core.beep(n === '1' ? 1320 : 880); } catch (e) { } }
}
function guestLabel(s: string) {
  if (/^1 \/ \d+$/.test(s)) { try { Cam.resetShots(); } catch (e) { } try { Cam.startRec(); duo.guestRec = true; } catch (e) { } }
  const keep = /^\d+ \/ \d+$|번 컷$|촬영 끝/.test(s) || /^#\d+$|Shooting done|done!/i.test(s);
  if (keep) { if (Cam.live.label !== s) { Cam.live.label = s; bump(); } } else setLabel(GUEST_IDLE);
}
async function applyShots(r: any) {
  let cs: HTMLCanvasElement[];
  try { cs = await Promise.all(r.blobs.map(decode)); } catch (e) { toast('사진을 받지 못했어요'); return; }
  if (!duo.active) return;
  const st = state;
  if (r.full || !st.shots.length) {
    Cam.resetShots();
    if (duo.guestRec) { duo.guestRec = false; try { await Cam.stopRec(true); } catch (e) { } }
    const arr: HTMLCanvasElement[] = [];
    r.idx.forEach((i: number, k: number) => { arr[i] = cs[k]; });
    st.shots = arr.filter(Boolean);
  } else {
    r.idx.forEach((i: number, k: number) => { st.shots[i] = cs[k]; core.clearCacheFor(i); });
    toast('친구가 다시 찍은 사진이 왔어요');
  }
  send({ t: 'got' });
  bump();
  if (!onScreen('s-edit')) navigate('/select');
}
async function applyBg(r: any) {
  try { (state as any).bgImg = await decode(r.blobs[0]); bump(); } catch (e) { console.warn('duo bg', e); }
}

/* ---------------- hooks ---------------- */
core.MC.hooks.afterShot.push((i: number) => { if (duo.role !== 'host' || !duo.active) return; duo.dirty.add(i); if (duo.connected) send({ t: 'flash', i }); });
core.MC.hooks.onReset.push(() => { if (duo.role === 'host') duo.dirty.clear(); });
core.MC.hooks.onShow.push((id: string) => {
  if (!duo.active || D.suppress) return;
  if (id === 's-intro' || id === 's-edition' || id === 's-receive') { endDuo('같이 찍기를 끝냈어요'); return; }
  if (duo.role === 'host' && duo.connected) { if (id === 's-cam') send({ t: 'cam' }); else if (id === 's-select') sendShots(); }
});
/** ?duo=<code>: open the code dialog with the code filled in (one tap to join; iOS needs that tap for sound + camera). */
export function routeDuo(raw: string) {
  const code = String(raw || '').replace(/\D/g, '');
  if (code.length !== 6) return false;
  try { const p = new URLSearchParams(location.search); p.delete('duo'); const q = p.toString(); history.replaceState(null, '', location.pathname + (q ? '?' + q : '') + location.hash); } catch (e) { }
  setTimeout(() => openModal('guest', code), 0);
  return true;
}
// Only the host shoots: block Space and stage taps on the guest, and Space on the host until the friend's camera is in.
addEventListener('keydown', (e) => {
  if (!duo.active || e.code !== 'Space' || !onScreen('s-cam')) return;
  const tag = document.activeElement && document.activeElement.tagName;
  if (tag === 'INPUT' || tag === 'SELECT' || tag === 'TEXTAREA') return;
  if (duo.role === 'guest') { e.preventDefault(); e.stopImmediatePropagation(); toast(GUEST_IDLE); }
  else if (duo.role === 'host' && !state.shooting && !vidOK(D.rv)) { e.preventDefault(); e.stopImmediatePropagation(); toast('친구 카메라가 들어오면 찍을 수 있어요'); }
}, true);
addEventListener('click', (e) => {
  if (!duo.active || duo.role !== 'guest') return;
  const v = Cam.live.video, st = v && v.parentElement;
  if (st && e.target && st.contains(e.target as Node)) e.stopPropagation();
}, true);

export const _t = { D, startGuest, startHost, end };
void MC;
