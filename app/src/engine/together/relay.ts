// 릴레이 네컷 — port of js/relay.js without the DOM. Same Worker routes and bodies (server/src/relay.js):
//   POST /v1/relay-create {title, cfg, multi} (auth) · relay-view {relayId} · relay-mine {} (auth) · relay-manage {relayId, action[, slot]} (auth)
//   POST /v1/relay-cut?relay=<id>&slot=<n>[&name=] (raw image/jpeg ≤ 400 KB, auth) · GET /relay/<id>/<cut>.jpg
// Same localStorage key 'momentcut:relay:v1' ({name, known:[{id,title,host,ts}]}) and the same link (<public site>?relay=<id>).
import { MC, ready, state, store, toast, t, navigate, publicBase, requirePro, saveBlob, core, bump, Cam, onRoute } from './common';
import { setEdition } from '../index';

export const ID_RE = /^[A-Za-z0-9_-]{22}$/, CID_RE = /^[A-Za-z0-9_-]{16}$/;
const KEY = 'momentcut:relay:v1';
export const MAX_KB = 400, TRIES = 3;
export const TICK = { ms: 1000 };
const LAYOUT_N: Record<string, number> = { strip: 4, wide: 4, square: 4, grid6: 6, grid6w: 6, grid9: 9 };
export const nOf = (cfg: any) => { try { return core.photoCount(cfg.layout) || 4; } catch (e) { return LAYOUT_N[cfg && cfg.layout] || 4; } };
export const dateKo = (tm: number) => { try { const d = new Date(tm); return (d.getMonth() + 1) + '월 ' + d.getDate() + '일'; } catch (e) { return ''; } };
export const clean = (v: any, n: number) => String(v || '').replace(/[\x00-\x1f\x7f<>]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, n);
const B = () => { const b = MC().backend; return b && b.configured && b.apiBase ? b : null; };
export const isConfigured = () => !!B();
export const linkOf = (id: string) => publicBase() + '?relay=' + id;

/* ---------- local list ---------- */
export const local = { name: '', known: [] as { id: string; title: string; host: boolean; ts: number }[] };
try { Object.assign(local, JSON.parse(localStorage.getItem(KEY) || '{}')); } catch (e) { /* ignore */ }
if (!Array.isArray(local.known)) local.known = [];
export const saveLocal = () => { try { localStorage.setItem(KEY, JSON.stringify(local)); } catch (e) { /* ignore */ } };
function remember(id: string, title: string, host: boolean) {
  const old = local.known.find((k) => k.id === id);
  if (old) { old.title = title || old.title; old.host = old.host || !!host; old.ts = Date.now(); }
  else local.known.unshift({ id, title: title || '', host: !!host, ts: Date.now() });
  local.known = local.known.slice(0, 30); saveLocal();
}
function forget(id: string) { local.known = local.known.filter((k) => k.id !== id); saveLocal(); }

// A frame that travels: no device-only pictures (내 프레임 frame images live in this device's IndexedDB).
export function portable(cfg: any) {
  let c: any = {}; try { c = JSON.parse(JSON.stringify(cfg || {})); } catch (e) { c = {}; }
  delete c.overlay;
  if (c.logo && !(typeof c.logo.src === 'string' && c.logo.src.length <= 40000)) delete c.logo;
  if (!LAYOUT_N[c.layout]) c.layout = 'strip';
  c.edition = c.edition || state.edition || 'xmas';
  return c;
}
export const lostParts = (cfg: any) => !!(cfg && (cfg.overlay || (cfg.logo && !(typeof cfg.logo.src === 'string' && cfg.logo.src.length <= 40000))));

