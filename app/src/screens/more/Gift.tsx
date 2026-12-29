// 🎁 선물 링크 (live js/gift.js): after a 4-cut is ready, upload it with a short note (gift-create, 30-day link
// ?gift=<id>) or save a self-contained HTML file that scratches open offline. The receiver page scratches off a cover
// (finger or mouse); once enough is scratched the photo shows with confetti, an optional chime and the note.
// The scratch card, the offline file and every server call are the live code (engine/more/legacy/gift.js, generated).
import { useEffect, useMemo, useRef, useState } from 'react';
import * as G from '../../engine/more/legacy/gift.js';
import { closeDialog, makeSignal, dropParam } from '../../engine/more/ui';
import { useT } from '../../engine/i18n';
import { MCx, loadLib, bootServices } from '../../engine/services';
import { exportCanvas } from '../../engine/export';
import { navigate } from '../../router';
import { Brand } from './Brand';
import { Modal } from './parts';
import s from './Gift.module.css';

const SW: Record<string, string> = { gold: '#e7c15e', snow: '#e8f1fb', hanji: '#ead9b5', rose: '#f6c1cc' };
export const giftList = makeSignal();
let listDirty = true;
const ready4 = () => { const st = MCx().state; const n = MCx().photoCount ? MCx().photoCount() : 4; return !!(st && Array.isArray(st.selected) && st.selected.length === n && st.selected.every((i: number) => st.shots && st.shots[i])); };
/** The editor's "🎁 선물 링크" button. */
export function openGift() {
  if (!ready4()) { MCx().toast('사진을 다 고른 뒤에 만들 수 있어요'); return; }
  import('../../engine/more/ui').then((u) => u.openDialog('gift', {}));
}
async function copy(url: string, t: (s: string) => string) {
  try { await navigator.clipboard.writeText(url); MCx().toast('링크를 복사했어요'); }
  catch (e) { try { window.prompt(t('링크를 복사해 주세요'), url); } catch (x) { MCx().toast('링크를 복사하지 못했어요'); } }
}

