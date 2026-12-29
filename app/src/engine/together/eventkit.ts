// 💐 행사 맞춤 + 🖼️ 행사 앨범 + 공유 앨범 (?album=) — port of js/eventkit.js. The frame drawing, the event types, the store
// sanitizer and the ZIP writer are copied verbatim (./legacy/eventkit-core.js, tools/extract-together.mjs); this file has the
// actions the live module's DOM handlers ran. Same storage ('momentcut:eventkit', MC.library owner 'ev:<id>') and the same
// Worker calls: MC.backend.invoke('album-create'|'album-delete'), POST /v1/album-upload?album=<id> (image/jpeg ≤ 600 KB,
// Bearer), POST /v1/album-view {albumId} (no token), GET /album/<id>/<photo>.jpg.
import { MC, ready, state, store, toast, t, navigate, currentRoute, requirePro, core, saveBlob, exportCanvas, appBase, query } from './common';
import * as K from './legacy/eventkit-core.js';
import { open as openEventMode, isOn as eventOn } from './event';
import { gal } from './guests';

export const { TYPES, typeOf, LAYOUTS, previewLayouts, buildCfg, overlayCanvas, fmtDate, fileSafe, clean, hexOr, zip, crc32, sanitizeEvent } = K;
const lib = () => K.lib();
const online = () => K.online();
const realUser = () => K.realUser();
const uid = () => Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
export const owner = (ev: any) => 'ev:' + ev.id;

/* ---------- store ---------- */
export const kit = store({ ...(K.load() as { events: any[]; active: string | null }), album: null as null | { ev: any; items: any[] }, upStatus: '', upDone: 0, upTotal: 0 });
export function save() {
  try { localStorage.setItem(K.KEY, JSON.stringify({ events: kit.events, active: kit.active })); kit.emit(); return true; }
  catch (e) { toast('저장 공간이 부족해서 행사 정보를 저장하지 못했어요'); return false; }
}
export const evById = (id: string) => kit.events.find((e: any) => e.id === id) || null;
export const activeEv = () => (kit.active ? evById(kit.active) : null);
export function setCollect(ev: any, on: boolean) {
  kit.events.forEach((e: any) => { if (e !== ev) e.collect = false; });
  ev.collect = !!on;
  kit.active = on ? ev.id : (kit.active === ev.id ? null : kit.active);
  save();
}
export const albumEv = () => activeEv() || kit.events[0] || null;
export function albumDesc() { const ev = albumEv(); if (!ev) return ''; return activeEv() ? t(`"${ev.name}" 사진을 모으고 있어요`) : t(`"${ev.name}" 사진을 모아 보고 내려받아요`); }
export function cardDesc() { return activeEv() ? t(`"${activeEv().name}" 앨범에 모으는 중이에요`) : t('행사 종류에 맞춘 로고·문구 프레임을 만들어요'); }

/** js/studio.js (MC._studio, the 프레임 area loads it: src/engine/frames/studio.ts) — frame store, images, compose hooks. */
export async function studioReady(): Promise<any> {
  if (MC()._studio) return MC()._studio;
  try { const m: any = await import('../frames/studio'); if (m && typeof m.ensureStudio === 'function') return await m.ensureStudio(); } catch (e) { console.warn('[eventkit] studio', e); }
  return MC()._studio || null;
}