/* ---------- server ---------- */
class RelayError extends Error { code: string; status: number; retryAfter?: number; constructor(code: string, status?: number, extra?: any) { super(code); this.code = code; this.status = status || 0; Object.assign(this, extra || {}); } }
async function token(required: boolean) {
  const b = B(); if (!b) throw new RelayError('not_configured');
  try { return (await b.session()).access_token; } catch (e: any) { if (required) throw new RelayError(e && e.code === 'not_configured' ? 'not_configured' : 'auth'); return null; }
}
export async function post(name: string, body: any, opts: { auth?: boolean; blob?: Blob; query?: string } = {}) {
  const b = B(); if (!b) throw new RelayError('not_configured');
  const tok = await token(!!opts.auth);
  const headers: Record<string, string> = { 'Content-Type': opts.blob ? 'image/jpeg' : 'application/json' };
  if (tok) headers.Authorization = 'Bearer ' + tok;
  const ctl = typeof AbortController === 'function' ? new AbortController() : null;
  const tm = ctl ? setTimeout(() => ctl.abort(), opts.blob ? 30000 : 15000) : 0;
  let res: Response;
  try { res = await fetch(b.apiBase + '/v1/' + name + (opts.query || ''), { method: 'POST', headers, body: opts.blob || JSON.stringify(body || {}), signal: ctl ? ctl.signal : undefined }); }
  catch (e: any) { throw new RelayError(e && e.name === 'AbortError' ? 'timeout' : 'network'); }
  finally { if (tm) clearTimeout(tm); }
  let j: any = null; try { j = await res.json(); } catch (e) { j = null; }
  if (!res.ok) throw new RelayError((j && j.error) || (res.status === 429 ? 'rate_limited' : res.status === 404 ? 'not_found' : 'server'), res.status, { retryAfter: j && j.retryAfter });
  return j || {};
}
export function errText(e: any) {
  const c = e && e.code;
  return ({
    not_configured: '릴레이 링크는 서버가 준비되면 쓸 수 있어요.',
    network: '인터넷 연결을 확인하고 다시 해 주세요.', timeout: '서버가 늦게 답해요. 잠시 뒤 다시 해 주세요.',
    rate_limited: '잠시 뒤 다시 해 주세요.', daily_limit: '오늘은 더 올릴 수 없어요. 내일 다시 해 주세요.',
    storage_full: '저장 공간이 가득 찼어요. 나중에 다시 해 주세요.', slot_taken: '방금 다른 친구가 그 칸을 채웠어요. 다른 칸을 골라 주세요.',
    already_in: '이미 한 칸을 채웠어요. 내 컷을 빼면 다시 찍을 수 있어요.', relay_closed: '릴레이가 마감됐어요.', relay_full: '모든 칸이 다 찼어요.',
    not_found: '릴레이를 찾지 못했어요. 링크가 맞는지, 기간이 지나지 않았는지 확인해 주세요.', too_large: '사진이 너무 커요.',
    too_many: '열려 있는 릴레이가 너무 많아요. 끝난 릴레이를 지워 주세요.', auth: '로그인 확인이 안 돼요. 잠시 뒤 다시 해 주세요.',
  } as Record<string, string>)[c] || '잠시 문제가 생겼어요. 다시 해 주세요.';
}

