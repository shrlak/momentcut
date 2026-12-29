// Cards of the 함께 tab added by other areas (live: MC.shell.addHomeCard({tab:'together', group})).
// addTogetherCard({id, icon, title, desc, group: 'friends'|'event'|'more', order, onClick, when, badge}) → {update(patch), remove()}.
import { store } from './common';
export interface TCard {
  id: string; icon?: any; title: string; desc?: string | (() => string); group?: string; order?: number; badge?: string; label?: string;
  onClick: (e?: any) => any; when?: () => boolean; disabled?: boolean; showInEvent?: boolean;
}
export const cards = store({ list: [] as TCard[] });
export function addTogetherCard(c: TCard) {
  cards.list = [...cards.list.filter((x) => x.id !== c.id), { group: 'more', order: 90, ...c }]; cards.emit();
  return {
    update(p: Partial<TCard>) { cards.list = cards.list.map((x) => (x.id === c.id ? { ...x, ...p } : x)); cards.emit(); },
    remove() { cards.list = cards.list.filter((x) => x.id !== c.id); cards.emit(); },
  };
}