/* ---------- 행사 맞춤 ---------- */
export function defaultSpec(type?: string) {
  const T = typeOf(type || 'wedding');
  return { type: T.id, name: '', date: '', phrase: t(T.phrases[0]), hashtag: '', monogram: '', logo: '', bg: T.bg, accent: T.accent };
}
export async function resizeLogo(file: File): Promise<string> {
  const S = await studioReady();
  if (S && typeof S.resizeLogo === 'function') return S.resizeLogo(file);
  const u = URL.createObjectURL(file);
  try {
    const im: any = await K.loadImage(u);
    const type = file.type === 'image/jpeg' ? 'image/jpeg' : 'image/png';
    let out = '';
    for (const max of [512, 384, 256]) {
      const s = Math.min(1, max / Math.max(im.width, im.height));
      const c = document.createElement('canvas'); c.width = Math.max(1, Math.round(im.width * s)); c.height = Math.max(1, Math.round(im.height * s));
      const x = c.getContext('2d')!; x.imageSmoothingQuality = 'high'; x.drawImage(im, 0, 0, c.width, c.height);
      out = c.toDataURL(type, 0.9); if (out.length < 900000) break;
    }
    if (!/^data:image\/(png|jpeg);base64,/.test(out)) throw new Error('encode');
    return out;
  } finally { URL.revokeObjectURL(u); }
}
/** Saves the frame (내 프레임, through MC._studio — the 프레임 area's studio port) with one frame picture per layout. */
export async function makeFrame(spec: any) {
  const S = await studioReady();
  if (!S || typeof S.addFrame !== 'function' || typeof S.putImage !== 'function' || typeof S.sanitizeCfg !== 'function') { toast('프레임 기능을 불러오지 못했어요'); return null; }
  const pre = buildCfg(spec, null); const overlay: Record<string, string> = {};
  for (const type of K.FRAME_LAYOUTS) {
    const c = overlayCanvas(type, spec, pre, 2);
    let data = ''; try { data = c.toDataURL('image/png'); } catch (e) { data = ''; }
    if (!/^data:image\/png;base64,/.test(data)) continue;
    const id = 'ov_' + uid().replace(/[^a-z0-9]/g, '');
    await S.putImage(id, data); overlay[type] = id;
  }
  const cfg = S.sanitizeCfg(buildCfg(spec, Object.keys(overlay).length ? overlay : null));
  if (!cfg) { toast('프레임을 만들지 못했어요'); return null; }
  const frame = { id: uid(), name: (spec.name || typeOf(spec.type).name).slice(0, 30), at: Date.now(), cfg };
  if (!S.addFrame(frame)) return null;
  return frame;
}
function findFrame(id: string) { const S = MC()._studio; try { return (S && S.loadFrames ? S.loadFrames() : []).find((f: any) => f.id === id) || null; } catch (e) { return null; } }
export async function createEvent(spec: any, o: { collect: boolean; lock: boolean }) {
  const frame = await makeFrame(spec);
  if (!frame) return null;
  const ev = sanitizeEvent({ id: uid().replace(/[^a-z0-9]/g, ''), type: spec.type, name: spec.name, date: spec.date, phrase: spec.phrase, hashtag: spec.hashtag,
    monogram: spec.monogram, bg: spec.bg, accent: spec.accent, frameId: frame.id, createdAt: Date.now(), collect: false });
  kit.events.unshift(ev);
  while (kit.events.length > K.MAX_EVENTS) kit.events.pop();
  if (o && o.collect) setCollect(ev, true); else save();
  toast(t(`"${ev.name}" 프레임을 만들었어요. 내 프레임에도 있어요`));
  if (o && o.lock) await useFrame(ev, true);
  return ev;
}
export async function useFrame(ev: any, lock: boolean) {
  const S = await studioReady(), fr = findFrame(ev.frameId);
  if (!fr || !S || typeof S.applyFrame !== 'function') { toast('이 행사 프레임을 찾지 못했어요. 내 프레임에서 지웠다면 새로 만들어 주세요'); return; }
  await S.applyFrame(fr);
  navigate('/frame');
  if (lock) {
    if (eventOn()) { toast('행사 모드가 이미 켜져 있어요'); return; }
    await openEventMode({ lock: true });   // "지금 프레임으로 고정해요" ticked
  }
}
export async function removeEvent(ev: any) {
  const L = lib(); let n = 0;
  if (L) { try { n = (await L.list(owner(ev))).length; } catch (e) { n = 0; } }
  const msg = t(`"${ev.name}" 행사를 지울까요?`) + (n ? ' ' + t(`이 기기의 행사 앨범 사진 ${n}장도 함께 지워져요.`) : '') + (ev.album ? ' ' + t('온라인 앨범은 그대로 있어요 (앨범 화면에서 지울 수 있어요).') : '') + ' ' + t('프레임은 내 프레임에 남아요.');
  if (!K.confirmAsk(msg)) return;
  if (L && n) { try { await L.clear({ owner: owner(ev) }); } catch (e) { /* ignore */ } }
  kit.events = kit.events.filter((e: any) => e !== ev);
  if (kit.active === ev.id) kit.active = null;
  save(); toast('행사를 지웠어요');
}
export function countOf(ev: any): Promise<number> { const L = lib(); return L ? L.list(owner(ev)).then((x: any[]) => x.length).catch(() => 0) : Promise.resolve(0); }

