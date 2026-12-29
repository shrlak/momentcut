// 💌 사진 속 메시지 (live js/message.js): record a voice message (≤ 60 s) or a video letter (≤ 15 s) in the editor,
// upload it (message-create), and a small QR printed in a frame corner opens ?msg=<id> — the play page below.
// Recording, upload, the QR plate (MC.hooks.compose) and every server call are the live code
// (engine/more/legacy/message.js, generated); this file is the UI: the editor box, the modal, the play page and
// 설정 > 사진 속 메시지.
import { useEffect, useMemo, useRef, useState } from 'react';
import * as M from '../../engine/more/legacy/message.js';
import { closeDialog, openDialog, makeSignal, dropParam } from '../../engine/more/ui';
import { useT } from '../../engine/i18n';
import { MCx, loadLib, bootServices } from '../../engine/services';
import { navigate } from '../../router';
import { Brand } from './Brand';
import { Modal } from './parts';
import s from './Message.module.css';

export const msgSig = makeSignal();
let open = false;
M.ui.renderModal = () => msgSig.bump();
M.ui.renderSlot = () => msgSig.bump();
let wired = false;
/** once: the live module's other wiring (reset after a saved photo, account changes, photo upload after a save) */
function wire() {
  if (wired) return; wired = true;
  const MC = MCx();
  loadLib('qrcode.js').catch(() => {});
  MC.hooks.onReset.push(() => { const a = M.getAtt(); if (a && a.exported) M.setAtt(null); });
  const b = M.B();
  if (b && typeof b.onUser === 'function') b.onUser((u: any) => {
    M.markDirty(); msgSig.bump();
    const a = M.getAtt();
    if (a && a.ownerUid && (!u || u.id !== a.ownerUid)) { a.id = null; a.ownerUid = null; if (a.blob) { a.status = 'local'; M.refreshAll(); } else M.setAtt(null); }
  });
  // the finished photo was saved / sent / copied / printed (the editor keeps it in the gallery): send the small photo
  const L = MC.library;
  if (L && L.onChange) L.onChange(() => { const a = M.getAtt(); if (!a || document.body.classList.contains('mc-framegen')) return; a.exported = true; if (a.status === 'uploaded') setTimeout(M.syncPhoto, 400); });
}
export function openMessage(kind?: 'voice' | 'video') {
  try { if (MCx().event && MCx().event.isOn && MCx().event.isOn()) return; } catch (e) { /* */ }
  wire(); if (kind === 'voice' || kind === 'video') M.R.kind = kind; open = true; openDialog('message', { kind });
}
function statusLine(): { t: string; err: boolean } {
  const a = M.getAtt(), pos = M.prefs.pos === 'left' ? '왼쪽' : '오른쪽';
  if (!a) return { t: 'QR을 찍으면 목소리나 짧은 영상 편지가 나와요. 선물용으로 좋아요.', err: false };
  if (a.status === 'uploading') return { t: '올리는 중이에요… 끝나면 사진에 QR이 들어가요.', err: false };
  if (a.status === 'uploaded') return { t: 'QR이 사진 ' + pos + ' 아래에 들어갔어요.', err: false };
  if (a.status === 'error') return { t: a.error || '올리지 못했어요.', err: true };
  return { t: 'QR 링크는 서버가 준비되면 만들 수 있어요. 지금은 이 기기에만 있어요.', err: false };
}
async function copyLink(id: string | null, t: (s: string) => string) {
  const url = M.playURL(id || (M.getAtt() && M.getAtt().id));
  try { await navigator.clipboard.writeText(url); MCx().toast('링크를 복사했어요'); } catch (e) { window.prompt(t('링크를 복사해 주세요'), url); }
}