/* ---------- images ---------- */
export async function blobImg(blob: Blob | null): Promise<any> {
  if (!blob) return null;
  if (typeof createImageBitmap === 'function') { try { return await createImageBitmap(blob); } catch (e) { /* fall back */ } }
  return new Promise((res) => {
    const u = URL.createObjectURL(blob), im = new Image();
    const done = (v: any) => { clearTimeout(tm); res(v); };
    const tm = setTimeout(() => done(null), 10000);
    im.onload = () => done(im); im.onerror = () => { URL.revokeObjectURL(u); done(null); };
    im.src = u;
  });
}
export const toBlob = (c: HTMLCanvasElement, type: string, q?: number) => new Promise<Blob | null>((res) => { try { c.toBlob((b) => res(b), type, q); } catch (e) { res(null); } });
export async function jpegUnder(src: HTMLCanvasElement, maxKB: number) {
  let w = src.width, hh = src.height;
  const cap = 1600; if (w > cap) { hh = Math.round(hh * cap / w); w = cap; }
  for (let pass = 0; pass < 4; pass++) {
    const c = document.createElement('canvas'); c.width = w; c.height = hh;
    const x = c.getContext('2d')!; x.fillStyle = '#fff'; x.fillRect(0, 0, w, hh); x.drawImage(src, 0, 0, w, hh);
    for (const q of [0.86, 0.76, 0.66]) { const b = await toBlob(c, 'image/jpeg', q); if (b && b.size <= maxKB * 1024) return b; }
    w = Math.round(w * 0.78); hh = Math.round(hh * 0.78);
  }
  return null;
}
/** Composes on a canvas inside the document (editor-only compose hooks keep out, as on the live app). */
export function composeTo(cfg: any, imgs: any[], scale?: number) {
  const c = document.createElement('canvas');
  const box = document.createElement('div'); box.setAttribute('aria-hidden', 'true'); box.style.cssText = 'position:absolute;width:0;height:0;overflow:hidden'; box.appendChild(c);
  document.body.appendChild(box);
  try { core.compose(c, cfg, imgs, { scale: scale || 1 }); } finally { box.remove(); }
  return c;
}
export function cropFrom(video: HTMLVideoElement, mirror: boolean) {
  const vw = video.videoWidth || 1280, vh = video.videoHeight || 960;
  let sw = vw, sh = vw * 3 / 4; if (sh > vh) { sh = vh; sw = vh * 4 / 3; }
  const w = Math.round(Math.min(sw, 1600)), hh = Math.round(w * 3 / 4);
  const c = document.createElement('canvas'); c.width = w; c.height = hh;
  const x = c.getContext('2d')!; if (mirror) { x.translate(w, 0); x.scale(-1, 1); }
  x.drawImage(video, (vw - sw) / 2, (vh - sh) / 2, sw, sh, 0, 0, w, hh);
  return c;
}
export function cropImage(im: any) {
  const vw = im.width, vh = im.height;
  let sw = vw, sh = vw * 3 / 4; if (sh > vh) { sh = vh; sw = vh * 4 / 3; }
  const w = Math.round(Math.min(sw, 1600)) || 1200, hh = Math.round(w * 3 / 4);
  const c = document.createElement('canvas'); c.width = w; c.height = hh;
  c.getContext('2d')!.drawImage(im, (vw - sw) / 2, (vh - sh) / 2, sw, sh, 0, 0, w, hh);
  return c;
}

/* ---------- screen state ---------- */
type Img = { blob: Blob; img: any; url: string } | undefined;
export type View =
  | { v: 'hub'; server: any[] | null; err: string }
  | { v: 'loading' }
  | { v: 'msg'; title: string; text: string; sub?: string }
  | { v: 'relay' }
  | { v: 'offline' } | { v: 'turn'; i: number } | { v: 'pass'; i: number } | { v: 'reveal' };
export const relay = store({ view: { v: 'hub', server: null, err: '' } as View, guest: false, cur: null as null | { id: string; data: any; imgs: Img[]; fresh?: boolean; saved?: boolean },
  off: null as null | { cfg: any; n: number; cuts: HTMLCanvasElement[]; names: string[]; saved?: boolean }, cam: null as null | CamOpts, busy: false });
export interface CamOpts { title: string; sub?: string; useText?: string; busyText?: string; onDone: (c: HTMLCanvasElement, msg: (s: string) => void) => Promise<boolean>; onCancel?: () => void }
const show = (view: View) => { relay.view = view; relay.emit(); if (!onRoute('/relay') && !relay.guest) navigate('/relay'); };
export function setGuest(on: boolean) { relay.guest = !!on; document.body.classList.toggle('mcr-guest', !!on); relay.emit(); }
export function leaveToApp() { setGuest(false); dropRelayParam(); relay.cam = null; navigate('/start'); }
function dropRelayParam() { try { const q = new URLSearchParams(location.search); if (!q.has('relay')) return; q.delete('relay'); const s = q.toString(); history.replaceState(history.state, '', location.pathname + (s ? '?' + s : '') + location.hash); } catch (e) { /* ignore */ } }

