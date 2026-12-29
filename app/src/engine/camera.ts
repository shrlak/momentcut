// Camera, shooting sequence and the session video — ports of index.html "camera" and "video recording" without the DOM.
// The screen passes its <video> element and gets the countdown / label / flash through `live` + bump().
import * as core from './legacy/core.js';
import { bump, state } from './store';
import { t } from './i18n';

/** What the camera screen shows: countdown text, the line under it, flash pulses. */
export const live = { count: '', countSmall: false, label: '', flash: 0, video: null as HTMLVideoElement | null, error: '', shotNo: 1 };
const rec: { mr: MediaRecorder | null; chunks: Blob[]; raf: number; flash: number; mime: string } = { mr: null, chunks: [], raf: 0, flash: 0, mime: '' };

export function demoStream(): MediaStream {
  const c = document.createElement('canvas'); c.width = 1280; c.height = 960; const x = c.getContext('2d')!; const t0 = performance.now();
  (function draw() {
    const tt = (performance.now() - t0) / 1000; const g = x.createLinearGradient(0, 0, 1280, 960);
    g.addColorStop(0, `hsl(${(tt * 20) % 360},55%,55%)`); g.addColorStop(1, `hsl(${(tt * 20 + 120) % 360},55%,40%)`);
    x.fillStyle = g; x.fillRect(0, 0, 1280, 960); x.font = '300px serif'; x.textAlign = 'center'; x.textBaseline = 'middle';
    x.fillText(core.ED[core.edOk(state.edition)].demo, 640 + Math.sin(tt * 1.5) * 180, 500 + Math.cos(tt * 2) * 40);
    x.fillStyle = 'rgba(255,255,255,.9)'; x.font = '48px sans-serif'; x.fillText('DEMO CAMERA  ' + new Date().toLocaleTimeString(), 640, 860);
    if (state.demo) requestAnimationFrame(draw);
  })();
  return (c as any).captureStream(30);
}

export async function listCams(): Promise<{ id: string; label: string }[]> {
  try {
    const devs = (await navigator.mediaDevices.enumerateDevices()).filter((d) => d.kind === 'videoinput');
    return devs.map((d, i) => ({ id: d.deviceId, label: d.label || t('카메라') + ' ' + (i + 1) }));
  } catch (e) { return []; }
}
export function currentDeviceId(): string {
  const tr = state.stream && state.stream.getVideoTracks()[0];
  return (tr && tr.getSettings && tr.getSettings().deviceId) || '';
}

/** Opens the camera (or the demo camera). Resolves '' on success, or the message to show. */
export async function openCamera(demo: boolean, deviceId?: string): Promise<string> {
  try {
    stopCamera();
    if (demo) { state.demo = true; state.stream = demoStream(); }
    else {
      if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) throw Object.assign(new Error('nosupport'), { name: 'NoSupport' });
      const v: MediaTrackConstraints = { width: { ideal: 1280 }, height: { ideal: 960 }, aspectRatio: { ideal: 4 / 3 } };
      if (deviceId) v.deviceId = { exact: deviceId }; else v.facingMode = 'user';
      state.stream = await navigator.mediaDevices.getUserMedia({ video: v, audio: false }); state.demo = false;
    }
    if (state.retake < 0 && !state.shots.length) resetShots();
    bump(); return '';
  } catch (e: any) {
    console.warn(e); const n = e && e.name;
    return n === 'NotAllowedError' ? t('카메라 권한이 막혀 있어요. 주소창의 카메라 아이콘에서 허용한 뒤 다시 시도해 주세요.')
      : n === 'NotFoundError' ? t('연결된 카메라를 찾지 못했어요.')
      : n === 'NotReadableError' ? t('다른 앱이 카메라를 쓰고 있어요. 그 앱을 닫고 다시 시도해 주세요.')
      : (location.protocol === 'file:' ? t('파일로 열면 카메라를 쓸 수 없어요. 웹 주소(https)로 열어 주세요.') : t('카메라를 켜지 못했어요.'));
  }
}
export function stopCamera() { if (state.stream) { state.stream.getTracks().forEach((tr) => tr.stop()); state.stream = null; } state.demo = false; }
export function resetShots() {
  state.videoBlob = null; state.shots = []; state.selected = []; state.retake = -1; core.filterCache.clear();
  idleLabel(); core.runHooks('onReset'); bump();
}
export function idleLabel() { live.label = state.retake >= 0 ? t('{0}번 컷을 다시 찍어요', { 0: state.retake + 1 }) : t('준비되면 촬영 버튼을 눌러요'); }