/** The editor box (live #mcmBox in #slotEdit): what is attached, 메시지 넣기 / 보기 / 다시 올리기, 빼기. */
export function MessageBox() {
  const t = useT(); msgSig.use(); wire();
  try { if ((MCx().event && MCx().event.isOn && MCx().event.isOn()) || /[?&](get|join)(=|&|$)/.test(location.search)) return null; } catch (e) { /* */ }
  const a = M.getAtt(); const sl = statusLine();
  const detach = () => { if (!a) return; const was = !!a.id; M.setAtt(null); MCx().toast(was ? '사진에서 뺐어요. 서버의 메시지는 설정에서 지울 수 있어요' : '메시지를 뺐어요'); };
  return (
    <div className={s.box}>
      <span className={s.tx}><b>{a ? '💌 ' + t(M.kindName(a.kind)) + ' · ' + M.mmss(a.durationMs) : t('💌 사진 속 메시지')}</b>
        <small className={sl.err ? s.err : ''} role="status">{t(sl.t)}</small></span>
      <button type="button" className={s.sec} onClick={a && a.status === 'error' ? () => M.upload() : () => openMessage()}>{t(a ? (a.status === 'error' ? '다시 올리기' : '메시지 보기') : '메시지 넣기')}</button>
      {a && <button type="button" className={s.sec} aria-label={t('사진에서 메시지 빼기')} onClick={detach}>{t('빼기')}</button>}
    </div>
  );
}

