// 갤러리: finished 4-cuts kept on this device (js/library.js, IndexedDB 'momentcut-library'), per account.
import { useEffect, useState } from 'react';
import { useT } from '../engine/i18n';
import { useServiceChange } from '../engine/useServices';
import { download } from '../engine/export';
import { Page, Title } from '../components/Page';
import { Card } from '../components/Controls';
import { Button } from '../components/Button';
import { Sheet } from '../components/Sheet';
import { toast } from '../components/Toast';
import s from './Gallery.module.css';

export function Gallery() {
  const t = useT(); const L = useServiceChange('library');
  const [items, setItems] = useState<any[] | null>(null); const [open, setOpen] = useState<{ item: any; url: string; blob: Blob } | null>(null);
  const urls = useState(() => new Map<string, string>())[0];
  const refresh = () => { if (!L || !L.list) { setItems([]); return; } L.list().then((l: any[]) => setItems(l)).catch(() => setItems([])); };
  useEffect(() => { refresh(); }, [L]);
  const thumb = (it: any) => { if (!it.thumb) return ''; let u = urls.get(it.id); if (!u) { u = URL.createObjectURL(it.thumb); urls.set(it.id, u); } return u; };
  const show = async (it: any) => { const r = await L.get(it.id); if (r && r.blob) setOpen({ item: it, blob: r.blob, url: URL.createObjectURL(r.blob) }); };
  return (
    <Page width="lg">
      <Title sub={t('저장하거나 보낸 네컷이 이 기기에만 모여요. 서버에 올리지 않아요.')}>{t('갤러리')}</Title>
      {items === null ? <p>{t('불러오는 중이에요…')}</p> : !items.length ? <Card><p className={s.calm}>{t('아직 담긴 사진이 없어요. 네컷을 저장하면 여기에 모여요.')}</p></Card> : (
        <div className={s.grid}>{items.map((it) => <button key={it.id} type="button" className={s.cell} onClick={() => show(it)} aria-label={new Date(it.ts).toLocaleString()}>{thumb(it) && <img src={thumb(it)} alt="" />}</button>)}</div>
      )}
      <Sheet open={!!open} onClose={() => setOpen(null)} title={open ? new Date(open.item.ts).toLocaleDateString() : ''}>
        {open && <>
          <img src={open.url} alt="" className={s.big} />
          <div className={s.row}>
            <Button variant="primary" onClick={() => download(open.blob, `momentcut-${open.item.id}.${open.blob.type.includes('png') ? 'png' : 'jpg'}`)}>{t('내려받기')}</Button>
            <Button variant="danger" onClick={async () => { if (!confirm(t('이 사진을 지울까요?'))) return; await L.remove([open.item.id]); setOpen(null); toast(t('지웠어요')); refresh(); }}>{t('지우기')}</Button>
          </div>
        </>}
      </Sheet>
    </Page>
  );
}
