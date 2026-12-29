import { useEffect, useState } from 'react';
import { useT } from '../engine/i18n';
import { setHideToast } from '../engine/native';
import s from './Toast.module.css';

let push: (t: string) => void = () => {};
/** Show a short message at the bottom (same role as the live app's toast()). Korean text is shown in the UI language,
 *  so the live modules' toasts (studio.js, billing.js … call MC.toast with Korean) read in English in English mode. */
export function toast(t: string) { if (t) push(t); }
export function ToastHost() {
  const t = useT();
  const [msg, setMsg] = useState(''); const [n, setN] = useState(0);
  useEffect(() => { push = (m) => { setMsg(m); setN((x) => x + 1); }; setHideToast(() => setMsg('')); }, []);
  useEffect(() => { if (!msg) return; const id = setTimeout(() => setMsg(''), 2300); return () => clearTimeout(id); }, [msg, n]);
  return <div className={s.toast + (msg ? ' ' + s.show : '')} role="status" aria-live="polite">{msg ? t(msg) : ''}</div>;
}
