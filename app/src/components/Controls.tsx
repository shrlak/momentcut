// Small form controls: segmented choice, chips, switch, text field, section card.
import type { ReactNode, InputHTMLAttributes } from 'react';
import s from './Controls.module.css';

export function Segmented<T extends string | number>({ options, value, onChange, label, className = '' }:
  { options: { v: T; label: ReactNode; disabled?: boolean; hidden?: boolean; title?: string }[]; value: T; onChange: (v: T) => void; label?: string; className?: string }) {
  return (
    <div className={s.seg + ' ' + className} role="group" aria-label={label}>
      {options.filter((o) => !o.hidden).map((o) => (
        <button key={String(o.v)} type="button" className={o.v === value ? s.on : ''} aria-pressed={o.v === value}
          disabled={o.disabled} title={o.title} onClick={() => onChange(o.v)}>{o.label}</button>
      ))}
    </div>
  );
}
export function Chips({ items, isOn, onPick, label }: { items: { id: string; name: string }[]; isOn: (id: string) => boolean; onPick: (id: string) => void; label?: string }) {
  return (
    <div className={s.chips} role="group" aria-label={label}>
      {items.map((it) => <button key={it.id} type="button" className={isOn(it.id) ? s.on : ''} aria-pressed={isOn(it.id)} onClick={() => onPick(it.id)}>{it.name}</button>)}
    </div>
  );
}
export function Switch({ checked, onChange, children }: { checked: boolean; onChange: (v: boolean) => void; children: ReactNode }) {
  return (
    <label className={s.switch}>
      <span>{children}</span>
      <input type="checkbox" role="switch" checked={checked} onChange={(e) => onChange(e.target.checked)} />
      <i aria-hidden="true" />
    </label>
  );
}
export function Field({ label, hint, children, className = '' }: { label: ReactNode; hint?: ReactNode; children: ReactNode; className?: string }) {
  return <label className={s.field + ' ' + className}><span className={s.flabel}>{label}</span>{children}{hint && <span className={s.hint}>{hint}</span>}</label>;
}
export function TextInput(p: InputHTMLAttributes<HTMLInputElement>) { return <input {...p} className={s.input + ' ' + (p.className || '')} />; }
export function Card({ title, children, className = '', aside }: { title?: ReactNode; children: ReactNode; className?: string; aside?: ReactNode }) {
  return <section className={s.card + ' ' + className}>{(title || aside) && <div className={s.cardHead}>{title && <h3>{title}</h3>}{aside}</div>}{children}</section>;
}
export function Label({ children }: { children: ReactNode }) { return <div className={s.label}>{children}</div>; }
