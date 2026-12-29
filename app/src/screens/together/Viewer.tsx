// Photo viewer + slideshow of the 행사 앨범 / 공유 앨범 (live js/eventkit.js openViewer / slideshow).
import { useEffect, useRef, useState } from 'react';
import { useT } from '../../engine/i18n';
import { saveBlob, toast, reduceMotion } from '../../engine/together/common';
import { Button } from '../../components/Button';
import s from './Viewer.module.css';

export interface ViewOpts { blob?: Blob | null; src?: string; cap: string; name: string; fetch?: () => Promise<Blob>; prev?: (() => void) | null; next?: (() => void) | null; del?: () => Promise<boolean> }
export function Viewer({ o, onClose }: { o: ViewOpts; onClose: () => void }) {
  const t = useT(); const [url, setUrl] = useState('');
  useEffect(() => { if (!o.blob) { setUrl(o.src || ''); return; } const u = URL.createObjectURL(o.blob); setUrl(u); return () => URL.revokeObjectURL(u); }, [o]);
  useEffect(() => {
    const k = (e: KeyboardEvent) => { if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); onClose(); } else if (e.key === 'ArrowLeft' && o.prev) { e.preventDefault(); o.prev(); } else if (e.key === 'ArrowRight' && o.next) { e.preventDefault(); o.next(); } };
    document.addEventListener('keydown', k, true); return () => document.removeEventListener('keydown', k, true);
  }, [o, onClose]);
  const save = async () => {
    let b = o.blob || null; if (!b && o.fetch) { try { b = await o.fetch(); } catch (e) { b = null; } }
    if (!b) { toast('사진을 받지 못했어요. 인터넷 연결을 확인해 주세요'); return; }
    try { await saveBlob(b, o.name || 'momentcut.jpg'); } catch (e) { toast('저장하지 못했어요'); }
  };
  return <div className={s.view} role="dialog" aria-modal="true" aria-label={t('사진 크게 보기')}>
    {url && <img src={url} alt={t('행사 네컷')} />}
    <div className={s.cap} aria-live="polite">{o.cap}</div>
    <div className={s.row}>
      <Button aria-label={t('이전 사진')} disabled={!o.prev} onClick={() => o.prev && o.prev()}>‹</Button>
      <Button variant="primary" autoFocus onClick={save}>{t('저장')}</Button>
      {o.del && <Button onClick={async () => { if (await o.del!()) onClose(); }}>{t('지우기')}</Button>}
      <Button onClick={onClose}>{t('닫기')}</Button>
      <Button aria-label={t('다음 사진')} disabled={!o.next} onClick={() => o.next && o.next()}>›</Button>
    </div>
  </div>;
}
/** Fullscreen slideshow; `next()` returns the next picture {src, cap} (5 s each, new photos join while it runs). */
export function Slideshow({ next, onClose }: { next: () => Promise<{ src: string; cap: string } | null>; onClose: () => void }) {
  const t = useT(); const box = useRef<HTMLDivElement>(null);
  const [cur, setCur] = useState<{ src: string; cap: string } | null>(null); const [fade, setFade] = useState(false);
  useEffect(() => {
    let alive = true, tm: any = 0;
    try { const el: any = box.current; if (el && el.requestFullscreen && !document.fullscreenElement) el.requestFullscreen().catch(() => {}); } catch (e) { /* */ }
    const step = async () => {
      const n = await next(); if (!alive) return; if (!n) { onClose(); return; }
      if (reduceMotion()) setCur(n); else { setFade(true); setTimeout(() => { if (alive) { setCur(n); setFade(false); } }, 450); }
      tm = setTimeout(step, 5000);
    };
    step();
    const k = (e: KeyboardEvent) => { if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); onClose(); } };
    document.addEventListener('keydown', k, true);
    return () => { alive = false; clearTimeout(tm); document.removeEventListener('keydown', k, true); try { if (document.fullscreenElement && document.exitFullscreen) document.exitFullscreen().catch(() => {}); } catch (e) { /* */ } };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  return <div ref={box} className={s.show} role="dialog" aria-modal="true" aria-label={t('슬라이드쇼')}>
    {cur && <img src={cur.src} alt="" className={fade ? s.fade : ''} />}
    <div className={s.t}>{cur ? cur.cap : ''}</div>
    <Button className={s.x} autoFocus onClick={onClose}>{t('닫기')}</Button>
  </div>;
}
