// Route changes for the extension sheets (they close when leaving the editor, as the live onShow hooks did).
import { currentRoute } from '../../router';

const subs = new Set<(r: string) => void>();
let last = currentRoute();
addEventListener('hashchange', () => { const r = currentRoute(); if (r === last) return; last = r; subs.forEach((f) => { try { f(r); } catch (e) { console.warn(e); } }); });
export function onRoute(f: (r: string) => void) { subs.add(f); return () => { subs.delete(f); }; }
