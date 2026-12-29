// Small controls of the frame screens (ports of js/frametab.js seg / slider / colorBtn / check / textIn / chips / fileBtn /
// openMenu). Every value change that edits the draft takes one undo step (hist), as on the live app.
import { createContext, useContext, useEffect, useRef, useState, type ReactNode, type CSSProperties } from 'react';
import { createPortal } from 'react-dom';
import { useT } from '../../engine/i18n';
import { hist } from '../../engine/frames/session';
import { PALETTE } from '../../engine/frames/session';
import { HEX } from '../../engine/frames/studio';
import s from './ui.module.css';

export const cx = (...a: (string | false | null | undefined)[]) => a.filter(Boolean).join(' ');

/* ---------- icons (js/frametab.js SVG + LICON, original line drawings) ---------- */
const SVG: Record<string, string> = {
  theme: '<path d="M12 3a9 9 0 1 0 0 18c1.1 0 1.6-.8 1.6-1.6 0-.5-.2-.9-.5-1.2-.3-.3-.5-.7-.5-1.2 0-.9.7-1.6 1.6-1.6H16a5 5 0 0 0 5-5C21 6.6 17 3 12 3z"/><circle cx="7.5" cy="11" r="1.2"/><circle cx="10" cy="7" r="1.2"/><circle cx="15" cy="7.5" r="1.2"/>',
  bg: '<rect x="3.5" y="3.5" width="17" height="17" rx="3"/><path d="M3.5 15l5-5 4 4 3-3 5 5"/>',
  slot: '<rect x="4" y="3" width="16" height="7.5" rx="1.5"/><rect x="4" y="13.5" width="16" height="7.5" rx="1.5"/>',
  text: '<path d="M5 6V4.5h14V6M12 4.5v15M9 19.5h6"/>',
  sticker: '<path d="M12 3.5l2.5 5.2 5.7.8-4.1 4 1 5.6L12 16.4l-5.1 2.7 1-5.6-4.1-4 5.7-.8z"/>',
  logo: '<circle cx="12" cy="12" r="8.5"/><path d="M8.5 15.5V8.5l3.5 4 3.5-4v7"/>',
  art: '<rect x="3.5" y="3.5" width="17" height="17" rx="2"/><rect x="7" y="7" width="10" height="10" rx="1" stroke-dasharray="2 2"/>',
  eye: '<path d="M2.5 12s3.5-6.5 9.5-6.5S21.5 12 21.5 12s-3.5 6.5-9.5 6.5S2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>',
  eyeoff: '<path d="M4 4l16 16M9.9 5.8A9.7 9.7 0 0 1 12 5.5c6 0 9.5 6.5 9.5 6.5a17 17 0 0 1-3 3.7M6.3 7.4A16 16 0 0 0 2.5 12s3.5 6.5 9.5 6.5c1.4 0 2.7-.3 3.8-.8"/>',
  lock: '<rect x="5.5" y="10.5" width="13" height="9.5" rx="2"/><path d="M8.5 10.5V8a3.5 3.5 0 0 1 7 0v2.5"/>',
  unlock: '<rect x="5.5" y="10.5" width="13" height="9.5" rx="2"/><path d="M8.5 10.5V8a3.5 3.5 0 0 1 6.8-1.2"/>',
  grip: '<circle cx="9" cy="7" r="1.2"/><circle cx="15" cy="7" r="1.2"/><circle cx="9" cy="12" r="1.2"/><circle cx="15" cy="12" r="1.2"/><circle cx="9" cy="17" r="1.2"/><circle cx="15" cy="17" r="1.2"/>',
  up: '<path d="M12 19V5M6 11l6-6 6 6"/>', down: '<path d="M12 5v14M6 13l6 6 6-6"/>',
  copy: '<rect x="8.5" y="8.5" width="11" height="11" rx="2"/><path d="M15.5 8.5V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v7.5a2 2 0 0 0 2 2h2.5"/>',
  rename: '<path d="M4 20h4l10.5-10.5-4-4L4 16v4zM13.5 6.5l4 4"/>', trash: '<path d="M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 13h9l1-13"/>',
  layers: '<path d="M12 3.5l9 4.5-9 4.5-9-4.5z"/><path d="M3 12.5l9 4.5 9-4.5"/><path d="M3 16.5l9 4.5 9-4.5" opacity=".55"/>',
  core: '<path d="M4 7h16M4 12h10M4 17h13"/>',
  undo: '<path d="M9 14L4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/>', redo: '<path d="M15 14l5-5-5-5"/><path d="M20 9H9.5a5.5 5.5 0 0 0 0 11H13"/>',
  zin: '<circle cx="11" cy="11" r="6.5"/><path d="M20 20l-4.3-4.3M8 11h6M11 8v6"/>', zout: '<circle cx="11" cy="11" r="6.5"/><path d="M20 20l-4.3-4.3M8 11h6"/>',
  png: '<path d="M12 4v11M7 10.5l5 5 5-5"/><path d="M5 19.5h14"/>', open: '<path d="M12 20V9M7 13.5l5-5 5 5"/><path d="M5 4.5h14"/>', plus: '<path d="M12 5v14M5 12h14"/>',
};
SVG.pin = SVG.sticker; SVG.overlay = SVG.art; SVG.photos = SVG.slot;
export function Ico({ id, size = 20, className }: { id: string; size?: number; className?: string }) {
  return <span className={cx(s.ico, className)} aria-hidden="true" dangerouslySetInnerHTML={{ __html: `<svg viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${SVG[id] || ''}</svg>` }} />;
}

