// Area plug file (frames): 프레임 tab — 내 프레임, the frame studio (editor), 프레임 마켓 + 공식 프레임, and the
// 내 계정 > 구매 · 판매 views (src/screens/market/OwnedSales.tsx, rendered by Account.tsx).
// Importing this file loads the live frame engine (js/studio.js, verbatim, see src/engine/frames/studio.ts) so saved
// frames' logos, frame pictures, extra texts, pinned stickers and layers draw in every strip, as on the live site,
// and puts MC.frameTab / MC.market on window.MC for the live modules that call them.
export { EN } from './frames-en';
import * as core from '../engine/legacy/core.js';
import { navigate } from '../router';
import { ensureStudio, sampleImages } from '../engine/frames/studio';
import * as F from '../engine/frames/session';
import * as M from '../engine/frames/market';
import { q, openDlg, closeDlg } from '../screens/market/state';
import { FramesTab } from '../screens/frames/FramesTab';

const MC = core.MC as any;
ensureStudio();

// js/frametab.js API (open(id | 'new' | 'blank'), mode, dirty) — other live modules and the editor's shortcuts call it
MC.frameTab = {
  open: (what?: string) => ensureStudio().then(() => { if (!what && !F.session()) navigate('/frames'); F.open(what); }),
  openImage: (file: File, note?: string) => ensureStudio().then(() => F.openImage(file, note)),
  importFile: (file: File) => ensureStudio().then(() => F.importAny(file)),
  mode: () => F.getMode(), dirty: () => F.isDirty(), onShoot: null,
  _t: { sampleImages, readDraft: () => F.readDraft(), save: F.save, leave: F.leave, undo: F.undo, redo: F.redo, setGroup: F.setGroup, get E() { return F.session(); } },
};
// js/market.js API
MC.market = {
  open: (v?: string) => { if (v) q.sort = v; M.setPrefOpen(true); navigate('/market'); },
  close: () => { M.setPrefOpen(false); closeDlg(); },
  isOpen: () => location.hash.startsWith('#/market'),
  refresh: () => { /* the screen reloads when shown */ },
  openItem: (id: string) => { navigate('/market'); openDlg({ kind: 'item', id }); },
  openUpload: (edit?: any) => { navigate('/market'); openDlg({ kind: 'upload', edit }); },
  official: { load: M.loadOfficial, open: (id: string) => M.loadOfficial().then((l) => { const it = l.find((x) => x.id === id); if (it) { navigate('/market'); openDlg({ kind: 'official', id }); } return !!it; }), items: () => (M.offItems || []).slice() },
};

export const routes: Record<string, () => JSX.Element> = {
  '/frames': () => <FramesTab view="mine" />,
  '/frames/studio': () => <FramesTab view="studio" />,
  '/market': () => <FramesTab view="market" />,
};
