import type { ReactNode } from 'react';
import s from './Page.module.css';

/** One screen's frame: centred column, room for the tab bar. `width` = max content width. */
export function Page({ children, width = 'md', className = '', center }: { children: ReactNode; width?: 'sm' | 'md' | 'lg' | 'xl'; className?: string; center?: boolean }) {
  return <main className={[s.page, s[width], center ? s.center : '', className].join(' ')}>{children}</main>;
}
export function Title({ children, sub }: { children: ReactNode; sub?: ReactNode }) {
  return <div className={s.title}><h1>{children}</h1>{sub && <p>{sub}</p>}</div>;
}
