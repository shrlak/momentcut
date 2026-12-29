// Which "more" dialogs are open (paywall, waiver, consent, confirm, gift, message, capsule, album, cards …).
// The dialogs themselves are React (src/screens/more/*, mounted once by <MoreHost/> in the header); engine code and the
// live service modules open them through these functions, like the live modules opened their own DOM sheets.
import { useSyncExternalStore } from 'react';

export type Dialogs = {
  paywall?: { feature: string | null };
  waiver?: { productId: string; resolve: (at: number | null) => void };
  consent?: { uid: string; resolve: (v: boolean) => void };
  confirm?: { title: string; text: string; ok: string; danger?: boolean; resolve: (v: boolean) => void };
  gift?: Record<string, never>;
  message?: { kind?: 'voice' | 'video' };
  capsule?: { view: 'make' | 'done' | 'view' | 'list' | 'compare'; id?: string; prefill?: { title?: string } };
  album?: { view: 'list' | 'book'; gid?: string };
  albumEdit?: { gid: string | null; preselect?: string; after?: (g: any) => void };
  albumTag?: { itemId: string };
  cards?: { kind?: string; tpl?: string };
};
let state: Dialogs = {};
const subs = new Set<() => void>();
const emit = () => subs.forEach((f) => { try { f(); } catch (e) { console.warn(e); } });

export function openDialog<K extends keyof Dialogs>(k: K, v: NonNullable<Dialogs[K]>) { state = { ...state, [k]: v }; emit(); }
export function closeDialog(k: keyof Dialogs) { if (!(k in state)) return; const n = { ...state }; delete n[k]; state = n; emit(); }
export const dialogs = () => state;
export function useDialogs(): Dialogs { return useSyncExternalStore((f) => { subs.add(f); return () => { subs.delete(f); }; }, () => state); }
export const anyOpen = () => Object.keys(state).length > 0;

/** The live shell's confirmBox(title, text, okLabel, danger): resolves true on OK. */
export function confirmBox(title: string, text: string, ok = '확인', danger = false): Promise<boolean> {
  return new Promise((resolve) => openDialog('confirm', { title, text, ok, danger, resolve }));
}

/** Tiny pub/sub for "something changed, redraw" (gift list, message state, capsules, albums). */
export function makeSignal() {
  let v = 0; const s = new Set<() => void>();
  return {
    bump() { v++; s.forEach((f) => { try { f(); } catch (e) { console.warn(e); } }); },
    use() { return useSyncExternalStore((f) => { s.add(f); return () => { s.delete(f); }; }, () => v); },
    on(f: () => void) { s.add(f); return () => { s.delete(f); }; },
  };
}

/** live leaveGift / leavePlay: the ?gift= / ?msg= goes away when the receiver screen closes, so a reload doesn't open it again */
export function dropParam(k: string) { try { const q = new URLSearchParams(location.search); if (!q.has(k)) return; q.delete(k); const qs = q.toString(); history.replaceState(history.state, '', location.pathname + (qs ? '?' + qs : '') + location.hash); } catch (e) { /* */ } }
