// Line icons from the live app (js/shell.js set, copied into engine/legacy/icons.js) + the sprite symbols (#mcMark …).
import { ICONS } from '../engine/legacy/icons.js';

export type IconName = keyof typeof ICONS | string;
export function Icon({ name, size = 20, className }: { name: IconName; size?: number; className?: string }) {
  const svg = ICONS[name as string];
  if (!svg) return null;
  return <span className={className} style={{ display: 'inline-flex', width: size, height: size }} aria-hidden="true"
    dangerouslySetInnerHTML={{ __html: svg.replace(/width="\d+" height="\d+"/, `width="${size}" height="${size}"`) }} />;
}
/** A symbol of the sprite (index.html <svg><defs>): mcMark, mcMarkFull, i-camera, i-home, i-expand, i-dice, i-arrow. */
export function Sym({ id, size = 20, className }: { id: string; size?: number; className?: string }) {
  return <svg className={className} width={size} height={size} aria-hidden="true" focusable="false"><use href={'#' + id} /></svg>;
}
