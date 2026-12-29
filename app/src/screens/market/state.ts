// UI state of the market screens that outlives a screen (js/market.js q / items / next, the one open dialog).
import { useSyncExternalStore } from 'react';

export const q = { sort: 'new', edition: '', text: '', offset: 0 };
export let offCountry = '';
export const setOffCountry = (v: string) => { offCountry = v; fire(); };
export type MktDlg = { kind: 'item'; id: string } | { kind: 'official'; id: string } | { kind: 'upload'; edit?: any } | { kind: 'report'; it: any } | null;
let dlg: MktDlg = null;
let ver = 0;
const subs = new Set<() => void>();
export function fire() { ver++; subs.forEach((f) => f()); }
export function useMkt() { useSyncExternalStore((f) => { subs.add(f); return () => { subs.delete(f); }; }, () => ver); return dlg; }
export function openDlg(d: MktDlg) { dlg = d; fire(); }
export function closeDlg() { dlg = null; fire(); }
// bumped when the list should load again (upload, delete, admin action)
export let reloadSeq = 0;
export function reload() { reloadSeq++; q.offset = 0; fire(); }
