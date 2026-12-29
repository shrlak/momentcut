// UI language. Korean is the source language (as in the live app): write every UI string in Korean and wrap it in t();
// in English, t() looks it up in the same dictionary the live app uses (js/i18n-en.js → legacy/i18n-en.js).
// Same localStorage key ('momentcut:lang'), so the choice carries over from the live site.
import { useSyncExternalStore } from 'react';
import { i18n } from './legacy/i18n-core.js';
import { EXTRA_EN as EXTRA_BASE } from './i18n-extra';
import { EN as EN_frames } from '../areas/frames';
import { EN as EN_together } from '../areas/together';
import { EN as EN_extras } from '../areas/extras';
import { EN as EN_more } from '../areas/more';

/* ---------- one dictionary, as the live i18n.js sees it ----------
 * js/i18n-en.js is one big object plus later blocks that add to window.MC_I18N_EN (account, 혜택, 소식 받기, frame layers…).
 * The generated legacy/i18n-en.js exports only the first object, and i18n-core builds its {0}-template patterns from it
 * when it loads. So: merge every later block and the areas' EN maps into the same dict, and add the patterns of the keys
 * that came in this way (same rules as i18n-core: literal length, quoted / separator flags, longest first). */
const dict = i18n.dict as Record<string, string>;
const patterns = (i18n as any)._patterns as any[];
const esc = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const PH = /\{(\w+)\}/g;
function addPattern(k: string) {
  if (!/\{\w+\}/.test(k)) return;
  const names: string[] = []; let lit = 0, re = '^', last = 0;
  k.replace(PH, (m, n, i) => { const part = k.slice(last, i); re += esc(part); lit += part.replace(/\s/g, '').length; re += '([\\s\\S]+?)'; names.push(n); last = i + m.length; return m; });
  const tail = k.slice(last); re += esc(tail) + '$'; lit += tail.replace(/\s/g, '').length;
  if (!lit) return;
  patterns.push({ k, re: new RegExp(re), names, lit, v: dict[k], quoted: /["“‘']\{\w+\}["”’']/.test(k), sep: /\s·\s|\n|[.?!]\s/.test(k) });
}
/** Add entries the dictionary doesn't have yet (an existing entry wins, as in the live file's later blocks). */
export function addEnglish(map: Record<string, string> | null | undefined) {
  if (!map) return;
  let added = false;
  for (const k of Object.keys(map)) {
    if (Object.prototype.hasOwnProperty.call(dict, k) || typeof map[k] !== 'string') continue;
    dict[k] = map[k]; addPattern(k); added = true;
  }
  if (added && Array.isArray(patterns)) patterns.sort((a, b) => b.lit - a.lit);
}
addEnglish((globalThis as any).MC_I18N_EN);
addEnglish({ ...EXTRA_BASE, ...EN_frames, ...EN_together, ...EN_extras, ...EN_more });

export type Lang = 'ko' | 'en';
export const lang = (): Lang => i18n.lang();
export const setLang = (l: Lang) => i18n.setLang(l);
/** t('사진 {0}장', {0: 3}) → '사진 3장' / '3 photos'. */
export const t = (ko: string, vars?: Record<string, string | number>) => i18n.t(ko, vars) as string;

const sub = (f: () => void) => i18n.onLang(f);
/** Re-render when the language changes; returns t. */
export function useT() {
  useSyncExternalStore(sub, () => i18n.lang());
  return t;
}
