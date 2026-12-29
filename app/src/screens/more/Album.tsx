// 📚 우리 앨범 (live js/ouralbum.js): in 갤러리, tag 4-cuts with a group ("우리 가족", "지민이랑", …) and view a group as a
// book — a cover with the group's name, one 4-cut per page in date order, turned with a page-flip (none with reduced
// motion), arrow keys, swipe or ‹ ›. A group saves as one long image (split when very long) or a multi-page PDF.
// Everything stays on this device. Store, tags, PDF and long image are the live code (engine/more/legacy/ouralbum.js).
// Needs the 프로 월 구독 (MC.requirePro('album')), as live.
import { useEffect, useRef, useState } from 'react';
import * as O from '../../engine/more/legacy/ouralbum.js';
import { closeDialog, openDialog, dialogs, makeSignal } from '../../engine/more/ui';
import { useT } from '../../engine/i18n';
import { useServiceChange } from '../../engine/useServices';
import { MCx } from '../../engine/services';
import { Modal } from './parts';
import s from './Album.module.css';

export const albumSig = makeSignal();
O.onChange(() => albumSig.bump());
const reduceMotion = () => { try { return matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (e) { return false; } };
/** 우리 앨범 list (the 함께 > 더 즐기기 card and the gallery strip open this). */
export async function openAlbumList() {
  if (!O.L()) { MCx().toast('이 브라우저에서는 갤러리를 쓸 수 없어요'); return; }
  if (typeof MCx().requirePro === 'function' && !(await MCx().requirePro('album'))) return;   // 프로 월 구독 (js/billing.js)
  openDialog('album', { view: 'list' });
}
export function openBook(gid: string) { if (!O.group(gid)) { openAlbumList(); return; } openDialog('album', { view: 'book', gid }); }
export function editGroup(gid: string | null, opts?: { preselect?: string; after?: (g: any) => void }) { openDialog('albumEdit', { gid, ...(opts || {}) }); }

function useUrls() {
  const set = useRef(new Set<string>());
  useEffect(() => () => { set.current.forEach((u) => URL.revokeObjectURL(u)); set.current.clear(); }, []);
  return (b: Blob) => { const u = URL.createObjectURL(b); set.current.add(u); return u; };
}

export function AlbumOverlay({ view, gid }: { view: 'list' | 'book'; gid?: string }) {
  const t = useT(); albumSig.use(); const ref = useRef<HTMLDivElement>(null); const h2 = useRef<HTMLHeadingElement>(null); const last = useRef<HTMLElement | null>(null);
  const close = () => closeDialog('album');
  useEffect(() => { last.current = last.current || (document.activeElement as HTMLElement); return () => { try { last.current && last.current.isConnected && last.current.focus(); } catch (e) { /* */ } }; }, []);
  useEffect(() => { setTimeout(() => { try { h2.current?.focus({ preventScroll: true }); } catch (e) { /* */ } }, 30); }, [view, gid]);
  // a route change away from the gallery closes it (live onShow)
  useEffect(() => { const f = () => { if (!location.hash.startsWith('#/gallery')) close(); }; addEventListener('hashchange', f); return () => removeEventListener('hashchange', f); }, []);
  const keys = (e: React.KeyboardEvent) => {
    if (dialogs().albumEdit || dialogs().paywall) return;
    if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); close(); return; }
    if (e.key === 'Tab' && ref.current) {
      const f = [...ref.current.querySelectorAll<HTMLElement>('button,input,textarea,a[href]')].filter((b) => !(b as HTMLButtonElement).disabled);
      if (!f.length) return; const k = f.indexOf(document.activeElement as HTMLElement);
      if (e.shiftKey ? k <= 0 : k === f.length - 1) { e.preventDefault(); f[e.shiftKey ? f.length - 1 : 0].focus(); }
    }
  };
  const g = gid ? O.group(gid) : null;
  return (
    <div ref={ref} className={s.ov} role="dialog" aria-modal="true" aria-labelledby="mcoaT" onKeyDown={keys}>
      <div className={s.top}>
        {view === 'book' && <button type="button" className={s.sec} aria-label={t('앨범 목록')} onClick={() => openDialog('album', { view: 'list' })}>‹</button>}
        <h2 id="mcoaT" ref={h2} tabIndex={-1}>{view === 'book' && g ? g.emoji + ' ' + g.name : t('우리 앨범')}</h2>
        <button type="button" className={s.sec} aria-label={t('닫기')} onClick={close}>×</button>
      </div>
      {view === 'list' ? <AlbumList /> : g ? <Book key={g.id} gid={g.id} /> : null}
    </div>
  );
}
function AlbumList() {
  const t = useT(); const v = albumSig.use(); const [c, setC] = useState<Record<string, number> | null>(null);
  useEffect(() => { O.counts().then(setC).catch(() => setC({})); }, [v]);
  if (!c) return <div className={s.body} />;
  return <div className={s.body}>
    <p className={s.lead}>{t('같은 친구나 커플끼리 찍은 네컷을 모아 한 권처럼 넘겨 봐요. 앨범은 이 기기에만 있어요.')}</p>
    <div className={s.grid}>
      {O.mine().map((g: any) => <button key={g.id} type="button" className={s.cover} aria-label={t('{0} 앨범, 사진 {1}장', { 0: g.name, 1: c[g.id] || 0 })} onClick={() => openBook(g.id)}>
        <i aria-hidden="true">{g.emoji || '📚'}</i><b>{g.name}</b><small>{t('{0}장', { 0: c[g.id] || 0 })}</small></button>)}
      <button type="button" className={s.cover + ' ' + s.add} onClick={() => editGroup(null)}><i aria-hidden="true">＋</i><b>{t('새 앨범')}</b>
        <small>{t(c._all ? '사진을 골라 담아요' : '갤러리에 사진이 생기면 담을 수 있어요')}</small></button>
    </div>
  </div>;
}
function Book({ gid }: { gid: string }) {
  const t = useT(); const v = albumSig.use(); const [items, setItems] = useState<any[] | null>(null); const [i, setI] = useState(0); const [st, setSt] = useState('');
  const [turning, setTurning] = useState<null | { from: number; dir: number }>(null);
  const url = useUrls(); const cache = useRef(new Map<string, string>()); const [, force] = useState(0);
  const g = O.group(gid);
  useEffect(() => { O.itemsOf(gid).then((x: any[]) => setItems(x.slice(0, O.MAX_PAGES))); }, [gid, v]);
  const n = items ? items.length + 2 : 0;
  const loadFull = async (it: any) => {
    if (!it || cache.current.has(it.id)) return;
    try { const r = await O.L().get(it.id); if (r && r.blob) { cache.current.set(it.id, url(r.blob)); force((x) => x + 1); } } catch (e) { /* thumb stays */ }
  };
  useEffect(() => { if (items) [i, i + 1].forEach((k) => loadFull(items[k - 1])); }, [i, items]);
  const turn = (d: number) => {
    if (!items || turning) return; const k = i + d; if (k < 0 || k >= n) return;
    if (reduceMotion()) { setI(k); return; }
    setTurning({ from: i, dir: d }); setI(k); setTimeout(() => setTurning(null), 560);
  };
  const go = (k: number) => { if (!items || turning) return; setI(Math.max(0, Math.min(n - 1, k))); };
  useEffect(() => {
    const keys = (e: KeyboardEvent) => {
      if (dialogs().albumEdit || (e.target && /INPUT|TEXTAREA/.test((e.target as HTMLElement).tagName))) return;
      if (e.key === 'ArrowRight' || e.key === 'PageDown') { e.preventDefault(); turn(1); } else if (e.key === 'ArrowLeft' || e.key === 'PageUp') { e.preventDefault(); turn(-1); }
      else if (e.key === 'Home') { e.preventDefault(); go(0); } else if (e.key === 'End') { e.preventDefault(); go(n - 1); }
    };
    document.addEventListener('keydown', keys, true); return () => document.removeEventListener('keydown', keys, true);
  });
  const sx = useRef<number | null>(null);
  if (!items || !g) return <div className={s.body} />;
  if (!items.length) return <div className={s.body}><p className={s.empty}>{t('이 앨범에는 아직 사진이 없어요.')}</p>
    <div className={s.menu}><button type="button" className={s.pri} onClick={() => editGroup(gid)}>{t('사진 담기')}</button><button type="button" className={s.sec} onClick={() => editGroup(gid)}>{t('이름 · 표지 바꾸기')}</button></div></div>;
  const page = (k: number, cls = '') => {
    if (k === 0) {
      const first = items[0], lastI = items[items.length - 1];
      const range = O.mKo(first.ts) === O.mKo(lastI.ts) ? t(O.mKo(first.ts)) : t(O.mKo(first.ts)) + ' – ' + t(O.mKo(lastI.ts));
      return <div key={'p0' + cls} className={s.pg + ' ' + s.cov + ' ' + cls} role="group" aria-label={t('표지')}><i aria-hidden="true">{g.emoji || '📚'}</i><h3>{g.name}</h3><p>{range}</p><p>{t('네컷 {0}장', { 0: items.length })}</p><div className={s.wm} aria-hidden="true">Moment Cut</div></div>;
    }
    if (k === n - 1) return <div key={'pe' + cls} className={s.pg + ' ' + s.cov + ' ' + s.end + ' ' + cls} role="group" aria-label={t('뒤표지')}><i aria-hidden="true">✨</i><p>{t('다음 페이지는 또 함께 찍어요')}</p><div className={s.wm} aria-hidden="true">Moment Cut</div></div>;
    const it = items[k - 1]; const src = cache.current.get(it.id) || (it.thumb ? thumbUrl(it) : '');
    return <div key={'p' + k + cls} className={s.pg + ' ' + cls} role="group" aria-label={t('{0}쪽', { 0: k })}><img src={src} alt={t(O.dKo(it.ts) + '에 찍은 네컷')} /><div className={s.cap}>{t(O.dKo(it.ts))}</div><div className={s.no} aria-hidden="true">{k}</div></div>;
  };
  function thumbUrl(it: any) { const key = 't:' + it.id; let u = cache.current.get(key); if (!u) { u = url(it.thumb); cache.current.set(key, u); } return u; }
  const stObj = { set textContent(v: string) { setSt(v ? t(v) : ''); }, get textContent() { return st; } };
  return <>
    <div className={s.stage} onPointerDown={(e) => { sx.current = e.clientX; }} onPointerCancel={() => { sx.current = null; }}
      onPointerUp={(e) => { if (sx.current == null) return; const dx = e.clientX - sx.current; sx.current = null; if (Math.abs(dx) > 40) turn(dx < 0 ? 1 : -1); }}>
      <div className={s.book} role="region" aria-roledescription={t('책')} aria-label={t('{0} 앨범', { 0: g.name })}>
        {turning && turning.dir > 0 ? <>{page(i)}{page(turning.from, s.turnOut)}</>
          : turning && turning.dir < 0 ? <>{page(turning.from)}{page(i, s.turnIn)}</> : page(i)}
      </div>
    </div>
    <div className={s.nav}><button type="button" className={s.sec} aria-label={t('이전 쪽')} disabled={i === 0} onClick={() => turn(-1)}>‹</button>
      <span aria-live="polite">{i === 0 ? t('표지') : i === n - 1 ? t('끝') : `${i} / ${n - 2}`}</span>
      <button type="button" className={s.sec} aria-label={t('다음 쪽')} disabled={i === n - 1} onClick={() => turn(1)}>›</button></div>
    <div className={s.menu}>
      <button type="button" className={s.sec} onClick={() => editGroup(gid)}>{t('사진 넣기 · 빼기')}</button>
      <button type="button" className={s.sec} onClick={() => O.exportLong(gid, stObj)}>{t('🖼️ 긴 이미지로 저장')}</button>
      <button type="button" className={s.sec} onClick={() => O.exportPdf(gid, stObj)}>{t('📄 PDF로 저장')}</button>
    </div>
    <p className={s.st} role="status">{st}</p>
  </>;
}

