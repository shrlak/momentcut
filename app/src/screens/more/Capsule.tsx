// ⏳ 타임캡슐 (live js/capsule.js): in the editor, "1년 뒤에 다시 찍기" keeps this 4-cut for the same date next year
// (on this device: the photo in the gallery, the record in localStorage 'momentcut:capsule:v1'), with an .ics file for
// the calendar. When the day comes the home and the gallery show a note; "다시 찍기" picks last year's frame, and after
// shooting the editor offers "작년과 나란히 보기" (last year's and this year's side by side, saved as one image).
// Store, .ics, the side-by-side image and redo are the live code (engine/more/legacy/capsule.js, generated).
import { useEffect, useMemo, useRef, useState } from 'react';
import * as C from '../../engine/more/legacy/capsule.js';
import { closeDialog, openDialog, makeSignal } from '../../engine/more/ui';
import { useT } from '../../engine/i18n';
import { MCx } from '../../engine/services';
import { Modal } from './parts';
import s from './Capsule.module.css';

export const capSig = makeSignal();
C.ui.refreshUI = () => capSig.bump();
const eventOn = () => { try { return !!(MCx().event && MCx().event.isOn && MCx().event.isOn()); } catch (e) { return false; } };
const redoActive = () => !!(C.store.redo && C.get(C.store.redo.id) && C.T.now() - C.store.redo.at < C.REDO_MS);
const show = (view: 'make' | 'done' | 'view' | 'list' | 'compare', id?: string, prefill?: { title?: string }) => openDialog('capsule', { view, id, prefill });
export function openDue() { const d = C.dueList(); if (d.length === 1) show('view', d[0].id); else openList(); }
export function openList() { show('list'); }
export function viewCapsule(id: string) {
  if (!C.get(id)) { MCx().toast('이 기기에는 그 타임캡슐이 없어요. 타임캡슐을 만든 기기에서 열어 주세요'); return; }
  show('view', id);
}

/** The editor button (live #mctcBtn): "⏳ 1년 뒤에 다시 찍기", or "⏳ 작년과 나란히 보기" within 12 h of a redo. */
export function CapsuleButton({ className = '' }: { className?: string }) {
  const t = useT(); capSig.use();
  if (eventOn() || /[?&](get|join)(=|&|$)/.test(location.search) || document.body.classList.contains('mc-framegen')) return null;
  const redo = redoActive();
  return <button type="button" className={className + (redo ? ' ' + s.hot : '')} onClick={() => {
    if (redo) { if (!C.ready()) { MCx().toast('사진을 다 고른 뒤에 볼 수 있어요'); return; } show('compare', C.store.redo.id); }
    else { if (!C.ready()) { MCx().toast('사진을 다 고른 뒤에 담을 수 있어요'); return; } show('make'); }
  }}>{t(redo ? '⏳ 작년과 나란히 보기' : '⏳ 1년 뒤에 다시 찍기')}</button>;
}

