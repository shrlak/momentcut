// A QR code canvas (lib/qrcode.js through the engine's drawQR); blank white while `text` is empty.
import { useEffect, useRef } from 'react';
import { drawQR, clearQR } from '../../engine/together/common';
import u from './ui.module.css';

export function Qr({ text, size = 264, label, className }: { text: string; size?: number; label: string; className?: string }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => { const c = ref.current; if (!c) return; if (text) drawQR(text, c); else clearQR(c); }, [text]);
  return <canvas ref={ref} width={size} height={size} className={className || u.qr} role="img" aria-label={label} />;
}