/* ---------- a canvas element copied from a drawn source (thumbnails) ---------- */
export function CanvasCopy({ src, className, label }: { src: HTMLCanvasElement | null; className?: string; label?: string }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const c = ref.current; if (!c || !src) return;
    c.width = src.width || 40; c.height = src.height || 60;
    try { const x = c.getContext('2d'); if (x && src.width) { x.clearRect(0, 0, c.width, c.height); x.drawImage(src, 0, 0); } } catch (e) { /* */ }
  });
  return <canvas ref={ref} className={className} role={label ? 'img' : undefined} aria-label={label} />;
}
/** A canvas drawn by `draw(c)` whenever `dep` changes. */
export function DrawCanvas({ draw, dep, className, label, style }: { draw: (c: HTMLCanvasElement) => void; dep: unknown; className?: string; label?: string; style?: CSSProperties }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => { const c = ref.current; if (c) { try { draw(c); } catch (e) { console.warn(e); } } }, [dep]);   // eslint-disable-line react-hooks/exhaustive-deps
  return <canvas ref={ref} className={className} role={label ? 'img' : undefined} aria-label={label} style={style} />;
}

/* ---------- segmented choice ---------- */
export function Seg<V extends string>({ label, items, value, onPick, className, hide }: { label: string; items: [V, string][]; value: V | ''; onPick: (v: V) => void; className?: string; hide?: (v: V) => boolean }) {
  const t = useT();
  return (
    <div className={cx(s.seg, className)} role="group" aria-label={t(label)}>
      {items.map(([v, l]) => (hide && hide(v)) ? null : (
        <button key={v} type="button" className={v === value ? s.on : ''} aria-pressed={v === value} onClick={() => onPick(v)}>{t(l)}</button>
      ))}
    </div>
  );
}

/* ---------- slider: one undo step per drag ---------- */
export function Slider({ label, min, max, step, value, onInput, unit = '', className }: { label: string; min: number; max: number; step: number; value: number; onInput: (v: number) => void; unit?: string; className?: string }) {
  const t = useT();
  const started = useRef(false);
  return (
    <label className={cx(s.range, className)}>
      <span>{t(label)}</span>
      <input type="range" min={min} max={max} step={step} value={value} aria-label={t(label)}
        onPointerDown={() => { started.current = false; }}
        onChange={(e) => { if (!started.current) { hist(); started.current = true; } onInput(+e.target.value); }}
        onKeyUp={() => { started.current = false; }} onPointerUp={() => { started.current = false; }} />
      <output className={s.val}>{String(Math.round(value * 100) / 100) + unit}</output>
    </label>
  );
}