export function CapsuleModal({ view, id, prefill }: { view: string; id?: string; prefill?: { title?: string } }) {
  const t = useT(); capSig.use();
  const close = () => closeDialog('capsule');
  const cap = id ? C.get(id) : null;
  const title = view === 'make' ? '⏳ 1년 뒤에 다시 찍기' : view === 'done' ? '담았어요 ⏳' : view === 'list' ? '⏳ 타임캡슐' : view === 'compare' && cap ? cap.title + ' · 1년 전과 오늘' : cap ? '⏳ ' + cap.title : '⏳ 타임캡슐';
  return (
    <Modal onClose={close} title={t(title)} labelId="mctcT" className={s.card}>
      {view === 'make' && <Make prefill={prefill} />}
      {view === 'done' && cap && <Done cap={cap} />}
      {view === 'view' && cap && <View cap={cap} />}
      {view === 'compare' && cap && <Compare cap={cap} />}
      {view === 'list' && (C.store.items.length ? <List inModal /> : <p>{t('아직 담은 타임캡슐이 없어요. 편집 화면에서 “1년 뒤에 다시 찍기”를 눌러 담아요.')}</p>)}
    </Modal>
  );
}
function Make({ prefill }: { prefill?: { title?: string } }) {
  const t = useT(); const [title, setTitle] = useState(prefill && prefill.title ? prefill.title : ''); const [note, setNote] = useState(''); const [st, setSt] = useState(''); const [busy, setBusy] = useState(false);
  const due = C.nextYear(C.T.now());
  const go = async () => { setBusy(true); setSt(t('담는 중이에요…')); const cap = await C.create(title, note); if (!cap) { setBusy(false); setSt(t('담지 못했어요. 다시 해 주세요.')); return; } show('done', cap.id); };
  return <div>
    <p>{t('이 네컷을 담아 두고, 1년 뒤 같은 날 같은 프레임으로 다시 찍어요. 그날 작년 사진과 나란히 볼 수 있어요.')}</p>
    <div className={s.date}>{t('{0}에 열려요', { 0: t(C.dateKo(due)) })}</div>
    <label className={s.lbl} htmlFor="mctcTitle">{t('이름')}</label>
    <input className={s.in} id="mctcTitle" maxLength={24} placeholder={t('예) 우리 가족 크리스마스')} value={title} onChange={(e) => setTitle(e.target.value)} />
    <label className={s.lbl} htmlFor="mctcNote">{t('메모')}</label>
    <textarea className={s.in} id="mctcNote" maxLength={100} rows={2} placeholder={t('1년 뒤의 우리에게 한마디 (선택)')} value={note} onChange={(e) => setNote(e.target.value)} />
    <div className={s.acts}><button type="button" className={s.pri} disabled={busy} onClick={go}>{t('⏳ 타임캡슐 담기')}</button></div>
    <p className={s.fine} role="status">{st}</p>
    <p className={s.fine}>{t('사진과 타임캡슐은 이 기기에만 보관돼요. 웹은 1년 뒤에 스스로 알림을 보낼 수 없어서, 캘린더 일정 파일로 알려 드려요. 그날 앱을 열면 홈과 갤러리에도 알림이 떠요.')}</p>
  </div>;
}
function Done({ cap }: { cap: any }) {
  const t = useT();
  return <div>
    <p>{t('타임캡슐에 담았어요. 캘린더에 넣어 두면 그날 알림이 와요.')}</p>
    <div className={s.date}>{t(C.dateKo(cap.due))}</div>
    <div className={s.acts}><button type="button" className={s.pri} onClick={() => C.saveIcs(cap.id)}>{t('📅 캘린더에 넣기 (.ics)')}</button>
      <button type="button" className={s.sec} onClick={() => closeDialog('capsule')}>{t('닫기')}</button></div>
    <p className={s.fine}>{t('캘린더 일정의 링크는 이 기기에서 열어 주세요. 설정 > 타임캡슐에서 언제든 다시 받을 수 있어요.')}</p>
  </div>;
}
function useSrc(cap: any, open: boolean) {
  const [u, setU] = useState<{ url: string; full: boolean; blob?: Blob } | null>(null);
  useEffect(() => {
    let url = '', alive = true;
    (open ? C.lastYearSrc(cap) : Promise.resolve(cap.thumb ? { url: cap.thumb } : null)).then((src: any) => {
      if (!alive || !src) return; url = src.blob ? URL.createObjectURL(src.blob) : src.url; setU({ url, full: !!src.full, blob: src.blob });
    });
    return () => { alive = false; if (url && url.startsWith('blob:')) URL.revokeObjectURL(url); };
  }, [cap.id, open]);
  return u;
}
function View({ cap }: { cap: any }) {
  const t = useT(); const left = C.daysLeft(cap.due), open = left <= 0; const src = useSrc(cap, open);
  const redo = () => { closeDialog('capsule'); C.redo(cap.id); };
  return <div>
    <div className={s.date}>{t(open ? (cap.state === 'done' ? '다시 찍었어요 ✓' : '열렸어요!') : `D-${left} · ${C.dateKo(cap.due)}에 열려요`)}</div>
    <div className={s.photo + (open ? '' : ' ' + s.locked)}>{src && <img src={src.url} alt={t(open ? C.dateKo(cap.created) + '에 찍은 네컷' : '아직 열리지 않은 타임캡슐')} />}</div>
    {open && cap.note && <p>{'“' + cap.note + '”'}</p>}
    <p className={s.fine}>{t(C.dateKo(cap.created) + '에 담았어요.' + (open ? '' : ' 그날까지는 흐리게 보여요.'))}</p>
    <div className={s.acts}>
      {open && cap.state !== 'done' && <button type="button" className={s.pri} onClick={redo}>{t('📸 같은 프레임으로 다시 찍기')}</button>}
      {cap.state === 'done' && <button type="button" className={s.sec} onClick={redo}>{t('📸 한 번 더 찍기')}</button>}
      {!open && <button type="button" className={s.pri} onClick={() => C.saveIcs(cap.id)}>{t('📅 캘린더에 넣기 (.ics)')}</button>}
      <button type="button" className={s.sec} onClick={() => { if (!window.confirm(t('타임캡슐을 지울까요? 갤러리의 사진은 그대로 남아요.'))) return; C.remove(cap.id); closeDialog('capsule'); MCx().toast('지웠어요'); }}>{t('타임캡슐 지우기')}</button>
    </div>
  </div>;
}
function Compare({ cap }: { cap: any }) {
  const t = useT(); const [st, setSt] = useState(''); const [busy, setBusy] = useState(false);
  const now = useMemo(() => { try { return C.whiteUnder(MCx().exportCanvas()); } catch (e) { return null; } }, []);
  const [before, setBefore] = useState<any>(undefined); const [src, setSrc] = useState<any>(null); const prevB = useRef<HTMLCanvasElement>(null); const prevUrl = useRef('');
  useEffect(() => {
    let alive = true;
    (async () => { const sr = await C.lastYearSrc(cap); const im = await C.loadImage(sr); if (!alive) return; setSrc(sr); setBefore(im); if (sr) { prevUrl.current = sr.blob ? URL.createObjectURL(sr.blob) : sr.url; } if (sr && !sr.full) setSt(t('작년 사진은 갤러리에서 지워져서 작은 미리 보기로 넣어요.')); })();
    return () => { alive = false; if (prevUrl.current.startsWith('blob:')) URL.revokeObjectURL(prevUrl.current); };
  }, []);
  useEffect(() => { const c = prevB.current; if (!c || !now) return; const k = Math.min(1, 520 / now.width); c.width = Math.round(now.width * k); c.height = Math.round(now.height * k); c.getContext('2d')!.drawImage(now, 0, 0, c.width, c.height); }, [now, before]);
  if (!now) { setTimeout(() => { MCx().toast('사진을 만들지 못했어요'); closeDialog('capsule'); }, 0); return null; }
  if (before === null) { setTimeout(() => { MCx().toast('작년 사진을 이 기기에서 찾지 못했어요'); closeDialog('capsule'); }, 0); return null; }
  if (before === undefined) return <p className={s.fine}>{t('불러오는 중이에요…')}</p>;
  const saveIt = async () => {
    setBusy(true);
    try {
      const c = C.combine(before, now, cap); const blob = await C.toBlob(c, 'image/jpeg', 0.92); if (!blob) throw new Error('blob');
      const ok = await MCx().saveBlob(blob, 'momentcut-1년전과오늘.jpg');
      if (ok) MCx().toast(MCx().IS_TOUCH ? '공유 창에서 이미지 저장을 누르면 사진첩에 들어가요' : '나란히 저장했어요');
      const lib = C.L(); let cmpId = null;
      if (lib && !cap.cmpLibId) { try { const it = await lib.add(blob, { w: c.width, h: c.height, layout: 'compare', edition: MCx().state.edition, via: 'capsule' }); cmpId = it && it.id; } catch (e) { /* optional */ } }
      cap.state = 'done'; cap.doneAt = C.T.now(); if (cmpId) cap.cmpLibId = cmpId;
      if (C.store.redo && C.store.redo.id === cap.id) C.store.redo = null;
      C.save(); capSig.bump();
      cap.redoLibId = await C.keepInLibrary(now); C.save();
    } catch (e) { setSt(t('저장하지 못했어요.')); } finally { setBusy(false); }
  };
  return <div>
    {cap.note && <p>{t('작년의 메모: “{0}”', { 0: cap.note })}</p>}
    <div className={s.cmp}><figure><img src={prevUrl.current || (src && src.url)} alt={t(C.dateKo(cap.created) + '에 찍은 네컷')} /><figcaption>{t(C.dateKo(cap.created))}</figcaption></figure>
      <figure><canvas ref={prevB} role="img" aria-label={t('오늘 찍은 네컷')} /><figcaption>{t('오늘')}</figcaption></figure></div>
    <div className={s.acts}><button type="button" className={s.pri} disabled={busy} onClick={saveIt}>{t('💾 나란히 저장')}</button>
      <button type="button" className={s.sec} onClick={() => show('make', undefined, { title: cap.title })}>{t('⏳ 또 1년 뒤에 담기')}</button></div>
    <p className={s.fine} role="status">{st}</p>
  </div>;
}
export function List({ inModal }: { inModal?: boolean }) {
  const t = useT(); capSig.use();
  return <ul className={s.list}>{C.store.items.map((c: any) => { const left = C.daysLeft(c.due), open = left <= 0; return (
    <li key={c.id} className={open ? '' : s.lockedLi}>{c.thumb ? <img src={c.thumb} alt="" /> : <span aria-hidden="true">⏳</span>}
      <span><b>{c.title}</b><br />{t(c.state === 'done' ? '다시 찍었어요 ✓' : open ? '열렸어요! 다시 찍어 봐요' : `D-${left} · ${C.dateKo(c.due)}`)}</span>
      <button type="button" className={s.sec} aria-label={t('{0} 보기', { 0: c.title })} onClick={() => { void inModal; viewCapsule(c.id); }}>{t('보기')}</button></li>); })}</ul>;
}
/** 설정 > 타임캡슐 */
export function CapsulePane() {
  const t = useT(); capSig.use();
  return <div className={s.pane}><p>{t('편집 화면의 “⏳ 1년 뒤에 다시 찍기”로 담은 네컷이에요. 1년 뒤 같은 날 열려요. 이 기기에만 보관돼요.')}</p>
    {C.store.items.length ? <List /> : <p className={s.calm}>{t('아직 담은 타임캡슐이 없어요.')}</p>}</div>;
}
/** The note in 갤러리 (and the banner on the home: CapsuleBanner) while a capsule is open. */
export function CapsuleNote() {
  const t = useT(); capSig.use();
  useEffect(() => { const id = setInterval(() => { if (!document.hidden) capSig.bump(); }, 10 * 60000); const v = () => { if (!document.hidden) { C.load(); capSig.bump(); } }; document.addEventListener('visibilitychange', v); return () => { clearInterval(id); document.removeEventListener('visibilitychange', v); }; }, []);
  const d = C.dueList();
  if (!d.length || eventOn()) return null;
  return <div className={s.note} role="note"><span aria-hidden="true">⏳</span><span>{d.length > 1 ? t('타임캡슐 {0}개가 열렸어요.', { 0: d.length }) : t('1년 전 오늘 담은 “{0}”이 열렸어요.', { 0: d[0].title })}</span>
    <button type="button" className={s.sec} onClick={openDue}>{t('열어 보기')}</button></div>;
}
/** The home card (live addHomeCard tab:'home', only while a capsule is open). */
export function CapsuleBanner({ className = '' }: { className?: string }) {
  const t = useT(); capSig.use(); const d = C.dueList();
  if (!d.length || eventOn()) return null;
  return <button type="button" className={s.banner + ' ' + className} onClick={openDue}><span aria-hidden="true">⏳</span>
    <span><b>{d.length > 1 ? t('타임캡슐 {0}개가 열렸어요', { 0: d.length }) : t('타임캡슐이 열렸어요')}</b><small>{t('1년 전 오늘 찍은 “{0}” — 같은 프레임으로 다시 찍어 봐요', { 0: d[0].title })}</small></span></button>;
}
