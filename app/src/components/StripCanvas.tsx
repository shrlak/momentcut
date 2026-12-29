// A canvas that shows a composed 4-cut (engine compose()). Re-draws when `deps` change.
// The canvas keeps the strip's own size × scale; CSS sizes it (className / style), so a designer only styles the box.
import { forwardRef, useEffect, useImperativeHandle, useRef, type CSSProperties, type CanvasHTMLAttributes } from 'react';
import { compose } from '../engine';
import type { Cfg, Sticker } from '../engine';

export interface StripProps {
  cfg: Cfg; images?: (HTMLCanvasElement | HTMLImageElement | null)[]; scale?: number; stickers?: Sticker[]; active?: number;
  bgImg?: HTMLImageElement | null; deps?: unknown[]; className?: string; style?: CSSProperties; label?: string;
  onDraw?: (c: HTMLCanvasElement) => void;
  canvasProps?: CanvasHTMLAttributes<HTMLCanvasElement>;
}
export const StripCanvas = forwardRef<HTMLCanvasElement, StripProps>(function StripCanvas(
  { cfg, images = [], scale = 0.5, stickers = [], active = -1, bgImg = null, deps = [], className, style, label, onDraw, canvasProps }, fwd) {
  const ref = useRef<HTMLCanvasElement>(null);
  useImperativeHandle(fwd, () => ref.current as HTMLCanvasElement);
  useEffect(() => {
    const c = ref.current; if (!c) return;
    try { compose(c, cfg, images, { scale, stickers, active, bgImg }); onDraw && onDraw(c); } catch (e) { console.warn('compose', e); }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [cfg, scale, active, bgImg, ...deps]);
  return <canvas ref={ref} className={className} style={style} role={label ? 'img' : undefined} aria-label={label} {...canvasProps} />;
});
