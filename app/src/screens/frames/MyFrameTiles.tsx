// "내 프레임" tiles on the frame-pick screen (#/frame) — js/studio.js buildFrameRow / refreshLists: each saved frame drawn
// with the current layout, 그림 / 로고 badge, tap = apply (keeps the current layout, like the built-in themes).
// FramePick.tsx mounts it right above its "이 프레임으로 촬영하기" button: <MyFrameTiles />  (renders nothing without frames)
import * as core from '../../engine/legacy/core.js';
import { useT } from '../../engine/i18n';
import { useEngine } from '../../engine/store';
import { useStudio, type FrameRec } from '../../engine/frames/studio';
import { CanvasCopy, cx } from './ui';
import s from './MyFrameTiles.module.css';

export function MyFrameTiles({ className, tileClass }: { className?: string; tileClass?: string }) {
  const t = useT();
  const st = useEngine();
  const S = useStudio();
  if (!S) return null;
  const list: FrameRec[] = S.loadFrames();
  if (!list.length) return null;
  const cur = S.sig(st.cfg), lay = st.cfg.layout;
  return (
    <section id="stPreMine" className={cx(s.sec, className)}>
      <h3>{t('내 프레임')}</h3>
      <div className={s.tiles}>
        {list.map((fr) => {
          const c = document.createElement('canvas');
          try { core.compose(c, { ...fr.cfg, layout: lay, preset: '' }, [], { scale: lay === 'strip' ? 0.1 : 0.07 }); } catch (e) { /* */ }
          const on = S.sig(fr.cfg) === cur;
          return (
            <button key={fr.id} type="button" className={cx(s.tile, tileClass, on && s.on)} aria-pressed={on} title={fr.name} aria-label={t('내 프레임 ' + fr.name)} onClick={() => S.applyFrame(fr)}>
              <CanvasCopy src={c} /><span data-no-i18n="">{fr.name}</span>
              {(fr.cfg.logo || fr.cfg.overlay) && <span className={s.badge}>{t(fr.cfg.overlay ? '그림' : '로고')}</span>}
            </button>
          );
        })}
      </div>
    </section>
  );
}
