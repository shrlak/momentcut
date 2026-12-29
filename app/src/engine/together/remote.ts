// 📱 폰으로 셔터 (phone remote) — port of js/remote.js without the DOM. Same wire format, so a phone on the live app
// can drive a React-app camera and the other way round:
//   peer id 'mcrc' + 32 hex (crypto random), or the server's 'mc…' id from MC.rooms.create('remote') (+ a 6-digit code)
//   phone → host: hello, shoot, stop, timer{v}, retake, ping      host → phone: st{…}, shot{n}, msg{text}, busy, bye
// JSON strings ≤ 512 chars on a PeerJS data connection ('raw' serialization from the phone). The phone never gets photos.
import { MC, ready, state, store, toast, isOpen, vibrate, newPeer, rooms, roomMessage, appBase, requirePro, screenNow, shootBtn, camShoot, camIdle, cancelShooting, navigate, core, Cam, bump, onEngine, t } from './common';
import { duo } from './duo';
import { currentRoute } from '../../router';

export const ID_RE = /^mc(?:rc)?[0-9a-f]{32}$/;
export const TIMERS = [0, 3, 5, 10];
const PING_MS = 3000, HOST_DEAD_MS = 12000, PHONE_DEAD_MS = 15000, IDLE_CLOSE_MS = 20 * 60 * 1000;
const SHOTS = () => core.shotCount() || 8;

function randomId() { const a = new Uint8Array(16); crypto.getRandomValues(a); return 'mcrc' + Array.from(a, (b) => b.toString(16).padStart(2, '0')).join(''); }
function send(c: any, o: any) { if (!isOpen(c)) return false; try { c.send(JSON.stringify(o)); return true; } catch (e) { return false; } }
export function parse(d: any) {
  if (typeof d !== 'string' || d.length > 512) return null;
  try { const o = JSON.parse(d); return o && typeof o === 'object' && typeof o.t === 'string' ? o : null; } catch (e) { return null; }
}
const asText = (d: any) => (typeof d === 'string' ? d : (d && d.byteLength != null ? new TextDecoder().decode(d) : ''));
const onScreen = (id: string) => screenNow() === id;
const isGuestDuo = () => duo.role === 'guest';

/* ================= shutter semantics ================= */
// → 'shot' | 'start' | 'busy' | 'not-cam' | 'guest'
export function press(): string {
  if (!onScreen('s-cam')) return 'not-cam';
  if (isGuestDuo()) return 'guest';
  if (typeof state.manualResolve === 'function') { state.manualResolve(); return 'shot'; }
  if (state.shooting) return 'busy';
  const b = shootBtn();
  if (b && b.disabled) return 'busy';
  camShoot();
  return 'start';
}
function stop() {
  if (!state.shooting) return false;
  try { cancelShooting(); } catch (e) { return false; }
  camIdle(); toast('촬영을 멈췄어요'); return true;
}
function setTimer(v: number) {
  v = +v; if (!TIMERS.includes(v) || state.shooting) return false;
  state.timer = v; try { core.savePrefs(); } catch (e) { /* ignore */ } bump();
  return state.timer === v;
}
let lastIdx = -1;
function canRetake() { return !state.shooting && (state.shots || []).length > 0 && (onScreen('s-select') || onScreen('s-cam')); }
function retakeLast() {
  if (!canRetake()) return false;
  const i = lastIdx >= 0 && lastIdx < state.shots.length ? lastIdx : state.shots.length - 1;
  state.retake = i; camIdle();
  if (!onScreen('s-cam')) { navigate('/shoot'); setTimeout(() => press(), 400); return true; }
  return press() === 'start';
}

/* ================= host ================= */
export const host = store({ state: 'off' as 'off' | 'opening' | 'waiting' | 'connected' | 'error', text: '', id: '', code: '', open: false });
const H: any = { peer: null, conn: null, room: null, lastRx: 0, idleT: 0, pingT: 0, pushT: 0, opening: false };
export const hosting = () => !!H.peer;
export const connected = () => isOpen(H.conn);
export const linkFor = (id: string) => appBase() + '?remote=' + encodeURIComponent(id);

