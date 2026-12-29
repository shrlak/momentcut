// 갤러리 (live js/shell.js s-library + js/library.js): finished 4-cuts kept on this device (IndexedDB
// 'momentcut-library'), per account. Who the photos belong to, the "이 기기에만" note with the space used, photos taken
// before signing in (→ 내 계정으로 옮기기), an open time capsule, the 우리 앨범 strip, 선택 (multi-select → 지우기), and a
// viewer: ‹ › (or ← →), 💾 저장하기, 공유하기, other modules' buttons (📚 앨범에 넣기 …) and 지우기.
import { useEffect, useRef, useState } from 'react';
import { useT, lang } from '../engine/i18n';
import { useServiceChange, useUser } from '../engine/useServices';
import { MCx } from '../engine/services';
import { confirmBox } from '../engine/more/ui';
import { viewerActions } from '../engine/more/compat';
import { fmtBytes } from './more/settings/Panes';
import { navigate } from '../router';
import { Page } from '../components/Page';
import { CapsuleNote } from './more/Capsule';
import { AlbumStrip } from './more/Album';
import s from './Gallery.module.css';

const dateText = (ts: number) => { try { return new Date(ts).toLocaleString(lang() === 'en' ? 'en-US' : 'ko-KR', { year: 'numeric', month: 'long', day: 'numeric', hour: 'numeric', minute: '2-digit' }); } catch (e) { return ''; } };
const fileNameOf = (it: any) => { const d = new Date(it.ts), p = (n: number) => String(n).padStart(2, '0'); return `momentcut-${d.getFullYear()}${p(d.getMonth() + 1)}${p(d.getDate())}-${p(d.getHours())}${p(d.getMinutes())}${p(d.getSeconds())}.${/png/.test(it.type) ? 'png' : 'jpg'}`; };
const canShareFiles = () => { try { return !!((navigator as any).canShare && (navigator as any).canShare({ files: [new File([new Blob(['x'], { type: 'image/jpeg' })], 'x.jpg', { type: 'image/jpeg' })] })); } catch (e) { return false; } };

