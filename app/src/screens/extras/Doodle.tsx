// 낙서 (live js/doodle.js): the editor tab with pen / brush / highlighter / eraser, colours and sizes, and — while the
// tab is open — a drawing canvas over the picture (#out) plus a quick bar under it. Strokes, drawing and the compose
// layer are the live code (engine/extras/gen/doodle.gen.js); this file is only the controls.
import { useEffect, useRef } from 'react';
import { useT } from '../../engine/i18n';
import { useExtras, UI } from '../../engine/extras';
import s from './Doodle.module.css';

export function DoodlePanel() {
  const t = useT(); const X = useExtras(); const D = X.doodle;
  if (!D) return null;
  const { tool, color, size } = D.prefs();
  const canU = D.D.undo.length > 0, canR = D.D.redo.length > 0, has = D.D.strokes.length > 0;
  const sz = D.SIZES.find((x: any) => x.v === size);
  return (<>
    <section className={s.sec}><h3>{t('도구')}</h3>
      <div className={s.seg} role="group" aria-label={t('낙서 도구')}>
        {D.TOOLS.map((it: any) => <button key={it.id} type="button" className={it.id === tool ? s.on : ''} aria-pressed={it.id === tool} onClick={() => D.setTool(it.id)}>
          <span aria-hidden="true">{it.icon} </span>{t(it.name)}</button>)}
      </div>
    </section>
    <section className={s.sec}><h3>{t('색')}</h3>
      <div className={s.colors} role="group" aria-label={t('색')}>
        {D.COLORS.map(([c, n]: [string, string]) => {
          const on = c.toLowerCase() === color.toLowerCase();
          return <button key={c} type="button" className={on ? s.on : ''} aria-pressed={on} aria-label={t(n)} title={t(n)} style={{ ['--dd-c' as any]: c }} onClick={() => D.setColor(c)} />;
        })}
        <label className={s.custom} title={t('다른 색')}><span className="vh">{t('다른 색 고르기')}</span>
          <input type="color" value={color} onChange={(e) => D.setColor(e.target.value)} /></label>
      </div>
    </section>
    <section className={s.sec}><h3>{t('굵기')}</h3>
      <div className={s.seg} role="group" aria-label={t('굵기')}>
        {D.SIZES.map((it: any) => <button key={it.id} type="button" className={sz && sz.id === it.id ? s.on : ''} aria-pressed={!!sz && sz.id === it.id} onClick={() => D.setSize(it.v)}>{t(it.name)}</button>)}
      </div>
      <label className={s.range}><span>{t('굵기')}</span>
        <input type="range" min="1" max="30" step="1" value={size} aria-label={t('굵기')} onChange={(e) => D.setSize(e.target.value)} /><output>{size}</output></label>
    </section>
    <section className={s.sec}>
      <div className={s.tools}>
        <button type="button" disabled={!canU} onClick={D.undo}>↶ {t('되돌리기')}</button>
        <button type="button" disabled={!canR} onClick={D.redo}>↷ {t('다시 하기')}</button>
        <button type="button" disabled={!has} onClick={D.clear}>{t('모두 지우기')}</button>
      </div>
      <p className={s.small}>{t('이 탭이 열려 있는 동안 사진 위에 손가락, 펜, 마우스로 그려요. 낙서는 이번 네컷에만 들어가고, 저장·QR·인쇄·움직이는 네컷에 같이 담겨요.')}</p>
      <p className={s.small + ' ' + s.kbd}><kbd>Ctrl</kbd>+<kbd>Z</kbd> {t('되돌리기')} · <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>Z</kbd> {t('다시 하기')}</p>
    </section>
  </>);
}

/** The drawing surface over #out (same box) + the quick bar under the picture; only while the 낙서 tab is open. */
export function DoodleLayer({ on, onDone }: { on: boolean; onDone: () => void }) {
  const t = useT(); const X = useExtras(); const D = X.doodle;
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => { UI.doodle.leave = onDone; }, [onDone]);
  useEffect(() => {
    if (!D) return;
    D.attach(ref.current); D.setMode(on);
    if (!on) return;
    const out = document.getElementById('out');
    const ro = typeof ResizeObserver === 'function' && out ? new ResizeObserver(() => D.relayout()) : null;
    if (ro && out) ro.observe(out);
    const rz = () => D.relayout(); addEventListener('resize', rz);
    return () => { ro && ro.disconnect(); removeEventListener('resize', rz); };
  }, [D, on]);
  useEffect(() => () => { if (D) D.setMode(false); }, [D]);
  if (!D) return null;
  const { tool, color } = D.prefs(); const canU = D.D.undo.length > 0, canR = D.D.redo.length > 0;
  const toolName = (D.TOOLS.find((x: any) => x.id === tool) || D.TOOLS[0]).name;
  return (<>
    <canvas ref={ref} className={s.ov} hidden={!on} aria-label={t('낙서 그리는 곳')} role="img" />
    {on && <div className={s.quick} role="toolbar" aria-label={t('낙서')}>
      <span className={s.dot} aria-hidden="true" title={t(toolName)} style={{ background: tool === 'eraser' ? 'transparent' : color }} />
      <span className={s.hint}>{t('사진 위에 그려요')}</span>
      <button type="button" aria-label={t('되돌리기')} disabled={!canU} onClick={D.undo}>↶</button>
      <button type="button" aria-label={t('다시 하기')} disabled={!canR} onClick={D.redo}>↷</button>
      <button type="button" className={s.done} onClick={onDone}>{t('그리기 끝')}</button>
    </div>}
  </>);
}
/** Tab label: "낙서 ●" when there is a drawing (live syncButtons). */
export function useDoodleTab() {
  const X = useExtras(); const has = !!(X.doodle && X.doodle.D.strokes.length);
  return { label: has ? '낙서 ●' : '낙서', aria: has ? '낙서 (그린 것 있음)' : '낙서' };
}