export function status() {
  const scr = onScreen('s-cam') ? 'cam' : onScreen('s-select') ? 'select' : onScreen('s-edit') ? 'edit' : 'other';
  const c = String(Cam.live.count || '').trim(); const b = shootBtn();
  return {
    t: 'st', scr, shooting: !!state.shooting, n: (state.shots || []).length, total: SHOTS(),
    count: /^\d{1,2}$/.test(c) ? +c : 0, waiting: typeof state.manualResolve === 'function',
    timer: +state.timer || 0, label: String(t(Cam.live.label || '')).slice(0, 60),
    retake: Number.isInteger(state.retake) ? state.retake : -1, canRetake: canRetake(),
    canStart: scr === 'cam' && !state.shooting && !!(b && !b.disabled),
    guest: isGuestDuo(),
  };
}
function pushSoon() { if (!isOpen(H.conn) || H.pushT) return; H.pushT = setTimeout(() => { H.pushT = 0; send(H.conn, status()); }, 60); }
let lastSig = '';
onEngine(() => { if (!isOpen(H.conn)) return; const s = JSON.stringify(status()); if (s !== lastSig) { lastSig = s; pushSoon(); } });

function hostCmd(o: any) {
  H.lastRx = Date.now();
  let r;
  switch (o.t) {
    case 'hello': case 'ping': break;
    case 'shoot':
      r = press();
      if (r === 'not-cam') send(H.conn, { t: 'msg', text: onScreen('s-select') ? '지금은 사진을 고르는 화면이에요.' : '먼저 촬영 화면을 열어 주세요.' });
      else if (r === 'busy') send(H.conn, { t: 'msg', text: '카운트다운 중이에요.' });
      else if (r === 'guest') send(H.conn, { t: 'msg', text: '같이 찍기에서는 친구 쪽에서 찍어요.' });
      break;
    case 'stop': if (!stop()) send(H.conn, { t: 'msg', text: '찍는 중이 아니에요.' }); break;
    case 'timer': if (!setTimer(o.v)) send(H.conn, { t: 'msg', text: '찍는 중에는 타이머를 바꿀 수 없어요.' }); break;
    case 'retake': if (!retakeLast()) send(H.conn, { t: 'msg', text: '다시 찍을 컷이 없어요.' }); break;
    default: return;
  }
  pushSoon();
}
function setHostState(s: typeof host.state, text?: string) { host.state = s; host.text = text || ''; host.id = H.peer ? host.id : ''; host.emit(); }

