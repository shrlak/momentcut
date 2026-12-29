// "워터마크 없애기" in the editor's ••• sheet while the free watermark is on (live js/billing.js mountUnmark/syncUnmark).
import * as E from '../../engine';
import { useT } from '../../engine/i18n';
import { Button } from '../../components/Button';

export function UnmarkButton() {
  const t = useT(); E.useEngine();
  const W = window as any, CFG = W.MC_CONFIG || {}, MC = W.MC, B = MC && MC.billing;
  if (CFG.ALL_FREE || !CFG.FREE_WATERMARK || !B) return null;
  let noMark = false; try { noMark = !!(B.noMark && B.noMark()); } catch (e) { /* */ }
  if (noMark) return null;
  return <Button title={t('베이직 이상이면 사진과 영상에 Moment Cut 표시가 없어요')} onClick={() => { MC.requirePro('nomark'); }}>{t('워터마크 없애기')}</Button>;
}
