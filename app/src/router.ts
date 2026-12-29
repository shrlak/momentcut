// Tiny hash router: #/edit, #/settings/account … (hash routes need no server rewrites on GitHub Pages).
// Query parameters of the page itself (?get=…, ?ed=…, ?mc_ticket=…) stay in location.search, as on the live site.
import { useSyncExternalStore } from 'react';

const read = () => { const h = location.hash.replace(/^#/, ''); return h.startsWith('/') ? h.split('?')[0] : '/'; };
const subs = new Set<() => void>();
window.addEventListener('hashchange', () => subs.forEach((f) => f()));

export function navigate(to: string, replace = false) {
  if (read() === to) return;
  if (replace) { history.replaceState(history.state, '', '#' + to); subs.forEach((f) => f()); }
  else location.hash = to;
  window.scrollTo(0, 0);
}
export function back(fallback = '/') { if (history.length > 1) history.back(); else navigate(fallback); }
export const currentRoute = read;
export function useRoute(): string {
  return useSyncExternalStore((f) => { subs.add(f); return () => { subs.delete(f); }; }, read);
}
