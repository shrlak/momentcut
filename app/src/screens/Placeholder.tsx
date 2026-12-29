// Screens not moved to React yet. Each one is listed in PARITY.md; the live app still has them.
import { useT } from '../engine/i18n';
import { Page, Title } from '../components/Page';
import { Card } from '../components/Controls';
import s from './Placeholder.module.css';

export function Placeholder({ title, what }: { title: string; what: string }) {
  const t = useT();
  return (
    <Page width="sm">
      <Title>{t(title)}</Title>
      <Card className={s.card}>
        <p className={s.big}>🚧 {t('아직 옮기는 중')}</p>
        <p className={s.what}>{what}</p>
        <p className={s.small}>{t('지금 쓰는 Moment Cut에서는 그대로 쓸 수 있어요.')} <a href="../" target="_blank" rel="noopener">shrlak.github.io/momentcut</a></p>
      </Card>
    </Page>
  );
}