export function GiftMake() {
  const t = useT(); const [from, setFrom] = useState(G.prefs.from || ''); const [note, setNote] = useState(''); const [cover, setCover] = useState(G.prefs.cover || 'gold');
  const [st, setSt] = useState(''); const [err, setErr] = useState(false); const [busy, setBusy] = useState(false); const [out, setOut] = useState<{ url: string; from: string } | null>(null);
  const src = useMemo(() => { try { return exportCanvas(); } catch (e) { return null; } }, []);
  const thumb = useRef<HTMLCanvasElement>(null);
  const made = useRef<any>(null);
  const online = !!G.B();
  useEffect(() => { const c = thumb.current; if (!c || !src) return; const k = Math.min(1, 172 / src.width); c.width = Math.round(src.width * k); c.height = Math.round(src.height * k); c.getContext('2d')!.drawImage(src, 0, 0, c.width, c.height); }, [src]);
  const close = () => closeDialog('gift');
  if (!src) { setTimeout(() => { MCx().toast('사진을 만들지 못했어요'); close(); }, 0); return null; }
  const meta = () => { G.prefs.from = G.clean(from, 16); G.savePrefs(); return { from: G.prefs.from, note: G.clean(note, 80), cover: G.prefs.cover }; };
  const smallJpeg = async (cap: string) => (made.current && made.current.cap === cap ? made.current : (made.current = Object.assign({ cap }, await G.jpegUnder(src, cap === 'file' ? 900 : G.MAX_KB, cap === 'file' ? 1400 : 1600))));
  const link = async () => {
    setBusy(true); setErr(false); setSt(t('올리는 중이에요…')); setOut(null);
    try {
      const j = await smallJpeg('link'); if (!j || !j.blob) throw new G.GiftError('too_large');
      const m = meta();
      const q = '?cover=' + encodeURIComponent(m.cover) + (m.note ? '&note=' + encodeURIComponent(m.note) : '') + (m.from ? '&from=' + encodeURIComponent(m.from) : '');
      const r = await G.post('gift-create', null, { auth: true, blob: j.blob, query: q });
      if (!G.ID_RE.test(r.giftId || '')) throw new G.GiftError('server');
      setSt(r.expiresAt ? t('{0}까지 열 수 있어요.', { 0: t(G.dateKo(r.expiresAt)) }) : '');
      setOut({ url: G.linkOf(r.giftId), from: m.from }); listDirty = true; giftList.bump();
    } catch (e) { setErr(true); setSt(t(G.errText(e))); } finally { setBusy(false); }
  };
  const file = async () => {
    setBusy(true); setErr(false); setSt(t('파일을 만드는 중이에요…'));
    try {
      const j = await smallJpeg('file'); if (!j || !j.blob) throw new G.GiftError('too_large');
      const f = await G.htmlFile(j.blob, Object.assign(meta(), { w: j.w, h: j.h })); if (!f) throw new G.GiftError('server');
      const ok = await MCx().saveBlob(f, 'momentcut-선물.html');
      setSt(ok ? t('파일을 만들었어요. 메신저나 메일로 보내면, 받는 사람이 열어서 긁을 수 있어요.') : '');
    } catch (e: any) { setErr(true); setSt(t(e && e.code === 'too_large' ? '사진이 너무 커서 파일을 만들지 못했어요.' : '파일을 만들지 못했어요.')); } finally { setBusy(false); }
  };
  return (
    <Modal onClose={close} labelId="mcgfT" className={s.card}>
      <div className={s.top}><canvas ref={thumb} aria-hidden="true" /><div><h3 id="mcgfT">{t('🎁 긁어서 여는 선물')}</h3>
        <p>{t('받는 사람이 카드를 긁어야 네컷이 드러나요. 짧은 메모도 함께 보낼 수 있어요.')}</p></div></div>
      <label className={s.lbl} htmlFor="mcgfFrom">{t('보내는 사람')}</label>
      <input className={s.in} id="mcgfFrom" maxLength={16} placeholder={t('예) 스펜서')} value={from} autoComplete="nickname" onChange={(e) => setFrom(e.target.value)} />
      <label className={s.lbl} htmlFor="mcgfNote">{t('메모 (80자까지)')}</label>
      <textarea className={s.in} id="mcgfNote" maxLength={80} rows={2} placeholder={t('예) 메리 크리스마스! 우리 또 찍자 💛')} value={note} onChange={(e) => setNote(e.target.value)} />
      <span className={s.lbl}>{t('카드 무늬')}</span>
      <div className={s.chips} role="radiogroup" aria-label={t('카드 무늬')}>{(G.COVERS as [string, string][]).map(([id, name]) => (
        <button key={id} type="button" role="radio" aria-checked={cover === id} aria-pressed={cover === id} onClick={() => { G.prefs.cover = id; G.savePrefs(); setCover(id); }}><i style={{ background: SW[id] }} aria-hidden="true" />{t(name)}</button>))}</div>
      <div className={s.acts}>
        {online && <button type="button" className={s.pri} disabled={busy} onClick={link}>{t('🔗 선물 링크 만들기')}</button>}
        <button type="button" className={online ? s.sec : s.pri} disabled={busy} onClick={file}>{t('📄 파일로 보내기')}</button>
      </div>
      <p className={s.st}>{t(online ? '링크는 30일 동안 열려요. 링크를 가진 사람은 누구나 사진을 볼 수 있어요.' : '선물 링크는 서버가 준비되면 만들 수 있어요. 지금은 파일로 보낼 수 있어요. 받는 사람이 파일을 열면 브라우저에서 바로 긁을 수 있어요.')}</p>
      <p className={s.st + (err ? ' ' + s.err : '')} role="status">{st}</p>
      {out && <LinkBox url={out.url} from={out.from} />}
    </Modal>
  );
}
function LinkBox({ url, from }: { url: string; from: string }) {
  const t = useT(); const qr = useRef<HTMLCanvasElement>(null);
  useEffect(() => { loadLib('qrcode.js').then(() => { if (qr.current) MCx().drawQR(url, qr.current); }).catch(() => {}); }, [url]);
  const text = t((from ? from + '님이 ' : '') + '네컷 선물을 보냈어요. 긁어서 열어 보세요 🎁');
  return (
    <div className={s.qr}><canvas ref={qr} width={240} height={240} role="img" aria-label={t('선물 링크 QR 코드')} />
      <div className={s.qrr}><div className={s.link}>{url}</div>
        <div className={s.row}>
          {(navigator as any).share && <button type="button" className={s.pri} onClick={async () => { try { await navigator.share({ title: t('Moment Cut 선물'), text, url }); } catch (e: any) { if (!e || e.name !== 'AbortError') copy(url, t); } }}>{t('공유하기')}</button>}
          <button type="button" className={s.sec} onClick={() => copy(url, t)}>{t('링크 복사')}</button>
        </div></div></div>
  );
}

