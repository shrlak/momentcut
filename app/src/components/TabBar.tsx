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
/** The five bottom tabs (촬영 · 프레임 · 갤러리 · 함께 · 설정), as in the live app's js/shell.js. */
export function TabBar() {
  const t = useT(); const r = useRoute();
  return (
    <nav className={s.bar} aria-label={t('메뉴')}>
      {TABS.map((x) => {
        const on = x.match.some((m) => r === m || r.startsWith(m + '/'));
        return <button key={x.id} type="button" className={on ? s.on : ''} aria-current={on ? 'page' : undefined} onClick={() => navigate(x.to)}>
          <Icon name={x.icon} size={22} /><span>{t(x.label)}</span></button>;
      })}
    </nav>
  );
}
