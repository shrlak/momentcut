// Area plug file (more): 설정 (every page), 내 계정, 요금제 + the paywall, 로그인, 갤러리 (+ 우리 앨범), 사진 속 메시지,
// 선물 링크, 타임캡슐, 카드, and the receivers opened by a link (?gift=, ?msg=, ?capsule=). Screens: src/screens/Settings.tsx,
// Account.tsx, Pricing.tsx, Login.tsx, Gallery.tsx, src/screens/more/*; engine: src/engine/more/*.
// Importing this file registers the 설정 pages, the link receivers and the live MC.* APIs of these modules, so App.tsx needs
// no change. Dialogs (paywall, waiver, 소식 받기, 선물, 메시지, 타임캡슐, 앨범, 카드) render from <MoreHost/> in the Header.
export { EN } from '../screens/more/en';
import { useEffect } from 'react';
import * as core from '../engine/legacy/core.js';
import * as E from '../engine';
import { i18n } from '../engine/legacy/i18n-core.js';
import { navigate, currentRoute } from '../router';
import { registerSettingsPage, getPage, type Group } from '../engine/more/settings';
import { KNOWN_ROUTES, saveFormat, addViewerAction } from '../engine/more/compat';
import { rowValue } from '../engine/more/pricing';
import { openDialog } from '../engine/more/ui';
import { slots } from '../engine/extras/slots';
import { addTogetherCard } from '../engine/together/cards';
import * as O from '../engine/more/legacy/ouralbum.js';
import * as G from '../engine/more/legacy/gift.js';
import * as Msg from '../engine/more/legacy/message.js';
import * as C from '../engine/more/legacy/capsule.js';
import * as K from '../engine/more/legacy/cards.js';
import { Settings } from '../screens/Settings';
import { Account } from '../screens/Account';
import { Pricing } from '../screens/Pricing';
import { Login } from '../screens/Login';
import { Gallery } from '../screens/Gallery';
import { AppPane } from '../screens/more/settings/AppPane';
import { SavePane, SoundPane, LangPane, DataPane, dataValue, InfoPane, ShootPane, EventPane, eventOn } from '../screens/more/settings/Panes';
import { MessagePane, MessagePlay, openMessage } from '../screens/more/Message';
import { GiftPane, GiftReceive, openGift } from '../screens/more/Gift';
import { CapsulePane, viewCapsule, openList as openCapsules } from '../screens/more/Capsule';
import { openAlbumList, openBook } from '../screens/more/Album';
import { openCards, CARDS_ENTRY } from '../screens/more/Cards';

export { MessageBox, openMessage } from '../screens/more/Message';
export { CapsuleButton, CapsuleBanner, openDue } from '../screens/more/Capsule';
export { openGift } from '../screens/more/Gift';
export { openCards, CARDS_ENTRY } from '../screens/more/Cards';
export { openAlbumList, AlbumStrip } from '../screens/more/Album';
export { registerSettingsPage } from '../engine/more/settings';

const MC = core.MC as any;
// (the live dictionary's later blocks on window.MC_I18N_EN are merged by src/engine/i18n.ts, with their {0} patterns)
const q0 = new URLSearchParams(location.search);
const GUEST = q0.has('get');

/* ---------- 설정 pages (live js/shell.js addPane + each module's addSettingsSection; same ids, groups, orders) ---------- */
const loggedIn = () => { try { return !!(MC.auth && typeof MC.auth.signedIn === 'function' && MC.auth.signedIn()); } catch (e) { return false; } };
function accValue() {
  const B = MC.backend, A = MC.auth;
  if (!B || !B.configured || !A) return '준비 중';
  try { if (A.signedIn && A.signedIn()) return A.nameOf ? A.nameOf(A.user()) : '로그인함'; } catch (e) { return ''; }
  return '로그인 안 함';
}
const shootValue = () => { const st = E.state as any; return [st.timer === 0 ? '수동' : (st.timer || 5) + '초', E.layoutName((st.cfg || {}).layout)].filter(Boolean).join(' · '); };
const pwa = () => { try { return MC.pwa && MC.pwa.state ? MC.pwa.state() : {}; } catch (e) { return {}; } };
registerSettingsPage({ id: 'shoot', title: '촬영 옵션', icon: 'options', group: 'shoot', order: 10, value: shootValue, listed: false, Component: ShootPane });
registerSettingsPage({ id: 'event', title: '행사 모드', icon: 'event', group: 'shoot', order: 30, value: () => (eventOn() ? '켜짐' : '꺼짐'),
  when: () => !!(MC.event && typeof MC.event.open === 'function') && (eventOn() || loggedIn()), Component: EventPane });
