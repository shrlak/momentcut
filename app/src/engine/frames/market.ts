// 프레임 마켓 engine — the non-UI half of js/market.js: the same Worker routes and bodies (market-list, market-item,
// market-buy, market-download, market-like, market-review, market-report, market-delete, market-admin, market-upload
// (raw body), market-sales, profile-get, profile-update), the same localStorage keys ('momentcut:market:got',
// 'momentcut:market:hidden-sellers', 'momentcut:market:v1') and the 공식 프레임 list (frames/official.json, copied into
// public/legacy-frames/ by tools/extract-frames.mjs).
import { studio, sampleImages, MC } from './studio';
import { lang } from '../i18n';

export const MCFG = ((window as any).MC_CONFIG && (window as any).MC_CONFIG.MARKET) || { ENABLED: true, PRICE_STEPS: [0, 300, 500, 1000, 1500, 2000, 3000, 5000] };
export const LS_GOT = 'momentcut:market:got', LS_HIDE = 'momentcut:market:hidden-sellers', LS_VIEW = 'momentcut:market:v1';
export const B = () => (MC.backend && MC.backend.configured ? MC.backend : null);
export const signedIn = () => { try { return !!(MC.auth && MC.auth.signedIn && MC.auth.signedIn()); } catch (e) { return false; } };
export const CNAME = () => ((window as any).MC_CONFIG && (window as any).MC_CONFIG.CREDIT_NAME) || 'Moments';
export const cr = (n: number) => (Number(n) || 0).toLocaleString('ko-KR') + ' ' + CNAME();
export const priceSteps = (): number[] => ((((window as any).MC_CONFIG && (window as any).MC_CONFIG.MARKET) || MCFG).PRICE_STEPS || [0]).slice();
export const lsJ = <T,>(k: string, d: T): T => { try { return JSON.parse(localStorage.getItem(k) || 'null') || d; } catch (e) { return d; } };
export const lsS = (k: string, v: unknown) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) { /* private mode */ } };
export const pageURL = (name: string) => { let b = ''; try { b = MC.appBase(); } catch (e) { b = ''; } return b.replace(/[^/]*$/, '') + name; };
export const edName = (e: string) => { const E = MC.ED && MC.ED[e]; return E ? (E.emoji ? E.emoji + ' ' : '') + E.name : ''; };
export const LAYN: Record<string, string> = { strip: '세로', wide: '가로', square: '사각형' };
export const hiddenSellers = () => new Set<string>(lsJ<string[]>(LS_HIDE, []));
export const got = () => lsJ<Record<string, any>>(LS_GOT, {});
export const prefs = lsJ<{ open?: boolean }>(LS_VIEW, {});
export function setPrefOpen(on: boolean) { prefs.open = on; lsS(LS_VIEW, prefs); }
// until the server answers (market-list → test), go by js/config.js: no "테스트" badge flashing up in live mode
export let testMode = !((window as any).MC_CONFIG && (window as any).MC_CONFIG.PAYMENT_MODE === 'live');
export const setTest = (v: boolean) => { testMode = v; };

