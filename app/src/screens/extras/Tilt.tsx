// 입체 보기 (live js/tilt.js): the finished 4-cut in three layers with parallax (tilt, mouse or drag) and a 3-second loop.
// Layers, drawing and the loop encoder are the live code (engine/extras/gen/tilt.gen.js); this is the viewer (port of
// build/open/close/loop/onOrient/enableTilt/onSave).
import { useEffect, useRef, useState } from 'react';
import * as E from '../../engine';
import * as Xp from '../../engine/export';
import { useT, t as tr } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { toast } from '../../components/Toast';
import { useSheet, commonStyles as c } from './common';
import s from './Tilt.module.css';

let job: { cancel: boolean } | null = null;
export function TiltSheet() {
  const t = useT(); const X = useExtras(); const T = X.tilt;
  const [open, setOpenRaw] = useSheet('tilt', '/edit');
  const [hint, setHint] = useState(''); const [prog, setProg] = useState(''); const [busy, setBusy] = useState(false);
  const [tiltLabel, setTiltLabel] = useState('📱 기울여서 보기'); const [vidLabel, setVidLabel] = useState('🎬 영상으로 저장');
  const cv = useRef<HTMLCanvasElement>(null);
  const V = useRef<any>(null);
  const close = () => {
    if (job) job.cancel = true;
    const v = V.current; if (v) { cancelAnimationFrame(v.raf); if (v.orient) removeEventListener('deviceorientation', onOrient); v.Ls.free(); V.current = null; }
    setOpenRaw(false);
  };
  function onOrient(e: DeviceOrientationEvent) {
    const v = V.current; if (!v || e.beta == null || e.gamma == null) return;
    if (v.base == null) v.base = [e.beta, e.gamma];
    const amp = T.reduceMotion() ? 0.5 : 1;
    v.tx = T.clamp((e.gamma - v.base[1]) / 18, -1, 1) * amp; v.ty = T.clamp((e.beta - v.base[0]) / 18, -1, 1) * amp;
    v.lastInput = performance.now(); v.src = 'orient';
  }
  useEffect(() => {
    if (!open || !T) return;
    const st = E.state, n = E.photoCount();
    if (!st.selected || st.selected.length !== n) { toast(tr('먼저 사진을 {0}장 골라 주세요', { 0: n })); setOpenRaw(false); return; }
    const L = E.getLayout(st.cfg.layout, st.cfg);
    const dpr = Math.min(2, window.devicePixelRatio || 1), sc = Math.min(560 / L.H, 560 / L.W, 1) * dpr * 1.2;
    const Ls = T.layers(sc); const el = cv.current;
    if (!Ls || !el) { setOpenRaw(false); return; }
    el.width = Ls.W; el.height = Ls.H; el.className = st.cfg.layout;
    const rm = T.reduceMotion();
    const v = V.current = { Ls, x: el.getContext('2d'), tx: 0, ty: 0, cx: 0, cy: 0, dx: 9, dy: 9, first: true, t0: performance.now(), lastInput: rm ? Infinity : -1e9, raf: 0, src: 'pointer', base: null, orient: false };
    setTiltLabel('📱 기울여서 보기'); setVidLabel(T.canVideo() ? '🎬 영상으로 저장' : '💾 GIF로 저장'); setProg('');
    setHint(T.hasOrient() ? '‘기울여서 보기’를 누르고 폰을 기울이거나, 손가락으로 끌어 보세요.' : '마우스를 사진 위에서 움직여 보세요.');
    const loop = (now: number) => {
      if (V.current !== v) return;
      let tx = v.tx, ty = v.ty;
      if (!T.reduceMotion() && now - v.lastInput > 2500) { const a = (now - v.t0) / 1000 * 1.1; tx = Math.sin(a) * 0.45; ty = Math.cos(a * 0.8) * 0.3; }   // idle sway
      v.cx += (tx - v.cx) * 0.12; v.cy += (ty - v.cy) * 0.12;
      if (Math.abs(v.cx - v.dx) > 0.002 || Math.abs(v.cy - v.dy) > 0.002 || v.first) {
        T.draw(v.x, v.Ls, v.cx, v.cy); v.dx = v.cx; v.dy = v.cy; v.first = false;
        el.style.transform = `rotateX(${(-v.cy * 7).toFixed(2)}deg) rotateY(${(v.cx * 7).toFixed(2)}deg)`;
      }
      v.raf = requestAnimationFrame(loop);
    };
    v.raf = requestAnimationFrame(loop);
    return () => { cancelAnimationFrame(v.raf); };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open]);
  const pt = (e: React.PointerEvent) => {
    const v = V.current, el = cv.current; if (!v || !el) return; const r = el.getBoundingClientRect(); if (!r.width) return;
    v.tx = T.clamp(((e.clientX - r.left) / r.width - 0.5) * 2, -1, 1); v.ty = T.clamp(((e.clientY - r.top) / r.height - 0.5) * 2, -1, 1);
    v.lastInput = performance.now(); v.src = 'pointer';
  };
  async function enableTilt() {
    const v = V.current; if (!v) return;
    if (v.src === 'orient') { v.base = null; setHint('지금 기울기를 가운데로 맞췄어요.'); return; }
    const D: any = (window as any).DeviceOrientationEvent;
    try {
      if (D && typeof D.requestPermission === 'function') {          // iOS 13+: only from a tap
        const r = await D.requestPermission();
        if (r !== 'granted') { setHint('기울기 권한이 꺼져 있어요. 손가락으로 끌어서 움직여 보세요.'); return; }
      }
      addEventListener('deviceorientation', onOrient);
      v.orient = true; v.src = 'orient'; v.base = null;
      setTiltLabel('↺ 가운데 맞추기'); setHint('폰을 살짝 기울여 보세요. 사진, 프레임, 스티커가 따로 움직여요.');
      setTimeout(() => { if (V.current === v && v.base == null) { setHint('기울기를 읽지 못했어요. 손가락으로 끌어서 움직여 보세요.'); v.src = 'pointer'; } }, 1500);
    } catch (e) { setHint('이 기기에서는 기울기를 쓸 수 없어요. 손가락으로 끌어 보세요.'); }
  }
  async function onSave() {
    const key = (() => { try { return JSON.stringify([E.state.cfg, E.state.stickers, E.state.selected]); } catch (e) { return ''; } })();
    const saved = T.tok.saved;
    if (saved && saved.key === key) {
      const ok = await Xp.saveBlob(saved.blob, saved.name);
      if (ok) toast(tr(E.IS_TOUCH ? '공유 창에서 저장을 누르면 사진첩에 들어가요' : '입체 영상을 저장했어요'));
      return;
    }
    if (job) job.cancel = true;
    const tok = job = { cancel: false };
    setBusy(true); setProg('만드는 중이에요… 6초쯤 걸려요');
    let r: any = null;
    try { r = await T.makeLoop((p: number) => setProg(tr('만드는 중이에요… {0}%', { 0: Math.round(p * 100) })), tok); } catch (e) { console.warn('[tilt]', e); r = null; }
    finally { if (job === tok) job = null; setBusy(false); }
    if (tok.cancel) return;
    if (!r) { setProg(''); toast(tr('이 브라우저에서는 저장하지 못했어요')); return; }
    T.tok.saved = { key, ...r };
    setProg('다 만들었어요.');
    if (E.IS_TOUCH) { setVidLabel('💾 저장하기'); toast(tr('한 번 더 누르면 저장해요')); return; }
    const ok = await Xp.saveBlob(r.blob, r.name);
    if (ok) toast(tr('입체 영상을 저장했어요'));
  }
  if (!T) return null;
  return (
    <Sheet open={open} onClose={close} title={t('입체 보기')} wide>
      <div className={c.body}>
        <p className={c.lead} aria-live="polite">{t(hint)}</p>
        <div className={s.stage} onPointerMove={(e) => { const v = V.current; if (!v || v.src === 'orient') return; if (e.pointerType === 'mouse' || e.buttons) pt(e); }}
          onPointerDown={(e) => { const v = V.current; if (!v || v.src === 'orient') return; pt(e); }}
          onPointerLeave={() => { const v = V.current; if (v && v.src === 'pointer') { v.tx = 0; v.ty = 0; } }}>
          <canvas ref={cv} role="img" aria-label={t('입체로 움직이는 완성 네컷')} />
        </div>
        <div className={c.row}>
          {T.hasOrient() && <Button onClick={enableTilt}>{t(tiltLabel)}</Button>}
          {(T.canVideo() || (window as any).MCGif) && <Button variant="primary" disabled={busy} onClick={onSave}>{t(vidLabel)}</Button>}
        </div>
        <p className={s.prog} aria-live="polite">{t(prog)}</p>
      </div>
    </Sheet>
  );
}
