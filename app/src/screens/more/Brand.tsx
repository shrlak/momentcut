// The brand block on link-opened pages (선물, 메시지): the mark over the "Moment Cut" wordmark (live index.html .recv-brand).
import { Mark, Wordmark } from '../../components/Brand';
import s from './Brand.module.css';
export function Brand() { return <div className={s.brand} aria-hidden="true"><span className={s.mark}><Mark size={56} /></span><span className={s.wm}><Wordmark size={46} /></span></div>; }
