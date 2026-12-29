// Small building blocks shared by the "more" screens (settings pages, account, gallery dialogs): the live .mcs-card,
// .mcs-kv, .mcs-row, calm / hint lines, a modal dialog (live .modal / .modal-card) and a slot for DOM nodes that other
// modules hand over (MC.shell.addSettingsSection). Styles: parts.module.css.
import { useEffect, useRef, type ReactNode } from 'react';
import { iconHTML } from '../../engine/more/icons';
import { useT } from '../../engine/i18n';
import s from './parts.module.css';

export function MCard({ title, children, className = '' }: { title?: ReactNode; children: ReactNode; className?: string }) {
  return <div className={s.card + ' ' + className} role={title ? 'group' : undefined} aria-label={typeof title === 'string' ? title : undefined}>{title && <h3 className={s.ch}>{title}</h3>}{children}</div>;
}
export function KV({ k, children }: { k: ReactNode; children: ReactNode }) { return <div className={s.kv}><span>{k}</span><b>{children}</b></div>; }
export function Row({ children, className = '' }: { children: ReactNode; className?: string }) { return <div className={s.row + ' ' + className}>{children}</div>; }
export function Calm({ children, className = '' }: { children: ReactNode; className?: string }) { return <p className={s.calm + ' ' + className}>{children}</p>; }
export function Hint({ children, className = '' }: { children: ReactNode; className?: string }) { return <p className={s.hint + ' ' + className}>{children}</p>; }
export function Lead({ children }: { children: ReactNode }) { return <p className={s.lead}>{children}</p>; }
export function Status({ children, err }: { children: ReactNode; err?: boolean }) { return <p className={s.status + (err ? ' ' + s.err : '')} role="status" aria-live="polite">{children}</p>; }
/** A settings / card icon: a line icon by name or emoji, else the emoji itself. */
export function LineIcon({ name, className = '' }: { name: string; className?: string }) {
  const html = iconHTML(name);
  return html ? <span className={className} aria-hidden="true" dangerouslySetInnerHTML={{ __html: html }} /> : <span className={className} aria-hidden="true">{name || '•'}</span>;
}
/** DOM nodes a live module handed to MC.shell.addSettingsSection — moved into this box while it is shown. */
export function DomNodes({ nodes }: { nodes: HTMLElement[] }) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => { const box = ref.current; if (!box) return; nodes.forEach((n) => box.appendChild(n)); return () => { nodes.forEach((n) => { if (n.parentNode === box) box.removeChild(n); }); }; }, [nodes]);
  return <div ref={ref} className={s.dom} />;
}
/** A centred modal dialog (the live .modal + .modal-card): Esc / a tap outside closes, focus stays inside. */
export function Modal({ open = true, onClose, title, children, labelId, wide, className = '', z }: { open?: boolean; onClose: () => void; title?: ReactNode; children: ReactNode; labelId?: string; wide?: boolean; className?: string; z?: number }) {
  const t = useT(); const card = useRef<HTMLDivElement>(null); const close = useRef(onClose); close.current = onClose;
  useEffect(() => {
    if (!open) return;
    const last = document.activeElement as HTMLElement | null;
    setTimeout(() => { const c = card.current; if (!c) return; const f = c.querySelector<HTMLElement>('input,textarea,select,[data-autofocus]') || c; try { f.focus({ preventScroll: true }); } catch (e) { /* */ } }, 30);
    return () => { try { last && last.isConnected && last.focus(); } catch (e) { /* */ } };
  }, [open]);
  if (!open) return null;
  const keys = (e: React.KeyboardEvent) => {
    if (e.key === 'Escape') { e.stopPropagation(); close.current(); return; }
    if (e.key !== 'Tab' || !card.current) return;
    const f = [...card.current.querySelectorAll<HTMLElement>('button,input,textarea,select,a[href],video[controls],audio[controls]')].filter((b) => !(b as HTMLButtonElement).disabled && b.offsetParent !== null);
    if (!f.length) return; const k = f.indexOf(document.activeElement as HTMLElement);
    if (e.shiftKey ? k <= 0 : k === f.length - 1) { e.preventDefault(); f[e.shiftKey ? f.length - 1 : 0].focus(); }
  };
  return (
    <div className={s.scrim} style={z ? { zIndex: z } : undefined} onClick={(e) => { if (e.target === e.currentTarget) close.current(); }} onKeyDown={keys}>
      <div ref={card} className={s.modal + (wide ? ' ' + s.wide : '') + ' ' + className} role="dialog" aria-modal="true" aria-labelledby={labelId} aria-label={!labelId && typeof title === 'string' ? title : undefined} tabIndex={-1}>
        <button type="button" className={s.x} aria-label={t('닫기')} onClick={() => close.current()}>×</button>
        {title && <h2 id={labelId} className={s.mt}>{title}</h2>}
        {children}
      </div>
    </div>
  );
}
