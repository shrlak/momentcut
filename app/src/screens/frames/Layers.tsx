// 레이어 panel (js/frametab.js buildLayers): top → bottom; hide, lock, rename, select; free layers (logo, texts, stickers)
// reorder by dragging the grip or Alt+↑/↓; actions for the selected layer: 위로 · 아래로 · 복제 · 이름 바꾸기 · 지우기.
import { useRef, useState } from 'react';
import { useT } from '../../engine/i18n';
import { useStudio, clamp } from '../../engine/frames/studio';
import * as F from '../../engine/frames/session';
import { Ico, IconBtn, cx } from './ui';
import s from './Layers.module.css';

export function Layers({ onClose, className }: { onClose: () => void; className?: string }) {
  const t = useT();
  const S = useStudio()!;
  const E = F.useFT()!;
  const list = useRef<HTMLUListElement>(null);
  const [drag, setDrag] = useState<{ key: string; from: number; to: number } | null>(null);
  const rows: any[] = S.layers.list(E.cfg), cur = F.selKey();
  const free: string[] = S.layers.order(E.cfg);
  const freeRows = rows.filter((r) => free.includes(r.key));
  const focusRow = (k: string | null, role = 'name') => setTimeout(() => {
    const ul = list.current; if (!ul) return;
    const li = (k ? ul.querySelector(`[data-k="${k}"]`) : ul.querySelector('[data-on="1"]') || ul.querySelector('li')) as HTMLElement | null;
    const b = li && (li.querySelector(`[data-r="${role}"]`) || li.querySelector('[data-r="name"]')) as HTMLElement | null;
    try { b?.focus(); } catch (e) { /* */ }
  }, 0);
  const gripDown = (e: React.PointerEvent, key: string) => {
    e.preventDefault();
    const ul = list.current; if (!ul) return;
    const lis = [...ul.querySelectorAll('li')].filter((li) => free.includes((li as HTMLElement).dataset.k || '')) as HTMLElement[];
    const from = lis.findIndex((li) => li.dataset.k === key);
    if (from < 0) return;
    let to = from;
    setDrag({ key, from, to });
    const move = (ev: PointerEvent) => {
      ev.preventDefault();
      let n = 0;
      lis.forEach((li, i) => { const b = li.getBoundingClientRect(); if (ev.clientY > b.top + b.height / 2) n = i + (i >= from ? 0 : 1); });
      to = clamp(n, 0, lis.length - 1);
      setDrag({ key, from, to });
    };
    const up = () => {
      document.removeEventListener('pointermove', move, true); document.removeEventListener('pointerup', up, true); document.removeEventListener('pointercancel', up, true);
      setDrag(null);
      if (to !== from) F.layerMoveTo(key, lis.length - 1 - to);   // display is top → bottom, the order bottom → top
    };
    document.addEventListener('pointermove', move, true); document.addEventListener('pointerup', up, true); document.addEventListener('pointercancel', up, true);
  };
  const r = rows.find((x) => x.key === cur);
  return (
    <section className={cx(s.layers, className)} aria-labelledby="ftLayT">
      <div className={s.lhead}>
        <h3 id="ftLayT"><Ico id="layers" /><span>{t('레이어')}</span><small>{rows.length}</small></h3>
        <button type="button" className={cx(s.ibtn, s.lclose)} aria-label={t('레이어 닫기')} onClick={onClose}><span aria-hidden="true">×</span></button>
      </div>
      <ul ref={list} className={s.laylist} aria-label={t('레이어 (위가 앞)')}>
        {rows.map((row) => {
          const on = row.key === cur, fi = freeRows.findIndex((x) => x.key === row.key);
          const dropA = drag && fi === drag.to && drag.to < drag.from, dropB = drag && fi === drag.to && drag.to > drag.from;
          const named = S.layers.name(E.cfg, row.key) || row.kind === 'text';
          // default names are Korean UI text (스티커 🎄 → Sticker 🎄); names the user typed stay as they are
          const nm: string = named ? row.name : row.kind === 'pin' && row.name.startsWith('스티커 ') ? t('스티커') + row.name.slice(3) : t(row.name);
          return (
            <li key={row.key} data-k={row.key} data-on={on ? '1' : undefined} className={cx(s.lrow, on && s.on, row.hidden && s.off, row.fixed && s.fixed, drag && drag.key === row.key && s.drag, dropA && s.dropAbove, dropB && s.dropBelow)}>
              {row.canMove && row.kind !== 'overlay'
                ? <span className={s.lgrip} aria-hidden="true" title={t('끌어서 순서 바꾸기')} data-r="grip" onPointerDown={(e) => gripDown(e, row.key)}><Ico id="grip" /></span>
                : <span className={cx(s.lgrip, s.none)} aria-hidden="true" />}
              {row.canHide
                ? <button type="button" className={cx(s.ibtn, s.leye)} data-r="eye" aria-pressed={!row.hidden} aria-label={t(row.hidden ? '보이기: {0}' : '숨기기: {0}', { 0: nm })} title={t(row.hidden ? '보이기' : '숨기기')} onClick={() => F.layerHide(row.key)}><Ico id={row.hidden ? 'eyeoff' : 'eye'} /></button>
                : <span className={cx(s.ibtn, s.none)} aria-hidden="true" />}
              <button type="button" className={s.lname} data-r="name" aria-pressed={on} aria-label={t('{0} 레이어', { 0: nm }) + (row.hidden ? t(', 숨김') : '') + (row.locked ? t(', 잠김') : '')}
                onClick={() => F.selectKey(row.key)} onDoubleClick={() => { if (!row.fixed) F.layerRename(row.key); }}
                onKeyDown={(e) => {
                  if (e.altKey && (e.key === 'ArrowUp' || e.key === 'ArrowDown') && row.canMove) { e.preventDefault(); F.layerMove(row.key, e.key === 'ArrowUp' ? 1 : -1); focusRow(row.key); }
                  else if (e.key === 'ArrowUp' || e.key === 'ArrowDown') { e.preventDefault(); const b = [...(list.current?.querySelectorAll('[data-r="name"]') || [])] as HTMLElement[], i = b.indexOf(e.currentTarget); b[i + (e.key === 'ArrowUp' ? -1 : 1)]?.focus(); }
                  else if ((e.key === 'Delete' || e.key === 'Backspace') && row.canDel) { e.preventDefault(); F.layerDel(row.key); focusRow(null); }
                  else if (e.key === 'F2' && !row.fixed) { e.preventDefault(); F.layerRename(row.key); }
                }}>
                <Ico id={row.kind === 'core' ? 'core' : row.kind} /><span className={s.lnm} data-no-i18n={named ? '' : undefined}>{nm}</span>
              </button>
              {row.canLock
                ? <button type="button" className={cx(s.ibtn, s.llock, row.locked && s.lon)} data-r="lock" aria-pressed={!!row.locked} aria-label={t(row.locked ? '잠금 풀기: {0}' : '잠그기: {0}', { 0: nm })} title={t(row.locked ? '잠금 풀기' : '잠그기')} onClick={() => F.layerLock(row.key)}><Ico id={row.locked ? 'lock' : 'unlock'} /></button>
                : row.fixed ? <span className={cx(s.ibtn, s.fixedIco)} title={t('고정된 레이어')} aria-hidden="true"><Ico id="lock" /></span> : <span className={cx(s.ibtn, s.none)} aria-hidden="true" />}
            </li>
          );
        })}
      </ul>
      <div className={s.lacts} role="group" aria-label={t('고른 레이어')}>
        <IconBtn icon="up" label="위로" onClick={() => F.layerMove(cur, 1)} disabled={!(r && r.canMove && r.up)} />
        <IconBtn icon="down" label="아래로" onClick={() => F.layerMove(cur, -1)} disabled={!(r && r.canMove && r.down)} />
        <IconBtn icon="copy" label="복제" onClick={() => F.layerDup(cur)} disabled={!(r && r.canDup)} />
        <IconBtn icon="rename" label="이름 바꾸기" onClick={() => F.layerRename(cur)} disabled={!(r && !r.fixed)} />
        <IconBtn icon="trash" label="지우기" className={s.danger} onClick={() => F.layerDel(cur)} disabled={!(r && r.canDel)} />
        <button type="button" className={s.lprops} onClick={onClose}>{t('속성')}</button>
      </div>
    </section>
  );
}