/** The receiver page (?gift=<id>): scratch to reveal, then 사진 저장 and 나도 네컷 만들기. */
export function GiftReceive() {
  const t = useT(); const id = useMemo(() => String(new URLSearchParams(location.search).get('gift') || ''), []);
  const [title, setTitle] = useState(t('선물을 여는 중이에요…')); const [sub, setSub] = useState(''); const [fail, setFail] = useState(false);
  const [gf, setGf] = useState<any>(null); const [revealed, setRevealed] = useState(false); const [sound, setSound] = useState(!!G.prefs.sound);
  const box = useRef<HTMLDivElement>(null); const sc = useRef<any>(null); const blob = useRef<Blob | null>(null); const url = useRef(''); const h2 = useRef<HTMLHeadingElement>(null); const opts = useRef<any>(null);
  useEffect(() => {
    document.body.classList.add('mcgf-guest');
    let alive = true;
    (async () => {
      await bootServices();   // a link opens straight here: wait for the service modules (MC.backend)
      if (!alive) return;
      const b = G.B();
      const no = (a: string, c: string) => { if (!alive) return; setTitle(t(a)); setSub(t(c)); setFail(true); };
      if (!b) return no('선물을 열 수 없어요', '이 주소에서는 아직 선물 링크를 쓸 수 없어요. 보낸 분께 사진을 받아 주세요.');
      if (!G.ID_RE.test(id)) return no('선물을 찾지 못했어요', '링크 주소가 올바르지 않아요.');
      let data: any;
      try { data = await G.post('gift-view', { giftId: id }); }
      catch (e: any) { return no(e.code === 'not_found' ? '선물을 찾지 못했어요' : '선물을 불러오지 못했어요', e.code === 'not_found' ? '기간이 지났거나 보낸 분이 지웠을 수 있어요.' : G.errText(e)); }
      try { const r = await fetch(b.apiBase + '/gift/' + id + '.jpg'); if (!r.ok) throw new Error(String(r.status)); blob.current = await r.blob(); }
      catch (e) { return no('선물을 불러오지 못했어요', '인터넷 연결을 확인하고 다시 열어 주세요.'); }
      if (!alive) return;
      const g = data.gift || {}; const from = G.clean(g.from, 16);
      url.current = URL.createObjectURL(blob.current!);
      setTitle(t('선물이 도착했어요 🎁')); setSub(from ? t('{0}님이 보낸 네컷이에요', { 0: from }) : t('누군가 네컷을 보냈어요'));
      try { document.title = t(from ? from + '님의 선물' : '네컷 선물') + ' · Moment Cut'; } catch (e) { /* */ }
      setGf({ ...g, from });
    })();
    return () => { alive = false; document.body.classList.remove('mcgf-guest'); dropParam('gift'); if (sc.current) { try { sc.current.destroy(); } catch (e) { /* */ } } if (url.current) URL.revokeObjectURL(url.current); };
  }, []);
  useEffect(() => {
    if (!gf || !box.current || sc.current) return;
    opts.current = { title: t('긁어서 열어 보세요'), src: url.current, w: gf.w || 600, h: gf.h || 1800, cover: gf.cover || 'gold', reduced: G.reduceMotion(), sound: G.prefs.sound,
      onReveal: () => { setRevealed(true); G.post('gift-view', { giftId: id, opened: true }).catch(() => {}); } };
    sc.current = G.mountScratch(box.current, opts.current);
    try { h2.current?.focus({ preventScroll: true }); } catch (e) { /* */ }
  }, [gf]);
  const leave = () => { try { const q = new URLSearchParams(location.search); q.delete('gift'); const qs = q.toString(); history.replaceState(history.state, '', location.pathname + (qs ? '?' + qs : '') + '#/start'); } catch (e) { /* */ } navigate('/start', true); };
  const make = <button type="button" className={s.sec} onClick={leave}>{t('📸 나도 네컷 만들기')}</button>;
  return (
    <main className={s.page} aria-labelledby="mcgfPT">
      <Brand />
      <h2 id="mcgfPT" ref={h2} tabIndex={-1}>{title}</h2>
      <p className={s.sub} role="status">{sub}</p>
      {fail && <div className={s.row}>{make}</div>}
      {gf && <>
        <div ref={box} />
        {!revealed && <><p className={s.hint}>{t('손가락이나 마우스로 카드를 문질러 주세요.')}</p>
          <div className={s.row}><button type="button" className={s.sec} onClick={() => sc.current && sc.current.reveal()}>{t('한 번에 열기')}</button>
            <button type="button" className={s.sec} aria-pressed={sound} onClick={() => { G.prefs.sound = !G.prefs.sound; G.savePrefs(); if (opts.current) opts.current.sound = G.prefs.sound; setSound(G.prefs.sound); }}>{sound ? t('🔔 소리 켬') : t('🔕 소리 끔')}</button></div></>}
        {revealed && <div>
          {gf.note && <div className={s.note}>{gf.note}{gf.from && <small>— {gf.from}</small>}</div>}
          <div className={s.row}><button type="button" className={s.pri} onClick={async () => { if (blob.current && await MCx().saveBlob(blob.current, 'momentcut-gift.jpg')) MCx().toast(MCx().IS_TOUCH ? '공유 창에서 이미지 저장을 누르면 사진첩에 들어가요' : '사진을 저장했어요'); }}>{t('💾 사진 저장')}</button>{make}</div>
        </div>}
        <p className={s.fine}>{(gf.expiresAt ? t('{0}까지 열 수 있어요.', { 0: t(G.dateKo(gf.expiresAt)) }) + ' ' : '') + t('Moment Cut으로 만든 선물이에요.')}</p>
      </>}
    </main>
  );
}

