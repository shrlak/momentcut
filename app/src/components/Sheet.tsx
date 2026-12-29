// Modal bottom sheet (phones) / centred dialog (wider). Closes on Esc and on a tap outside.
import { useEffect, useRef, type ReactNode } from 'react';
import s from './Sheet.module.css';

export function Sheet({ open, onClose, title, children, wide }: { open: boolean; onClose: () => void; title?: ReactNode; children: ReactNode; wide?: boolean }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const last = document.activeElement as HTMLElement | null;
    const k = (e: KeyboardEvent) => { if (e.key === 'Escape') { e.stopPropagation(); onClose(); } };
    document.addEventListener('keydown', k, true); setTimeout(() => ref.current?.focus(), 0);
    return () => { document.removeEventListener('keydown', k, true); try { last?.focus(); } catch (e) { /* */ } };
  }, [open, onClose]);
  if (!open) return null;
  return (
    <div className={s.scrim} onClick={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <div className={s.sheet + (wide ? ' ' + s.wide : '')} role="dialog" aria-modal="true" aria-label={typeof title === 'string' ? title : undefined} tabIndex={-1} ref={ref}>
        <div className={s.head}>{title && <h2>{title}</h2>}<button type="button" className={s.x} onClick={onClose} aria-label="닫기">✕</button></div>
        {children}
      </div>
    </div>
  );
}