/* ---------- 행사 앨범 (host) ---------- */
export async function openAlbum(id?: string) {
  const ev = (id && evById(id)) || activeEv() || kit.events[0];
  if (!ev) { navigate('/eventkit'); return; }
  kit.album = { ev, items: [] }; kit.emit();
  navigate('/evalbum');
  await reloadAlbum();
}
export async function reloadAlbum() {
  if (!kit.album) return; const L = lib();
  kit.album.items = L ? await L.list(owner(kit.album.ev)).catch(() => []) : [];
  const ev = kit.album.ev; kit.upTotal = kit.album.items.length; kit.upDone = kit.album.items.filter((it: any) => ev.uploaded[it.id]).length;
  kit.emit();
}
export async function getBlob(id: string): Promise<Blob | null> { const L = lib(); try { const r = await L.get(id); return (r && r.blob) || null; } catch (e) { return null; } }
export async function removePhoto(id: string) { if (!K.confirmAsk(t('이 사진을 행사 앨범에서 지울까요?'))) return false; await lib().remove([id]); toast('지웠어요'); reloadAlbum(); return true; }
export async function saveZipHost(setLabel: (s: string | null) => void) {
  const a = kit.album; const L = lib(); if (!a || !L) return;
  const items = a.items.slice().reverse(); if (!items.length) return;
  setLabel(t('묶는 중…'));
  try {
    const files = [];
    for (let i = 0; i < items.length; i++) {
      const r = await L.get(items[i].id).catch(() => null); if (!r || !r.blob) continue;
      const ext = r.blob.type === 'image/png' ? 'png' : 'jpg';
      files.push({ name: `${fileSafe(a.ev.name)}-${String(i + 1).padStart(3, '0')}.${ext}`, data: r.blob, date: new Date(items[i].ts || Date.now()) });
    }
    const z = await zip(files);
    await saveBlob(z, `${fileSafe(a.ev.name)}-앨범-${files.length}장.zip`);
    toast(t(`${files.length}장을 ZIP으로 묶었어요`));
  } catch (e) { console.warn('[eventkit] zip', e); toast('ZIP을 만들지 못했어요. 저장 공간을 확인해 주세요'); }
  finally { setLabel(null); }
}
/* ---- online album (host) ---- */
const ERR: Record<string, string> = {
  rate_limited: '요청이 너무 많아요. 잠시 뒤 다시 해 주세요.', daily_limit: '오늘 올릴 수 있는 양을 다 썼어요. 내일 다시 올려 주세요.',
  storage_full: '온라인 앨범 저장 공간이 가득 찼어요.', album_full: '이 앨범에 올릴 수 있는 사진 수를 다 채웠어요.',
  too_many_albums: '온라인 앨범은 10개까지 만들 수 있어요. 안 쓰는 앨범을 지워 주세요.', account_required: '로그인한 계정으로만 온라인 앨범을 만들 수 있어요.',
  not_configured: '온라인 앨범은 아직 준비 중이에요.', not_found: '온라인 앨범을 찾지 못했어요. 기간이 지나 지워졌을 수 있어요.', expired: '온라인 앨범 기간이 끝났어요.',
  network: '서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.', timeout: '서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.', too_large: '사진이 너무 커요.',
};
export const errText = (e: any) => ERR[(e && e.code) || ''] || '잠시 뒤 다시 해 주세요.';
export const isOnline = online, isReal = realUser;
export function albumUrl(ev: any) {
  if (!ev.album) return '';
  if (ev.album.viewUrl) return ev.album.viewUrl;
  let base = ''; try { base = appBase(); } catch (e) { base = ''; }
  return /^https:\/\//.test(base) ? base.split('?')[0].split('#')[0] + '?album=' + ev.album.id : '';
}
export async function createOnline(ev: any): Promise<string> {
  if (!(await requirePro('album'))) return '';
  try {
    const r = await MC().backend.invoke('album-create', { title: ev.name, eventType: ev.type, date: ev.date, phrase: ev.phrase });
    if (!r || !K.ALBUM_RE.test(r.albumId || '')) throw Object.assign(new Error('bad'), { code: 'server' });
    ev.album = { id: r.albumId, expiresAt: +r.expiresAt || 0, viewUrl: typeof r.viewUrl === 'string' && /^https:\/\//.test(r.viewUrl) ? r.viewUrl : '' };
    ev.uploaded = {}; save();
    toast('온라인 앨범을 만들었어요. 사진을 올릴게요');
    reloadAlbum().then(() => uploadPending(ev));
    return '';
  } catch (e) { return errText(e); }
}
async function toJpeg(blob: Blob) {
  if (blob.type === 'image/jpeg' && blob.size <= K.UPLOAD_MAX) return blob;
  const im: any = await K.blobImage(blob);
  try {
    let scale = Math.min(1, 2400 / Math.max(im.width, im.height)), q = 0.9, out: Blob | null = null;
    for (let i = 0; i < 8; i++) {
      const c = document.createElement('canvas'); c.width = Math.max(1, Math.round(im.width * scale)); c.height = Math.max(1, Math.round(im.height * scale));
      const x = c.getContext('2d')!; x.fillStyle = '#fff'; x.fillRect(0, 0, c.width, c.height); x.drawImage(im, 0, 0, c.width, c.height);
      out = await K.blobOf(c, 'image/jpeg', q);
      if (out && out.size <= K.UPLOAD_MAX) return out;
      if (q > 0.72) q -= 0.08; else scale *= 0.82;
    }
    throw Object.assign(new Error('too large'), { code: 'too_large' });
  } finally { try { im.close && im.close(); } catch (e) { /* ignore */ } }
}
let uploading: any = null;
export async function uploadPending(ev: any, manual?: boolean) {
  if (!online() || !realUser() || !ev.album) return;
  if (uploading) { uploading.again = true; return; }
  uploading = { again: false };
  const L = lib();
  try {
    do {
      uploading.again = false;
      const items = L ? (await L.list(owner(ev)).catch(() => [])).reverse() : [];
      const todo = items.filter((it: any) => !ev.uploaded[it.id]);
      for (const it of todo) {
        if (!ev.album) return;
        const r = await L.get(it.id).catch(() => null); if (!r || !r.blob) continue;
        const jpg = await toJpeg(r.blob);
        const res = await postPhoto(ev.album.id, jpg);
        ev.uploaded[it.id] = res.photoId; save();
        kit.upTotal = items.length; kit.upDone = items.filter((x: any) => ev.uploaded[x.id]).length; kit.emit();
      }
    } while (uploading.again);
    if (manual) toast('모두 올렸어요');
  } catch (e: any) {
    console.warn('[eventkit] upload', e && e.code);
    if (e && e.code === 'not_found') { ev.album = null; ev.uploaded = {}; save(); }
    toast(errText(e));
  } finally {
    uploading = null;
    if (kit.album && kit.album.ev === ev && currentRoute() === '/evalbum') reloadAlbum();
  }
}
async function postPhoto(albumId: string, blob: Blob) {
  const b = MC().backend; const s = await b.session();
  const ctl = typeof AbortController === 'function' ? new AbortController() : null;
  const tm = ctl ? setTimeout(() => ctl.abort(), 30000) : 0;
  let res: Response;
  try { res = await window.fetch(b.apiBase + '/v1/album-upload?album=' + encodeURIComponent(albumId), { method: 'POST', headers: { Authorization: 'Bearer ' + s.access_token, 'Content-Type': 'image/jpeg' }, body: blob, signal: ctl ? ctl.signal : undefined }); }
  catch (e: any) { throw Object.assign(new Error('network'), { code: e && e.name === 'AbortError' ? 'timeout' : 'network' }); }
  finally { if (tm) clearTimeout(tm); }
  let j: any = null; try { j = await res.json(); } catch (e) { j = null; }
  if (!res.ok || !j || !/^[A-Za-z0-9_-]{16}$/.test(j.photoId || '')) throw Object.assign(new Error('upload'), { code: (j && j.error) || (res.status === 429 ? 'rate_limited' : 'server') });
  return j;
}
export async function deleteOnline(ev: any) {
  if (!ev.album) return;
  if (!K.confirmAsk(t('온라인 앨범을 지울까요? 링크로는 더 이상 볼 수 없어요. 이 기기의 사진은 그대로 있어요.'))) return;
  try { await MC().backend.invoke('album-delete', { albumId: ev.album.id }); }
  catch (e: any) { if (!(e && e.code === 'not_found')) { toast(errText(e)); return; } }
  ev.album = null; ev.uploaded = {}; save(); toast('온라인 앨범을 지웠어요'); reloadAlbum();
}

/* ---------- 공유 앨범 (guest, ?album=<id>) ---------- */
export type GuestAlbum = { state: 'loading' } | { state: 'calm'; text: string; sub?: string | null } | { state: 'ok'; title: string; sub: string; photos: any[]; expiresAt: number; base: string; id: string };
export const shared = store({ view: { state: 'loading' } as GuestAlbum });
export async function openShared(id: string) {
  document.body.classList.add('mcek-guest');
  const calm = (text: string, sub?: string | null) => { shared.view = { state: 'calm', text, sub }; shared.emit(); };
  await ready();
  if (!online()) { calm('이 앨범은 지금 열 수 없어요.', '앨범을 만든 분께 사진을 받아 주세요.'); return; }
  shared.view = { state: 'loading' }; shared.emit();
  let data: any;
  try {
    const ctl = typeof AbortController === 'function' ? new AbortController() : null;
    const tm = ctl ? setTimeout(() => ctl.abort(), 15000) : 0;
    const res = await window.fetch(MC().backend.apiBase + '/v1/album-view', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ albumId: id }), signal: ctl ? ctl.signal : undefined });
    if (tm) clearTimeout(tm);
    data = await res.json().catch(() => null);
    if (!res.ok) { calm(res.status === 404 ? '앨범을 찾지 못했어요.' : res.status === 429 ? '잠시 뒤 다시 열어 주세요.' : '앨범을 불러오지 못했어요.', res.status === 404 ? '링크가 맞는지, 기간이 지나지 않았는지 확인해 주세요.' : null); return; }
  } catch (e) { calm('앨범을 불러오지 못했어요.', '인터넷 연결을 확인하고 다시 열어 주세요.'); return; }
  const A = data && data.album, photos = (data && Array.isArray(data.photos) ? data.photos : []).filter((p: any) => p && /^[A-Za-z0-9_-]{16}$/.test(p.id || ''));
  if (!A) { calm('앨범을 불러오지 못했어요.'); return; }
  const title = clean(A.title, 40) || t('공유 앨범');
  try { document.title = title + ' · Moment Cut'; } catch (e) { /* ignore */ }
  const sub = [t(typeOf(A.eventType).name), fmtDate(A.date), clean(A.phrase, 60), t(`사진 ${photos.length}장`)].filter(Boolean).join(' · ');
  shared.view = { state: 'ok', title, sub, photos, expiresAt: +A.expiresAt || 0, base: MC().backend.apiBase, id }; shared.emit();
}
export const sharedUrl = (v: any, p: any) => v.base + '/album/' + v.id + '/' + p.id + '.jpg';
export async function fetchShared(v: any, p: any) { const r = await window.fetch(sharedUrl(v, p)); if (!r.ok) throw new Error('http ' + r.status); return r.blob(); }
export async function zipShared(setLabel: (s: string | null) => void) {
  const v: any = shared.view; if (v.state !== 'ok') return;
  try {
    const files = []; const list = v.photos.slice().reverse();
    for (let i = 0; i < list.length; i++) {
      setLabel(t(`받는 중… ${i + 1}/${list.length}`));
      try { files.push({ name: `${fileSafe(v.title)}-${String(i + 1).padStart(3, '0')}.jpg`, data: await fetchShared(v, list[i]), date: new Date(list[i].ts || Date.now()) }); } catch (e) { /* skip one */ }
    }
    if (!files.length) throw new Error('none');
    await saveBlob(await zip(files), `${fileSafe(v.title)}-${files.length}장.zip`);
    if (files.length < list.length) toast(t(`${list.length - files.length}장은 받지 못했어요`));
  } catch (e) { toast('사진을 받지 못했어요. 인터넷 연결을 확인해 주세요'); }
  finally { setLabel(null); }
}

