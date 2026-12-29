// ✨ 더 만들기 (live MC.editorMore in js/flipbook.js): one button in the editor's ••• sheet that opens a grid of extra makers
// (플립북, 입체 보기, 옷 색 맞춤, 날짜·날씨 도장, 카드 …). Modules add tiles with MC.editorMore.add({id, icon, title, desc, onClick, order, when}).
import { useEffect, useState } from 'react';
import { useT } from '../../engine/i18n';
import { useSlot, bindMoreSheet, moreState } from '../../engine/extras/slots';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { toast } from '../../components/Toast';
import { onRoute } from './route';
import s from './More.module.css';

export function MoreSheet() {
  const t = useT(); const items = useSlot('editorMore');
  const [open, setOpen] = useState(false);
  useEffect(() => { bindMoreSheet(setOpen); return onRoute((r) => { if (r !== '/edit') setOpen(false); }); }, []);
  return (
    <Sheet open={open} onClose={() => setOpen(false)} title={t('더 만들기')}>
      <p className={s.lead}>{t('이 네컷으로 다른 것도 만들어 보세요.')}</p>
      <div className={s.grid} role="list">
        {items.map((it) => {
          const { off, desc } = moreState(it);
          return (
            <button key={it.id} type="button" role="listitem" className={s.tile + (off ? ' ' + s.off : '')} aria-disabled={off ? 'true' : undefined}
              onClick={() => { if (off) { toast(off); return; } setOpen(false); try { it.onClick(); } catch (e) { console.warn('[more]', e); } }}>
              <span className={s.ic} aria-hidden="true">{it.icon || '✨'}</span>
              <span className={s.tx}><b>{t(it.title)}</b><small>{desc}</small></span>
            </button>
          );
        })}
      </div>
    </Sheet>
  );
}
/** "✨ 더 만들기" (live #mcxMoreBtn); hidden while there is nothing to offer or in the frame generator. */
export function MoreButton({ onOpen }: { onOpen?: () => void }) {
  const t = useT(); const items = useSlot('editorMore');
  if (!items.length || document.body.classList.contains('mc-framegen')) return null;
  return <Button aria-haspopup="dialog" onClick={() => { onOpen && onOpen(); (window as any).MC.editorMore.open(); }}>{t('✨ 더 만들기')}</Button>;
}
