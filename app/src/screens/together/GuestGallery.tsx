// 📲 손님 폰 갤러리 (live s-gallery, js/gallery.js host): join QR, counters, newest-first grid, lightbox, fullscreen slideshow
// (new arrivals jump the queue, 5 s each), 모두 저장, 링크 복사, 닫기.
import { useEffect, useRef } from 'react';
import { useT } from '../../engine/i18n';
import { useStore, download, navigate } from '../../engine/together/common';
import * as G from '../../engine/together/guests';
import { Button } from '../../components/Button';
import { Qr } from './Qr';
import u from './ui.module.css';
import s from './GuestGallery.module.css';

export function GuestGallery() {
  const t = useT(); const g = useStore(G.gal); const ss = useRef<HTMLDivElement>(null);
  const n = g.photos.length;
  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      if (G.gal.slide.on) { if (e.key === 'Escape') { e.preventDefault(); G.slideStop(); } else if (e.key === 'ArrowRight' || e.key === ' ') { e.preventDefault(); G.slideNext(true); } return; }
      if (G.gal.lb >= 0) { if (e.key === 'Escape') { e.preventDefault(); G.lbClose(); } else if (e.key === 'ArrowLeft') { e.preventDefault(); G.lbMove(1); } else if (e.key === 'ArrowRight') { e.preventDefault(); G.lbMove(-1); } }
    };
    document.addEventListener('keydown', k); return () => document.removeEventListener('keydown', k);
  }, []);
  if (!G.hosting() && !g.open) return <main className={s.page}><div className={u.card}><p className={u.calm}>{t('손님 갤러리가 닫혀 있어요.')}</p><div className={u.row}><Button variant="primary" onClick={G.openGallery}>📲 {t('손님 폰으로 찍기')}</Button></div></div></main>;
  const lb = g.lb >= 0 ? g.photos[g.lb] : null, sl = g.slide.on ? g.photos[g.slide.i] : null;
  return (
    <main className={s.page}>
      <div className={s.head}>
        <div className={s.qrBox}><Qr text={g.url} size={260} label={t('손님용 QR 코드')} className={s.qr} /></div>
        <div className={s.info}>
          <h2>📲 {t('손님 폰 갤러리')}</h2>
          <p>{t('손님은 QR을 찍어 자기 폰으로 찍고 보내요')}</p>
          <p>{t('지금 고른 프레임이 손님 폰에도 그대로 적용돼요.')}</p>
          <p className={s.stat}>{t(g.status)}</p>
          {g.guests > 0 && <p className={s.stat}>{t('연결된 손님 ' + g.guests + '명')}</p>}
          <p className={s.count}>{t('받은 사진 ' + n + '장')}</p>
          <div className={u.row}>
            <Button variant="primary" disabled={!n} onClick={() => G.slideStart(ss.current)}>▶ {t('슬라이드쇼')}</Button>
            <Button disabled={!n || g.saving} onClick={G.saveAll}>💾 {t('모두 저장')}</Button>
            <Button onClick={G.copyLink}>🔗 {t('링크 복사')}</Button>
            <Button onClick={() => navigate('/start')}>📸 {t('내 네컷 찍기')}</Button>
            <Button onClick={G.closeGallery}>{t('닫기')}</Button>
          </div>
        </div>
      </div>
      {!n && <div className={s.empty}>{t('아직 받은 사진이 없어요. 손님이 사진을 보내면 여기에 바로 모여요.')}</div>}
      <div className={s.grid}>
        {g.photos.map((p, i) => ({ p, i })).reverse().filter(({ p }) => !p.bad).map(({ p, i }) => (
          <button key={p.no} type="button" aria-label={t('사진 ' + p.no + ' 크게 보기')} onClick={() => G.lbOpen(i)}>
            <img src={p.url} alt={t('손님 네컷 ' + p.no)} loading="lazy" onError={() => G.markBad(p)} />
            {p.isNew && <span className={s.new}>NEW</span>}<span className={s.no}>#{p.no}</span>
          </button>))}
      </div>
      {lb && <div className={s.ov} role="dialog" aria-label={t('사진 크게 보기')} onClick={(e) => { if (e.target === e.currentTarget) G.lbClose(); }}>
        <img src={lb.url} alt={t('받은 네컷 사진')} />
        <div className={s.cap}>{'#' + lb.no + ' · ' + t(n + '장 중')}</div>
        <div className={u.row}>
          <Button aria-label={t('더 최근 사진')} onClick={() => G.lbMove(1)}>◀</Button>
          <Button variant="primary" onClick={() => download(lb.blob, lb.name)}>💾 {t('저장')}</Button>
          <Button aria-label={t('이전 사진')} onClick={() => G.lbMove(-1)}>▶</Button>
          <Button onClick={G.lbClose}>{t('닫기')}</Button>
        </div>
      </div>}
      <div ref={ss} className={s.ov + ' ' + s.show} hidden={!g.slide.on} role="dialog" aria-label={t('슬라이드쇼')} onClick={G.slideStop}>
        {sl && <img key={sl.no} src={sl.url} alt={t('슬라이드쇼 사진')} className={s.fade} />}
        {sl && <div className={s.cap}>{'#' + sl.no + ' · ' + t('받은 사진 ' + n + '장') + ' · ' + t('눌러서 닫기')}</div>}
      </div>
    </main>
  );
}

/** Guest phone (?join=): the banner on the start screen. */
export function GuestBanner() {
  const t = useT(); const g = useStore(G.guest);
  if (!g.on) return null;
  return <div className={s.banner + (g.warn ? ' ' + s.warn : '')} role="status">{t(g.banner)}</div>;
}
/** Guest phone (?join=): 🎉 행사 갤러리로 보내기 in the editor. */
export function GuestSend() {
  const t = useT(); const g = useStore(G.guest);
  if (!g.on) return null;
  return <div className={s.gbox} data-mc-together="send">
    <Button variant="primary" disabled={g.sending} onClick={G.guestSend}>🎉 {t(g.sent ? '한 번 더 보내기' : '행사 갤러리로 보내기')}</Button>
    <div className={s.gst} role="status">{t(g.st)}</div>
  </div>;
}
