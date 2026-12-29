// js/auth.js draws its sheet (login, 내 계정, 계정 삭제, 본인 확인 …) with Korean text; the live i18n.js translated it in the
// English UI with its page pass. The React app has no page pass, so this translates that one sheet's text and labels.
import { i18n } from '../legacy/i18n-core.js';
let mo: MutationObserver | null = null;
function pass(root: Element) {
  if (i18n.lang() !== 'en') return;
  const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  for (let n = w.nextNode(); n; n = w.nextNode()) {
    const s = n.nodeValue || ''; const k = s.trim(); if (!k || !/[가-힣]/.test(k)) continue;
    const r = i18n.translate(k); if (r && r !== k) n.nodeValue = s.replace(k, r);
  }
  root.querySelectorAll('[aria-label],[title]').forEach((el) => ['aria-label', 'title'].forEach((a) => {
    const v = el.getAttribute(a); if (v && /[가-힣]/.test(v)) { const r = i18n.translate(v); if (r && r !== v) el.setAttribute(a, r); }
  }));
}
export function skinAuthSheet() {
  if (mo || typeof MutationObserver === 'undefined') return;
  let busy = false;
  mo = new MutationObserver(() => {
    if (busy) return; busy = true;
    try { document.querySelectorAll('.modal.mca').forEach((el) => pass(el)); } finally { busy = false; }
  });
  mo.observe(document.body, { childList: true, subtree: true, characterData: true });
}
