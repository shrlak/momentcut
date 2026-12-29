// Native glue for the iOS Capacitor app (iPhone / iPad) — a port of the live js/native.js. Does nothing on the web.
// - Saves photos / videos into a "Moment Cut" album (@capacitor-community/media, plugin "Media")
// - Shares a saved file with the system share sheet (@capacitor/share, "Share")
// - A light haptic on every shot (@capacitor/haptics, "Haptics")
// As live, besides MC.saveBlob it routes navigator.share({files}) and <a download href="blob:…"> clicks (what the
// modules use to save) to the album save. engine/export.ts saveBlob() calls nativeSave() directly when isNative().
// The "저장했어요 · 공유하기" bar is React: src/components/NativeBar.tsx (useNativeBar()).
// Capacitor injects window.Capacitor (capacitor.js, added to index.html by mobile/scripts/copy-web.mjs) before this runs.
import { useSyncExternalStore } from 'react';
import * as core from './legacy/core.js';

const W = window as any;
export function isNative(): boolean { try { const C = W.Capacitor; return !!(C && C.isNativePlatform && C.isNativePlatform()); } catch (e) { return false; } }

const ALBUM = 'Moment Cut';
let C: any = null, PLATFORM = 'ios', Media: any = null, Share: any = null, Haptics: any = null;
function plugin(name: string) {
  if (C.Plugins && C.Plugins[name]) return C.Plugins[name];
  if (typeof C.registerPlugin === 'function') { try { return C.registerPlugin(name); } catch (e) { /* fall through */ } }
  if (typeof C.nativePromise === 'function') return new Proxy({}, { get: (_, m) => (m === 'then' || typeof m !== 'string' ? undefined : (o: any) => C.nativePromise(name, m, o || {})) });
  return null;
}
const toast = (t: string) => { try { (core.MC as any).toast(t); } catch (e) { /* not ready */ } };
let hideToast: () => void = () => {};
/** Toast.tsx hands its "hide now" here, so the saved bar replaces the save toast (live removed #toast.show). */
export function setHideToast(f: () => void) { hideToast = f; }
const later = (fn: () => void) => setTimeout(fn, 30);   // after the caller's own toast so ours wins

/* ---------- album ---------- */
let albumPromise: Promise<string | null> | null = null;
async function findAlbum() {
  const r = await Media.getAlbums(); const list = (r && r.albums) || [];
  return list.find((a: any) => a.name === ALBUM && (!a.type || a.type === 'user')) || null;
}
function albumId() {
  if (!albumPromise) {
    albumPromise = (async () => {
      let a = await findAlbum();
      if (!a) { await Media.createAlbum({ name: ALBUM }); a = await findAlbum(); }
      return a ? a.identifier : null;
    })().catch((e) => { console.warn('[native] album', e); albumPromise = null; return null; });
  }
  return albumPromise;
}