registerSettingsPage({ id: 'account', title: '계정', icon: 'account', group: 'account', order: 10, value: accValue, Component: Account });
registerSettingsPage({ id: 'pricing', title: '요금제', icon: 'pricing', group: 'account', order: 20, value: rowValue, Component: Pricing,
  when: () => !!MC.billing && !(window as any).MC_CONFIG?.ALL_FREE });
registerSettingsPage({ id: 'message', title: '사진 속 메시지', icon: 'message', group: 'photo', order: 10, Component: MessagePane, when: () => !GUEST });
registerSettingsPage({ id: 'gift', title: '선물 링크', icon: 'message', group: 'photo', order: 14, Component: GiftPane, when: () => !GUEST });
registerSettingsPage({ id: 'capsule', title: '타임캡슐', icon: 'save', group: 'photo', order: 16, Component: CapsulePane, when: () => !GUEST });
registerSettingsPage({ id: 'save', title: '저장', icon: 'save', group: 'photo', order: 20, value: () => (saveFormat() === 'jpg' ? 'JPG' : 'PNG'), Component: SavePane });
registerSettingsPage({ id: 'sound', title: '소리', icon: 'sound', group: 'photo', order: 30, value: () => ((E.state as any).sound ? '카운트다운 켜짐' : '카운트다운 꺼짐'), Component: SoundPane });
registerSettingsPage({ id: 'lang', title: '언어', icon: 'lang', group: 'device', order: 5, value: () => (i18n.lang() === 'en' ? 'English' : '한국어'), Component: LangPane });
registerSettingsPage({ id: 'data', title: '데이터', icon: 'data', group: 'device', order: 10, value: dataValue, Component: DataPane });
registerSettingsPage({ id: 'app', title: '앱', icon: 'app', group: 'device', order: 20,
  when: () => { const s: any = pwa(); return !!(s.supported || s.canInstall || s.updateReady || s.standalone); },
  value: () => { const s: any = pwa(); return s.updateReady ? '새 버전 있어요' : s.standalone ? '설치됨' : s.canInstall ? '설치할 수 있어요' : ''; }, Component: AppPane });
registerSettingsPage({ id: 'info', title: '정보', icon: 'info', group: 'device', order: 30, value: () => { const c = (window as any).MC_CONFIG || {}; return c.APP_VERSION || c.version || ''; }, Component: InfoPane });
// other areas' sections (src/engine/extras/slots.ts slots.settings: 날짜·날씨 도장 …) become pages of their own
function mirrorSlots() {
  for (const it of slots.settings.list()) {
    if (getPage(it.id)) continue;
    const render = it.render;
    registerSettingsPage({ id: it.id, title: it.title || it.id, group: (it.group as Group) || 'more', order: it.order ?? 50, icon: it.icon || 'more', Component: () => <>{render ? render() : null}</> });
  }
}
mirrorSlots(); slots.settings.subscribe(mirrorSlots);

/* ---------- link receivers: ?gift= and ?msg= open their screen inside the app (live hooks.route), ?capsule= opens it ---------- */
const recv = !GUEST && (q0.get('gift') != null ? '/gift' : q0.get('msg') != null ? '/msg' : '');
if (recv && !location.hash.startsWith('#' + recv)) { try { history.replaceState(history.state, '', location.pathname + location.search + '#' + recv); } catch (e) { /* */ } }
MC.hooks.route.push((q: URLSearchParams) => { if (q.get('gift') == null) return false; if (currentRoute() !== '/gift') navigate('/gift', true); return true; });
MC.hooks.route.push((q: URLSearchParams) => { if (q.get('msg') == null) return false; if (currentRoute() !== '/msg') navigate('/msg', true); return true; });
MC.hooks.route.push((q: URLSearchParams) => {
  const id = q.get('capsule'); if (id == null) return false;
  try { const u = new URLSearchParams(location.search); u.delete('capsule'); const s = u.toString(); history.replaceState(history.state, '', location.pathname + (s ? '?' + s : '') + location.hash); } catch (e) { /* */ }
  setTimeout(() => { navigate('/start'); viewCapsule(String(id)); }, 0);
  return true;
});
// the receivers stay silent (live gift.js / message.js quiet): App.tsx starts the music on the first pointerdown/keydown;
// these run first (registered at import). Scratching uses pointermove; clicks still work.
const quiet = (e: Event) => {
  const b = document.body.classList, r = currentRoute();
  if ((r === '/gift' && b.contains('mcgf-guest')) || (r === '/msg' && b.contains('mcm-playing'))) e.stopImmediatePropagation();
};
addEventListener('pointerdown', quiet, true); addEventListener('keydown', quiet, true);

