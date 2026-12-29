// The installable-web-app UI (live js/pwa.js): the "새 버전이 있어요 · 새로고침" prompt and the iPhone / in-app browser
// "홈 화면에 추가" help sheet. State lives in src/engine/pwa.ts; 설정 > 앱 is screens/more/settings/AppPane.tsx.
import { usePwa, applyUpdate, dismissUpdateToast, closeInstallHelp } from '../engine/pwa';
import { useT, lang } from '../engine/i18n';
import { Sheet } from './Sheet';
import { Button } from './Button';
import s from './PwaHost.module.css';

export function PwaHost() {
  const t = useT(); const p = usePwa();
  // the live dictionary translates these step pieces one by one; in English a suffix needs its own space, and
  // "목록에서" already reads "From the list, choose" (so its "를 골라요" would say choose twice)
  const en = lang() === 'en'; const sfx = (ko: string) => (en ? ' ' : '') + t(ko);
  return <>
    {p.toast && p.updateReady && <div className={s.up} role="status">
      <span>{t('새 버전이 있어요')}</span>
      <button type="button" className={s.go} onClick={() => applyUpdate()}>{t('새로고침')}</button>
      <button type="button" className={s.x} aria-label={t('닫기')} onClick={dismissUpdateToast}>✕</button>
    </div>}
    <Sheet open={!!p.help} onClose={closeInstallHelp} title={t(p.help === 'inapp' ? 'Safari에서 열어 주세요' : '홈 화면에 추가하기')}>
      {p.help === 'inapp'
        ? <ol className={s.steps}>
            <li>{t('오른쪽 아래(또는 위)')} <b>⋯</b> {t('메뉴를 눌러요')}</li>
            <li><b>{t('Safari로 열기')}</b>{sfx('(다른 브라우저로 열기)를 골라요')}</li>
            <li>{t('Safari에서')} <b>{t('공유 → 홈 화면에 추가')}</b>{sfx('를 눌러요')}</li>
          </ol>
        : <ol className={s.steps}>
            <li>{t('Safari 아래(또는 주소창 옆)의')} <b>{t('공유')}</b> {t('버튼을 눌러요')}</li>
            <li>{t('목록에서')} <b>{t('홈 화면에 추가')}</b>{en ? '' : t('를 골라요')}</li>
            <li>{t('오른쪽 위')} <b>{t('추가')}</b>{sfx('를 누르면 앱처럼 열 수 있어요')}</li>
          </ol>}
      <Button variant="primary" block onClick={closeInstallHelp}>{t('알겠어요')}</Button>
    </Sheet>
  </>;
}