function Player({ kind, url }: { kind: string; url: string }) {
  const t = useT();
  return kind === 'video' ? <video className={s.review} src={url} controls playsInline preload="metadata" aria-label={t('녹화한 영상 편지')} />
    : <audio src={url} controls preload="metadata" aria-label={t('녹음한 목소리 메시지')} />;
}
export function MessageModal({ kind }: { kind?: 'voice' | 'video' }) {
  const t = useT(); msgSig.use();
  const live = useRef<HTMLVideoElement>(null); const time = useRef<HTMLParagraphElement>(null); const meter = useRef<HTMLDivElement>(null);
  useEffect(() => { wire(); if (kind) M.R.kind = kind; return () => { open = false; }; }, []);
  // the copied recording code drives these elements (camera preview, timer text, level meter)
  useEffect(() => { M.UI.live = live.current; M.UI.time = time.current; M.UI.meter = meter.current; });
  const close = () => { if (M.R.mr) M.stopRecording(); M.stopStream(); closeDialog('message'); };
  const configured = !!M.B(); const a = M.getAtt(); const R = M.R;
  let note = '', err = false;
  if (!a) {
    const rec = !!R.mr;
    if (R.err) { note = R.err; err = true; }
    else if (rec) note = R.kind === 'video' ? '녹화하고 있어요. 다 말했으면 멈추기를 눌러요.' : '녹음하고 있어요. 다 말했으면 멈추기를 눌러요.';
    else if (R.result) note = configured ? '마음에 들면 “이걸로 넣기”를 눌러요. 서버에 올리고 사진에 QR을 넣어요.' : '마음에 들면 “이걸로 넣기”를 눌러요.';
    else note = R.kind === 'video' ? '동그란 버튼을 누르면 앞 카메라로 녹화해요.' : '동그란 버튼을 누르면 녹음을 시작해요.';
    note = t(note); if (!configured && !R.err) note += ' ' + t('QR 링크는 서버가 준비되면 만들 수 있어요.');
  } else { const sl = statusLine(); note = t(sl.t); err = sl.err; }
  const S = M.QR_SIZES[M.prefs.size] || M.QR_SIZES.normal;
  const optSeg = (key: 'pos' | 'size', items: [string, string][], label: string) => <div><span>{t(label)}</span><div className={s.seg} role="group" aria-label={t(label)}>
    {items.map(([v, x]) => <button key={v} type="button" aria-pressed={M.prefs[key] === v} onClick={() => { M.prefs[key] = v; M.savePrefs(); M.refreshAll(); }}>{t(x)}</button>)}</div></div>;
  return (
    <Modal onClose={close} title={t('사진 속 메시지')} labelId="mcmT" className={s.card}>
      <p className={s.p}>{t('목소리나 짧은 영상 편지를 남기면 사진에 QR이 들어가요. 찍으면 메시지가 나와요.')}</p>
      {!a ? <div>
        <div className={s.seg} role="group" aria-label={t('메시지 종류')}>
          {(['voice', 'video'] as const).map((k) => <button key={k} type="button" aria-pressed={R.kind === k} disabled={!!R.mr} onClick={() => { if (R.mr) return; M.discardResult(); R.err = ''; R.kind = k; msgSig.bump(); }}>
            {k === 'voice' ? t('🎙️ 목소리 (최대 {0}초)', { 0: M.LIM.voiceSec }) : t('🎥 영상 편지 (최대 {0}초)', { 0: M.LIM.videoSec })}</button>)}
        </div>
        <div className={s.stage}>
          {R.result ? <Player kind={R.result.kind} url={R.result.url} />
            : R.kind === 'video' ? <video ref={live} playsInline muted autoPlay aria-label={t('카메라 미리보기')} />
            : <div ref={meter} className={s.meter} aria-hidden="true">{[0.5, 0.8, 1, 0.7, 0.95, 0.6, 0.85, 0.55, 0.75].map((w, i) => <i key={i} style={{ ['--w' as any]: String(w) }} />)}</div>}
        </div>
        <p ref={time} className={s.time} aria-live="off">{R.result ? t(M.kindName(R.result.kind)) + ' · ' + M.mmss(R.result.durationMs) : R.mr ? undefined : '0:00 / ' + M.mmss(M.maxSec(R.kind) * 1000)}</p>
        {!R.result && <button type="button" className={s.rec + (R.mr ? ' ' + s.on : '')} aria-label={t(R.mr ? '멈추기' : R.kind === 'video' ? '녹화 시작' : '녹음 시작')} onClick={() => (R.mr ? M.stopRecording() : M.startRecording())} />}
        {R.result && <div className={s.row}><button type="button" className={s.sec} onClick={() => { M.discardResult(); msgSig.bump(); }}>{t('다시 하기')}</button><button type="button" className={s.pri} onClick={() => M.useResult()}>{t('이걸로 넣기')}</button></div>}
      </div> : <div>
        <p className={s.sum}>{'💌 ' + t(M.kindName(a.kind)) + ' · ' + M.mmss(a.durationMs)}</p>
        {a.localUrl && <div className={s.stage}><Player kind={a.kind} url={a.localUrl} /></div>}
        {a.status === 'uploaded' && <div className={s.opts}>
          {optSeg('pos', [['right', '오른쪽 아래'], ['left', '왼쪽 아래']], 'QR 위치')}
          {optSeg('size', [['normal', '보통'], ['large', '크게']], 'QR 크기')}
          <small className={s.fine}>{t('인쇄하면 QR이 약 {0}cm예요. 잘 안 찍히면 “크게”를 골라 주세요.', { 0: (S / 300 * 2.54).toFixed(1) })}</small>
          <label className={s.check}><input type="checkbox" checked={!!M.prefs.photo} onChange={(e) => { M.prefs.photo = e.target.checked; M.savePrefs(); if (a.photoHash && !M.prefs.photo) M.syncPhoto(); msgSig.bump(); }} /> {t('재생 화면에 이 사진도 함께 보여 주기')}</label>
        </div>}
        <div className={s.row}>
          {a.status === 'error' && configured && <button type="button" className={s.pri} onClick={() => M.upload()}>{t('다시 올리기')}</button>}
          {a.status === 'uploaded' && <button type="button" className={s.sec} onClick={() => copyLink(null, t)}>{t('링크 복사')}</button>}
          {a.blob && <button type="button" className={s.sec} onClick={() => { const name = 'MomentCut-' + (a.kind === 'video' ? 'video' : 'voice') + '-' + (MCx().stamp ? MCx().stamp() : Date.now()) + '.' + M.extOf(a.mime); try { MCx().saveBlob(a.blob, name); } catch (e) { MCx().toast('저장하지 못했어요'); } }}>{t('파일로 저장')}</button>}
        </div>
        <div className={s.row}>
          <button type="button" className={s.sec} onClick={() => { if (a.id && !window.confirm(t('새로 녹음하면 지금 QR 대신 새 QR이 들어가요. 계속할까요?'))) return; M.setAtt(null); }}>{t('새로 녹음')}</button>
          {a.id && <button type="button" className={s.sec} onClick={async () => { if (!window.confirm(t('서버에서 이 메시지를 지울까요? 이미 인쇄한 QR도 더 이상 열리지 않아요.'))) return; await M.removeFromServer(); }}>{t('서버에서 지우기')}</button>}
        </div>
      </div>}
      <p className={s.note + (err ? ' ' + s.err : '')} role="status" aria-live="polite">{note}</p>
      <p className={s.fine}>{configured ? t('메시지는 QR이나 링크를 가진 사람만 열 수 있어요. {0}일 뒤 저절로 지워지고, 그 전에 언제든 지울 수 있어요. 계정을 삭제하면 같이 지워져요.', { 0: M.LIM.ttlDays }) : t('녹음은 이 기기에만 있어요. 페이지를 닫으면 사라져요.')}</p>
      <div className={s.row}><button type="button" className={s.green} onClick={close}>{t('완료')}</button></div>
    </Modal>
  );
}
void open;