/** 설정 > 선물 링크: my gift links (gift-mine), copy / delete. */
export function GiftPane() {
  const t = useT(); const ver = giftList.use(); const [st, setSt] = useState(''); const [items, setItems] = useState<any[] | null>(null); const at = useRef(0);
  const load = async (force = false) => {
    if (!G.B()) { setSt(t('선물 링크는 서버가 준비되면 쓸 수 있어요. 지금은 편집 화면에서 파일로 보낼 수 있어요.')); setItems([]); return; }
    if (!force && !listDirty && Date.now() - at.current < 60000 && items) return;
    try { const r = await G.post('gift-mine', {}, { auth: true }); listDirty = false; at.current = Date.now(); const gs = r.gifts || []; setItems(gs); setSt(gs.length ? '' : t('아직 만든 선물 링크가 없어요.')); }
    catch (e: any) { setSt(t(e && (e.code === 'network' || e.code === 'timeout') ? '서버에 연결하지 못했어요.' : '불러오지 못했어요.')); }
  };
  useEffect(() => { load(); }, [ver]);
  return (
    <div className={s.pane}>
      <p>{t('네컷을 저장한 뒤 편집 화면의 🎁 선물 링크로 만들어요. 받는 사람이 카드를 긁으면 사진이 드러나요.')}</p>
      <p className={s.st} role="status">{st}</p>
      <ul className={s.list}>{(items || []).map((g) => (
        <li key={g.id}><span><b>{g.note || t('메모 없는 선물')}</b><br />{`${t(G.dateKo(g.createdAt))} · ${t(g.opened ? '열어 봤어요 ✓' : '아직 안 열었어요')} · ${t('{0}까지', { 0: t(G.dateKo(g.expiresAt)) })}`}</span>
          <button type="button" className={s.sec} onClick={() => copy(G.linkOf(g.id), t)}>{t('링크 복사')}</button>
          <button type="button" className={s.sec} onClick={async () => {
            if (!window.confirm(t('이 선물 링크를 지울까요? 받은 사람도 더 이상 열 수 없어요.'))) return;
            try { await G.post('gift-delete', { giftId: g.id }, { auth: true }); MCx().toast('지웠어요'); listDirty = true; load(true); } catch (e) { MCx().toast(G.errText(e)); }
          }}>{t('지우기')}</button></li>))}</ul>
    </div>
  );
}