export function errText(e: any): string {
  const c = e && e.code;
  const own: Record<string, string> = { bad_frame: '이 프레임은 올릴 수 없어요. 글자에 링크나 기호(<, >)가 있으면 빼 주세요.', bad_title: '제목을 2글자 이상 적어 주세요.', bad_price: '가격을 다시 골라 주세요.',
    seller_required: '판매자 이름과 판매자 약관 동의가 먼저 필요해요.', too_many_items: '올릴 수 있는 프레임 수를 다 썼어요. 안 쓰는 프레임을 내려 주세요.', daily_cap: '오늘은 더 올릴 수 없어요. 내일 다시 해 주세요.',
    storage_full: '마켓 저장 공간이 가득 찼어요.', too_large: '프레임 파일이 너무 커요. 그림이나 로고를 더 작은 이미지로 바꿔 주세요.', bad_image: '미리보기를 만들지 못했어요.',
    license_required: '먼저 받거나 사야 해요.', not_available: '지금은 받을 수 없는 프레임이에요.', price_changed: '가격이 바뀌었어요. 다시 확인해 주세요.', own_item: '내가 올린 프레임이에요.',
    blocked: '운영 정책에 따라 내려간 프레임이에요.', forbidden: '권한이 없어요.', not_found: '프레임을 찾지 못했어요.', login_required: '로그인이 필요해요.' };
  if (own[c]) return own[c];
  if (MC.wallet && MC.wallet.errText) return MC.wallet.errText(e);
  if (c === 'not_configured') return '아직 준비 중이에요.';
  if (c === 'network' || c === 'timeout') return '인터넷 연결을 확인해 주세요.';
  return '잠시 뒤 다시 해 주세요.';
}
export async function call(name: string, body?: any) { return B().invoke(name, body || {}); }
/** Raw-body Worker call (uploads are bigger than invoke's JSON limit on the server). */
export async function rawCall(name: string, text: string) {
  const s = await B().session();
  const r = await fetch(B().apiBase + '/v1/' + name, { method: 'POST', headers: { Authorization: 'Bearer ' + s.access_token, 'Content-Type': 'application/json' }, body: text });
  let j: any = null; try { j = await r.json(); } catch (e) { j = null; }
  if (!r.ok) throw Object.assign(new Error((j && j.message) || 'HTTP ' + r.status), { code: (j && j.error) || 'server', status: r.status });
  return j || {};
}
export const thumbURL = (it: any) => (B() ? B().apiBase + it.thumb : '');
export function samples() { return sampleImages(); }

/* ---------- 공식 프레임 (static) ---------- */
const OFF_BASE = import.meta.env.BASE_URL + 'legacy-frames/';
const OFF_URL = OFF_BASE + 'frames/official.json';
const OFF_FILE = /^frames\/official\/[A-Za-z0-9_-]{1,40}\.momentcut-frame\.json$/, OFF_THUMB = /^frames\/official\/[A-Za-z0-9_-]{1,40}\.jpg$/;
export interface Official { id: string; country: 'kr' | 'us'; edition: string; name: string; nameEn: string; when: string; whenEn: string; desc: string; descEn: string; tags: string[]; file: string; thumb: string }
let offP: Promise<Official[]> | null = null;
export let offItems: Official[] | null = null;
export function loadOfficial(): Promise<Official[]> {
  if (offP) return offP;
  offP = (async () => {
    let j: any = null;
    try { const r = await fetch(OFF_URL, { cache: 'no-cache' }); if (r.ok) j = await r.json(); } catch (e) { j = null; }
    const list = j && j.kind === 'momentcut-official' && Array.isArray(j.items) ? j.items : [];
    offItems = list.filter((x: any) => x && /^[A-Za-z0-9_-]{16}$/.test(x.id) && OFF_FILE.test(x.file) && OFF_THUMB.test(x.thumb) && typeof x.name === 'string').slice(0, 60)
      .map((x: any) => ({ id: x.id, country: x.country === 'us' ? 'us' : 'kr', edition: String(x.edition || ''), name: x.name.slice(0, 40), nameEn: String(x.nameEn || '').slice(0, 60),
        when: String(x.when || '').slice(0, 30), whenEn: String(x.whenEn || '').slice(0, 40), desc: String(x.desc || '').slice(0, 200), descEn: String(x.descEn || '').slice(0, 240),
        tags: Array.isArray(x.tags) ? x.tags.map(String).slice(0, 8) : [], file: x.file, thumb: x.thumb }));
    return offItems!;
  })();
  return offP;
}
export const offURL = (p: string) => OFF_BASE + p;
export const offIds = () => new Set((offItems || []).map((x) => x.id));
export const en = () => lang() === 'en';
export const offTxt = (it: any, k: string) => (en() && it[k + 'En']) || it[k] || '';
export async function officialFile(it: Official) {
  const r = await fetch(offURL(it.file), { cache: 'no-cache' });
  if (!r.ok) throw Object.assign(new Error('http ' + r.status), { code: 'network' });
  const t = await r.text();
  if (t.length > 2 * 1024 * 1024) throw Object.assign(new Error('too large'), { code: 'too_large' });
  return t;
}
/** 내 프레임에 넣기 for a 공식 프레임 (no login): the same import as a frame file; English UI keeps the English name. */
export async function addOfficial(it: Official, text: string) {
  const S = studio();
  const fr = await S.importText(text);
  if (!fr) return null;
  if (en() && it.nameEn && S.renameFrame) { try { S.renameFrame(fr.id, it.nameEn.slice(0, 30)); fr.name = it.nameEn.slice(0, 30); } catch (e) { /* keep the Korean name */ } }
  const g = got(); g['off:' + it.id] = { frame: fr.id, at: Date.now() }; lsS(LS_GOT, g);
  return fr;
}