export function Gallery() {
  const t = useT(); const L = useServiceChange('library'); const user = useUser();
  const [items, setItems] = useState<any[] | null>(null); const [selecting, setSelecting] = useState(false); const [sel, setSel] = useState<Set<string>>(new Set());
  const [use, setUse] = useState(''); const [local, setLocal] = useState(0); const [view, setView] = useState<number | null>(null);
  const urls = useRef(new Map<string, string>());
  const refresh = async () => {
    if (!L || !L.available) { setItems([]); return; }
    try {
      const list = await L.list(); setItems(list);
      const ids = new Set(list.map((x: any) => x.id)); setSel((p) => new Set([...p].filter((id) => ids.has(id)))); if (!list.length) setSelecting(false);
      const me = L.owner(); if (me !== 'local') { const c = await L.owners(); setLocal(c.local || 0); } else setLocal(0);
      const est = await L.estimate(); setUse(est.quota ? ` (${fmtBytes(est.usage)} / ${fmtBytes(est.quota)})` : '');
    } catch (e) { console.warn('[gallery]', e); }
  };
  useEffect(() => { refresh(); }, [L, user && user.id]);
  // live: L().onChange → redraw the grid (a new photo, a delete, a move)
  useEffect(() => { if (!L || typeof L.onChange !== 'function') return; const off = L.onChange(() => { refresh(); }); return () => { if (typeof off === 'function') off(); }; }, [L]);
  useEffect(() => () => { urls.current.forEach((u) => URL.revokeObjectURL(u)); urls.current.clear(); }, []);
  const thumb = (it: any) => { if (!it.thumb) return ''; let u = urls.current.get(it.id); if (!u) { u = URL.createObjectURL(it.thumb); urls.current.set(it.id, u); } return u; };
  const B = MCx().backend, A = MCx().auth;
  const who = B && B.configured && A && A.signedIn && A.signedIn() ? t('{0} 계정의 사진이에요', { 0: A.nameOf ? A.nameOf(A.user()) : t('내 계정') }) : t(B && B.configured ? '로그인하지 않고 찍은 사진이에요' : '이 기기에서 찍은 사진이에요');
  const all = !!items && sel.size === items.length;
  const del = async () => {
    const n = sel.size; if (!n) return;
    if (!(await confirmBox(t('사진 {0}장을 지울까요?', { 0: n }), t('이 기기의 갤러리에서 지워요. 사진첩에 저장한 사진은 그대로 남아요.'), t('지우기'), true))) return;
    await L.remove([...sel]); setSel(new Set()); setSelecting(false); MCx().toast(`${n}장을 지웠어요`); refresh();
  };
  return (
    <Page width="lg">
      <div className={s.head}><div><h1>{t('갤러리')}</h1><p>{who}</p></div></div>
      <div className={s.note} role="note"><span aria-hidden="true">📱</span><span><b>{t('이 기기에만 저장돼요.')}</b> {t('사이트 데이터를 지우면 사라지니 사진첩에도 저장하세요.')}{use}</span></div>
      {local > 0 && <div className={s.note}><span aria-hidden="true">👤</span><span className={s.grow}>{t('로그인하지 않고 담은 사진이 {0}장 있어요.', { 0: local })}</span>
        <button type="button" className={s.sec} onClick={async () => { await L.move('local', L.owner()); MCx().toast(`${local}장을 옮겼어요`); refresh(); }}>{t('내 계정으로 옮기기')}</button></div>}
      <CapsuleNote />
      <AlbumStrip />
      {items && items.length > 0 && <div className={s.tools}>
        {!selecting ? <><span className={s.count}>{t('{0}장', { 0: items.length })}</span><button type="button" className={s.sec} onClick={() => { setSelecting(true); setSel(new Set()); }}>{t('선택')}</button></>
          : <><span className={s.count} aria-live="polite">{t('{0}장 골랐어요', { 0: sel.size })}</span>
            <button type="button" className={s.sec} onClick={() => setSel(all ? new Set() : new Set(items.map((x) => x.id)))}>{t(all ? '모두 풀기' : '모두 고르기')}</button>
            <button type="button" className={s.sec + ' ' + s.danger} disabled={!sel.size} onClick={del}>{t('지우기')}</button>
            <button type="button" className={s.sec} onClick={() => { setSelecting(false); setSel(new Set()); }}>{t('완료')}</button></>}
      </div>}
      {items === null ? <p className={s.calm}>{t('불러오는 중이에요…')}</p>
        : !L || !L.available ? <div className={s.empty}>{t('이 브라우저에서는 사진을 보관할 수 없어요. 사진첩에 저장해 주세요.')}</div>
        : !items.length ? <div className={s.empty}><p>{t('아직 담긴 사진이 없어요. 네컷을 저장하거나 QR로 받으면 여기에 모여요.')}</p>
          <button type="button" className={s.pri} onClick={() => navigate('/start')}>{t('📸 촬영하러 가기')}</button></div>
        : <div className={s.lib + (selecting ? ' ' + s.selecting : '')}>{items.map((it, i) => (
          <button key={it.id} type="button" data-id={it.id} aria-pressed={selecting ? sel.has(it.id) : undefined} aria-label={dateText(it.ts) + ' ' + t('네컷 사진') + (selecting ? '' : ', ' + t('크게 보기'))}
            onClick={() => { if (selecting) setSel((p) => { const n = new Set(p); if (n.has(it.id)) n.delete(it.id); else n.add(it.id); return n; }); else setView(i); }}>
            {thumb(it) ? <img src={thumb(it)} alt="" loading="lazy" decoding="async" /> : <span>🖼️</span>}<span className={s.ck} aria-hidden="true">✓</span></button>))}</div>}
      {view != null && items && items.length > 0 && <Viewer items={items} start={view} onClose={(id) => { setView(null); refresh().then(() => { const b = id && document.querySelector<HTMLElement>(`[data-id="${id}"]`); try { b && b.focus(); } catch (e) { /* */ } }); }} onDeleted={refresh} />}
    </Page>
  );
}

