// 공유 앨범 (?album=<22-char id>, live s-album): guests view the event's online album, save one photo or a ZIP, slideshow.
import { useEffect, useState } from 'react';
import { useT, lang } from '../../engine/i18n';
import { useStore } from '../../engine/together/common';
import * as K from '../../engine/together/eventkit';
import { Button } from '../../components/Button';
import { Viewer, Slideshow, type ViewOpts } from './Viewer';
import u from './ui.module.css';
import s from './EvAlbum.module.css';

export function SharedAlbum({ id }: { id: string }) {
  const t = useT(); const sh = useStore(K.shared);
  const [view, setView] = useState<ViewOpts | null>(null); const [show, setShow] = useState(false); const [zipLbl, setZipLbl] = useState<string | null>(null);
  useEffect(() => { K.openShared(id); }, [id]);
  const v = sh.view;
  if (v.state === 'loading') return <main className={s.page}><div className={u.head}><h2>{t('공유 앨범')}</h2><p>{t('불러오는 중…')}</p></div></main>;
  if (v.state === 'calm') return <main className={s.page}><div className={u.head}><h2>{t('공유 앨범')}</h2></div><div className={u.card}><p className={u.calm}>{t(v.text)}</p>{v.sub && <p>{t(v.sub)}</p>}</div></main>;
  const photos = v.photos;
  const open = (i: number) => { const p = photos[i]; if (!p) return;
    setView({ src: K.sharedUrl(v, p), cap: `${i + 1} / ${photos.length}`, name: `${K.fileSafe(v.title)}-${String(photos.length - i).padStart(3, '0')}.jpg`, fetch: () => K.fetchShared(v, p),
      prev: i > 0 ? () => open(i - 1) : null, next: i < photos.length - 1 ? () => open(i + 1) : null }); };
  let si = 0;
  const nextShow = async () => { if (!photos.length) return null; const i = si % photos.length; si = i + 1; return { src: K.sharedUrl(v, photos[i]), cap: `${i + 1} / ${photos.length}` }; };
  return <main className={s.page}>
    <div className={u.head}><h2 tabIndex={-1}>{v.title}</h2><p>{v.sub}</p></div>
    <div className={u.row}>
      <Button variant="primary" disabled={!photos.length} onClick={() => setShow(true)}>▶ {t('슬라이드쇼')}</Button>
      <Button disabled={!photos.length || zipLbl != null} onClick={() => K.zipShared(setZipLbl)}>{zipLbl || t('모두 저장 (ZIP)')}</Button>
    </div>
    <div className={u.card}>{photos.length ? <div className={s.grid} role="group" aria-label={t('앨범 사진')}>
      {photos.map((p: any, i: number) => <button key={p.id} type="button" aria-label={t(`사진 ${i + 1} 크게 보기`)} onClick={() => open(i)}><img src={K.sharedUrl(v, p)} alt="" loading="lazy" decoding="async" /></button>)}
    </div> : <div className={s.empty}>{t('아직 올라온 사진이 없어요. 조금 뒤 다시 열어 주세요.')}</div>}</div>
    <p className={u.small}>{(v.expiresAt ? t(new Date(v.expiresAt).toLocaleDateString(lang() === 'en' ? 'en-US' : 'ko-KR') + '까지 볼 수 있어요.') + ' ' : '') + t('Moment Cut으로 만든 앨범이에요.')}</p>
    {view && <Viewer o={view} onClose={() => setView(null)} />}
    {show && <Slideshow next={nextShow} onClose={() => setShow(false)} />}
  </main>;
}
