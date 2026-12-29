// 움직이는 네컷 (live js/motion.js): preview + GIF / live clip / QR. Clips, rendering and the GIF/video encoders are the
// live code (engine/extras/gen/motion.gen.js); this is the dialog (port of buildModal/openModal/prepareGif/onGif/onVid/onQr).
import { useEffect, useRef, useState } from 'react';
import * as E from '../../engine';
import * as Xp from '../../engine/export';
import { useT, t as tr } from '../../engine/i18n';
import { useExtras, X as XX, UI } from '../../engine/extras';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { toast } from '../../components/Toast';
import { useSheet, Progress, kb, reduceMotion, commonStyles as c } from './common';

let job: { cancel: boolean } | null = null;
export function MotionSheet() {
  const t = useT(); const X = useExtras(); const Mo = X.motion;
  const [open, setOpen] = useSheet('motion', '/edit');
  const [prog, setProgS] = useState<{ p: number | null; text: string }>({ p: null, text: '' });
  const [busy, setBusy] = useState(false); const [playing, setPlaying] = useState(false);
  const [vidLabel, setVidLabel] = useState('🎬 라이브 영상으로 저장');
  const cv = useRef<HTMLCanvasElement>(null);
  const play = useRef<{ frames: HTMLCanvasElement[]; seq: number[]; j: number; timer: any; x: CanvasRenderingContext2D } | null>(null);
  const setProg = (p: number | null, text?: string) => setProgS((o) => ({ p, text: text == null ? o.text : text }));
  const ok = !!(Mo && open && Mo.available());

  const stopPlay = () => { if (play.current) { clearInterval(play.current.timer); play.current.timer = 0; } setPlaying(false); };
  const resumePlay = () => {
    const P = play.current; if (!P) return; stopPlay();
    P.timer = setInterval(() => { P.j = (P.j + 1) % P.seq.length; P.x.drawImage(P.frames[P.seq[P.j]], 0, 0); }, 1000 / Mo.FPS); setPlaying(true);
  };
  const close = () => {
    if (job) job.cancel = true; stopPlay();
    if (play.current) play.current.frames.forEach((f) => { f.width = f.height = 0; }); play.current = null;
    setBusy(false); setOpen(false);
  };
  useEffect(() => {
    if (!open || !Mo) return;
    setProg(null); setVidLabel('🎬 라이브 영상으로 저장');
    if (!Mo.available()) return;
    try {   // startPreview()
      const L = E.getLayout(E.state.cfg.layout, E.state.cfg);
      const R = Mo.renderer(Math.min(1, 440 / L.H, 460 / L.W));
      if (R && cv.current) {
        const frames: HTMLCanvasElement[] = []; for (let k = 0; k < Mo.LEN; k++) frames.push(R.draw(k));
        const el = cv.current; el.width = R.w; el.height = R.h; const x = el.getContext('2d')!;
        play.current = { frames, seq: Mo.seqOf(), j: Mo.AT, timer: 0, x }; x.drawImage(frames[Mo.AT], 0, 0);
        if (!reduceMotion()) resumePlay();
      }
    } catch (e) { console.warn('[motion] preview', e); }
    prepareGif();
    return () => { stopPlay(); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open]);

  async function prepareGif(): Promise<Blob | null> {
    const M = Mo.M;
    if (M.gif && M.gif.sig === Mo.sig()) { setProg(1, tr('GIF 준비됐어요 · {0}', { 0: kb(M.gif.blob.size) })); return M.gif.blob; }
    if (job) job.cancel = true;
    const tok = job = { cancel: false };
    setBusy(true); setProg(0, tr('움직이는 네컷을 만드는 중이에요… 0%'));
    try {
      const blob = await Mo.makeGif((p: number, again: number) => setProg(p, tr(again ? '파일 크기를 줄여서 다시 만드는 중이에요… {0}%' : '움직이는 네컷을 만드는 중이에요… {0}%', { 0: Math.round(p * 100) })), tok);
      if (tok.cancel) return null;
      if (!blob) throw new Error('empty');
      setProg(1, tr('GIF 준비됐어요 · {0}', { 0: kb(blob.size) })); return blob;
    } catch (e) {
      console.warn('[motion] gif', e);
      if (!tok.cancel) { setProg(null); toast(tr('GIF를 만들지 못했어요. 다시 눌러 주세요')); }
      return null;
    } finally { if (job === tok) { job = null; setBusy(false); } }
  }
  async function onGif() {
    const M = Mo.M; let blob = M.gif && M.gif.sig === Mo.sig() ? M.gif.blob : null;
    if (!blob) { blob = await prepareGif(); if (!blob) return; if (E.IS_TOUCH) { toast(tr('다 만들었어요. 한 번 더 누르면 저장해요')); return; } }
    const done = await Xp.saveBlob(blob, M.gif ? M.gif.name : `momentcut-motion-${E.stamp()}.gif`);
    if (done) toast(tr(E.IS_TOUCH ? '공유 창에서 이미지 저장을 누르면 사진첩에 들어가요' : '움직이는 네컷을 저장했어요'));
  }
  async function onVid() {
    const M = Mo.M; let blob = M.vid && M.vid.sig === Mo.sig() ? M.vid.blob : null;
    if (!blob) {
      if (job) job.cancel = true;
      const tok = job = { cancel: false };
      setBusy(true); setProg(0, tr('라이브 영상을 만드는 중이에요… 4초쯤 걸려요'));
      try { blob = await Mo.makeVideo((p: number) => setProg(p, tr('라이브 영상을 만드는 중이에요… {0}%', { 0: Math.round(p * 100) })), tok); }
      catch (e) { console.warn('[motion] video', e); blob = null; }
      finally { if (job === tok) { job = null; setBusy(false); } }
      if (tok.cancel) return;
      if (!blob) { setProg(null); toast(tr('이 브라우저에서는 영상을 만들지 못했어요. GIF로 저장해 주세요')); return; }
      setProg(1, tr('라이브 영상 준비됐어요 · {0}', { 0: kb(blob.size) })); setVidLabel('💾 라이브 영상 저장');
      if (E.IS_TOUCH) { toast(tr('다 만들었어요. 한 번 더 누르면 저장해요')); return; }
    }
    const done = await Xp.saveBlob(blob!, M.vid ? M.vid.name : `momentcut-live-${E.stamp()}.mp4`);
    if (done) toast(tr(E.IS_TOUCH ? '공유 창에서 비디오 저장을 누르면 사진첩에 들어가요' : '라이브 영상을 저장했어요'));
  }
  async function onQr() { const blob = await prepareGif(); if (!blob) return; close(); try { UI.motion.openQr && UI.motion.openQr(); } catch (e) { console.warn(e); } }

  if (!Mo) return null;
  const canV = Mo.canVideo();
  return (
    <Sheet open={open} onClose={close} title={t('움직이는 네컷')}>
      <div className={c.body}>
        <p className={c.lead}>{t('사진 칸마다 찍기 전후 2초가 움직여요. 프레임, 글씨, 스티커는 그대로예요.')}</p>
        {open && !ok && <p className={c.why}>{t(Mo.whyNot())}</p>}
        <div className={c.prev} hidden={!ok}>
          <canvas ref={cv} role="img" aria-label={t('움직이는 네컷 미리 보기')} />
          <button type="button" className={c.play} aria-pressed={playing} onClick={() => { if (!play.current) return; if (play.current.timer) stopPlay(); else resumePlay(); }}>
            {playing ? t('⏸ 멈춤') : t('▶ 움직임 보기')}</button>
        </div>
        <Progress p={prog.p} text={prog.text} />
        {ok && <div className={c.row}>
          <Button variant="primary" disabled={busy} onClick={onGif}>{t('💾 GIF로 저장')}</Button>
          {canV && <Button disabled={busy} onClick={onVid}>{t(vidLabel)}</Button>}
          {Mo.hasFilesHook() && <Button variant="primary" disabled={busy} onClick={onQr}>{t('📱 QR로 핸드폰에 받기')}</Button>}
        </div>}
        {ok && <p className={c.note}>{t(canV ? 'GIF는 어디서나 움직여요. 라이브 영상은 사진 앱에 짧은 영상으로 들어가요.' : 'GIF는 어디서나 움직여요.')}</p>}
      </div>
    </Sheet>
  );
}
/** The editor's "🎞️ 움직이는 네컷 (GIF)" button (live #mcmBtn in #slotEdit). */
export function MotionButton({ onOpen }: { onOpen?: () => void }) {
  const t = useT(); useExtras();
  if (!XX.motion || document.body.classList.contains('mc-framegen')) return null;
  return <Button onClick={() => { onOpen && onOpen(); UI.motion.open && UI.motion.open(); }} title={t('찍기 전후 2초가 움직이는 GIF나 짧은 영상으로 저장해요')}>{t('🎞️ 움직이는 네컷 (GIF)')}</Button>;
}
