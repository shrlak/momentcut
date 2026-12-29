// The header ⋯ menu (live js/shell.js "header ⋯ menu (narrow phones)"): at ≤ 560 px the header keeps 홈 and the profile
// picture; the occasional buttons — the plan badge (→ 요금제), 설정, 전체 화면 — are offered here instead.
// Esc / a tap outside closes it; ↑ ↓ move between the rows.
import { useEffect, useRef } from 'react';
import { isNative } from '../engine/native';
import { useT } from '../engine/i18n';
import { navigate } from '../router';
import { MCx } from '../engine/services';
import { chipText } from '../engine/more/paywall';
import { Icon, Sym } from '../components/Icon';
import s from './MenuSheet.module.css';

export function MenuSheet({ open, onClose }: { open: boolean; onClose: () => void }) {
  const t = useT(); const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    setTimeout(() => ref.current?.querySelector<HTMLElement>('button')?.focus(), 0);
    const out = (e: MouseEvent) => { if (ref.current && !ref.current.contains(e.target as Node)) onClose(); };
    const wide = () => { if (innerWidth > 560) onClose(); };
    document.addEventListener('click', out, true); addEventListener('resize', wide);
    return () => { document.removeEventListener('click', out, true); removeEventListener('resize', wide); };
  }, [open, onClose]);
  if (!open) return null;
  const chip = chipText();
  const run = (f: () => void) => { onClose(); f(); };
  const fs = () => { try { document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen(); } catch (e) { /* */ } };
  const keys = (e: React.KeyboardEvent) => {
    const list = [...(ref.current?.querySelectorAll<HTMLElement>('button') || [])]; const i = list.indexOf(document.activeElement as HTMLElement);
    if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); onClose(); }
    else if (e.key === 'ArrowDown') { e.preventDefault(); (list[(i + 1) % list.length] || list[0]).focus(); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); (list[(i - 1 + list.length) % list.length] || list[0]).focus(); }
    else if (e.key === 'Tab') onClose();
  };
  return (
    <div ref={ref} className={s.menu} role="menu" aria-label={t('더 보기')} onKeyDown={keys}>
      {chip && <button type="button" role="menuitem" onClick={() => run(() => MCx().pricing.open())}><span className={s.ico}><Icon name="star" size={20} /></span><span>{t(chip.title)}</span></button>}
      <button type="button" role="menuitem" onClick={() => run(() => navigate('/settings'))}><span className={s.ico}><Icon name="settings" size={20} /></span><span>{t('설정')}</span></button>
      {!isNative() && <button type="button" role="menuitem" onClick={() => run(fs)}><span className={s.ico}><Sym id="i-expand" size={20} /></span><span>{t('전체 화면')}</span></button>}
    </div>
  );
}
