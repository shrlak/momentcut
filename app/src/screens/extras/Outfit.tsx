// 옷 색 맞춤 (live js/outfit.js): reads the clothes colours in the chosen photos and offers three frame colour schemes.
// Sampling, k-means, schemes and apply/undo are the live code (engine/extras/gen/outfit.gen.js); this is the dialog.
import { useEffect, useRef, useState } from 'react';
import * as E from '../../engine';
import { useT, t as tr } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import { Sheet } from '../../components/Sheet';
import { Button } from '../../components/Button';
import { toast } from '../../components/Toast';
import { useSheet, commonStyles as c } from './common';
import s from './Outfit.module.css';

export function OutfitSheet() {
  const t = useT(); const X = useExtras(); const O = X.outfit;
  const [open, setOpenRaw] = useSheet('outfit', '/edit');
  const [res, setRes] = useState<any>(null); const [msg, setMsg] = useState(''); const [, force] = useState(0);
  useEffect(() => {
    if (!open || !O) return;
    if (O.selectedShots().length < 1) { toast(tr('먼저 사진을 골라 주세요')); setOpenRaw(false); return; }
    let live = true; setRes(null); setMsg('옷 색을 읽는 중이에요…');
    (async () => {
      let r = null; try { r = await O.analyse(); } catch (e) { console.warn('[outfit]', e); }
      if (!live) return;
      if (!r || !r.main) { setMsg('옷 색을 찾지 못했어요. 옷이 화면 아래쪽에 보이게 찍으면 더 잘 읽어요.'); return; }
      setMsg(''); setRes({ r, sch: O.schemes(r) });
    })();
    return () => { live = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open]);
  if (!O) return null;
  return (
    <Sheet open={open} onClose={() => setOpenRaw(false)} title={t('옷 색 맞춤')} wide>
      <div className={c.body}>
        <p className={c.lead}>{t('사진 속 옷 색을 읽어서 어울리는 프레임 색을 골랐어요. 눌러서 바로 바꿔 보세요.')}</p>
        <div className={s.sw} aria-live="polite">
          {msg ? t(msg) : res && <><span>{t('찍힌 옷 색')}</span>
            {res.r.colors.map((col: any, i: number) => <span key={i}><i style={{ background: col.hex }} aria-hidden="true" />{t(O.colorName(col))} {Math.round(col.share * 100)}%</span>)}</>}
        </div>
        {res && <div className={s.list}>
          {res.sch.map((sc: any) => <button key={sc.id} type="button" className={s.opt} aria-pressed={O.applied() === sc.id} aria-label={`${t(sc.name)} ${t('적용')}: ${t(sc.why)}`}
            onClick={() => { O.apply(sc); force((n) => n + 1); toast(t('{0} 색을 적용했어요', { 0: t(sc.name) })); }}>
            <Preview sc={sc} /><b>{t(sc.name)}</b><small>{t(sc.why)}</small></button>)}
        </div>}
        <div className={c.row}>
          {O.canUndo() && <Button onClick={() => { if (O.undo()) { toast(t('원래 프레임 색으로 돌렸어요')); force((n) => n + 1); } }}>{t('↩︎ 원래 색으로')}</Button>}
          <Button variant="primary" onClick={() => setOpenRaw(false)}>{t('완료')}</Button>
        </div>
        <p className={c.small}>{t('사진은 이 기기 안에서만 읽어요.')}</p>
      </div>
    </Sheet>
  );
}
/** preview(sc): the 4-cut with the scheme (live mcoc-opt canvas). */
function Preview({ sc }: { sc: any }) {
  const ref = useRef<HTMLSpanElement>(null); const X = useExtras();
  useEffect(() => {
    const el = ref.current, O = X.outfit; if (!el || !O) return;
    const cv = document.createElement('canvas');
    const base = O.base() || E.state.cfg, cfg = O.cfgWith(base, sc);
    const L = E.getLayout(cfg.layout, cfg), scale = Math.min(230 / L.H, 190 / L.W) * Math.min(2, window.devicePixelRatio || 1);
    let imgs: any[] = []; try { imgs = E.images(); } catch (e) { imgs = []; }
    try { E.compose(cv, cfg, imgs, { scale, stickers: E.state.stickers || [], active: -1, bgImg: null }); } catch (e) { console.warn('[outfit] preview', e); }
    cv.setAttribute('aria-hidden', 'true'); el.replaceChildren(cv);
  }, [sc]);
  return <span ref={ref} className={s.pv} />;
}
