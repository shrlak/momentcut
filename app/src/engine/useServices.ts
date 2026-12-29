// React hooks over the service modules (MC.backend user, MC.billing state, MC.wallet state, MC.library changes).
import { useEffect, useState } from 'react';
import { MCx } from './services';
import { onEngine } from './store';

/** The signed-in user ({id, is_anonymous, provider, name, email, photo}) or null; follows every auth change. */
export function useUser() {
  const [u, setU] = useState<any>(() => { try { return MCx().backend?.user?.() || null; } catch (e) { return null; } });
  useEffect(() => {
    let off: any = null; const hook = () => { const B = MCx().backend; if (B && B.onUser && !off) off = B.onUser((x: any) => setU(x)); };
    hook(); const un = onEngine(hook); return () => { un(); if (typeof off === 'function') off(); };
  }, []);
  return u;
}
/** Re-render when a service emits a change (MC.billing / MC.wallet / MC.library onChange). */
export function useServiceChange(name: 'billing' | 'wallet' | 'library') {
  const [, set] = useState(0);
  useEffect(() => {
    let off: any = null; const hook = () => { const S = MCx()[name]; if (S && S.onChange && !off) off = S.onChange(() => set((x) => x + 1)); };
    hook(); const un = onEngine(hook); return () => { un(); if (typeof off === 'function') off(); };
  }, [name]);
  return MCx()[name];
}