export function captureVideo(v: HTMLVideoElement): HTMLCanvasElement {
  const vw = v.videoWidth || 1280, vh = v.videoHeight || 960; let sw = vw, sh = vw * 3 / 4; if (sh > vh) { sh = vh; sw = vh * 4 / 3; }
  const w = Math.round(Math.min(sw, 1600)), h = Math.round(w * 3 / 4), c = document.createElement('canvas'); c.width = w; c.height = h; const x = c.getContext('2d')!;
  if (state.mirror) { x.translate(w, 0); x.scale(-1, 1); } x.drawImage(v, (vw - sw) / 2, (vh - sh) / 2, sw, sh, 0, 0, w, h); return c;
}
function capture(): HTMLCanvasElement {
  if (core.MC.hooks.capture) { try { const hc = core.MC.hooks.capture(); if (hc) return hc; } catch (e) { console.warn(e); } }
  return captureVideo(live.video!);
}

async function countdown() {
  if (state.timer === 0) {
    live.countSmall = true; live.count = core.IS_TOUCH ? t('화면을 눌러 찍어요') : t('화면을 누르거나 Space'); bump();
    await new Promise<void>((r) => { state.manualResolve = r; }); state.manualResolve = null; live.countSmall = false; live.count = ''; bump(); return;
  }
  for (let s = state.timer; s >= 1; s--) { if (!state.shooting) break; live.count = String(s); bump(); core.beep(s === 1 ? 1320 : 880); await core.sleep(1000); }
  live.count = ''; bump();
}
function flash() { core.shutter(); rec.flash = 1; live.flash++; bump(); }

/** 8 (10, 12) shots in a row; resolves true when the session finished (then go to the select screen). */
export async function shootAll(): Promise<boolean> {
  if (state.shooting) return false; core.ac();
  if (state.retake >= 0) return shootOne(state.retake);
  state.shooting = true; resetShots(); state.shooting = true; startRec(); live.label = t('촬영 중…'); bump();
  const NS = core.shotCount();
  for (let i = 0; i < NS; i++) {
    live.shotNo = i + 1; live.label = `${i + 1} / ${NS}`; bump(); await countdown(); if (!state.shooting) return false;
    flash(); state.shots.push(capture()); core.runHooks('afterShot', state.shots.length - 1, state.shots[state.shots.length - 1]); bump();
    await core.sleep(state.timer === 0 ? 250 : 700); if (!state.shooting) return false;
  }
  state.shooting = false; live.label = t('촬영 끝!'); bump(); await core.sleep(500); await stopRec(true); return true;
}
async function shootOne(i: number): Promise<boolean> {
  state.shooting = true; live.shotNo = i + 1; live.label = t('{0}번 컷', { 0: i + 1 }); bump();
  await countdown(); if (!state.shooting) return false; flash(); state.shots[i] = capture(); core.runHooks('afterShot', i, state.shots[i]); core.clearCacheFor(i); bump();
  await core.sleep(500); state.shooting = false; state.retake = -1; bump(); return true;
}
export function cancelShooting() {
  if (state.shooting && state.retake < 0) stopRec(false);
  state.shooting = false; if (state.manualResolve) state.manualResolve(); live.count = ''; live.countSmall = false; bump();
}
/** The shutter button (live #shootBtn click): starts the session, or the one retake; then the select screen.
 *  Used by the camera screen, 동작 셔터 (js/gesture.js) and remote shutters (MC.camPress). */
export async function pressShutter(): Promise<boolean> {
  if (state.shooting || live.error) return false;
  const done = await shootAll();
  if (done) nav('/select'); else idleLabel();
  bump(); return done;
}
export const canPress = () => !state.shooting && !live.error;
let nav: (to: string) => void = () => {};
export function setCamNavigator(n: (to: string) => void) { nav = n; }
/** Tap on the stage / Space in manual mode. */
export function manualShot() { if (state.manualResolve) { state.manualResolve(); return true; } return false; }