/** 설정 > 사진 속 메시지: my uploaded messages (message-list), put one in the next photo, copy, delete. */
export function MessagePane() {
  const t = useT(); const v = msgSig.use(); const [items, setItems] = useState<any[] | null>(null); const [st, setSt] = useState('');
  const b = M.B();
  const load = async () => {
    if (!b) return;
    if (!b.user()) { setItems([]); setSt(t('아직 올린 메시지가 없어요.')); return; }   // don't create an account just to look
    setSt(t('불러오는 중이에요…'));
    try {
      const r = await b.invoke('message-list', {});
      if (r && r.limits) Object.keys(M.LIM).forEach((k) => { if (Number.isFinite(+r.limits[k])) M.LIM[k] = +r.limits[k]; });
      const list = (r && Array.isArray(r.messages) ? r.messages : []).filter((m: any) => m && M.ID_RE.test(String(m.id)));
      setItems(list); setSt(list.length ? '' : t('아직 올린 메시지가 없어요.'));
    } catch (e: any) { setSt(t(e && (e.code === 'network' || e.code === 'timeout') ? '서버에 연결하지 못했어요.' : '불러오지 못했어요.')); }
  };
  useEffect(() => { wire(); load(); }, [v]);
  return (
    <div className={s.pane}>
      <p className={s.hint}>{b ? t('사진 QR에 넣은 목소리·영상 메시지예요. 링크를 가진 사람만 열 수 있고, {0}일 뒤 저절로 지워져요.', { 0: M.LIM.ttlDays }) : t('서버가 준비되면 여기에서 올린 메시지를 보고 지울 수 있어요. 지금은 녹음이 이 기기에만 있어요.')}</p>
      <ul className={s.list} aria-label={t('올린 메시지')}>{(items || []).map((m) => {
        const line = t(m.kind === 'video' ? '🎥 영상 편지' : '🎙️ 목소리') + ' · ' + M.mmss(m.durationMs) + ' · ' + t(M.dateKo(m.createdAt)) + ' (' + t('{0}까지', { 0: t(M.dateKo(m.expiresAt)) }) + ')';
        return <li key={m.id}><span>{line}</span>
          <button type="button" className={s.sec} aria-label={line + ' ' + t('사진에 넣기')} onClick={() => { M.setAtt({ kind: m.kind, blob: null, mime: m.mime, durationMs: m.durationMs || 0, localUrl: null, id: m.id, expiresAt: m.expiresAt, ownerUid: (b.user() || {}).id || null, status: 'uploaded', error: '', exported: false, photoHash: m.photo ? 'server' : '' }); MCx().toast('다음에 꾸미는 사진에 이 QR이 들어가요'); }}>{t('이 사진에 넣기')}</button>
          <button type="button" className={s.sec} aria-label={line + ' ' + t('링크 복사')} onClick={() => copyLink(m.id, t)}>{t('링크 복사')}</button>
          <button type="button" className={s.sec} aria-label={line + ' ' + t('지우기')} onClick={async () => {
            if (!window.confirm(t('이 메시지를 지울까요? 이미 인쇄한 QR도 더 이상 열리지 않아요.'))) return;
            try { await b.invoke('message-delete', { id: m.id }); const a = M.getAtt(); if (a && a.id === m.id) { a.id = null; a.status = a.blob ? 'local' : null; if (!a.blob) M.setAtt(null); else M.refreshAll(); } MCx().toast('지웠어요'); }
            catch (e: any) { MCx().toast(e && e.code === 'not_found' ? '이미 지워졌어요' : '지우지 못했어요. 잠시 뒤 다시 해 주세요.'); }
            load();
          }}>{t('지우기')}</button></li>;
      })}</ul>
      <p className={s.hint} role="status">{st}</p>
      {b && <button type="button" className={s.sec} onClick={() => load()}>{t('새로 고침')}</button>}
    </div>
  );
}

