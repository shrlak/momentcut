// 플립북 (live js/flipbook.js): the session's frames as a paper flip book; video or GIF. Scene, page curl and encoders are
// the live code (engine/extras/gen/flipbook.gen.js); this is the dialog (port of openModal/closeModal/run).
import { useEffect, useRef, useState } from 'react';
import * as E from '../../engine';
import * as Xp from '../../engine/export';
import { useT, t as tr } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { toast } from '../../components/Toast';
import { useSheet, Progress, kb, reduceMotion, commonStyles as c } from './common';

let job: { cancel: boolean } | null = null;
export function FlipbookSheet() {
  const t = useT(); const X = useExtras(); const F = X.flipbook;
  const [open, setOpenRaw] = useSheet('flipbook', '/edit');
  const [prog, setProgS] = useState<{ p: number | null; text: string }>({ p: null, text: '' });
  const [busy, setBusy] = useState(false); const [playing, setPlaying] = useState(false);
  const [info, setInfo] = useState<{ kind: string; count: number; dur: number } | null>(null);
  const cv = useRef<HTMLCanvasElement>(null);
  const play = useRef<{ sc: any; x: CanvasRenderingContext2D; t: number; raf: number } | null>(null);
  const setProg = (p: number | null, text?: string) => setProgS((o) => ({ p, text: text == null ? o.text : text }));
  const stopPlay = () => { if (play.current && play.current.raf) { cancelAnimationFrame(play.current.raf); play.current.raf = 0; } setPlaying(false); };
  const startPlay = () => {
    const P = play.current; if (!P) return; stopPlay();
    const t0 = performance.now() - P.t * 1000;
    const step = (now: number) => { P.t = (now - t0) / 1000; P.sc.draw(P.x, P.t % P.sc.dur); P.raf = requestAnimationFrame(step); };
    P.raf = requestAnimationFrame(step); setPlaying(true);
  };
  const close = () => { if (job) job.cancel = true; stopPlay(); if (play.current) { play.current.sc.free(); play.current = null; } setBusy(false); setOpenRaw(false); };
  // openModal(): checks first (toast instead of opening), then the scene
  useEffect(() => {
    if (!open || !F) return;
    const why = F.whyNot();
    if (why !== true) { toast(tr(why)); setOpenRaw(false); return; }
    const sc = F.buildScene(Math.min(720, Math.round(420 * Math.min(2, window.devicePixelRatio || 1))));
    if (!sc || !cv.current) { setOpenRaw(false); toast(tr('사진이 두 장 이상 있어야 만들 수 있어요')); return; }
    cv.current.width = sc.W; cv.current.height = sc.H;
    play.current = { sc, x: cv.current.getContext('2d')!, t: 0, raf: 0 }; sc.draw(play.current.x, 0);
    setInfo({ kind: sc.kind, count: sc.count, dur: sc.dur }); setProg(null);
    if (!reduceMotion()) startPlay();
    return () => { stopPlay(); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open]);

  async function run(kind: 'gif' | 'vid') {
    const FB = F.FB; const have = kind === 'gif' ? FB.gif : FB.vid;
    let blob = have && have.sig === F.sig() ? have.blob : null;
    if (!blob) {
      if (job) job.cancel = true;
      const tok = job = { cancel: false };
      setBusy(true); setProg(0, tr(kind === 'gif' ? 'GIF를 만드는 중이에요… 0%' : '영상을 만드는 중이에요… 0%'));
      try {
        blob = kind === 'gif'
          ? await F.makeGif((p: number, again: number) => setProg(p, tr(again ? '크기를 줄여서 다시 만드는 중이에요… {0}%' : 'GIF를 만드는 중이에요… {0}%', { 0: Math.round(p * 100) })), tok)
          : await F.makeVideo((p: number) => setProg(p, tr('영상을 만드는 중이에요… {0}%', { 0: Math.round(p * 100) })), tok);
      } catch (e) { console.warn('[flipbook]', e); blob = null; }
      finally { if (job === tok) { job = null; setBusy(false); } }
      if (tok.cancel) return;
      if (!blob) { setProg(null); toast(tr(kind === 'gif' ? 'GIF를 만들지 못했어요. 다시 눌러 주세요' : '이 브라우저에서는 영상을 만들지 못했어요. GIF로 저장해 주세요')); return; }
      setProg(1, tr('{0} 준비됐어요 · {1}', { 0: kind === 'gif' ? 'GIF' : tr('영상'), 1: kb(blob.size) }));
      if (E.IS_TOUCH) { toast(tr('다 만들었어요. 한 번 더 누르면 저장해요')); return; }
    }
    const f = kind === 'gif' ? FB.gif : FB.vid;
    const name = f ? f.name : `momentcut-flipbook-${E.stamp()}.${kind === 'gif' ? 'gif' : 'mp4'}`;
    const ok = await Xp.saveBlob(blob!, name);
    if (ok) toast(tr(E.IS_TOUCH ? '공유 창에서 저장을 누르면 사진첩에 들어가요' : '플립북을 저장했어요'));
  }

  if (!F) return null;
  const canV = F.canVideo();
  const sub = !info ? '' : info.kind === 'motion' ? t('움직이는 네컷 {0}장을 종이 만화처럼 넘겨요. 마지막 장은 완성한 네컷이에요.', { 0: info.count - 2 })
    : t('찍은 {0}장을 한 장씩 넘겨요. 움직이는 네컷을 켜고 찍으면 더 부드럽게 움직여요.', { 0: info.count - 2 });
  return (
    <Sheet open={open} onClose={close} title={t('플립북')}>
      <div className={c.body}>
        <p className={c.lead}>{sub}</p>
        <div className={c.prev}>
          <canvas ref={cv} role="img" aria-label={t('플립북 미리 보기')} style={{ width: 'min(100%, calc(46*var(--vh,1vh)), 420px)', aspectRatio: '1' }} />
          <button type="button" className={c.play} aria-pressed={playing} onClick={() => { if (!play.current) return; if (play.current.raf) stopPlay(); else startPlay(); }}>
            {playing ? t('⏸ 멈춤') : t('▶ 넘겨 보기')}</button>
        </div>
        <Progress p={prog.p} text={prog.text} />
        <div className={c.row}>
          {canV && <Button variant="primary" disabled={busy} onClick={() => run('vid')}>{t('🎬 영상으로 저장')}</Button>}
          <Button variant={canV ? 'secondary' : 'primary'} disabled={busy} onClick={() => run('gif')}>{t('💾 GIF로 저장')}</Button>
        </div>
        {info && <p className={c.note}>{t('{0}초쯤 돼요. 영상은 만드는 데 그만큼 걸려요. 이 기기 안에서만 만들어요.', { 0: Math.round(info.dur) })}</p>}
      </div>
    </Sheet>
  );
}