function Viewer({ items: list0, start, onClose, onDeleted }: { items: any[]; start: number; onClose: (id?: string) => void; onDeleted: () => void }) {
  const t = useT(); const L = MCx().library; const [items, setItems] = useState(list0); const [i, setI] = useState(start); const [cur, setCur] = useState<{ item: any; blob: Blob | null; url: string } | null>(null);
  const wrap = useRef<HTMLDivElement>(null); const save = useRef<HTMLButtonElement>(null);
  const shareOK = canShareFiles() || typeof MCx().shareBlob === 'function';
  useEffect(() => {
    let alive = true, url = '';
    const it = items[(i + items.length) % items.length];
    L.get(it.id).then((r: any) => { if (!alive) return; const blob = r && r.blob; url = blob ? URL.createObjectURL(blob) : ''; setCur({ item: it, blob, url }); }).catch(() => setCur({ item: it, blob: null, url: '' }));
    return () => { alive = false; if (url) URL.revokeObjectURL(url); };
  }, [i, items]);
  useEffect(() => { setTimeout(() => { try { save.current?.focus(); } catch (e) { /* */ } }, 20); }, []);
  const k = (i + items.length) % items.length; const it = items[k];
  const go = (d: number) => setI((x) => (x + d + items.length) % items.length);
  const close = () => onClose(cur && cur.item && cur.item.id);
  const keys = (e: React.KeyboardEvent) => {
    if (e.key === 'Escape') { e.stopPropagation(); close(); }
    else if (e.key === 'ArrowLeft' && items.length > 1) { e.preventDefault(); go(-1); }
    else if (e.key === 'ArrowRight' && items.length > 1) { e.preventDefault(); go(1); }
    else if (e.key === 'Tab' && wrap.current) {
      const f = [...wrap.current.querySelectorAll<HTMLButtonElement>('button')].filter((b) => !b.hidden && !b.disabled);
      const j = f.indexOf(document.activeElement as HTMLButtonElement); e.preventDefault(); f[(j + (e.shiftKey ? -1 : 1) + f.length) % f.length].focus();
    }
  };
  // a route change away from the gallery closes it (live onShow)
  useEffect(() => { const f = () => { if (!location.hash.startsWith('#/gallery')) onClose(); }; addEventListener('hashchange', f); return () => removeEventListener('hashchange', f); }, []);
  return (
    <div ref={wrap} className={s.view} role="dialog" aria-modal="true" aria-label={t('사진 크게 보기')} onKeyDown={keys}
      onClick={(e) => { const tg = e.target as HTMLElement; if (tg === wrap.current || tg.classList.contains(s.vimg)) close(); }}>
      <button type="button" className={s.x} aria-label={t('닫기')} onClick={close}>×</button>
      {items.length > 1 && <><button type="button" className={s.nav + ' ' + s.prev} aria-label={t('이전 사진')} onClick={() => go(-1)}>‹</button>
        <button type="button" className={s.nav + ' ' + s.next} aria-label={t('다음 사진')} onClick={() => go(1)}>›</button></>}
      <div className={s.vimg}>{cur && cur.url && <img src={cur.url} alt={t('{0}에 찍은 네컷 사진', { 0: dateText(cur.item.ts) })} />}</div>
      <div className={s.vbar}>
        <div className={s.vdate} aria-live="polite">{`${dateText(it.ts)} · ${k + 1} / ${items.length}`}</div>
        <button ref={save} type="button" className={s.pri} onClick={async () => {
          if (!cur || !cur.blob) return; const ok = await MCx().saveBlob(cur.blob, fileNameOf(cur.item));
          if (ok && !((window as any).Capacitor && (window as any).Capacitor.isNativePlatform && (window as any).Capacitor.isNativePlatform())) MCx().toast(MCx().IS_TOUCH ? '공유 창에서 이미지 저장을 누르면 사진첩에 들어가요' : '사진을 저장했어요');
        }}>{t('💾 저장하기')}</button>
        {shareOK && <button type="button" className={s.sec} onClick={async () => {
          if (!cur || !cur.blob) return; const name = fileNameOf(cur.item);
          try { if (typeof MCx().shareBlob === 'function') { await MCx().shareBlob(cur.blob, name); return; } await navigator.share({ files: [new File([cur.blob], name, { type: cur.blob.type || 'image/jpeg' })], title: 'Moment Cut' } as any); }
          catch (e: any) { if (!e || e.name !== 'AbortError') MCx().toast('공유하지 못했어요'); }
        }}>{t('공유하기')}</button>}
        {viewerActions.map((a) => <button key={a.id} type="button" className={s.sec} data-va={a.id} onClick={() => { if (cur && cur.item) { try { a.onClick(cur.item, cur.blob); } catch (e) { console.warn('[gallery] viewer action', e); } } }}>{t(a.label)}</button>)}
        <button type="button" className={s.sec + ' ' + s.danger} onClick={async () => {
          if (!cur || !cur.item) return;
          if (!(await confirmBox(t('이 사진을 지울까요?'), t('이 기기의 갤러리에서 지워요. 사진첩에 저장한 사진은 그대로 남아요.'), t('지우기'), true))) return;
          await L.remove([cur.item.id]); const rest = items.filter((x) => x.id !== cur.item.id); MCx().toast('지웠어요'); onDeleted();
          if (!rest.length) { onClose(); return; } setItems(rest); setI(Math.min(k, rest.length - 1));
        }}>{t('지우기')}</button>
      </div>
    </div>
  );
}
