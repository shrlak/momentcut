// A tiny external store around the legacy `state` object (src/engine/legacy/core.js).
// The engine keeps mutating that one object exactly like the vanilla app did (so every copied function keeps working);
// after a change, call bump() and every component that called useEngine() re-renders.
import { useSyncExternalStore } from 'react';
import { state as coreState } from './legacy/core.js';
export const state = coreState as EngineState;

let version = 0;
const subs = new Set<() => void>();

export function bump() {
  version++;
  subs.forEach((f) => { try { f(); } catch (e) { console.warn(e); } });
}
function subscribe(f: () => void) { subs.add(f); return () => { subs.delete(f); }; }

/** Re-render on every engine change; returns the live legacy state object. */
export function useEngine() {
  useSyncExternalStore(subscribe, () => version);
  return state as EngineState;
}
export function onEngine(f: () => void) { return subscribe(f); }

export interface Sticker { x: number; y: number; s: number; r?: number; e?: string; a?: string; t?: 'text'; c?: string }
export interface Cfg {
  edition: string; layout: string; preset: string; bg: string; bgColor: string; top: string[]; corner: string; bottom: string;
  border: string; borderColor: string; titleText: string; titleFont: string; titleColor: string; textColor: string;
  message: string; dateOn: boolean; dateFmt: string; brandOn: boolean; brandText: string; filter: string; mood?: string;
  bdayName?: string; bdayAge?: string; [k: string]: any;
}
export interface EngineState {
  edition: string; stream: MediaStream | null; demo: boolean; timer: number; mirror: boolean; guide: boolean; sound: boolean;
  videoBlob: Blob | null; videoExt: string; shots: HTMLCanvasElement[]; selected: number[]; stickers: Sticker[]; active: number;
  shooting: boolean; retake: number; orderPick: number; bgImg: HTMLImageElement | null; cfg: Cfg; history: string[];
  manualResolve: null | (() => void); [k: string]: any;
}
