// Phone side of the QR transfer (?get=<peer id>&ed=…): receives the PNG / video / GIF and offers save buttons.
import { useEffect, useState } from 'react';
import * as E from '../engine';
import { startReceive, type RecvFile } from '../engine/export';
import { useT } from '../engine/i18n';
import { Mark, Wordmark } from '../components/Brand';
import { Button } from '../components/Button';
import { Page } from '../components/Page';
import s from './Receive.module.css';

export function Receive({ id }: { id: string }) {
  const t = useT();
  const [status, setStatus] = useState(t('연결하는 중…')); const [retry, setRetry] = useState(false);
  const [p, setP] = useState(0); const [files, setFiles] = useState<RecvFile[]>([]);
  useEffect(() => {
    const ed = E.edOk(new URLSearchParams(location.search).get('ed')); E.state.edition = ed; document.body.classList.toggle('ed-' + ed, ed !== 'xmas');
    startReceive(id, { status: (x, r) => { setStatus(x); setRetry(!!r); }, progress: setP, file: (f) => setFiles((l) => [...l, f]) });
  }, [id]);
  return (
    <Page width="sm" className={s.wrap}>
      <div className={s.brand}><Mark size={56} /><Wordmark size={30} /></div>
      <p role="status" className={s.status}>{status}</p>
      {retry && <Button onClick={() => location.reload()}>{t('다시 시도하기')}</Button>}
      <div className={s.bar}><i style={{ width: Math.round(p * 100) + '%' }} /></div>
      {files.map((f) => {
        const isV = f.type.startsWith('video'), gif = f.type === 'image/gif';
        const canShare = !!(navigator as any).canShare && (navigator as any).canShare({ files: [f.file] });
        return (
          <div key={f.name} className={s.item}>
            {isV ? <video src={f.url} controls playsInline /> : <img src={f.url} alt={t('네컷 사진')} />}
            <div className={s.row}>
              {canShare && <Button variant="primary" onClick={() => navigator.share({ files: [f.file] }).catch(() => {})}>{isV ? '🎬 ' + t('영상을 사진 앱에 저장') : gif ? '🎞️ ' + t('움직이는 네컷을 사진 앱에 저장') : '📲 ' + t('사진을 사진 앱에 저장')}</Button>}
              <a className={s.dl} href={f.url} download={f.name}>{isV ? '⬇️ ' + t('영상 파일로 받기') : gif ? '⬇️ ' + t('GIF 파일로 받기') : '⬇️ ' + t('사진 파일로 받기')}</a>
            </div>
          </div>
        );
      })}
    </Page>
  );
}
