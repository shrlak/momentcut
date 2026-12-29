import { useEffect, useState } from 'react';
import s from './Toast.module.css';

let push: (t: string) => void = () => {};
/** Show a short message at the bottom (same role as the live app's toast()). */
export function toast(t: string) { if (t) push(t); }
export function ToastHost() {
  const [msg, setMsg] = useState(''); const [n, setN] = useState(0);
  useEffect(() => { push = (t) => { setMsg(t); setN((x) => x + 1); }; }, []);
  useEffect(() => { if (!msg) return; const id = setTimeout(() => setMsg(''), 2300); return () => clearTimeout(id); }, [msg, n]);
  return <div className={s.toast + (msg ? ' ' + s.show : '')} role="status" aria-live="polite">{msg}</div>;
}
