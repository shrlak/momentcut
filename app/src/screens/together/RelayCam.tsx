// The one-cut camera sheet of 릴레이 네컷 (live js/relay.js openCam): 3-second countdown, 1–3 tries, pick one, 사진 고르기,
// 카메라 바꾸기; front camera mirrored; 4:3 crop up to 1600 px.
import { useEffect, useRef, useState } from 'react';
import { useT } from '../../engine/i18n';
import { core } from '../../engine/together/common';
import * as RL from '../../engine/together/relay';
import s from './RelayCam.module.css';

export function RelayCam({ o }: { o: RL.CamOpts }) {
  const t = useT();
  const video = useRef<HTMLVideoElement>(null); const stream = useRef<MediaStream | null>(null); const file = useRef<HTMLInputElement>(null);
  const alive = useRef(true); const fl = useRef<HTMLDivElement>(null); const last = useRef<Element | null>(document.activeElement);
  const [facing, setFacing] = useState<'user' | 'environment'>('user');
  const [tries, setTries] = useState<{ canvas: HTMLCanvasElement; url: string }[]>([]);
  const [pick, setPick] = useState(-1); const [busy, setBusy] = useState(false); const [cnt, setCnt] = useState(''); const [msg, setMsg] = useState(''); const [hasStream, setHas] = useState(false);
  const stop = () => { if (stream.current) { try { stream.current.getTracks().forEach((x) => x.stop()); } catch (e) { /* */ } stream.current = null; } };
  useEffect(() => { alive.current = true; return () => { alive.current = false; stop(); try { (last.current as any)?.focus?.(); } catch (e) { /* */ } }; }, []);
  useEffect(() => {
    let off = false;
    (async () => {
      stop(); setHas(false);
      try {
        if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) throw Object.assign(new Error('no'), { name: 'NoSupport' });
        const st = await navigator.mediaDevices.getUserMedia({ video: { facingMode: facing, width: { ideal: 1280 }, height: { ideal: 960 } }, audio: false });
        if (off) { st.getTracks().forEach((x) => x.stop()); return; }
        stream.current = st; const v = video.current!; v.srcObject = st; await (v.play() || Promise.resolve()).catch(() => {}); setMsg(''); setHas(true);
      } catch (e: any) {
        const n = e && e.name;
        setMsg(n === 'NotAllowedError' ? '카메라 권한이 막혀 있어요. 허용한 뒤 다시 해 보거나, 사진을 골라 주세요.' : n === 'NotFoundError' ? '카메라를 찾지 못했어요. 사진을 골라 주세요.' : '카메라를 켜지 못했어요. 사진을 골라 주세요.');
      }
    })();
    return () => { off = true; };
  }, [facing]);
  const addTry = (canvas: HTMLCanvasElement) => {
    const url = (() => { try { return canvas.toDataURL('image/jpeg', 0.7); } catch (e) { return ''; } })();
    setTries((l) => { const n = [...l, { canvas, url }]; setPick(n.length - 1); setMsg(n.length < RL.TRIES ? '마음에 들면 올리고, 아니면 한 번 더 찍어요.' : '가장 마음에 드는 컷을 골라 올려 주세요.'); return n; });
  };
  const shoot = async () => {
    if (busy || !stream.current) { if (!stream.current) setMsg('카메라가 꺼져 있어요. 사진을 골라 주세요.'); return; }
    setBusy(true); setPick(-1);
    for (let k = 3; k >= 1; k--) { if (!alive.current) return; setCnt(String(k)); try { core.beep(k === 1 ? 1320 : 880); } catch (e) { /* */ } await new Promise((r) => setTimeout(r, RL.TICK.ms)); }
    if (!alive.current) return;
    setCnt(''); const f = fl.current; if (f) { f.classList.remove(s.on); void f.offsetWidth; f.classList.add(s.on); }
    const c = RL.cropFrom(video.current!, facing === 'user'); setBusy(false); addTry(c);
  };
  const onFile = async () => {
    const f = file.current!.files && file.current!.files[0]; file.current!.value = '';
    if (!f || !/^image\//.test(f.type || 'image/')) return;
    const im = await RL.blobImg(f); if (!im) { setMsg('이 사진은 열 수 없어요.'); return; }
    if (tries.length >= RL.TRIES) setTries((l) => l.slice(1));
    addTry(RL.cropImage(im));
  };
  const use = async () => {
    const tr = tries[pick]; if (!tr || busy) return;
    setBusy(true); setMsg(o.busyText || '올리는 중이에요…');
    let done = false; try { done = await o.onDone(tr.canvas, setMsg); } catch (e) { setMsg(RL.errText(e)); }
    if (!alive.current) return;
    setBusy(false); if (done) RL.closeCam();
  };
  const close = () => { RL.closeCam(); if (o.onCancel) o.onCancel(); };
  const shot = pick >= 0 && tries[pick] ? tries[pick].url : '';
  return (
    <div className={s.cam} role="dialog" aria-modal="true" aria-label={t(o.title || '한 컷 찍기')} onKeyDown={(e) => { if (e.key === 'Escape') { e.preventDefault(); close(); } }}>
      <div className={s.tt}>{t(o.title || '한 컷 찍기')}</div>
      {o.sub && <div className={s.msg}>{t(o.sub)}</div>}
      <div className={s.stage}>
        <video ref={video} className={facing === 'user' ? s.mirror : ''} autoPlay playsInline muted aria-label={t('카메라 미리 보기')} />
        {shot && !busy && <img className={s.shot} src={shot} alt="" />}
        <div className={s.cnt} aria-live="assertive">{cnt}</div>
        <div className={s.fl} ref={fl} />
      </div>
      <div className={s.tries} role="group" aria-label={t('찍은 컷')}>
        {tries.map((x, i) => <button key={i} type="button" aria-pressed={i === pick} aria-label={t(`${i + 1}번째 컷 고르기`)} onClick={() => setPick(i)}><img src={x.url} alt="" /></button>)}
      </div>
      <div className={s.msg} role="status">{t(msg)}</div>
      <div className={s.ctl}>
        <button type="button" className={s.primary} disabled={busy || tries.length >= RL.TRIES} onClick={shoot} autoFocus={hasStream}>
          {tries.length >= RL.TRIES ? t(`${RL.TRIES}번 다 찍었어요`) : tries.length ? t(`📸 한 번 더 (${tries.length}/${RL.TRIES})`) : t('📸 찍기 (3초)')}</button>
        <button type="button" className={s.primary} disabled={busy || pick < 0} onClick={use}>{t(o.useText || '이 컷으로 올리기')}</button>
      </div>
      <div className={s.ctl}>
        <button type="button" onClick={() => { setPick(-1); setFacing((f) => (f === 'user' ? 'environment' : 'user')); }}>↺ {t('카메라 바꾸기')}</button>
        <button type="button" onClick={() => file.current!.click()}>🖼️ {t('사진 고르기')}</button>
        <button type="button" onClick={close}>{t('닫기')}</button>
      </div>
      <input ref={file} type="file" accept="image/*" hidden onChange={onFile} />
    </div>
  );
}
