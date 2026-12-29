// Save / copy / print / originals and the QR "send to phone" transfer — ports of index.html "export" and "send to phone".
// Same file names (momentcut-YYYYMMDD-HHMMSS.png), same 2× export, same PeerJS wire format, so a phone opening the QR
// on the live site or this app gets the same files.
import * as core from './legacy/core.js';
import { state } from './store';
import { images } from './index';
import { t } from './i18n';
import { loadLib } from './services';
import { isNative, nativeSave } from './native';

const W = window as any;

export function exportCanvas(): HTMLCanvasElement {
  const c = document.createElement('canvas');
  core.compose(c, state.cfg, images(), { scale: 2, stickers: state.stickers, active: -1, bgImg: state.bgImg });
  return c;
}
export function download(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob); const a = document.createElement('a'); a.href = url; a.download = name;
  document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(url), 5000);
}
/** Live index.html saveBlob(); inside the iOS app (js/native.js port) it saves into the "Moment Cut" album instead. */
export async function saveBlob(blob: Blob, name: string): Promise<boolean> {
  if (isNative()) return nativeSave(blob, name);
  if (core.IS_TOUCH && (navigator as any).canShare) {
    try { const f = new File([blob], name, { type: blob.type }); if ((navigator as any).canShare({ files: [f] })) { await navigator.share({ files: [f] }); return true; } }
    catch (e: any) { if (e && e.name === 'AbortError') return false; }
  }
  download(blob, name); return true;
}
/** Resolves the toast to show. Keeps the finished 4-cut in the on-device gallery too (MC.library), like the live app. */
export function save(type: 'png' | 'jpg'): Promise<string> {
  const c = exportCanvas(); const jpg = type === 'jpg';
  if (jpg) { const x = c.getContext('2d')!; x.setTransform(1, 0, 0, 1, 0, 0); x.globalCompositeOperation = 'destination-over'; x.fillStyle = '#fff'; x.fillRect(0, 0, c.width, c.height); }
  return new Promise((res) => c.toBlob((b) => {
    if (!b) { res(t('저장에 실패했어요')); return; }
    keepInLibrary('save');
    saveBlob(b, `momentcut-${core.stamp()}.${jpg ? 'jpg' : 'png'}`).then((ok) => res(ok ? (core.IS_TOUCH ? t('공유 창에서 이미지 저장을 누르면 사진첩에 들어가요') : t('사진을 저장했어요')) : ''));
  }, jpg ? 'image/jpeg' : 'image/png', 0.93));
}
export async function copyImg(): Promise<string> {
  try {
    if (!W.ClipboardItem || !navigator.clipboard) throw new Error('no');
    const c = exportCanvas(); const blob = new Promise<Blob>((r) => c.toBlob((b) => r(b as Blob), 'image/png'));
    await navigator.clipboard.write([new W.ClipboardItem({ 'image/png': blob })]); keepInLibrary('copy');
    return t('사진을 복사했어요. 카톡이나 메시지에 붙여 넣어 보세요');
  } catch (e) { return t('이 브라우저에서는 복사가 안 돼요. 저장하기를 써 주세요'); }
}
export function printImg() {
  keepInLibrary('print'); const c = exportCanvas(); const im = document.createElement('img'); im.className = 'mc-print-img'; im.alt = '';
  im.onload = () => setTimeout(() => { window.print(); setTimeout(() => im.remove(), 1000); }, 50);
  im.src = c.toDataURL('image/png'); document.body.appendChild(im);
}
export async function saveRaw() {
  for (let i = 0; i < state.shots.length; i++) {
    await new Promise<void>((r) => state.shots[i].toBlob((b) => { if (b) download(b, `momentcut-raw-${i + 1}-${core.stamp()}.jpg`); r(); }, 'image/jpeg', 0.92));
    await core.sleep(350);
  }
}
export function saveVideo(): boolean {
  if (!state.videoBlob) return false; saveBlob(state.videoBlob, `momentcut-${core.stamp()}.${state.videoExt}`); return true;
}
/** The live app keeps every saved / copied / printed / QR-sent 4-cut in the on-device gallery (js/library.js captureNow,
 *  which it triggers from those buttons' clicks); here the actions call it directly, 0.7 s later like the live click hook. */