/* ---------- colour button + palette popover (one open at a time, shown over the tools panel) ---------- */
export const PopHost = createContext<HTMLElement | null>(null);
let openPop: { id: number; close: () => void } | null = null;
let popSeq = 0;
export function closePops() { if (openPop) openPop.close(); }
export function ColorBtn({ label, value, onPick }: { label: string; value: string; onPick: (v: string) => void }) {
  const t = useT();
  const host = useContext(PopHost);
  const [open, setOpen] = useState(false);
  const id = useRef(++popSeq);
  const btn = useRef<HTMLButtonElement>(null), pop = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const me = { id: id.current, close: () => setOpen(false) };
    if (openPop && openPop.id !== me.id) openPop.close();
    openPop = me;
    const down = (e: PointerEvent) => { const tg = e.target as Node; if (pop.current && !pop.current.contains(tg) && btn.current && !btn.current.contains(tg)) setOpen(false); };
    document.addEventListener('pointerdown', down, true);
    setTimeout(() => { const f = pop.current?.querySelector('[aria-pressed="true"]') as HTMLElement || pop.current?.querySelector('button') as HTMLElement; try { f?.focus(); } catch (e) { /* */ } }, 0);
    return () => { document.removeEventListener('pointerdown', down, true); if (openPop && openPop.id === me.id) openPop = null; try { btn.current?.focus(); } catch (e) { /* */ } };
  }, [open]);
  const pick = (v: string) => { if (!HEX.test(v)) return; hist(); onPick(v.toLowerCase()); };
  const cur = String(value).toLowerCase();
  const popEl = open ? (
    <div ref={pop} className={s.pop} role="dialog" aria-label={t(label) + ' ' + t('색')} onKeyDown={(e) => { if (e.key === 'Escape') { e.preventDefault(); setOpen(false); } }}>
      <div className={s.popt}>{t(label)}</div>
      <div className={s.pal}>{PALETTE.map((c) => <button key={c} type="button" style={{ background: c }} aria-label={c} aria-pressed={c === cur} onClick={() => pick(c)} />)}</div>
      <label className={s.native}><input type="color" value={HEX.test(value) ? value : '#ffffff'} aria-label={t(label) + ' ' + t('직접 고르기')} onChange={(e) => pick(e.target.value)} /><span>{t('직접 고르기')}</span></label>
      <button type="button" className={cx(s.btn, s.secondary, s.sm)} onClick={() => setOpen(false)}>{t('닫기')}</button>
    </div>
  ) : null;
  return (
    <>
      <button ref={btn} type="button" className={s.color} aria-haspopup="dialog" aria-expanded={open} aria-label={t(label) + ' ' + t('색 고르기')} onClick={() => setOpen(!open)}>
        <span className={s.sw} style={{ background: value }} /><span>{t(label)}</span>
      </button>
      {popEl && (host ? createPortal(popEl, host) : popEl)}
    </>
  );
}