/* ---------- live APIs of these modules ---------- */
const put = (k: string, v: any) => { if (MC[k] == null) MC[k] = v; };
put('setEdition', (ed: string) => E.setEdition(ed));   // capsule.redo
put('ourAlbum', { open: openAlbumList, openBook, groups: () => O.mine().map((g: any) => Object.assign({}, g)),
  tag(itemId: string, gid: string, on?: boolean) { if (!O.group(gid)) return false; O.setTag(itemId, gid, on !== false); O.save(); return true; },
  create(name: string, emoji: string) { const g = O.newGroup(name, emoji); O.save(); return g.id; },
  remove: O.deleteGroup, items: O.itemsOf, tagDialog: (itemId: string) => openDialog('albumTag', { itemId }),
  pdf: (gid: string) => O.exportPdf(gid, null), longImage: (gid: string) => O.exportLong(gid, null), onChange: O.onChange });
put('gift', { open: openGift, openGift: () => navigate('/gift'), isConfigured: () => !!G.B(), mountScratch: G.mountScratch, htmlFile: G.htmlFile });
put('message', { open: openMessage, attached: () => { const a = Msg.getAtt(); return a ? { kind: a.kind, durationMs: a.durationMs, id: a.id, status: a.status } : null; },
  detach: () => Msg.setAtt(null), playURL: Msg.playURL, isConfigured: () => !!Msg.B() });
put('capsule', { open: openCapsules, list: () => C.store.items.slice(), due: C.dueList, view: viewCapsule, redo: C.redo,
  compare: (id: string) => openDialog('capsule', { view: 'compare', id }), ics: C.ics });
put('cards', { open: openCards, render: K.render, pages: K.pages, makePDF: K.makePDF, print: K.print, state: () => JSON.parse(JSON.stringify({ kind: K.S.kind, tpl: K.S.tpl, page: K.S.page })) });
// 사진 보기의 "📚 앨범에 넣기" (live ouralbum addViewerAction), the editor's ✨ 더 만들기 > 카드 (live cards.js MC.editorMore.add),
// 함께 > 더 즐기기 > 우리 앨범 (live ouralbum addHomeCard)
addViewerAction({ id: 'ouralbum', label: '📚 앨범에 넣기', onClick: (item: any) => { if (item && item.id) openDialog('albumTag', { itemId: item.id }); } });
slots.editorMore.add(CARDS_ENTRY as any);
addTogetherCard({ id: 'ouralbum', icon: '📚', title: '우리 앨범', desc: '같은 친구나 커플끼리 찍은 네컷을 날짜순으로 모아 한 권처럼 넘겨 봐요', group: 'more', order: 20,
  onClick: () => { navigate('/gallery'); setTimeout(openAlbumList, 50); } });

/* ---------- routes ---------- */
function ToPricing() { useEffect(() => { navigate('/settings/pricing', true); }, []); return <Settings />; }
export const routes: Record<string, () => JSX.Element> = {
  '/settings': Settings, '/pricing': ToPricing, '/login': Login, '/gallery': Gallery, '/gift': GiftReceive, '/msg': MessagePlay,
};
for (const id of KNOWN_ROUTES) routes['/settings/' + id] = Settings;
void Account;

/** Optional for App.tsx (not needed: the receivers are routes inside the app, as on the live site). */
export function guestScreen(_q: URLSearchParams): JSX.Element | null { return null; }