export function keepInLibrary(via: 'save' | 'qr' | 'copy' | 'print') {
  setTimeout(() => { try { const L = W.MC && W.MC.library; if (L && typeof L.captureNow === 'function') L.captureNow(via); } catch (e) { /* */ } }, 700);
}

/* ---------- QR + WebRTC (PeerJS), no server storage ---------- */
async function iceServers() {
  if (typeof W.MC.getIceServers === 'function') { try { const l = await W.MC.getIceServers(); if (Array.isArray(l) && l.length) return l; } catch (e) { console.warn('iceServers', e); } }
  return [{ urls: ['stun:stun.cloudflare.com:3478', 'stun:stun.l.google.com:19302'] }];
}
export async function makePeer() { await loadLib('peerjs.min.js'); return new W.Peer({ debug: 0, config: { iceServers: await iceServers(), iceCandidatePoolSize: 4 } }); }
export function receiveURL(id: string) { return core.appBase() + '?get=' + encodeURIComponent(id) + '&ed=' + state.edition; }
export async function drawQR(text: string, c: HTMLCanvasElement) {
  await loadLib('qrcode.js');
  const q = W.qrcode(0, 'M'); q.addData(text); q.make(); const n = q.getModuleCount(), x = c.getContext('2d')!, q4 = 4, cell = Math.floor(c.width / (n + q4 * 2)), off = Math.floor((c.width - cell * n) / 2);
  x.fillStyle = '#fff'; x.fillRect(0, 0, c.width, c.height); x.fillStyle = '#111';
  for (let r = 0; r < n; r++) for (let k = 0; k < n; k++) if (q.isDark(r, k)) x.fillRect(off + k * cell, off + r * cell, cell, cell);
}
export async function buildFiles() {
  const c = exportCanvas(); const photo = await new Promise<Blob | null>((r) => c.toBlob(r, 'image/png')); const st = core.stamp(); const files: { name: string; type: string; blob: Blob }[] = [];
  if (photo) files.push({ name: `momentcut-${st}.png`, type: 'image/png', blob: photo });
  if (state.videoBlob) files.push({ name: `momentcut-${st}.${state.videoExt}`, type: state.videoBlob.type, blob: state.videoBlob });
  for (const f of core.MC.hooks.files || []) {
    try { const x = await f(); if (x) [].concat(x).forEach((o: any) => { if (o && o.blob && o.name) files.push({ name: o.name, type: o.type || o.blob.type, blob: o.blob }); }); } catch (e) { console.warn('files hook', e); }
  }
  return files;
}
const share: { peer: any; id: string | null } = { peer: null, id: null };
/** Opens (or reuses) the sending peer, draws the QR into `canvas`; `status` gets each line to show. */
export async function openShare(canvas: HTMLCanvasElement, status: (s: string) => void) {
  keepInLibrary('qr');
  const sendTo = (conn: any) => {
    let alive = true; conn.on('close', () => { alive = false; });
    conn.on('open', async () => {
      try {
        status(t('핸드폰이 연결됐어요. 보내는 중…')); const files = await buildFiles();
        conn.send(JSON.stringify({ t: 'meta', files: files.map((f) => ({ name: f.name, type: f.type, size: f.blob.size })) }));
        const CH = 64000;
        for (const f of files) {
          const buf = await f.blob.arrayBuffer();
          for (let o = 0; o < buf.byteLength; o += CH) { if (!alive) return; while (conn.dataChannel && conn.dataChannel.bufferedAmount > 4e6) { await core.sleep(25); if (!alive) return; } conn.send(buf.slice(o, o + CH)); }
        }
        conn.send(JSON.stringify({ t: 'done' })); status(t('보냈어요 ✓ 다른 핸드폰도 QR을 찍으면 받을 수 있어요'));
      } catch (e) { console.warn(e); status(t('보내다가 끊겼어요. QR을 다시 찍어 주세요')); }
    });
  };
  try { await Promise.all([loadLib('peerjs.min.js'), loadLib('qrcode.js')]); } catch (e) { status(t('QR 기능을 불러오지 못했어요. 인터넷 연결을 확인해 주세요')); return; }
  if (share.peer && !share.peer.destroyed && share.id && !share.peer.disconnected) { await drawQR(receiveURL(share.id), canvas); status(t('QR을 찍어 주세요')); return; }
  if (share.peer && !share.peer.destroyed && share.peer.disconnected) { try { share.peer.reconnect(); status(t('다시 연결하는 중…')); return; } catch (e) { /* */ } }
  const x = canvas.getContext('2d')!; x.fillStyle = '#fff'; x.fillRect(0, 0, canvas.width, canvas.height); status(t('QR을 만드는 중…'));
  try {
    share.peer = await makePeer();
    share.peer.on('open', async (id: string) => { share.id = id; await drawQR(receiveURL(id), canvas); status(t('QR을 찍어 주세요')); });
    share.peer.on('connection', (conn: any) => sendTo(conn));
    share.peer.on('error', (e: any) => { console.warn(e); status(t('연결 서버에 닿지 못했어요. 잠시 뒤 다시 눌러 주세요')); try { share.peer.destroy(); } catch (_) { /* */ } share.peer = null; });
  } catch (e) { status(t('이 브라우저에서는 QR 받기를 쓸 수 없어요')); }
}