/** 새 앨범 / 앨범 고치기 (over the overlay or the gallery). */
export function AlbumEdit({ gid, preselect, after }: { gid: string | null; preselect?: string; after?: (g: any) => void }) {
  const t = useT(); const g = gid ? O.group(gid) : null; const url = useUrls();
  const [all, setAll] = useState<any[] | null>(null); const [sel, setSel] = useState<Set<string>>(new Set()); const [name, setName] = useState(g ? g.name : ''); const [emoji, setEmoji] = useState(g ? g.emoji : O.EMOJI[0]);
  const nameRef = useRef<HTMLInputElement>(null);
  useEffect(() => { O.L().list(O.owner()).catch(() => []).then((a: any[]) => { setAll(a); setSel(new Set(g ? a.filter((x) => O.tagsOf(x.id).includes(g.id)).map((x) => x.id) : preselect ? [preselect] : [])); }); }, []);
  const close = () => closeDialog('albumEdit');
  if (!all) return null;
  const save = () => {
    const nm = O.clean(name, 20);
    if (!nm) { nameRef.current?.focus(); MCx().toast('앨범 이름을 적어 주세요'); return; }
    const gg = g || O.newGroup(nm, emoji); gg.name = nm; gg.emoji = emoji;
    all.forEach((x) => O.setTag(x.id, gg.id, sel.has(x.id)));
    O.save(); close();
    MCx().toast(g ? '앨범을 고쳤어요' : `“${nm}” 앨범을 만들었어요`);
    if (after) after(gg); else if (dialogs().album) openBook(gg.id);
  };
  return (
    <Modal onClose={close} title={t(g ? '앨범 고치기' : '새 앨범')} labelId="mcoaMT" z={245} className={s.card}>
      <label className={s.lbl} htmlFor="mcoaName">{t('앨범 이름')}</label>
      <input ref={nameRef} className={s.in} id="mcoaName" maxLength={20} placeholder={t('예) 우리 가족, 지민이랑')} value={name} onChange={(e) => setName(e.target.value)} />
      <div className={s.sug} role="group" aria-label={t('이름 추천')}>{(O.SUGGEST as string[]).map((x) => <button key={x} type="button" onClick={() => { setName(t(x)); nameRef.current?.focus(); }}>{t(x)}</button>)}</div>
      <span className={s.lbl}>{t('표지')}</span>
      <div className={s.sug} role="radiogroup" aria-label={t('표지 그림')}>{(O.EMOJI as string[]).map((e) => <button key={e} type="button" role="radio" aria-checked={e === emoji} aria-pressed={e === emoji} aria-label={t('표지 {0}', { 0: e })} onClick={() => setEmoji(e)}>{e}</button>)}</div>
      <span className={s.lbl}>{t('담을 사진')} · <span aria-live="polite">{t('{0}장 골랐어요', { 0: sel.size })}</span></span>
      {all.length ? <div className={s.pick} role="group" aria-label={t('담을 사진')}>{all.map((it) => <button key={it.id} type="button" aria-pressed={sel.has(it.id)} aria-label={t(O.dKo(it.ts) + ' 네컷')}
        onClick={() => setSel((p) => { const n = new Set(p); if (n.has(it.id)) n.delete(it.id); else n.add(it.id); return n; })}>
        {it.thumb && <img src={url(it.thumb)} alt="" />}<span className={s.ck} aria-hidden="true">✓</span><small aria-hidden="true">{t(O.dKo(it.ts)).replace(/^\d+년 /, '')}</small></button>)}</div>
        : <p className={s.empty}>{t('갤러리에 아직 사진이 없어요. 네컷을 저장하면 여기에서 고를 수 있어요.')}</p>}
      <div className={s.menu + ' ' + s.stretch}>
        <button type="button" className={s.pri} onClick={save}>{t(g ? '저장' : '앨범 만들기')}</button>
        {g && <button type="button" className={s.sec} onClick={() => { if (!window.confirm(t('“{0}” 앨범을 지울까요? 갤러리의 사진은 그대로 남아요.', { 0: g.name }))) return; O.deleteGroup(g.id); close(); MCx().toast('앨범을 지웠어요'); if (dialogs().album) openDialog('album', { view: 'list' }); }}>{t('앨범 지우기')}</button>}
      </div>
    </Modal>
  );
}
/** From the photo viewer: which albums is this photo in? */
export function AlbumTag({ itemId }: { itemId: string }) {
  const t = useT(); albumSig.use(); const gs = O.mine(); const close = () => closeDialog('albumTag');
  return (
    <Modal onClose={close} title={t('📚 앨범에 넣기')} labelId="mcoaTT" z={245} className={s.card}>
      {gs.length ? <ul className={s.tagl}>{gs.map((g: any) => <li key={g.id}><label><input type="checkbox" checked={O.tagsOf(itemId).includes(g.id)}
        onChange={(e) => { O.setTag(itemId, g.id, e.target.checked); O.save(); MCx().toast(e.target.checked ? `“${g.name}”에 넣었어요` : `“${g.name}”에서 뺐어요`); }} /><span>{(g.emoji || '📚') + ' ' + g.name}</span></label></li>)}</ul>
        : <p>{t('아직 앨범이 없어요. 새 앨범을 만들어 이 사진을 담아요.')}</p>}
      <div className={s.menu}><button type="button" className={gs.length ? s.sec : s.pri} onClick={() => { close(); editGroup(null, { preselect: itemId, after: () => {} }); }}>{t('＋ 새 앨범')}</button>
        <button type="button" className={s.sec} onClick={close}>{t('완료')}</button></div>
    </Modal>
  );
}
/** The strip at the top of 갤러리 (live #mcoaStrip): one chip per album, ＋ 새 앨범. */
export function AlbumStrip() {
  const t = useT(); const v = albumSig.use(); const [c, setC] = useState<Record<string, number> | null>(null);
  const Lib = useServiceChange('library');   // the service modules load after the first render
  useEffect(() => { if (!O.L()) return; O.counts().then(setC).catch(() => setC(null)); }, [v, Lib]);
  useEffect(() => { const L = Lib; const off = L && L.onChange ? L.onChange(() => albumSig.bump()) : null; const B = MCx().backend; const off2 = B && B.onUser ? B.onUser(() => albumSig.bump()) : null; return () => { if (typeof off === 'function') off(); if (typeof off2 === 'function') off2(); }; }, [Lib]);
  if (!c || (!c._all && !O.mine().length)) return null;
  return <div className={s.strip} role="region" aria-labelledby="mcoaST">
    <h3 id="mcoaST">📚 {t('우리 앨범')}<small>{t(O.mine().length ? '눌러서 한 권처럼 넘겨 봐요' : '같은 친구나 커플끼리 찍은 네컷을 모아요')}</small></h3>
    <div className={s.chips}>{O.mine().map((g: any) => <button key={g.id} type="button" aria-label={t('{0} 앨범 펼치기, 사진 {1}장', { 0: g.name, 1: c[g.id] || 0 })} onClick={() => openBook(g.id)}>
      <b>{(g.emoji || '📚') + ' ' + g.name}</b><span>{String(c[g.id] || 0)}</span></button>)}
      <button type="button" className={s.addc} onClick={() => editGroup(null, { after: (gg) => openBook(gg.id) })}>{t('＋ 새 앨범')}</button></div>
  </div>;
}
