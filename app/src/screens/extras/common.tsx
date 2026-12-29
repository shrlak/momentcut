// Small pieces the extension sheets share: open state bound to a module's UI.open, progress bar, size text.
import { useEffect, useState } from 'react';
import { UI } from '../../engine/extras';
import { onRoute } from './route';
import s from './common.module.css';

/** [open, setOpen] wired to UI[name].open() (MC.flipbook.open() …) and closed when leaving `screen` (live onShow). */
export function useSheet(name: keyof typeof UI, route?: string): [boolean, (v: boolean) => void] {
  const [open, setOpen] = useState(false);
  useEffect(() => { UI[name].open = () => setOpen(true); UI[name].close = () => setOpen(false); return () => { UI[name].open = null; UI[name].close = null; }; }, [name]);
  useEffect(() => (route ? onRoute((r) => { if (r !== route) setOpen(false); }) : undefined), [route]);
  return [open, setOpen];
}
export function Progress({ p, text }: { p: number | null; text: string }) {
  if (p == null) return null;
  return (
    <div className={s.prog}>
      <div className={s.bar} role="presentation"><i style={{ width: Math.round(Math.max(0, Math.min(1, p)) * 100) + '%' }} /></div>
      <span aria-live="polite">{text}</span>
    </div>
  );
}
export const kb = (n: number) => n >= 1048576 ? (n / 1048576).toFixed(1) + 'MB' : Math.max(1, Math.round(n / 1024)) + 'KB';
export const reduceMotion = () => { try { return matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (e) { return false; } };
export { s as commonStyles };