const ICON_PLAY = <svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path fill="currentColor" d="M8 5.5v13a1 1 0 0 0 1.5.86l10.4-6.5a1 1 0 0 0 0-1.72L9.5 4.64A1 1 0 0 0 8 5.5z" /></svg>;
const ICON_PAUSE = <svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><rect x="6" y="5" width="4.2" height="14" rx="1.2" fill="currentColor" /><rect x="13.8" y="5" width="4.2" height="14" rx="1.2" fill="currentColor" /></svg>;
/** The play page (?msg=<id>): the message, the photo (if sent) and the Moment Cut brand. */
export function MessagePlay() {
  const t = useT(); const id = useMemo(() => String(new URLSearchParams(location.search).get('msg') || ''), []);
  const [title, setTitle] = useState(t('메시지를 불러오는 중이에요…')); const [sub, setSub] = useState(''); const [info, setInfo] = useState<any>(null);
  const [src, setSrc] = useState(''); const [ready, setReady] = useState(false); const [playing, setPlaying] = useState(false); const [pos, setPos] = useState(0); const [dl, setDl] = useState<{ href: string; name: string } | null>(null);
  const el = useRef<HTMLMediaElement | null>(null); const raf = useRef(0); const urlRef = useRef('');
  useEffect(() => {
    document.body.classList.add('mcm-playing'); let alive = true;
    (async () => {
      await bootServices();   // a link opens straight here: wait for the service modules (MC.backend)
      if (!alive) return;
      const b = M.B();
      if (!b) { setTitle(t('메시지를 열 수 없어요')); setSub(t('이 주소에서는 아직 메시지 기능을 쓸 수 없어요.')); return; }
      if (!M.ID_RE.test(id)) { setTitle(t('메시지를 찾지 못했어요')); setSub(t('QR 주소가 올바르지 않아요.')); return; }
      let i: any;
      try {
        const res = await fetch(b.apiBase + '/m/' + id + '/info', { method: 'GET' });
        if (res.status === 404) throw new M.MsgError('not_found', 404); if (res.status === 429) throw new M.MsgError('rate_limited', 429); if (!res.ok) throw new M.MsgError('server', res.status);
        i = await res.json();
      } catch (e: any) {
        if (!alive) return;
        setTitle(t(e && e.code === 'not_found' ? '메시지를 찾지 못했어요' : '메시지를 불러오지 못했어요'));
        setSub(t(e && e.code === 'not_found' ? '기간이 지났거나 보낸 사람이 지웠을 수 있어요.' : e && e.code === 'rate_limited' ? '잠시 뒤 다시 열어 주세요.' : '인터넷 연결을 확인하고 다시 열어 주세요.')); return;
      }
      if (!alive) return;
      const kind = i.kind === 'video' ? 'video' : 'voice'; i.kind = kind;
      setTitle(t(kind === 'video' ? '영상 편지가 도착했어요' : '목소리 메시지가 도착했어요')); setSub(t('버튼을 눌러 ' + (kind === 'video' ? '봐 주세요' : '들어 주세요') + '.'));
      setInfo(i);
      // Load the whole file once (one KV read); fall back to the direct address (Range requests).
      const direct = b.apiBase + '/m/' + id;
      try {
        const res = await fetch(direct); if (!res.ok) throw new Error(String(res.status));
        const blob = await res.blob(); if (!alive) return;
        urlRef.current = URL.createObjectURL(new Blob([blob], { type: i.mime || blob.type })); setSrc(urlRef.current);
        const probe = document.createElement(kind === 'video' ? 'video' : 'audio');
        if (i.mime && probe.canPlayType && probe.canPlayType(i.mime) === '') { setSub(t('이 브라우저에서는 재생이 안 될 수 있어요. 다른 브라우저로 열거나 파일로 받아 주세요.')); setDl({ href: urlRef.current, name: 'MomentCut-message.' + M.extOf(String(i.mime || '')) }); }
      } catch (e) { setSrc(direct); }
      setReady(true);
    })();
    return () => { alive = false; cancelAnimationFrame(raf.current); try { el.current?.pause(); } catch (e) { /* */ } document.body.classList.remove('mcm-playing'); dropParam('msg'); if (urlRef.current) URL.revokeObjectURL(urlRef.current); };
  }, []);
  const total = () => { const e = el.current; return e && Number.isFinite(e.duration) && e.duration > 0 ? e.duration * 1000 : (info && info.durationMs) || 0; };
  const paint = () => { const e = el.current; if (!e) return; setPos((e.currentTime || 0) * 1000); if (!e.paused) raf.current = requestAnimationFrame(paint); };
  const ev = { onPlay: () => { setPlaying(true); cancelAnimationFrame(raf.current); paint(); }, onPause: () => { setPlaying(false); paint(); }, onEnded: () => { setPlaying(false); paint(); } };
  const toggle = () => { const e = el.current; if (!e) return; if (e.paused || e.ended) { const p = e.play(); if (p && p.catch) p.catch(() => setSub(t('재생하지 못했어요. 한 번 더 눌러 주세요.'))); } else e.pause(); };
  const leave = () => { try { const q = new URLSearchParams(location.search); q.delete('msg'); const qs = q.toString(); history.replaceState(history.state, '', location.pathname + (qs ? '?' + qs : '') + '#/'); } catch (e) { /* */ } navigate('/', true); };
  const d = total();
  const b = M.B();
  return (
    <main className={s.play} aria-labelledby="mcmPT">
      <Brand />
      <h2 id="mcmPT">{title}</h2>
      <p className={s.psub} role="status">{sub}{dl && <> <a href={dl.href} download={dl.name}>{t('파일로 받기')}</a></>}</p>
      {info && <>
        {info.kind === 'video' && <video ref={(x) => { el.current = x; }} className={s.pvid} playsInline preload="auto" aria-label={t('영상 편지')} src={src || undefined} onClick={toggle} {...ev} />}
        {info.photo && b && <img className={s.photo} src={b.apiBase + '/m/' + id + '/photo'} alt={t('함께 보낸 네컷 사진')} decoding="async" />}
        <button type="button" className={s.playBtn} aria-label={t(playing ? '일시 정지' : '재생')} disabled={!ready} onClick={toggle}>{playing ? ICON_PAUSE : ICON_PLAY}</button>
        <div className={s.prog} aria-hidden="true"><i style={{ width: d ? Math.min(100, pos / d * 100).toFixed(1) + '%' : '0' }} /></div>
        <div className={s.ptime} aria-live="off">{M.mmss(pos) + ' / ' + M.mmss(d)}</div>
        <p className={s.meta}>{t('{0}에 남긴 메시지 · {1}까지 열 수 있어요', { 0: t(M.dateKo(info.createdAt)), 1: t(M.dateKo(info.expiresAt)) })}</p>
        {info.kind !== 'video' && <audio ref={(x) => { el.current = x; }} preload="auto" src={src || undefined} {...ev} />}
      </>}
      <button type="button" className={s.sec + ' ' + s.make} onClick={leave}>{t('📸 나도 네컷 만들기')}</button>
    </main>
  );
}