/* ---------- session video (same canvas, size, overlay text and codecs as the live app) ---------- */
function pickMime() {
  const list = ['video/mp4;codecs=avc1.42E01E,mp4a.40.2', 'video/mp4;codecs=avc1,mp4a', 'video/mp4', 'video/webm;codecs=vp9,opus', 'video/webm;codecs=vp8,opus', 'video/webm'];
  for (const m of list) { try { if (MediaRecorder.isTypeSupported(m)) return m; } catch (e) { /* */ } } return '';
}
export function startRec() {
  stopRec(false); if (!(window as any).MediaRecorder || !live.video) return; const v = live.video;
  const c = document.createElement('canvas'); c.width = 720; c.height = 540; const x = c.getContext('2d')!;
  const fcss = () => (core.FILTERS.find((f: any) => f.id === state.cfg.filter) || core.FILTERS[0]).css;
  const draw = () => {
    const vw = v.videoWidth || 1280, vh = v.videoHeight || 960, r = Math.max(720 / vw, 540 / vh), w = vw * r, h = vh * r;
    x.save(); x.fillStyle = '#000'; x.fillRect(0, 0, 720, 540); if (state.mirror) { x.translate(720, 0); x.scale(-1, 1); }
    try { x.filter = fcss(); } catch (e) { /* */ }
    const rs = core.MC.hooks.recSource && core.MC.hooks.recSource();
    if (rs) { x.restore(); x.save(); try { x.filter = fcss(); } catch (e) { /* */ } try { x.drawImage(rs, 0, 0, 720, 540); } catch (e) { /* */ } }
    else { try { x.drawImage(v, (720 - w) / 2, (540 - h) / 2, w, h); } catch (e) { /* */ } }
    x.restore(); x.filter = 'none';
    const cnt = live.count; if (cnt && cnt.length <= 2) { x.save(); x.font = "bold 170px 'Jua', sans-serif"; x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillStyle = '#fff'; x.shadowColor = 'rgba(0,0,0,.5)'; x.shadowBlur = 24; x.fillText(cnt, 360, 280); x.restore(); }
    x.save(); x.font = "16px 'Jua', sans-serif"; x.fillStyle = 'rgba(255,255,255,.85)'; x.fillText(live.label, 18, 32);
    if (!(core.MC.billing && core.MC.billing.noMark && core.MC.billing.noMark())) { x.textAlign = 'right'; x.font = "italic 700 22px 'Playfair Display', serif"; x.fillText(core.ED[state.edition].logo, 702, 522); }
    x.restore();
    if (rec.flash > 0) { x.fillStyle = `rgba(255,255,255,${rec.flash})`; x.fillRect(0, 0, 720, 540); rec.flash = Math.max(0, rec.flash - 0.08); }
    rec.raf = requestAnimationFrame(draw);
  };
  draw();
  try {
    const tracks: MediaStreamTrack[] = [...(c as any).captureStream(30).getVideoTracks()]; if (core.music.dest) tracks.push(...core.music.dest.stream.getAudioTracks());
    rec.mime = pickMime(); rec.chunks = [];
    rec.mr = new MediaRecorder(new MediaStream(tracks), rec.mime ? { mimeType: rec.mime, videoBitsPerSecond: 2500000 } : {});
    rec.mr.ondataavailable = (e) => { if (e.data && e.data.size) rec.chunks.push(e.data); }; rec.mr.start(1000);
  } catch (e) { console.warn('rec', e); cancelAnimationFrame(rec.raf); rec.mr = null; }
}
export function stopRec(keep: boolean): Promise<void> {
  return new Promise((res) => {
    cancelAnimationFrame(rec.raf); const mr = rec.mr; rec.mr = null; if (!mr || mr.state === 'inactive') { res(); return; }
    mr.onstop = () => {
      if (keep && rec.chunks.length) { const type = (mr.mimeType || rec.mime || 'video/webm').split(';')[0]; state.videoBlob = new Blob(rec.chunks, { type }); state.videoExt = type.includes('mp4') ? 'mp4' : 'webm'; }
      rec.chunks = []; res();
    };
    try { mr.stop(); } catch (e) { res(); }
  });
}
