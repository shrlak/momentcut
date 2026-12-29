// 설정 pages (live js/shell.js "설정: grouped list + pages" + every module's MC.shell.addSettingsSection).
// A page is one row in the grouped list and one pane. Built-in panes are React components (src/screens/more/settings/*);
// other areas add theirs with registerSettingsPage({ id, title, group, order, icon, Component }) — or a DOM node through
// the live-compatible MC.shell.addSettingsSection(title, node, {group, icon, order, value, when}) — so Settings.tsx never
// needs to know them. Same groups, orders and titles as the live app.
import { useSyncExternalStore, type ComponentType } from 'react';

export type Group = 'account' | 'shoot' | 'photo' | 'device' | 'more';
// group id 'shoot' keeps its id for modules that name it (행사 맞춤 …); it holds 행사 pages, so it reads 행사
export const GROUPS: [Group, string][] = [['account', '계정'], ['shoot', '행사'], ['photo', '사진'], ['device', '이 기기'], ['more', '더 보기']];
// where a module's addSettingsSection(title) goes when it doesn't say (live KNOWN)
export const KNOWN: Record<string, { group: Group; order: number; icon: string }> = {
  '사진 속 메시지': { group: 'photo', order: 10, icon: 'message' }, '행사 맞춤': { group: 'shoot', order: 40, icon: 'event' }, '요금제': { group: 'account', order: 20, icon: 'pricing' },
};

export interface SettingsPage {
  id: string; title: string; group: Group; order: number; icon: string;
  /** the grey value on the right of the row (already Korean; translated by the list) */
  value?: () => string;
  /** shown only while this is true */
  when?: () => boolean;
  /** false: no row (the page opens from its own link, as 촬영 옵션) */
  listed?: boolean;
  /** a row that runs this instead of opening a page */
  action?: () => void;
  /** the page body */
  Component?: ComponentType;
  /** or DOM nodes (MC.shell.addSettingsSection), shown inside cards in this order */
  nodes?: HTMLElement[];
  /** a short line under the page title */
  lead?: string;
}
const pages = new Map<string, SettingsPage>();
let seq = 0, version = 0;
const subs = new Set<() => void>();
export function settingsChanged() { version++; subs.forEach((f) => { try { f(); } catch (e) { console.warn(e); } }); }
export function useSettingsPages() { useSyncExternalStore((f) => { subs.add(f); return () => { subs.delete(f); }; }, () => version); return list(); }

export function registerSettingsPage(p: Partial<SettingsPage> & { id: string; title: string }): SettingsPage {
  const k = KNOWN[p.title] || ({} as Partial<SettingsPage>);
  const prev = pages.get(p.id);
  const full: SettingsPage = Object.assign({ group: k.group || 'more', order: k.order != null ? k.order : 50 + (seq++) / 100, icon: k.icon || 'more' }, prev || {}, p) as SettingsPage;
  if (!GROUPS.some(([g]) => g === full.group)) full.group = 'more';
  pages.set(full.id, full);
  settingsChanged();
  return full;
}
export function updateSettingsPage(id: string, patch: Partial<SettingsPage>) { const p = pages.get(id); if (p) { Object.assign(p, patch); settingsChanged(); } }
export function removeSettingsPage(id: string) { if (pages.delete(id)) settingsChanged(); }
export const getPage = (id: string) => pages.get(id) || null;
export function list(): SettingsPage[] { return [...pages.values()].sort((a, b) => a.order - b.order); }
export function pageOK(p: SettingsPage | null | undefined) { if (!p || p.action) return false; if (typeof p.when === 'function') { try { return !!p.when(); } catch (e) { return false; } } return true; }
export function rowVisible(p: SettingsPage) { if (p.listed === false) return false; if (typeof p.when === 'function') { try { return !!p.when(); } catch (e) { return false; } } return true; }
/** The first page in list order that can open (≥ 901 px opens it beside the list). */
export function firstPane(): string {
  for (const [g] of GROUPS) for (const p of list().filter((x) => x.group === g)) if (pageOK(p) && p.listed !== false) return p.id;
  return 'account';
}
/** MC.shell.addSettingsSection(title, node, opts): a page of its own, or a card inside the page of the same title. */
export function addSection(title: string, node: HTMLElement | null, opts: Record<string, any> = {}) {
  const card = document.createElement('div'); card.setAttribute('role', 'group'); card.setAttribute('aria-label', title);
  if (node) card.appendChild(node);
  const same = list().find((p) => !p.action && p.title === title);
  if (same) { same.nodes = [...(same.nodes || []), card]; settingsChanged(); return card; }
  const k = KNOWN[title] || ({} as any);
  registerSettingsPage({ id: opts.id || 'x' + (++seq), title, icon: opts.icon || k.icon || 'more', group: opts.group || k.group || 'more',
    order: opts.order != null && Number.isFinite(+opts.order) ? +opts.order : k.order != null ? k.order : 50 + seq / 100, value: opts.value, when: opts.when, nodes: [card] });
  return card;
}