/* ---------- upload helpers ---------- */
export function frameFile(fr: any, images: Record<string, string>) {
  const cfg = JSON.parse(JSON.stringify(fr.cfg));
  const data: any = { kind: 'momentcut-frame', v: 2, name: fr.name, edition: cfg.edition, created: new Date().toISOString(), cfg };
  if (images && Object.keys(images).length) data.images = images;
  return JSON.stringify(data);
}
export async function frameImages(fr: any) {
  const st = studio(), out: Record<string, string> = {};
  const ids: string[] = st.overlayIds ? st.overlayIds(fr.cfg) : [];
  for (const id of ids) {
    const d = await st.readImageData(id);
    if (typeof d === 'string' && /^data:image\/(png|jpeg|webp);base64,/.test(d)) out[id] = d;
  }
  return out;
}
function blobB64(b: Blob): Promise<string> {
  return new Promise((res, rej) => { const r = new FileReader(); r.onload = () => res(String(r.result).replace(/^data:[^,]*,/, '')); r.onerror = () => rej(r.error); r.readAsDataURL(b); });
}
/** Thumbnail = the frame with sample photos in its own layout, ≤ 115 KB JPEG (base64, no prefix). */
export async function makeThumb(fr: any): Promise<string | null> {
  const st = studio();
  const ids: string[] = st.overlayIds ? st.overlayIds(fr.cfg) : [];
  for (let i = 0; i < 15 && ids.some((id) => !st.getOverlay(id)); i++) await new Promise((r) => setTimeout(r, 100));
  for (const sc of [0.3, 0.24, 0.18]) {
    const c = document.createElement('canvas');
    st.renderPreview(c, fr.cfg, { scale: sc, layout: fr.cfg.layout, images: samples() });
    if (c.width > 1200 || c.height > 1600) continue;
    for (const qy of [0.82, 0.7, 0.58]) {
      const b = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', qy));
      if (b && b.size <= 115 * 1024) return blobB64(b);
    }
  }
  return null;
}

/* ---------- buy / download ---------- */
/** Puts a bought (or own / free) market frame into 내 프레임. → the new frame or null; msg(text) reports progress. */
export async function download(it: any, msg: (s: string) => void) {
  const S = studio();
  if (!S || !S.importText) { msg('이 버전에서는 프레임을 넣을 수 없어요.'); return null; }
  msg('내 프레임에 넣는 중이에요…');
  let r;
  try { r = await call('market-download', { id: it.id }); } catch (e) { msg(errText(e)); return null; }
  const fr = await S.importText(r.file);
  if (!fr) { msg('내 프레임에 넣지 못했어요.'); return null; }
  const g = got(); g[it.id] = { frame: fr.id, v: r.version, at: Date.now() }; lsS(LS_GOT, g);
  msg('');
  return fr;
}
export const newIdem = () => 'b' + Math.random().toString(36).slice(2, 12) + Date.now().toString(36);
export const walletState = () => { try { return MC.wallet && MC.wallet.state && MC.wallet.state(); } catch (e) { return null; } };
export const onWallet = (f: () => void): (() => void) => { try { if (MC.wallet && MC.wallet.onChange) return MC.wallet.onChange(f) || (() => {}); } catch (e) { /* */ } return () => {}; };
export const onUser = (f: () => void): (() => void) => { try { if (B() && MC.backend.onUser) return MC.backend.onUser(f) || (() => {}); } catch (e) { /* */ } return () => {}; };
