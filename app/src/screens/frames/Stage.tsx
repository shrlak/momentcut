// The frame editor's stage: the real frame drawn with sample photos (or your picked shots), zoom (buttons, Ctrl+wheel,
// pinch), texts and stickers dragged on it, arrow keys / Delete / Esc for the selected one — js/frametab.js drawNow … wrapWheel.
import { useEffect, useLayoutEffect, useRef } from 'react';
import { useT } from '../../engine/i18n';
import { useStudio, clamp, layoutOf, mineAvailable, layN, LAYS, layShape } from '../../engine/frames/studio';
import * as F from '../../engine/frames/session';
import { LayControls } from './LayControls';
import { Btn, IconBtn, Ico, Menu, Seg, cx } from './ui';
import s from './Studio.module.css';

const ZMIN = 0.5, ZMAX = 4;
const dprOf = () => clamp(window.devicePixelRatio || 1, 1, 2.5);

export function Stage({ showLayers, onLayers }: { showLayers: boolean; onLayers: () => void }) {
  const t = useT();
  const S = useStudio()!;
  const E = F.useFT()!;
  const cv = useRef<HTMLCanvasElement>(null), wrap = useRef<HTMLDivElement>(null);
  const drag = useRef<any>(null), pan = useRef<any>(null), pinch = useRef<any>(null), ptrs = useRef(new Map<number, { x: number; y: number }>());
  const cfg = E.cfg, L = layoutOf(cfg);

  /* ---------- draw ---------- */
  const drawNow = () => {
    const c = cv.current, w = wrap.current, e = F.session();
    if (!c || !e) return;
    const L = layoutOf(e.cfg);
    const pad = 8, bw = Math.max(0, (w?.clientWidth || 0) - pad), bh = Math.max(0, (w?.clientHeight || 0) - pad);
    let fit = bw && bh ? Math.min(bw / L.W, bh / L.H) : 0.4;
    if (!isFinite(fit) || fit <= 0) fit = 0.4;
    e.fit = fit;
    const z = clamp(+e.zoom || 1, ZMIN, ZMAX), css = fit * z;
    const scale = clamp(css * dprOf(), 0.15, 3);
    S.renderPreview(c, e.cfg, { scale, images: F.previewImages() });
    c.style.width = Math.round(L.W * css) + 'px'; c.style.height = Math.round(L.H * css) + 'px';
    drawSel(c, L, scale);
  };
  const dv = F.drawVersion();
  useLayoutEffect(() => { drawNow(); });   // every engine change (cheap enough at screen size; the live app redraws the same way)
  useEffect(() => {
    const w = wrap.current; if (!w || typeof ResizeObserver !== 'function') return;
    const ro = new ResizeObserver(() => drawNow()); ro.observe(w);
    return () => ro.disconnect();
  }, []);
  void dv;

  function drawSel(c: HTMLCanvasElement, L: any, scale: number) {
    const e = F.session();
    if (!e || !e.sel) return;
    const x = c.getContext('2d');
    if (!x) return;
    let cx0, cy, w, hh, r;
    if (e.sel.kind === 'text') {
      const id = e.sel.id, tx = (e.cfg.texts || []).find((q: any) => q.id === id);
      if (!tx) return;
      const m = S.textMetrics(tx, L, x);
      cx0 = tx.x * L.W; cy = tx.y * L.H; w = m.w + 12 * L.k; hh = m.px * 1.24; r = (tx.r || 0) * Math.PI / 180;
    } else if (e.sel.kind === 'pin') {
      const p = F.selPin();
      if (!p) return;
      const sz = F.pinSize(p);
      cx0 = p.x * L.W; cy = p.y * L.H; w = sz * 1.24; hh = sz * 1.24; r = +p.r || 0;
    } else return;
    x.save(); x.setTransform(scale, 0, 0, scale, 0, 0); x.translate(cx0, cy); x.rotate(r);
    x.setLineDash([6 / scale * 1.5, 4 / scale * 1.5]); x.lineWidth = 2 / scale * 1.2; x.strokeStyle = '#f2c14e';
    x.strokeRect(-w / 2, -hh / 2, w, hh);
    x.restore();
  }

  /* ---------- pointer ---------- */
  const ptOf = (e: React.PointerEvent | PointerEvent) => { const r = cv.current!.getBoundingClientRect(); return { x: clamp((e.clientX - r.left) / (r.width || 1), 0, 1), y: clamp((e.clientY - r.top) / (r.height || 1), 0, 1) }; };
  const onDown = (e: React.PointerEvent) => {
    const ss = F.session();
    if (!ss || pinch.current || e.isPrimary === false) return;
    const p = ptOf(e), key = S.layers.hit(p, ss.cfg);
    let target: any = null;
    if (key && key[0] === 't') { const tx = S.layers.find(ss.cfg, key); if (tx) target = { kind: 'text', id: tx.id, obj: tx }; }
    else if (key) { const i = F.pins().findIndex((q) => 'p_' + q.id === key); if (i >= 0) target = { kind: 'pin', i, obj: F.pins()[i] }; }
    if (!target) {
      if (ss.zoom > 1.01 && wrap.current) { pan.current = { x: e.clientX, y: e.clientY, sl: wrap.current.scrollLeft, st: wrap.current.scrollTop }; try { cv.current!.setPointerCapture(e.pointerId); } catch (x) { /* */ } }
      if (ss.sel) F.setSel(null);
      return;
    }
    e.preventDefault();
    ss.sel = target.kind === 'text' ? { kind: 'text', id: target.id } : { kind: 'pin', i: target.i };
    drag.current = { dx: p.x - target.obj.x, dy: p.y - target.obj.y, obj: target.obj, moved: false };
    try { cv.current!.setPointerCapture(e.pointerId); } catch (x) { /* */ }
    if (target.kind === 'text') { ss.group = 'text'; ss.sub.text = 'more'; } else { ss.group = 'sticker'; ss.sub.sticker = 'pins'; }
    F.draw();
  };
  const onMove = (e: React.PointerEvent) => {
    const w = wrap.current;
    if (pan.current && w && !pinch.current) { w.scrollLeft = pan.current.sl - (e.clientX - pan.current.x); w.scrollTop = pan.current.st - (e.clientY - pan.current.y); return; }
    const d = drag.current;
    if (!d || !F.session() || pinch.current) return;
    const p = ptOf(e);
    if (!d.moved) F.hist();
    d.obj.x = clamp(p.x - d.dx, 0, 1); d.obj.y = clamp(p.y - d.dy, 0, 1); d.moved = true;
    F.changed(); F.drawSoon();
  };
  const onUp = () => { pan.current = null; if (!drag.current) return; drag.current = null; F.draw(); };
  const onKey = (e: React.KeyboardEvent) => {
    const ss = F.session();
    if (!ss || !ss.sel) return;
    const sel = ss.sel;
    const obj = sel.kind === 'text' ? (ss.cfg.texts || []).find((q: any) => q.id === sel.id) : F.selPin();
    if (!obj) return;
    const st = e.shiftKey ? 0.05 : 0.01, mv = ({ ArrowLeft: [-st, 0], ArrowRight: [st, 0], ArrowUp: [0, -st], ArrowDown: [0, st] } as Record<string, number[]>)[e.key];
    if (mv) { e.preventDefault(); F.hist(); obj.x = clamp(obj.x + mv[0], 0, 1); obj.y = clamp(obj.y + mv[1], 0, 1); F.changed(); F.drawSoon(); return; }
    if (e.key === 'Delete' || e.key === 'Backspace') {
      e.preventDefault(); F.hist(true);
      if (sel.kind === 'text') S.ops.delText(F.T, sel.id); else F.delPin();
      F.draw();
    } else if (e.key === 'Escape') F.setSel(null);
  };

  /* ---------- zoom ---------- */
  const setZoom = (z: number) => {
    const ss = F.session(), w = wrap.current;
    if (!ss) return;
    const old = ss.zoom || 1;
    let nz = clamp(Math.round(z * 100) / 100, ZMIN, ZMAX);
    if (Math.abs(nz - 1) < 0.04) nz = 1;
    const cxv = w ? (w.scrollLeft + w.clientWidth / 2) / (old || 1) : 0, cyv = w ? (w.scrollTop + w.clientHeight / 2) / (old || 1) : 0;
    ss.zoom = nz;
    F.draw();
    requestAnimationFrame(() => { if (w) { w.scrollLeft = cxv * nz - w.clientWidth / 2; w.scrollTop = cyv * nz - w.clientHeight / 2; } });
  };
  const realZoom = () => { const ss = F.session(); if (!ss || !ss.fit) return 1; return clamp(2 / dprOf() / ss.fit, ZMIN, ZMAX); };
  useEffect(() => {
    const w = wrap.current; if (!w) return;
    const wheel = (e: WheelEvent) => { const ss = F.session(); if (!ss || !(e.ctrlKey || e.metaKey)) return; e.preventDefault(); setZoom((ss.zoom || 1) * Math.exp(-clamp(e.deltaY, -100, 100) * 0.004)); };
    const down = (e: PointerEvent) => {
      if (e.pointerType === 'mouse') return;
      ptrs.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
      const ss = F.session();
      if (ptrs.current.size === 2 && ss) { const [a, b] = [...ptrs.current.values()]; drag.current = null; pan.current = null; pinch.current = { d: Math.hypot(a.x - b.x, a.y - b.y) || 1, z: ss.zoom || 1 }; }
    };
    const move = (e: PointerEvent) => {
      if (!ptrs.current.has(e.pointerId)) return;
      ptrs.current.set(e.pointerId, { x: e.clientX, y: e.clientY });
      if (pinch.current && ptrs.current.size >= 2) { e.preventDefault(); const [a, b] = [...ptrs.current.values()]; setZoom(pinch.current.z * (Math.hypot(a.x - b.x, a.y - b.y) || 1) / pinch.current.d); }
    };
    const up = (e: PointerEvent) => { ptrs.current.delete(e.pointerId); if (ptrs.current.size < 2) pinch.current = null; };
    w.addEventListener('wheel', wheel, { passive: false });
    w.addEventListener('pointerdown', down, true); w.addEventListener('pointermove', move, true);
    w.addEventListener('pointerup', up, true); w.addEventListener('pointercancel', up, true);
    return () => { w.removeEventListener('wheel', wheel); w.removeEventListener('pointerdown', down, true); w.removeEventListener('pointermove', move, true); w.removeEventListener('pointerup', up, true); w.removeEventListener('pointercancel', up, true); };
  }, []);   // eslint-disable-line react-hooks/exhaustive-deps

  const z = E.zoom || 1, pct = Math.round((E.fit || 0.4) * z * dprOf() / 2 * 100);   // of the saved PNG's pixels
  const layLabel = `${t(layN(cfg.layout) + '컷')} · ${t(layShape(cfg.layout))}`;
  const mine = mineAvailable();
  return (
    <div className={s.stage}>
      <div className={s.stagebar}>
        <LayControls value={cfg.layout} onPick={F.setLayout} label="미리보기" className={s.wideOnly} />
        <div className={s.laywrap}>
          <Menu label={t('모양: ') + layLabel} btnClass={cx(s.btnSm, s.laymenu)} menuClass={s.layMenuList}
            items={LAYS.map(([v, nm, n]) => [(v === cfg.layout ? '✓ ' : '') + `${t(n + '컷')} ${t(nm)}`, () => F.setLayout(v)] as [string, () => void])}>{layLabel + ' ▾'}</Menu>
        </div>
        {mine && <Seg label="미리보기 사진" className={s.photos} items={[['sample', '샘플'], ['mine', '내 사진']]} value={E.photos} onPick={(v) => F.setPhotos(v as 'sample' | 'mine')} />}
        <div className={s.sbr}>
          <button type="button" className={cx(s.btnSm, s.laybtn)} aria-pressed={showLayers} aria-label={t('레이어')} onClick={onLayers}><Ico id="layers" /><span>{t('레이어')}</span></button>
        </div>
      </div>
      <div ref={wrap} className={cx(s.cwrap, z > 1.01 && s.zoomed)}>
        <canvas ref={cv} className={s.canvas} tabIndex={0} role="img"
          aria-label={t(`프레임 미리보기 (${S.consts.LAY_NAME[cfg.layout]}). 글자 ${(cfg.texts || []).length}개, 스티커 ${F.pins().length}개`)}
          onPointerDown={onDown} onPointerMove={onMove} onPointerUp={onUp} onPointerCancel={onUp} onKeyDown={onKey} />
      </div>
      <div className={s.sfoot}>
        <div className={s.hint}>{t('글자와 스티커는 끌어서 옮겨요 · 두 손가락이나 Ctrl+휠로 확대해요')}</div>
        <div className={s.zoom} role="group" aria-label={t('확대')}>
          <IconBtn icon="zout" label="축소" onClick={() => setZoom(z / 1.25)} disabled={z <= ZMIN} />
          <button type="button" className={s.zlab} aria-label={t('확대 {0}%, 누르면 화면에 맞춰요', { 0: pct })} onClick={() => setZoom(1)}>{z === 1 ? t('맞춤 {0}%', { 0: pct }) : pct + '%'}</button>
          <IconBtn icon="zin" label="확대" onClick={() => setZoom(z * 1.25)} disabled={z >= ZMAX} />
          <Btn className={s.z11} title={t('실제 크기 (저장되는 PNG의 픽셀 그대로)')} label={t('실제 크기로 보기')} onClick={() => setZoom(realZoom())}>1:1</Btn>
        </div>
      </div>
    </div>
  );
}
