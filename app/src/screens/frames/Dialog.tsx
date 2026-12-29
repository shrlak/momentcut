// The one open frame dialog (ask / askText from src/engine/frames/dialog.ts): focus stays inside, Esc and a tap outside close it.
import { useEffect, useRef, useState } from 'react';
import { useDialog } from '../../engine/frames/dialog';
import { useT } from '../../engine/i18n';
import { cx, uiStyles as u } from './ui';
import s from './Dialog.module.css';

export function FtDialogHost() {
  const d = useDialog();
  const t = useT();
  const box = useRef<HTMLDivElement>(null);
  const [text, setText] = useState('');
  useEffect(() => {
    if (!d) return;
    setText(d.input ? d.input.value : '');
    const prev = document.activeElement as HTMLElement | null;
    setTimeout(() => { const f = (box.current?.querySelector('input') || box.current?.querySelector('button')) as HTMLElement | null; try { f?.focus(); (f as HTMLInputElement)?.select?.(); } catch (e) { /* */ } }, 0);
    return () => { try { prev?.focus?.(); } catch (e) { /* */ } };
  }, [d]);
  if (!d) return null;
  const key = (e: React.KeyboardEvent) => {
    if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); d.done(null); }
    if (e.key === 'Tab') {   // keep focus inside
      const f = [...(box.current?.querySelectorAll('button,input') || [])] as HTMLElement[];
      if (!f.length) return;
      const i = f.indexOf(document.activeElement as HTMLElement);
      if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); }
    }
  };
  const lines = d.body == null ? [] : Array.isArray(d.body) ? d.body : [d.body];
  return (
    <div className={s.scrim} onClick={(e) => { if (e.target === e.currentTarget) d.done(null); }} onKeyDown={key}>
      <div ref={box} className={s.dlg} role="dialog" aria-modal="true" aria-labelledby="ftDlgT">
        <h3 id="ftDlgT">{t(d.title)}</h3>
        {lines.filter(Boolean).map((l, i) => <p key={i}>{t(l)}</p>)}
        {d.input && <input type="text" className={cx(u.text, s.in)} maxLength={d.input.max} value={text} aria-label={t(d.input.label)} autoComplete="off" spellCheck={false}
          onChange={(e) => setText(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); d.done('ok', text); } }} />}
        <div className={s.btns}>
          {d.buttons.map(([v, l, k]) => <button key={v} type="button" data-v={v} className={cx(u.btn, u.sm, k === 'primary' ? u.primary : u.secondary, k === 'danger' && s.danger)} onClick={() => d.done(v, text)}>{t(l)}</button>)}
        </div>
      </div>
    </div>
  );
}
