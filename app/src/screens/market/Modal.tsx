// The market's dialog box (js/market.js openDialog): × button, Esc and a tap outside close it; focus goes to the main
// button and back to where it was. One open at a time (state.ts).
import { useEffect, useRef, type ReactNode } from 'react';
import { useT } from '../../engine/i18n';
import s from './Market.module.css';

export function Modal({ label, onClose, wide, children }: { label: string; onClose: () => void; wide?: boolean; children: ReactNode }) {
  const t = useT();
  const card = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const last = document.activeElement as HTMLElement | null;
    const id = setTimeout(() => { const f = card.current?.querySelector('[data-focus]') || card.current?.querySelector('button.' + s.primary + ',button:not([data-x]),input'); try { (f as HTMLElement)?.focus(); } catch (e) { /* */ } }, 30);
    return () => { clearTimeout(id); try { last?.focus?.(); } catch (e) { /* */ } };
  }, []);
  return (
    <div className={s.modal} role="dialog" aria-modal="true" aria-label={t(label)} onClick={(e) => { if (e.target === e.currentTarget) onClose(); }}
      onKeyDown={(e) => { if (e.key === 'Escape') { e.stopPropagation(); onClose(); } }}>
      <div ref={card} className={s.card + (wide ? ' ' + s.wide : '')}>
        <button type="button" data-x="" className={s.x} aria-label={t('닫기')} onClick={onClose}>×</button>
        {children}
      </div>
    </div>
  );
}