/* ---------- hub ---------- */
export async function openHubPaid() { if (!(await requirePro('relay'))) return; return openHub(); }
export async function openHub() {
  setGuest(false);
  show({ v: 'hub', server: null, err: '' });
  await ready();
  if (B()) {
    try { const r = await post('relay-mine', {}, { auth: true }); show({ v: 'hub', server: r.relays || [], err: '' }); }
    catch (e: any) { if (e.code !== 'not_configured') show({ v: 'hub', server: null, err: errText(e) }); }
  }
}
export function knownRows(server: any[] | null) {
  const map = new Map<string, any>();
  local.known.forEach((k) => map.set(k.id, { id: k.id, title: k.title, host: k.host, local: true }));
  (server || []).forEach((r) => map.set(r.id, Object.assign(map.get(r.id) || {}, { id: r.id, title: r.title, host: r.host, count: r.count, slots: r.slots, finished: r.finished, expiresAt: r.expiresAt })));
  return [...map.values()];
}
/** The frame a new relay would use: 'now' (the current frame) or a preset of this edition, in a layout. */
export function createCfg(pick: string, lay: string) {
  const base = portable(state.cfg || {});
  let c = pick === 'now' ? base : portable(Object.assign(core.cfgFromPreset(pick), { titleText: base.titleText, message: base.message, dateOn: base.dateOn, brandOn: base.brandOn }));
  c = Object.assign({}, c, { layout: lay }); return c;
}
export async function create(pick: string, lay: string, title: string, multi: boolean): Promise<string> {
  try {
    const r = await post('relay-create', { title: clean(title, 30), cfg: createCfg(pick, lay), multi }, { auth: true });
    if (!ID_RE.test(r.relayId || '')) throw new RelayError('server');
    remember(r.relayId, clean(title, 30) || '릴레이 네컷', true);
    openRelay(r.relayId, { fresh: true }); return '';
  } catch (e) { return errText(e); }
}

