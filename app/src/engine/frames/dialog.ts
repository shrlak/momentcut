// Promise dialogs for the frame screens (port of js/frametab.js ask/askText and js/market.js ask).
// The engine asks; <FtDialogHost/> (src/screens/frames/Dialog.tsx) shows the one open dialog.
import { useSyncExternalStore } from 'react';

export type DlgButton = [value: string, label: string, kind?: 'primary' | 'secondary' | 'danger'];
export interface Dlg { title: string; body?: string | string[]; buttons: DlgButton[]; input?: { value: string; label: string; max: number }; done: (v: string | null, text?: string) => void }
let cur: Dlg | null = null;
let ver = 0;
const subs = new Set<() => void>();
const fire = () => { ver++; subs.forEach((f) => f()); };

export function ask(title: string, body: string | string[] | undefined, buttons: DlgButton[]): Promise<string | null> {
  return new Promise((res) => {
    if (cur) cur.done(null);
    const d: Dlg = { title, body, buttons, done: (v) => { if (cur !== d) return; cur = null; fire(); res(v); } };
    cur = d; fire();
  });
}
/** A one-line text prompt; resolves the typed text, or null. */
export function askText(title: string, value: string, label: string, max = 30): Promise<string | null> {
  return new Promise((res) => {
    if (cur) cur.done(null);
    const d: Dlg = { title, buttons: [['ok', '확인', 'primary'], ['no', '취소', 'secondary']], input: { value: value || '', label: label || title, max },
      done: (v, text) => { if (cur !== d) return; cur = null; fire(); res(v === 'ok' ? (text ?? '') : null); } };
    cur = d; fire();
  });
}
/** js/market.js ask(): 취소 / okText → true when confirmed. */
export async function confirmAsk(title: string, lines: string[], okText: string, danger?: boolean) {
  return (await ask(title, lines, [['no', '취소', 'secondary'], ['ok', okText, danger ? 'danger' : 'primary']])) === 'ok';
}
export const dialogOpen = () => !!cur;
export function closeDialog() { if (cur) cur.done(null); }
export function useDialog(): Dlg | null {
  useSyncExternalStore((f) => { subs.add(f); return () => { subs.delete(f); }; }, () => ver);
  return cur;
}
