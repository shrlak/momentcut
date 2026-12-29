// iOS app only (live js/native.js .mcn-bar): "사진을 ‘Moment Cut’ 앨범에 저장했어요 · 공유하기" after a save.
import { useNativeBar, hideBar, shareLast, ALBUM_NAME } from '../engine/native';
import { useT } from '../engine/i18n';
import s from './NativeBar.module.css';

export function NativeBar() {
  const t = useT(); const b = useNativeBar();
  if (!b.shown) return null;
  return <div className={s.bar} role="status">
    <span>{t('{0}을 ‘{1}’ 앨범에 저장했어요', { 0: t(b.video ? '영상' : '사진'), 1: ALBUM_NAME })}</span>
    {b.canShare && <button type="button" onClick={() => { hideBar(); shareLast(); }}>{t('공유하기')}</button>}
  </div>;
}