/* ---------- relay page ---------- */
async function fetchImgs(data: any) {
  const b = B(); const imgs: Img[] = [];
  await Promise.all((data.cuts || []).map(async (c: any) => {
    if (!CID_RE.test(c.id || '') || !(c.slot >= 0)) return;
    try { const r = await fetch(b.apiBase + '/relay/' + data.relay.id + '/' + c.id + '.jpg'); if (!r.ok) return; const bl = await r.blob(); imgs[c.slot] = { blob: bl, img: await blobImg(bl), url: URL.createObjectURL(bl) }; }
    catch (e) { /* skip one */ }
  }));
  return imgs;
}
function freeImgs(imgs: Img[] | null) { (imgs || []).forEach((x) => { if (x && x.url) { try { URL.revokeObjectURL(x.url); } catch (e) { /* ignore */ } } }); }
export async function openRelay(id: string, opts: { fresh?: boolean } = {}) {
  if (!ID_RE.test(String(id || ''))) { show({ v: 'msg', title: '릴레이 네컷', text: '링크 주소가 올바르지 않아요.' }); return; }
  if (!relay.cur || relay.cur.id !== id) show({ v: 'loading' });
  await ready();
  if (!B()) { show({ v: 'msg', title: '릴레이 네컷', text: '이 릴레이는 지금 열 수 없어요.', sub: '이 주소에서는 아직 릴레이 기능을 쓸 수 없어요. 링크를 보낸 친구에게 사진을 받아 주세요.' }); return; }
  let data;
  try { data = await post('relay-view', { relayId: id }); }
  catch (e: any) { show({ v: 'msg', title: '릴레이 네컷', text: errText(e) }); if (e.code === 'not_found') forget(id); return; }
  const prevImgs = relay.cur && relay.cur.id === id ? relay.cur.imgs : null;
  const imgs = await fetchImgs(data);
  freeImgs(prevImgs);
  relay.cur = { id, data, imgs, fresh: opts.fresh || (relay.cur && relay.cur.id === id ? relay.cur.fresh : false) };
  remember(id, data.relay.title, data.host);
  try { core.ambFromCfg((data.relay && data.relay.cfg) || { layout: 'strip' }); } catch (e) { /* ignore */ }
  show({ v: 'relay' });
}
export function showShare() { if (relay.cur) { relay.cur.fresh = true; relay.emit(); } }
export async function refreshQuiet() {
  const cur = relay.cur; if (!cur) return;
  try {
    const data = await post('relay-view', { relayId: cur.id });
    const sig = (d: any) => JSON.stringify([d.relay.finished, (d.cuts || []).map((c: any) => c.id)]);
    if (sig(data) !== sig(cur.data)) { await openRelay(cur.id); toast(data.relay.finished ? '릴레이가 완성됐어요!' : '새 컷이 들어왔어요'); }
  } catch (e) { /* quiet */ }
}
export async function copyLink(url: string) {
  try { await navigator.clipboard.writeText(url); toast('링크를 복사했어요'); }
  catch (e) { try { window.prompt(t('링크를 복사해 주세요'), url); } catch (x) { toast('링크를 복사하지 못했어요'); } }
}
export async function shareLink(remind: boolean) {
  const cur = relay.cur; if (!cur) return;
  const url = linkOf(cur.id), R0 = cur.data.relay;
  const left = (R0.slots || 4) - (cur.data.cuts || []).length;
  const text = remind ? t(`아직 ${left}칸 남았어요! 시간 날 때 한 컷 채워 줘요 📸`) : `${R0.title || t('릴레이 네컷')} — ${t('링크를 열고 한 컷 채워 줘요 📸')}`;
  if (navigator.share) { try { await navigator.share({ title: t('Moment Cut 릴레이 네컷'), text, url }); return; } catch (e: any) { if (e && e.name === 'AbortError') return; } }
  copyLink(text + ' ' + url);
}
export async function manage(action: string, ask?: string): Promise<string> {
  const cur = relay.cur; if (!cur) return '';
  if (ask && !window.confirm(t(ask))) return '';
  try {
    await post('relay-manage', { relayId: cur.id, action }, { auth: true });
    if (action === 'delete') { forget(cur.id); toast('릴레이를 지웠어요'); openHub(); return ''; }
    openRelay(cur.id); return '';
  } catch (e) { return errText(e); }
}
export async function removeCut(slot: number, mine: boolean) {
  const cur = relay.cur; if (!cur) return;
  if (!window.confirm(mine ? t('내 컷을 뺄까요? 다시 찍을 수 있어요.') : t(`${slot + 1}번 컷을 뺄까요?`))) return;
  try { await post('relay-manage', { relayId: cur.id, action: 'remove-cut', slot }, { auth: true }); toast('컷을 뺐어요'); openRelay(cur.id); }
  catch (e) { toast(errText(e)); }
}
const dayName = () => 'momentcut-relay-' + new Date().toISOString().slice(0, 10) + '.jpg';
export async function saveFinal(cfg: any, imgs: any[]) {
  const c = composeTo(cfg, imgs, 2);
  const blob = await toBlob(c, 'image/jpeg', 0.92);
  if (!blob) { toast('사진을 만들지 못했어요'); return; }
  const okSave = await saveBlob(blob, dayName());
  if (okSave) toast(core.IS_TOUCH ? '공유 창에서 이미지 저장을 누르면 사진첩에 들어가요' : '사진을 저장했어요');
  try { const L = MC().library; if (L && L.available && relay.cur && !relay.cur.saved) { relay.cur.saved = true; await L.add(blob, { w: c.width, h: c.height, layout: cfg.layout, edition: cfg.edition || '', via: 'relay' }); } } catch (e) { /* optional */ }
}
/** Load the cuts into the normal editor (stickers, filters, all the save options). */
export function decorate(cfg: any, imgs: any[], n: number) {
  const shots: HTMLCanvasElement[] = [];
  for (let i = 0; i < n; i++) {
    const src = imgs[i]; const c = document.createElement('canvas'); c.width = 1200; c.height = 900;
    const x = c.getContext('2d')!;
    if (src) x.drawImage(src, 0, 0, 1200, 900); else { x.fillStyle = '#e9e4da'; x.fillRect(0, 0, 1200, 900); }
    shots.push(c);
  }
  try {
    setGuest(false); dropRelayParam(); relay.cam = null;
    if (cfg.edition && state.edition !== cfg.edition) setEdition(cfg.edition);
    Cam.resetShots();
    state.cfg = Object.assign({}, state.cfg, cfg);
    state.shots = shots; state.selected = shots.map((_, i) => i);
    state.active = -1; state.orderPick = -1;
    navigate('/edit'); core.runHooks('onEditor'); bump();
  } catch (e) { console.warn('[relay] decorate', e); toast('편집기를 열지 못했어요'); }
}
/** Taking a cut for one slot (the camera sheet). */
export function takeCut(slot: number, nameOf: () => string) {
  const cur = relay.cur; if (!cur) return; const id = cur.id;
  openCam({ title: t(`${slot + 1}번 칸 찍기`), sub: '화면 가운데에 얼굴이 오게 찍어요. 4:3으로 잘려요.',
    onDone: async (canvas, msg) => {
      const blob = await jpegUnder(canvas, MAX_KB);
      if (!blob) { msg('사진을 줄이지 못했어요.'); return false; }
      const name = nameOf ? nameOf() : '';
      if (name) { local.name = name; saveLocal(); }
      try {
        const r = await post('relay-cut', null, { auth: true, blob, query: '?relay=' + encodeURIComponent(id) + '&slot=' + slot + (name ? '&name=' + encodeURIComponent(name) : '') });
        toast(r.done ? '마지막 칸이 채워져서 완성됐어요! 🎉' : '내 컷을 올렸어요');
        openRelay(id); return true;
      } catch (e: any) {
        msg(errText(e));
        if (e.code === 'slot_taken' || e.code === 'relay_full' || e.code === 'relay_closed' || e.code === 'already_in') setTimeout(() => { closeCam(); openRelay(id); }, 1600);
        return false;
      }
    } });
}
export function openCam(o: CamOpts) { relay.cam = o; relay.emit(); }
export function closeCam() { relay.cam = null; relay.emit(); }

