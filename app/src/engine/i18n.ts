// UI language. Korean is the source language (as in the live app): write every UI string in Korean and wrap it in t();
// in English, t() looks it up in the same dictionary the live app uses (js/i18n-en.js → legacy/i18n-en.js).
// Same localStorage key ('momentcut:lang'), so the choice carries over from the live site.
import { useSyncExternalStore } from 'react';
import { i18n } from './legacy/i18n-core.js';
import { EXTRA_EN } from './i18n-extra';

for (const [k, v] of Object.entries(EXTRA_EN)) if (!(k in i18n.dict)) i18n.dict[k] = v;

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
