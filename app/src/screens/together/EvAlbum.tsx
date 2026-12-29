// 🖼️ 행사 앨범 (live s-evalbum): the event's 4-cuts on this device (MC.library owner 'ev:<id>'), viewer, slideshow, ZIP,
// 모으기 on/off, and the online shared album (QR, link, upload progress, auto upload, delete).
import { useEffect, useState } from 'react';
import { useT, lang } from '../../engine/i18n';
import { useStore, MC, navigate } from '../../engine/together/common';
import * as K from '../../engine/together/eventkit';
import { Button } from '../../components/Button';
import { Qr } from './Qr';
import { Viewer, Slideshow, type ViewOpts } from './Viewer';
import u from './ui.module.css';
import s from './EvAlbum.module.css';

function useUrls(items: any[]) {
  const [urls, setUrls] = useState<string[]>([]);
  useEffect(() => { const l = items.map((it) => { try { return it.thumb ? URL.createObjectURL(it.thumb) : ''; } catch (e) { return ''; } }); setUrls(l); return () => l.forEach((x) => x && URL.revokeObjectURL(x)); }, [items]);
  return urls;
}
export function EvAlbum() {
  const t = useT(); const k = useStore(K.kit);
  const [view, setView] = useState<ViewOpts | null>(null); const [show, setShow] = useState(false); const [zipLbl, setZipLbl] = useState<string | null>(null);
  useEffect(() => { if (!k.album) { const e = K.albumEv(); if (e) K.openAlbum(e.id); else navigate('/eventkit'); } else K.reloadAlbum(); }, []);
  const urls = useUrls(k.album ? k.album.items : []);
  if (!k.album) return <main className={s.page} />;
  const ev = k.album.ev, items = k.album.items, n = items.length, L = MC().library;
  const open = async (j: number) => {
    const it = items[j]; if (!it) return; const blob = await K.getBlob(it.id);
    if (!blob) return;
    setView({ blob, cap: `${n - j} / ${n}`, name: `${K.fileSafe(ev.name)}-${String(n - j).padStart(3, '0')}.jpg`,
      prev: j < n - 1 ? () => open(j + 1) : null, next: j > 0 ? () => open(j - 1) : null, del: () => K.removePhoto(it.id) });
  };
  let si = 0;
  const nextShow = async () => {
    const list = L ? await L.list(K.owner(ev)).catch(() => []) : []; if (!list.length) return null;
    const i = si % list.length; si = i + 1; const b = await K.getBlob(list[i].id); if (!b) return null;
    return { src: URL.createObjectURL(b), cap: ev.name + ' · ' + `${i + 1} / ${list.length}` };
  };
  return <main className={s.page}>
    <div className={u.head}><h2 tabIndex={-1}>{ev.name + ' ' + t('앨범')}</h2><p>{[t(K.typeOf(ev.type).name), K.fmtDate(ev.date), t(`사진 ${n}장`)].filter(Boolean).join(' · ')}</p></div>
    <div className={u.row}>
      <Button variant="primary" disabled={!n} onClick={() => setShow(true)}>▶ {t('슬라이드쇼')}</Button>
      <Button disabled={!n || zipLbl != null} onClick={() => K.saveZipHost(setZipLbl)}>{zipLbl || t('ZIP으로 모두 저장')}</Button>
      <Button aria-pressed={ev.collect} onClick={() => { K.setCollect(ev, !ev.collect); }}>{t(ev.collect ? '모으는 중 · 멈추기' : '이 앨범에 모으기')}</Button>
      <Button onClick={() => navigate('/eventkit')}>{t('행사 맞춤')}</Button>
    </div>
    {!L && <div className={u.card}><p className={u.calm}>{t('이 브라우저는 기기에 사진을 보관할 수 없어서 행사 앨범을 쓸 수 없어요.')}</p></div>}
    <div className={u.card}>{n ? <div className={s.grid} role="group" aria-label={t('행사 앨범 사진')}>
      {items.map((it: any, i: number) => <button key={it.id} type="button" aria-label={t(`사진 ${n - i} 크게 보기`)} onClick={() => open(i)}>
        {urls[i] ? <img src={urls[i]} alt="" loading="lazy" decoding="async" /> : <span>🖼️</span>}
        {ev.uploaded[it.id] && <span className={s.up}>{t('올림')}</span>}</button>)}
    </div> : <div className={s.empty}>{t(ev.collect ? '아직 사진이 없어요. 네컷을 완성하면 여기에 모여요.' : '아직 사진이 없어요. "이 앨범에 모으기"를 켜고 촬영해 주세요.')}</div>}</div>
    <Online ev={ev} />
    {view && <Viewer o={view} onClose={() => setView(null)} />}
    {show && <Slideshow next={nextShow} onClose={() => setShow(false)} />}
  </main>;
}
function Online({ ev }: { ev: any }) {
  const t = useT(); const k = useStore(K.kit); const [msg, setMsg] = useState(''); const [busy, setBusy] = useState(false);
  let body;
  if (!K.isOnline()) body = <><p className={u.calm}>{t('손님이 링크로 보는 온라인 앨범은 준비하고 있어요.')}</p><p>{t('지금은 "ZIP으로 모두 저장"으로 사진을 묶어 손님들께 나눠 주세요. 사진은 이 기기에만 있어요.')}</p></>;
  else if (!K.isReal()) body = <><p className={u.calm}>{t('로그인하면 QR 하나로 손님 모두가 보고 저장하는 온라인 앨범을 만들 수 있어요.')}</p><div className={u.row}><Button variant="primary" onClick={() => navigate('/login')}>{t('로그인')}</Button></div></>;
  else if (!ev.album || (ev.album.expiresAt && ev.album.expiresAt < Date.now())) body = <>
    <p>{t('앨범 사진을 서버에 올려서, 손님이 QR이나 링크로 보고 저장할 수 있게 해요. 90일 뒤 자동으로 지워져요. 링크를 아는 사람은 누구나 볼 수 있어요.')}</p>
    <div className={u.row}><Button variant="primary" disabled={busy} onClick={async () => { setBusy(true); setMsg(''); const e = await K.createOnline(ev); setMsg(e); setBusy(false); }}>{t('온라인 앨범 만들기')}</Button></div>
    <p className={u.err} aria-live="polite">{t(msg)}</p></>;
  else {
    const url = K.albumUrl(ev), total = k.upTotal, done = k.upDone;
    body = <>
      <div className={s.qr}><Qr text={url} size={300} label={t('온라인 앨범 QR 코드')} className={s.qrc} />
        <div className={s.grow}><p className={u.calm}>{t('손님이 이 QR을 찍으면 앨범을 보고 저장할 수 있어요.')}</p><div className={u.link}>{url}</div>
          <div className={u.row}><Button onClick={async () => { try { await navigator.clipboard.writeText(url); MC().toast?.(t('링크를 복사했어요')); } catch (e) { /* */ } }}>{t('링크 복사')}</Button>
            <Button disabled={done >= total} onClick={() => K.uploadPending(ev, true)}>{t('새 사진 올리기')}</Button></div></div></div>
      <div className={u.bar} role="progressbar" aria-label={t('올린 사진')} aria-valuemin={0} aria-valuemax={total || 1} aria-valuenow={done}><i style={{ width: `${total ? Math.round(done / total * 100) : 0}%` }} /></div>
      <p aria-live="polite">{t(`${total}장 중 ${done}장 올렸어요`) + (ev.album.expiresAt ? ' · ' + t(`${new Date(ev.album.expiresAt).toLocaleDateString(lang() === 'en' ? 'en-US' : 'ko-KR')}까지 볼 수 있어요`) : '')}</p>
      <label className={u.check}><input type="checkbox" checked={ev.autoUpload} onChange={(e) => { ev.autoUpload = e.target.checked; K.save(); if (e.target.checked) K.uploadPending(ev); }} />
        <span>{t('새 사진 자동으로 올리기')}<small>{t('앨범에 모인 사진을 바로 온라인 앨범에도 올려요.')}</small></span></label>
      <div className={u.row}><Button onClick={() => K.deleteOnline(ev)}>{t('온라인 앨범 지우기')}</Button></div>
    </>;
  }
  return <div className={u.card} role="group" aria-labelledby="mcekOnT"><h3 id="mcekOnT">{t('온라인 공유 앨범')}</h3>{body}</div>;
}