export async function startHost() {
  if (H.peer || H.opening) return;
  if (!(window.crypto && crypto.getRandomValues)) { setHostState('error', '이 브라우저에서는 폰 리모컨을 쓸 수 없어요.'); return; }
  H.opening = true;
  setHostState('opening', '연결을 준비하고 있어요…');
  let id = '', code = '', room: any = null;
  try {
    const R = rooms();
    if (R) { try { room = await R.create('remote'); id = room.peerId; code = room.code; } catch (e) { room = null; } }
    if (!ID_RE.test(id)) { if (room) { try { room.close(); } catch (e) { /* ignore */ } room = null; } id = randomId(); code = ''; }
    const peer = await newPeer(id);
    H.peer = peer; H.room = room; host.id = id; host.code = code;
    peer.on('open', () => { if (H.peer !== peer) return; setHostState('waiting', '폰을 기다리고 있어요…'); });
    peer.on('connection', onConn);
    peer.on('disconnected', () => { if (H.peer === peer && !peer.destroyed) setTimeout(() => { try { if (H.peer === peer && peer.disconnected && !peer.destroyed) peer.reconnect(); } catch (e) { /* ignore */ } }, 1500); });
    peer.on('error', (e: any) => {
      if (H.peer !== peer) return;
      const ty = e && e.type;
      if (ty === 'peer-unavailable') return;
      if (ty === 'unavailable-id') { stopHost(true); startHost(); return; }
      if (host.state === 'opening') { stopHost(true); setHostState('error', '연결 서버에 닿지 못했어요. 잠시 뒤 다시 시도해 주세요.'); }
    });
    armIdle();
  } catch (e) {
    console.warn('remote host', e); stopHost(true); setHostState('error', '연결을 만들지 못했어요. 잠시 뒤 다시 시도해 주세요.');
  } finally { H.opening = false; }
}
function onConn(c: any) {
  if (isOpen(H.conn)) { c.on('open', () => { send(c, { t: 'busy' }); setTimeout(() => { try { c.close(); } catch (e) { /* ignore */ } }, 300); }); return; }
  H.conn = c;
  c.on('open', () => {
    if (H.conn !== c) return;
    H.lastRx = Date.now();
    setHostState('connected', '폰이 연결됐어요. 이제 폰으로 찍을 수 있어요.');
    toast('📱 폰 리모컨이 연결됐어요');
    send(c, status());
    clearInterval(H.pingT);
    H.pingT = setInterval(() => {
      if (H.conn !== c) return;
      if (Date.now() - H.lastRx > PHONE_DEAD_MS) { dropConn('폰과 연결이 끊겼어요. QR을 다시 찍으면 돼요.'); return; }
      send(c, status());
    }, PING_MS);
    armIdle();
  });
  c.on('data', (d: any) => { if (H.conn !== c) return; const o = parse(asText(d)); if (o) hostCmd(o); });
  c.on('close', () => { if (H.conn === c) dropConn('폰과 연결이 끊겼어요. QR을 다시 찍으면 돼요.'); });
  c.on('error', () => { if (H.conn === c) dropConn('폰과 연결이 끊겼어요.'); });
}
function dropConn(text: string) {
  const c = H.conn; H.conn = null;
  clearInterval(H.pingT); H.pingT = 0;
  if (c) { send(c, { t: 'bye' }); setTimeout(() => { try { c.close(); } catch (e) { /* ignore */ } }, 250); }
  if (H.peer) { setHostState('waiting', text || '폰을 기다리고 있어요…'); if (text) toast('📱 ' + text.split('.')[0]); }
  armIdle();
}
function armIdle() {
  clearTimeout(H.idleT);
  H.idleT = setTimeout(() => { if (!isOpen(H.conn) && H.peer) { stopHost(true); setHostState('off', '오래 연결이 없어서 닫았어요.'); } }, IDLE_CLOSE_MS);
}
export function stopHost(quiet?: boolean) {
  clearTimeout(H.idleT); clearInterval(H.pingT); clearTimeout(H.pushT); H.pingT = H.pushT = 0;
  const c = H.conn, peer = H.peer; H.conn = null;
  if (isOpen(c)) send(c, { t: 'bye' });
  setTimeout(() => { try { if (c) c.close(); } catch (e) { /* ignore */ } try { if (peer) peer.destroy(); } catch (e) { /* ignore */ } }, isOpen(c) ? 250 : 0);
  if (H.room) { try { H.room.close(); } catch (e) { /* ignore */ } }
  H.peer = null; H.room = null; host.id = ''; host.code = '';
  if (!quiet) setHostState('off', ''); else host.emit();
}
/** Opens the host dialog (camera panel button). */
export function openHostDialog() {
  host.open = true;
  if (!H.peer) startHost(); else if (host.state === 'connected') setHostState('connected', '폰이 연결돼 있어요.');
  host.emit();
}
export function closeHostDialog() { host.open = false; host.emit(); }
export async function openHostPaid() { if (await requirePro('remote')) openHostDialog(); }
export async function copyLink() {
  if (!host.id) return;
  try { await navigator.clipboard.writeText(linkFor(host.id)); toast('링크를 복사했어요. 폰에서 열어 주세요'); }
  catch (e) { toast('복사하지 못했어요. QR을 찍어 주세요'); }
}
core.MC.hooks.afterShot.push((i: number) => { lastIdx = i; if (H.conn) send(H.conn, { t: 'shot', n: i + 1 }); pushSoon(); });
core.MC.hooks.onReset.push(() => { lastIdx = -1; pushSoon(); });
core.MC.hooks.onShow.push((id: string) => {
  if (phone.on && !phone.viaLink && currentRoute() !== '/remote') endRemote();
  void id;
  if (id === 's-cam' || id === 's-select' || id === 's-edit') pushSoon();
  if (id !== 's-cam' && host.open) closeHostDialog();
});