/* ---------- save ---------- */
function blobToDataURL(blob: Blob): Promise<string> {
  return new Promise((res, rej) => {
    const fr = new FileReader();
    fr.onload = () => {
      const s = String(fr.result || ''); const i = s.indexOf(',');
      const mime = String(blob.type || 'application/octet-stream').split(';')[0].trim();   // drop ";codecs=…"
      res('data:' + mime + ';base64,' + s.slice(i + 1));
    };
    fr.onerror = () => rej(fr.error); fr.readAsDataURL(blob);
  });
}
let lastSaved: { name: string; type: string; path: string | null; identifier?: string } | null = null;
export async function saveToAlbum(blob: Blob, name: string) {
  if (!Media) throw new Error('Media plugin missing');
  const isVideo = /^video\//.test(blob.type) || /\.(mp4|mov|webm|m4v)$/i.test(name || '');
  const path = await blobToDataURL(blob);
  const fileName = String(name || 'momentcut').replace(/\.[^.]+$/, '');
  const call = (opts: any) => (isVideo ? Media.saveVideo(opts) : Media.savePhoto(opts));
  let res: any = null; const id = await albumId();
  try { res = await call(id ? { path, albumIdentifier: id, fileName } : { path, fileName }); }
  catch (e) {
    if (PLATFORM !== 'ios' || !id) throw e;
    res = await call({ path, fileName });      // iOS: no full library access → still save to Recents (add-only access)
  }
  lastSaved = { name, type: blob.type, path: (res && res.filePath) ? 'file://' + String(res.filePath).replace(/^file:\/\//, '') : null, identifier: res && res.identifier };
  return true;
}
export async function shareLast() {
  if (!Share || !lastSaved) return false;
  let p = lastSaved.path;
  if (!p && lastSaved.identifier && PLATFORM === 'ios' && !/^video\//.test(lastSaved.type || '')) {
    try { p = ((await Media.getMediaByIdentifier({ identifier: lastSaved.identifier })) || {}).path || null; } catch (e) { p = null; }
  }
  if (!p) { toast('사진첩에서 사진을 골라 공유해 주세요'); return false; }
  try { await Share.share({ files: [p], dialogTitle: 'Moment Cut 공유' }); return true; } catch (e) { return false; }
}

/* ---------- "저장했어요 · 공유하기" bar state ---------- */
const bar = { shown: false, video: false, canShare: false };
let barT: any = 0, ver = 0; const subs = new Set<() => void>();
const barEmit = () => { ver++; subs.forEach((f) => f()); };
export function useNativeBar() { useSyncExternalStore((f) => { subs.add(f); return () => { subs.delete(f); }; }, () => ver); return bar; }
export function hideBar() { bar.shown = false; barEmit(); }
function showSavedBar(isVideo: boolean) {
  bar.shown = true; bar.video = isVideo; bar.canShare = !!Share; barEmit();
  clearTimeout(barT); barT = setTimeout(hideBar, 6000);
}
export const ALBUM_NAME = ALBUM;

export async function nativeSave(blob: Blob, name: string): Promise<boolean> {
  try {
    await saveToAlbum(blob, name);
    later(() => { try { hideToast(); } catch (e) { /* */ } showSavedBar(/^video\//.test(blob.type)); });
    return true;
  } catch (e: any) {
    console.warn('[native] save failed', e);
    const denied = /denied|not allowed|permission/i.test(String((e && (e.message || e.code)) || ''));
    later(() => toast(denied ? '사진 접근이 꺼져 있어요. 설정 > Moment Cut에서 사진 권한을 켜 주세요' : '사진첩에 저장하지 못했어요. 다시 시도해 주세요'));
    return false;
  }
}

let started = false;
/** Installs the native overrides (no-op on the web). Called once from App.tsx's boot, before the services load. */
export function startNative() {
  if (started || !isNative()) return; started = true;
  C = W.Capacitor; const MC = core.MC as any;
  try { PLATFORM = C.getPlatform(); } catch (e) { PLATFORM = 'ios'; }
  Media = plugin('Media'); Share = plugin('Share'); Haptics = plugin('Haptics');
  document.documentElement.classList.add('mc-native', 'mc-' + PLATFORM);

  // 1) navigator.share: files → album save; text/url → system share sheet
  const origShare = navigator.share ? navigator.share.bind(navigator) : null;
  try {
    Object.defineProperty(navigator, 'canShare', { configurable: true, value: (d: any) => !!(d && ((d.files && d.files.length) || d.url || d.text)) });
    Object.defineProperty(navigator, 'share', {
      configurable: true,
      value: async (d: any) => {
        d = d || {};
        if (d.files && d.files.length) {
          let ok = true;
          for (const f of d.files) ok = (await nativeSave(f, f.name)) && ok;
          if (!ok) throw Object.assign(new Error('save failed'), { name: 'AbortError' });
          return;
        }
        if (Share) { await Share.share({ title: d.title, text: d.text, url: d.url }); return; }
        if (origShare) return origShare(d);
        throw new Error('share unavailable');
      },
    });
  } catch (e) { console.warn('[native] share override', e); }

  // 2) <a download href="blob:…"> clicks (export.download(), raw-photo save, receive page links)
  document.addEventListener('click', (e) => {
    const a = (e.target as any)?.closest?.('a[download]') as HTMLAnchorElement | null;
    if (!a) return;
    const href = a.getAttribute('href') || '';
    if (!/^(blob:|data:)/.test(href)) return;
    e.preventDefault();
    const name = a.getAttribute('download') || 'momentcut';
    fetch(href).then((r) => r.blob()).then((b) => nativeSave(b, name)).catch((err) => { console.warn(err); toast('저장하지 못했어요'); });
  }, true);

  // 3) a light haptic on every shot
  if (Haptics) MC.hooks.afterShot.push(() => { try { Promise.resolve(Haptics.impact({ style: 'LIGHT' })).catch(() => {}); } catch (e) { /* */ } });

  // 4) MC.saveBlob / MC.shareBlob (the compat layer puts export.saveBlob on MC; override it after the boot, as live)
  const own = () => {
    MC.saveBlob = (blob: Blob, name: string) => nativeSave(blob, name);
    MC.shareBlob = async (blob: Blob, name: string) => { if (await saveToAlbum(blob, name).catch(() => false)) return shareLast(); return false; };
    MC.native = { platform: PLATFORM, saveToAlbum, share: shareLast };
  };
  own();
  if (typeof MC.onReady === 'function') MC.onReady(own); else (MC._readyCbs = MC._readyCbs || []).push(own);
}
