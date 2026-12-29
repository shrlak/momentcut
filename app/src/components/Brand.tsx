import { Sym } from './Icon';
import s from './Brand.module.css';

/** "Moment CUT" wordmark (Playfair italic + spaced caps). */
export function Wordmark({ size = 24, className = '' }: { size?: number; className?: string }) {
  return <span className={s.wm + ' ' + className} style={{ fontSize: size }} aria-hidden="true"><i>Moment</i><b>Cut</b></span>;
}
export function Mark({ size = 34, full = false }: { size?: number; full?: boolean }) {
  return <Sym id={full ? 'mcMarkFull' : 'mcMark'} size={size} className={s.mark} />;
}
/** The hero block on home / start: big wordmark, a rule, one line under it. */
export function Hero({ sub }: { sub?: string }) {
  return <div className={s.hero}><Wordmark size={64} className={s.big} /><span className={s.rule} aria-hidden="true" />{sub && <p className={s.sub}>{sub}</p>}</div>;
}
