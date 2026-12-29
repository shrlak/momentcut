import { Icon } from './Icon';
import { navigate, useRoute } from '../router';
import { useT } from '../engine/i18n';
import s from './TabBar.module.css';

const TABS = [
  { id: 'shoot', icon: 'shoot', label: '촬영', to: '/start', match: ['/start', '/frame', '/shoot', '/select', '/edit'] },
  { id: 'frames', icon: 'frame', label: '프레임', to: '/frames', match: ['/frames', '/market'] },
  { id: 'gallery', icon: 'gallery', label: '갤러리', to: '/gallery', match: ['/gallery'] },
  { id: 'together', icon: 'together', label: '함께', to: '/together', match: ['/together'] },
  { id: 'settings', icon: 'settings', label: '설정', to: '/settings', match: ['/settings', '/login', '/pricing'] },
];
// link-opened guest pages (선물 · 메시지): no tab bar, as the live body.mcgf-guest / body.mcm-playing
const GUEST = ['/gift', '/msg'];
/** The five bottom tabs (촬영 · 프레임 · 갤러리 · 함께 · 설정), as in the live app's js/shell.js. Hidden on guest pages and,
 *  by CSS, while shooting or counting down (body.mc-shooting) and in 행사 모드 (body.mc-event: guests must not reach
 *  settings or the gallery). */
export function TabBar() {
  const t = useT(); const r = useRoute();
  if (GUEST.includes(r)) return null;
  return (
    <nav className={s.bar} aria-label={t('주 메뉴')}>
      {TABS.map((x) => {
        const on = x.match.some((m) => r === m || r.startsWith(m + '/'));
        return <button key={x.id} type="button" data-tab={x.id} className={on ? s.on : ''} aria-current={on ? 'page' : undefined} onClick={() => navigate(x.to)}>
          <span className={s.ico}><Icon name={x.icon} size={22} /></span><span className={s.lbl}>{t(x.label)}</span></button>;
      })}
    </nav>
  );
}