/* ---------- collecting the event's 4-cuts ---------- */
const shotIds = new WeakMap<object, number>(); let shotN = 0;
const sid = (c: any) => { if (!c || typeof c !== 'object') return 0; if (!shotIds.has(c)) shotIds.set(c, ++shotN); return shotIds.get(c)!; };
const sessions = new Map<string, { id: string; sig: string }>();
let capT: any = null, capBusy = false, capAgain = false;
export function collecting() {
  const ev = activeEv();
  if (!ev || !ev.collect || !lib()) return null;
  const q = query(); if (q.has('get') || q.has('join') || q.has('album')) return null;
  if (document.body.classList.contains('mc-framegen')) return null;
  const st = state;
  if (!st || !Array.isArray(st.selected) || st.selected.length !== K.nPhotos() || !st.selected.every((i: number) => st.shots && st.shots[i])) return null;
  return ev;
}
function sigNow() { try { return JSON.stringify([state.cfg, state.stickers, state.edition, !!state.bgImg]); } catch (e) { return String(Date.now()); } }
function scheduleCapture(ms: number) { clearTimeout(capT); capT = setTimeout(captureNow, ms); }
export async function captureNow() {
  const ev = collecting(); if (!ev) return null;
  if (capBusy) { capAgain = true; return null; }
  const st = state;
  const key = ev.id + '|' + st.selected.map((i: number) => sid(st.shots[i])).join(',');
  const sig = sigNow(), prev = sessions.get(key);
  if (prev && prev.sig === sig) return null;
  capBusy = true;
  try {
    let c: HTMLCanvasElement; try { c = exportCanvas(); } catch (e) { return null; }
    try { const x = c.getContext('2d')!; x.setTransform(1, 0, 0, 1, 0, 0); x.globalCompositeOperation = 'destination-over'; x.fillStyle = '#fff'; x.fillRect(0, 0, c.width, c.height); x.globalCompositeOperation = 'source-over'; } catch (e) { /* ignore */ }
    const blob = await K.blobOf(c, 'image/jpeg', 0.9); if (!blob) return null;
    const thumb = await K.thumbOf(c, c.width, c.height);
    const item = await lib().add(blob, { owner: owner(ev), w: c.width, h: c.height, thumb, layout: st.cfg.layout, edition: st.edition, via: 'event' });
    sessions.set(key, { id: item.id, sig });
    if (prev && prev.id) { try { await lib().remove([prev.id]); } catch (e) { /* ignore */ } if (ev.uploaded[prev.id]) delete ev.uploaded[prev.id]; }
    afterAdd(ev);
    return item;
  } catch (e: any) {
    if (e && e.name === 'LibraryFull') toast('보관함이 가득 차서 행사 앨범에 담지 못했어요. 갤러리에서 안 쓰는 사진을 지워 주세요');
    else if (e && e.name === 'QuotaExceededError') toast('기기 저장 공간이 부족해서 행사 앨범에 담지 못했어요');
    else console.warn('[eventkit] capture', e);
    return null;
  } finally { capBusy = false; if (capAgain) { capAgain = false; scheduleCapture(300); } }
}
let afterT: any = null;
function afterAdd(ev: any) {
  kit.emit(); clearTimeout(afterT);
  afterT = setTimeout(() => { if (kit.album && kit.album.ev === ev && currentRoute() === '/evalbum') reloadAlbum(); if (ev.album && ev.autoUpload) uploadPending(ev); }, 400);
}
const seenGuest = new WeakSet<object>();
async function pollGuests() {
  const ev = activeEv(); if (!ev || !ev.collect || !lib()) return;
  for (const p of gal.photos) {
    if (!p || !p.blob || seenGuest.has(p)) continue;
    seenGuest.add(p);
    try {
      let meta: any = { owner: owner(ev), via: 'guest', edition: state.edition };
      const im: any = await Promise.race([K.blobImage(p.blob).catch(() => null), new Promise((r) => setTimeout(() => r(null), 8000))]);
      if (!im || !im.width) continue;
      meta = Object.assign(meta, { w: im.width, h: im.height, thumb: await K.thumbOf(im, im.width, im.height) });
      try { im.close && im.close(); } catch (e) { /* ignore */ }
      await lib().add(p.blob, meta); afterAdd(ev);
    } catch (e: any) { if (e && e.name === 'LibraryFull') { toast('보관함이 가득 차서 손님 사진을 행사 앨범에 담지 못했어요'); return; } }
  }
}
let wired = false;
export function wireCapture() {
  if (wired) return; wired = true;
  core.MC.hooks.onEditor.push(() => { if (collecting()) scheduleCapture(1200); });
  document.addEventListener('click', (e) => {
    const b = e.target && (e.target as HTMLElement).closest ? (e.target as HTMLElement).closest('button') : null;
    if (b && currentRoute() === '/edit' && /저장|복사|인쇄|QR|영상|Save|Copy|Print|Video/i.test(b.textContent || '') && collecting()) scheduleCapture(700);
  }, true);
  const idle = () => { if (currentRoute() === '/edit' && collecting()) scheduleCapture(2500); };
  ['pointerup', 'keyup', 'change'].forEach((ty) => document.addEventListener(ty, idle, { capture: true, passive: true }));
  core.MC.hooks.onShow.push((id: string) => { if (id !== 's-edit') clearTimeout(capT); if (id === 's-intro' || id === 's-together') kit.emit(); });
  setInterval(pollGuests, 2000);
}
export const _t = { buildCfg, overlayCanvas, makeFrame, createEvent, captureNow, collecting, sanitizeEvent, crc32, zip, toJpeg, uploadPending, setCollect, TYPES, sessions, reload: () => { const l = K.load(); kit.events = l.events; kit.active = l.active; kit.emit(); } };
