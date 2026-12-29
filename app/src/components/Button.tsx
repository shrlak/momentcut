import type { ButtonHTMLAttributes, ReactNode } from 'react';
import s from './Button.module.css';

type Variant = 'primary' | 'secondary' | 'ghost' | 'link' | 'danger';
export function Button({ variant = 'secondary', size = 'md', block, icon, children, className = '', ...rest }:
  ButtonHTMLAttributes<HTMLButtonElement> & { variant?: Variant; size?: 'sm' | 'md' | 'lg'; block?: boolean; icon?: ReactNode }) {
  return <button type="button" className={[s.btn, s[variant], s[size], block ? s.block : '', className].join(' ')} {...rest}>{icon}{children}</button>;
}
