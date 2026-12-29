// 설정 > 앱 (live js/shell.js drawApp): installed / install button / no install menu, and "새 버전으로 바꾸기" when an update waits.
import { useT } from '../../../engine/i18n';
import { usePwa, install, applyUpdate } from '../../../engine/pwa';
import { Button } from '../../../components/Button';
import { MCard, Row } from '../parts';
import s from './AppPane.module.css';

export function AppPane() {
  const t = useT(); const p = usePwa();
  if (!p.supported && !p.canInstall && !p.updateReady) return null;
  return <MCard>
    <div id="mcsAppC">
      {p.standalone ? <p>{t('앱으로 설치해서 쓰고 있어요.')}</p>
        : p.canInstall ? <><p>{t('홈 화면에 추가하면 앱처럼 바로 열려요.')}</p><Row><Button onClick={() => { install(); }}>{t('📲 앱으로 설치')}</Button></Row></>
        : <p>{t('이 브라우저에서는 설치 메뉴가 없어요.')}</p>}
      {p.updateReady && <Row className={s.update}><Button variant="primary" onClick={() => applyUpdate()}>{t('새 버전으로 바꾸기')}</Button></Row>}
    </div>
  </MCard>;
}