/* ================= phone (remote control) ================= */
export interface PhoneSt { scr: string; shooting: boolean; n: number; total: number; count: number; waiting: boolean; timer: number; label: string; retake: number; canRetake: boolean; canStart: boolean; guest: boolean }
export const phone = store({ viaLink: false, on: false, hostId: '', pill: '연결 중…', pillCls: '', st: null as PhoneSt | null, conn: false, connecting: false, flash: 0, codeOk: false, joinMsg: '', joining: false, entry: false });
const R: any = { peer: null, conn: null, lastRx: 0, pingT: 0, tries: 0, wake: null, retryT: 0 };
function setPill(text: string, cls?: string) { phone.pill = text; phone.pillCls = cls || ''; phone.emit(); }
const sync = () => { phone.conn = isOpen(R.conn); phone.connecting = !!R.peer && !phone.conn; phone.emit(); };
export function cmd(tt: string, extra?: any) {
  if (!isOpen(R.conn)) { sync(); return; }
  send(R.conn, Object.assign({ t: tt }, extra || {}));
  if (tt === 'shoot') vibrate(15);
}
export async function connectRemote(hostId: string) {
  if (!ID_RE.test(hostId || '')) return;
  endRemote(true);
  phone.hostId = hostId; phone.on = true; phone.entry = false;
  setPill('연결 중…', 'wait');
  let peer: any;
  try { peer = await newPeer(); } catch (e) { setPill('연결 실패', 'err'); R.peer = null; sync(); return; }
  if (phone.hostId !== hostId) { try { peer.destroy(); } catch (e) { /* ignore */ } return; }
  R.peer = peer; sync();
  peer.on('open', () => {
    if (R.peer !== peer) return;
    const c = peer.connect(hostId, { serialization: 'raw', reliable: true });
    R.conn = c;
    c.on('open', () => {
      if (R.conn !== c) return;
      R.tries = 0; R.lastRx = Date.now();
      setPill('연결됨', 'ok');
      send(c, { t: 'hello', v: 1 });
      clearInterval(R.pingT);
      R.pingT = setInterval(() => { if (R.conn !== c) return; send(c, { t: 'ping' }); if (Date.now() - R.lastRx > HOST_DEAD_MS) lost('연결이 끊겼어요'); }, PING_MS);
      wakeOn(); sync();
    });
    c.on('data', (d: any) => { if (R.conn === c) remoteMsg(parse(asText(d))); });
    c.on('close', () => { if (R.conn === c) lost('연결이 끊겼어요'); });
    c.on('error', () => { if (R.conn === c) lost('연결이 끊겼어요'); });
  });
  peer.on('error', (e: any) => {
    if (R.peer !== peer) return;
    if (e && e.type === 'peer-unavailable') { lost('촬영 기기를 찾지 못했어요', true); return; }
    lost('연결하지 못했어요');
  });
}
function remoteMsg(o: any) {
  if (!o) return;
  R.lastRx = Date.now();
  if (o.t === 'st') {
    const prevCount = phone.st && phone.st.count;
    phone.st = {
      scr: String(o.scr || 'other'), shooting: !!o.shooting, n: Math.max(0, Math.min(99, o.n | 0)), total: Math.max(1, Math.min(99, o.total | 0 || 8)),
      count: Math.max(0, Math.min(99, o.count | 0)), waiting: !!o.waiting, timer: TIMERS.includes(+o.timer) ? +o.timer : 0,
      label: String(o.label || '').slice(0, 60), retake: Number.isInteger(o.retake) ? o.retake : -1, canRetake: !!o.canRetake, canStart: !!o.canStart, guest: !!o.guest,
    };
    if (phone.st.count && phone.st.count !== prevCount) vibrate(8);
    sync();
  } else if (o.t === 'shot') { vibrate([20, 40, 20]); phone.flash++; phone.emit(); }
  else if (o.t === 'msg') toast(String(o.text || '').slice(0, 80));
  else if (o.t === 'busy') lost('다른 폰이 이미 연결돼 있어요', true);
  else if (o.t === 'bye') lost('촬영 기기에서 연결을 끊었어요', true);
}
function lost(text: string, final?: boolean) {
  const hostId = phone.hostId;
  teardownRemote(); phone.hostId = hostId;
  setPill(text, 'err'); sync();
  if (!final && phone.on && R.tries < 3 && document.visibilityState !== 'hidden') {
    R.tries++; clearTimeout(R.retryT);
    R.retryT = setTimeout(() => { if (phone.on && phone.hostId === hostId && !R.peer) connectRemote(hostId); }, 1500 * R.tries);
  }
}
function teardownRemote() {
  clearInterval(R.pingT); R.pingT = 0;
  if (R.conn) { try { R.conn.close(); } catch (e) { /* ignore */ } }
  if (R.peer) { try { R.peer.destroy(); } catch (e) { /* ignore */ } }
  R.conn = null; R.peer = null; phone.st = null; wakeOff(); sync();
}
export function endRemote(keepOn?: boolean) {
  clearTimeout(R.retryT); teardownRemote();
  phone.hostId = ''; R.tries = 0;
  if (!keepOn) { phone.on = false; document.body.classList.remove('mcr-remote'); }
  phone.emit();
}
export const retry = () => connectRemote(phone.hostId);
async function wakeOn() { try { const n: any = navigator; if (n.wakeLock && !R.wake) { R.wake = await n.wakeLock.request('screen'); R.wake.addEventListener('release', () => { R.wake = null; }); } } catch (e) { R.wake = null; } }
function wakeOff() { try { if (R.wake) R.wake.release(); } catch (e) { /* ignore */ } R.wake = null; }
document.addEventListener('visibilitychange', () => {
  if (!phone.on) return;
  if (document.visibilityState === 'visible') { if (isOpen(R.conn)) wakeOn(); else if (phone.hostId && !R.peer) { R.tries = 0; connectRemote(phone.hostId); } }
});
export async function joinByCode(raw: string) {
  const code = String(raw || '').replace(/\D/g, '');
  if (code.length !== 6) { phone.joinMsg = '6자리 코드를 입력해 주세요.'; phone.emit(); return; }
  const Rm = rooms();
  if (!Rm) { phone.joinMsg = '코드 연결은 아직 쓸 수 없어요. QR을 찍어 연결해 주세요.'; phone.emit(); return; }
  phone.joining = true; phone.joinMsg = '찾는 중…'; phone.emit();
  try {
    const r = await Rm.join(code, 'remote');
    if (!ID_RE.test(String(r.peerId || ''))) throw new Error('bad id');
    phone.joinMsg = ''; connectRemote(String(r.peerId));
  } catch (e: any) {
    phone.joinMsg = (e && e.code === 'bad_request') ? '코드 연결은 아직 쓸 수 없어요. QR을 찍어 연결해 주세요.' : roomMessage(e, 'guest');
  } finally { phone.joining = false; phone.emit(); }
}
/** 함께 › 폰을 리모컨으로 (paid): the phone page without a QR, with the 6-digit code box. */
export async function openEntryPaid() { if (await requirePro('remote')) openEntry(); }
export function openEntry() {
  endRemote(true); phone.on = true; phone.entry = true; phone.codeOk = !!rooms();
  document.body.classList.add('mcr-remote');
  setPill('대기', ''); navigate('/remote');
}
/** ?remote=<id> (the camera's QR) — free. */
export function routeRemote(id: string) {
  phone.on = true; phone.viaLink = true; document.body.classList.add('mcr-remote');
  if (ID_RE.test(id)) connectRemote(id);
  else { phone.entry = true; setPill('주소가 올바르지 않아요', 'err'); ready().then(() => { phone.codeOk = !!rooms(); phone.emit(); }); }
}
export function leaveRemote() {
  phone.viaLink = false; endRemote();
  try { history.replaceState(null, '', location.pathname); } catch (e) { /* ignore */ }
  navigate('/');
}
addEventListener('pagehide', () => { if (H.peer) stopHost(true); if (phone.on) teardownRemote(); });
export const _t = { H, R, press, status };
void MC;
