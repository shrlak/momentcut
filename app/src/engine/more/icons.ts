// Settings row icons (live js/shell.js RICONS) and the emoji → line icon map (live EMOJI), same 24 px line set.
// Copied from the live file; the line icons by name come from the generated set (engine/legacy/icons.js).
import { ICONS as BASE } from '../legacy/icons.js';
const svg = (d: string) => `<svg viewBox="0 0 24 24" width="24" height="24" aria-hidden="true" focusable="false" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`;
const sic = svg;
const ICONS = BASE as Record<string, string>;
export const RICONS: Record<string, string> = {
    options: ICONS.options,
    edition: sic('<path d="M12 3l1.8 4.6L18.5 9l-4.7 1.4L12 15l-1.8-4.6L5.5 9l4.7-1.4z"/><path d="M18.5 15.5l.8 1.9 1.9.8-1.9.8-.8 1.9-.8-1.9-1.9-.8 1.9-.8z"/>'),
    event: sic('<rect x="5" y="10.5" width="14" height="10" rx="2"/><path d="M8.5 10.5V7.5a3.5 3.5 0 0 1 7 0v3"/><path d="M12 14.5v2.5"/>'),
    account: sic('<circle cx="12" cy="8.5" r="3.8"/><path d="M4.5 20c.8-3.8 3.8-6 7.5-6s6.7 2.2 7.5 6"/>'),
    save: sic('<path d="M12 4v10.5M7.5 10.5L12 15l4.5-4.5"/><path d="M5 19.5h14"/>'),
    message: sic('<rect x="3.5" y="5.5" width="17" height="13" rx="2"/><path d="M4 7l8 6 8-6"/>'),
    sound: sic('<path d="M4.5 9.5h3l4.5-4v13l-4.5-4h-3z"/><path d="M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11"/>'),
    data: sic('<ellipse cx="12" cy="6.5" rx="7" ry="2.8"/><path d="M5 6.5v5.5c0 1.5 3.1 2.8 7 2.8s7-1.3 7-2.8V6.5"/><path d="M5 12v5.5c0 1.5 3.1 2.8 7 2.8s7-1.3 7-2.8V12"/>'),
    app: sic('<rect x="7" y="2.8" width="10" height="18.4" rx="2.2"/><path d="M10.5 18h3"/>'),
    info: sic('<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5.5"/><path d="M12 7.6v.2" stroke-width="2.4"/>'),
    lang: sic('<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c2.4 2.3 3.6 5.2 3.6 8.5s-1.2 6.2-3.6 8.5c-2.4-2.3-3.6-5.2-3.6-8.5s1.2-6.2 3.6-8.5z"/>'),
    pricing: sic('<path d="M4 7.5h16v3a1.8 1.8 0 0 0 0 3.6v3H4v-3a1.8 1.8 0 0 0 0-3.6z"/><path d="M14.5 7.5v9.6" stroke-dasharray="1.6 1.6"/>'),
    more: sic('<circle cx="6" cy="12" r="1.3"/><circle cx="12" cy="12" r="1.3"/><circle cx="18" cy="12" r="1.3"/>')
};
const EMOJI: Record<string, string> = {
    '🔒': 'lock', '🔐': 'lock', '👯': 'duo', '👭': 'duo', '👫': 'duo', '💐': 'bouquet', '🌸': 'bouquet', '🖼️': 'album', '🖼': 'album', '📲': 'qr',
    '📚': 'book', '📖': 'book', '🐾': 'paw', '🐶': 'paw', '🎯': 'target', '🔗': 'link', '📱': 'remote', '⏳': 'hourglass', '⌛': 'hourglass',
    '🎁': 'gift', '💌': 'message', '✉️': 'message', '💖': 'heart', '❤️': 'heart', '💘': 'heart', '⭐': 'star', '🌟': 'star', '✨': 'sparkle',
    '📸': 'shoot', '📷': 'shoot', '🎥': 'video', '🎞️': 'video', '🎬': 'video', '🎵': 'music', '🎶': 'music', '🏠': 'home', '⚙️': 'settings',
    '🗓️': 'calendar', '📅': 'calendar', '☀️': 'sun', '🌤️': 'sun', '🖊️': 'pen', '✏️': 'pen', '🖍️': 'pen', '👛': 'wallet', '💳': 'wallet',
    '👗': 'shirt', '👕': 'shirt', '🕺': 'pose', '💃': 'pose', '🤸': 'pose', '🪞': 'mirror', '🏷️': 'stamp', '📮': 'stamp', '🔊': 'sound', '🌐': 'lang', '👤': 'account',
    '📍': 'pin', '🎨': 'palette', '🖌️': 'pen', '🖌': 'pen', '🎂': 'gift', '🎉': 'sparkle'
};

/** A row / card icon: a RICONS name, a line-icon name, or an emoji that maps to one; else null (show the text). */
export function iconHTML(ic: string | null | undefined): string | null {
  if (!ic) return null;
  if (RICONS[ic]) return RICONS[ic];
  if (ICONS[ic]) return ICONS[ic];
  const k = String(ic).trim(); const n = EMOJI[k] || EMOJI[k.replace(/\uFE0F/g, '')] || '';
  return (n && (RICONS[n] || ICONS[n])) || null;
}
