// Places where modules add things to screens they don't own — the React side of the live app's DOM slots:
//   editorMore   "✨ 더 만들기" sheet (live MC.editorMore from js/flipbook.js: 플립북, 옷 색 맞춤, 입체 보기, 도장, 카드 …)
//   editor       the editor's ••• sheet after the built-in save buttons (live #slotEdit: 움직이는 네컷, 메시지, 선물 …)
//   cam          the camera's 촬영 옵션 sheet (live #slotCam: ⚙︎ 촬영 옵션, 📱 폰으로 셔터, 같이 찍기 …)
//   stage        overlays on the camera picture (live children of #stage: pose card, gesture chip …)
//   shootOptions 설정 > 촬영 cards (live MC.shell.addShootOption: 움직이는 네컷, 포즈 가이드, 동작 셔터, 반려동물 …)
//   settings     other 설정 sections (live MC.shell.addSettingsSection: 날짜·날씨 도장 …)
//   homeMore     함께 > 더 즐기기 cards (live MC.shell.addHomeCard({tab:'together', group:'more'}): 포즈 미션, 반려동물 …)
// Any area can add to them (import from here, or window.MC.extras.slots); the owning screen renders them in `order`.
import { useSyncExternalStore, type ReactNode } from 'react';
import * as core from '../legacy/core.js';
import { t } from '../i18n';

export interface SlotItem { id: string; order?: number; title?: string; icon?: string; group?: string; render?: () => ReactNode; [k: string]: any }
export interface Registry<T extends SlotItem> {
  add(o: T): { remove(): void }; remove(id: string): void; list(): T[]; subscribe(f: () => void): () => void; version(): number;
}
function registry<T extends SlotItem>(): Registry<T> {
  const items: T[] = []; const subs = new Set<() => void>(); let ver = 0;
  const changed = () => { ver++; subs.forEach((f) => { try { f(); } catch (e) { console.warn(e); } }); };
  const reg: Registry<T> = {
    add(o) {
      const i = items.findIndex((x) => x.id === o.id); if (i >= 0) items.splice(i, 1);
      const it = { order: 50, ...o }; items.push(it); changed();
      return { remove() { const j = items.indexOf(it); if (j >= 0) { items.splice(j, 1); changed(); } } };
    },
    remove(id) { const i = items.findIndex((x) => x.id === id); if (i >= 0) { items.splice(i, 1); changed(); } },
    list: () => items.slice().sort((a, b) => (a.order ?? 50) - (b.order ?? 50)),
    subscribe(f) { subs.add(f); return () => { subs.delete(f); }; },
    version: () => ver,
  };
  return reg;
}
export interface MoreItem extends SlotItem { title: string; desc?: string | (() => string); onClick: () => void; when?: () => unknown }
export interface HomeCard extends SlotItem { title: string; desc: string | (() => string); onClick: () => void }

export const slots = {
  editorMore: registry<MoreItem>(), editor: registry<SlotItem>(), cam: registry<SlotItem>(), stage: registry<SlotItem>(),
  shootOptions: registry<SlotItem>(), settings: registry<SlotItem>(), homeMore: registry<HomeCard>(),
};
export type SlotName = keyof typeof slots;
/** Re-render on changes; returns the slot's items in order. */
export function useSlot<N extends SlotName>(name: N): ReturnType<(typeof slots)[N]['list']> {
  const r = slots[name] as Registry<any>;
  useSyncExternalStore(r.subscribe, r.version);
  return r.list() as any;
}

/* ---------- MC.editorMore: the live API (add / open / close / items), the sheet is screens/extras/MoreSheet.tsx ---------- */
let moreOpen: (v: boolean) => void = () => {};
export function bindMoreSheet(f: (v: boolean) => void) { moreOpen = f; }
/** One tile of the 더 만들기 sheet: true = available, a string = why not (live fill()). */
export function moreState(it: MoreItem): { off: string; desc: string } {
  let why: unknown = true;
  try { why = it.when ? it.when() : true; } catch (e) { why = true; }
  const off = why !== true && why !== undefined && why !== null && why !== false ? String(why) : (why === false ? '지금은 쓸 수 없어요' : '');
  return { off: off ? t(off) : '', desc: off ? t(off) : t((typeof it.desc === 'function' ? it.desc() : it.desc) || '') };
}
const MC = core.MC;
if (!MC.editorMore) {
  MC.editorMore = {
    add(o: MoreItem) { if (!o || !o.id || typeof o.onClick !== 'function') return null; return slots.editorMore.add(o); },
    open() { moreOpen(true); }, close() { moreOpen(false); },
    items: () => slots.editorMore.list().map((x) => ({ id: x.id, title: x.title, order: x.order })),
    _sync() { /* the button shows when there are items */ },
  };
}
MC.extras = Object.assign(MC.extras || {}, { slots });