/* ---- phone side ---- */
export interface RecvFile { name: string; type: string; url: string; file: File }
export async function startReceive(id: string, ev: { status: (s: string, retry?: boolean) => void; progress: (p: number) => void; file: (f: RecvFile) => void }) {
  try { await loadLib('peerjs.min.js'); } catch (e) { ev.status(t('받기 기능을 불러오지 못했어요. 인터넷 연결을 확인하고 새로고침해 주세요.')); return; }
  let files: { name: string; type: string; size: number }[] = [], cur = 0, parts: any[] = [], curGot = 0, total = 0, got = 0, opened = false;
  const peer = await makePeer();
  const fail = (s: string) => ev.status(s, true);
  const slow = setTimeout(() => { if (!opened) fail(t('연결이 오래 걸려요. 컴퓨터의 QR 창이 열려 있는지 확인하고 다시 시도해 주세요.')); }, 25000);
  peer.on('error', (e: any) => { console.warn(e); fail(e && e.type === 'peer-unavailable' ? t('QR이 만료됐어요. 컴퓨터에서 QR을 다시 열고 찍어 주세요.') : t('연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.')); });
  peer.on('open', () => {
    const conn = peer.connect(id, { serialization: 'raw', reliable: true });
    conn.on('open', () => { opened = true; clearTimeout(slow); ev.status(t('받는 중…')); });
    conn.on('close', () => { if (cur < files.length) fail(t('연결이 끊겼어요. QR을 다시 찍어 주세요.')); });
    conn.on('data', (d: any) => {
      if (typeof d === 'string') {
        const m = JSON.parse(d);
        if (m.t === 'meta') { files = m.files; total = files.reduce((x, f) => x + f.size, 0); cur = 0; parts = []; curGot = 0; got = 0; }
        if (m.t === 'done') { ev.progress(1); ev.status(t('다 받았어요') + ' ' + core.ED[core.edOk(state.edition)].done + ' ' + t('아래 버튼으로 저장해 주세요')); }
        return;
      }
      const n = d.byteLength != null ? d.byteLength : (d.size || 0); parts.push(d); curGot += n; got += n; ev.progress(total ? got / total : 0);
      while (cur < files.length && curGot >= files[cur].size) {
        const f = files[cur]; const blob = new Blob(parts, { type: f.type });
        ev.file({ name: f.name, type: f.type, url: URL.createObjectURL(blob), file: new File([blob], f.name, { type: f.type }) });
        cur++; parts = []; curGot = 0;
      }
    });
  });
}