/* ---------- 한 기기로 돌려 찍기 (offline) ---------- */
export function openOffline() {
  const cfg = portable(state.cfg || {}); const n = nOf(cfg);
  relay.off = { cfg, n, cuts: [], names: [] };
  show({ v: 'offline' });
}
export function offTurn(i: number) { const off = relay.off; if (!off) return; if (i >= off.n) { offReveal(); return; } show({ v: 'turn', i }); }
export function offShoot(i: number, name: string) {
  openCam({ title: t(`${i + 1}번째 컷`), useText: '이 컷으로 할게요', busyText: '담는 중이에요…',
    onDone: async (canvas) => { const off = relay.off!; off.cuts[i] = canvas; off.names[i] = clean(name, 12); setTimeout(() => offPass(i), 0); return true; } });
}
function offPass(i: number) { const off = relay.off!; if (i + 1 >= off.n) { offReveal(); return; } show({ v: 'pass', i }); }
export function offReveal() { show({ v: 'reveal' }); }
export async function offSave() {
  const off = relay.off; if (!off) return;
  const c = composeTo(off.cfg, off.cuts.slice(), 2); const blob = await toBlob(c, 'image/jpeg', 0.92);
  if (blob && await saveBlob(blob, dayName())) toast('사진을 저장했어요');
  try { const L = MC().library; if (blob && L && L.available && !off.saved) { off.saved = true; await L.add(blob, { w: c.width, h: c.height, layout: off.cfg.layout, edition: off.cfg.edition, via: 'relay' }); } } catch (e) { /* optional */ }
}

/** ?relay=<id> (friends who open a link: free, quiet page, no tab bar). */
export function routeRelay(id: string) { setGuest(true); openRelay(String(id)); }
core.MC.hooks.onShow.push(() => {
  if (onRoute('/relay') || relay.guest) return;
  relay.cam = null;
});
export const _t = { TICK, portable, jpegUnder, cropFrom, composeTo, errText, get cur() { return relay.cur; }, get off() { return relay.off; }, linkOf, publicBase };