export function Check({ label, checked, onChange }: { label: string; checked: boolean; onChange: (v: boolean) => void }) {
  const t = useT();
  return <label className={s.check}><input type="checkbox" checked={!!checked} onChange={(e) => { hist(); onChange(e.target.checked); }} /><span>{t(label)}</span></label>;
}
/** Text input that takes one undo step per focus. */
export function TextIn({ label, value, onChange, max = 30, ph = '', className, inputRef }: { label: string; value: string; onChange: (v: string) => void; max?: number; ph?: string; className?: string; inputRef?: React.Ref<HTMLInputElement> }) {
  const t = useT();
  const started = useRef(false);
  return <input ref={inputRef} type="text" className={cx(s.text, className)} maxLength={max} placeholder={t(ph)} aria-label={t(label)} value={value || ''}
    onFocus={() => { started.current = false; }} onChange={(e) => { if (!started.current) { hist(); started.current = true; } onChange(e.target.value); }} />;
}
export function Chips({ label, items, isOn, onPick, className }: { label: string; items: { id: string; name: string; font?: string; title?: string }[]; isOn: (v: string) => boolean; onPick: (v: string) => void; className?: string }) {
  const t = useT();
  return (
    <div className={cx(s.chips, className)} role="group" aria-label={t(label)}>
      {items.map((it) => <button key={it.id} type="button" title={it.title} className={isOn(it.id) ? s.on : ''} aria-pressed={!!isOn(it.id)} style={it.font ? { fontFamily: it.font } : undefined}
        onClick={() => { hist(); onPick(it.id); }}>{t(it.name)}</button>)}
    </div>
  );
}
export function FileBtn({ label, accept, onFile, className }: { label: string; accept: string; onFile: (f: File) => void; className?: string }) {
  const t = useT();
  return (
    <label className={cx(s.btn, s.secondary, s.sm, s.file, className)}>
      <span>{t(label)}</span>
      <input type="file" accept={accept} aria-label={t(label)} onChange={(e) => { const f = e.target.files && e.target.files[0]; e.target.value = ''; if (f) onFile(f); }} />
    </label>
  );
}
export function Btn({ children, onClick, kind = 'secondary', className, disabled, title, label }: { children: ReactNode; onClick: () => void; kind?: 'primary' | 'secondary' | 'danger'; className?: string; disabled?: boolean; title?: string; label?: string }) {
  return <button type="button" className={cx(s.btn, kind === 'primary' ? s.primary : s.secondary, s.sm, kind === 'danger' && s.danger, className)} disabled={disabled} title={title} aria-label={label} onClick={onClick}>{children}</button>;
}
export function IconBtn({ icon, label, onClick, disabled, className, pressed }: { icon: string; label: string; onClick: () => void; disabled?: boolean; className?: string; pressed?: boolean }) {
  const t = useT();
  return <button type="button" className={cx(s.ibtn, className)} aria-label={t(label)} title={t(label)} disabled={disabled} aria-pressed={pressed} onClick={onClick}><Ico id={icon} /></button>;
}
export const Sub = ({ children }: { children: string }) => { const t = useT(); return <div className={s.sub}>{t(children)}</div>; };
export const Note = ({ children, className }: { children: string; className?: string }) => { const t = useT(); return <div className={cx(s.note, className)}>{t(children)}</div>; };
export const Row = ({ children, className }: { children: ReactNode; className?: string }) => <div className={cx(s.row, className)}>{children}</div>;
export const Grow = ({ children }: { children: ReactNode }) => <div className={s.grow}>{children}</div>;

/* ---------- menu (⋯, PNG, 모양): a button and its popup list ---------- */
export function Menu({ label, items, children, className, btnClass, menuClass }: { label: string; items: [string, () => void, boolean?][]; children: ReactNode; className?: string; btnClass?: string; menuClass?: string }) {
  const t = useT();
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLDivElement>(null), btn = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    if (!open) return;
    const down = (e: PointerEvent) => { if (box.current && !box.current.contains(e.target as Node)) setOpen(false); };
    document.addEventListener('pointerdown', down, true);
    setTimeout(() => { try { (box.current?.querySelector('[role=menuitem]') as HTMLElement)?.focus(); } catch (e) { /* */ } }, 0);
    return () => document.removeEventListener('pointerdown', down, true);
  }, [open]);
  const key = (e: React.KeyboardEvent) => {
    const b = [...(box.current?.querySelectorAll('[role=menuitem]') || [])] as HTMLElement[], i = b.indexOf(document.activeElement as HTMLElement);
    if (e.key === 'Escape') { e.preventDefault(); setOpen(false); btn.current?.focus(); }
    else if (e.key === 'ArrowDown') { e.preventDefault(); b[(i + 1) % b.length]?.focus(); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); b[(i - 1 + b.length) % b.length]?.focus(); }
  };
  return (
    <div ref={box} className={cx(s.menuBox, className)}>
      <button ref={btn} type="button" className={btnClass} aria-haspopup="menu" aria-expanded={open} aria-label={label} onClick={() => setOpen(!open)}>{children}</button>
      {open && <div className={cx(s.menu, menuClass)} role="menu" onKeyDown={key}>
        {items.map(([l, fn, danger]) => <button key={l} type="button" role="menuitem" className={danger ? s.danger : ''} onClick={() => { setOpen(false); fn(); }}>{t(l)}</button>)}
      </div>}
    </div>
  );
}
export { s as uiStyles };
