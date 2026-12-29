// 💌 카드 만들기 (live js/cards.js, "✨ 더 만들기" in the editor): the finished 4-cut as a postcard (4×6 in, 앞면 + 뒷면)
// or a folded invitation / thank-you card (5×7 in, 겉면 + 안쪽). Every text is editable and remembered on this device
// ('momentcut:cards:v1'). PNG per side at 300 dpi, a PDF, or print. Kinds, templates, drawing, PDF and print are the
// live code (engine/more/legacy/cards.js, generated).
import { useEffect, useRef, useState } from 'react';
import * as K from '../../engine/more/legacy/cards.js';
import { closeDialog, openDialog } from '../../engine/more/ui';
import { useT } from '../../engine/i18n';
import { MCx } from '../../engine/services';
import { Modal } from './parts';
import s from './Cards.module.css';

const n4 = () => (typeof MCx().photoCount === 'function' ? MCx().photoCount() : 4);
/** live MC.cards.open(kind?, template?) */
export function openCards(kind?: string, tpl?: string) {
  const st = MCx().state || {};
  if (!st.selected || st.selected.length !== n4()) { MCx().toast('먼저 사진을 ' + n4() + '장 골라 주세요'); return; }
  openDialog('cards', { kind, tpl });
}
/** The entry in the editor's "✨ 더 만들기" sheet (live MC.editorMore.add). */
export const CARDS_ENTRY = { id: 'cards', icon: '💌', title: '카드 만들기', desc: '엽서 · 초대장 · 감사 카드', order: 15,
  when: () => ((MCx().state && MCx().state.selected && MCx().state.selected.length === n4()) ? true : '먼저 사진을 ' + n4() + '장 골라 주세요.'), onClick: () => openCards() };
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const stamp = () => { try { return MCx().stamp(); } catch (e) { return String(Date.now()); } };

export function CardsMaker({ kind, tpl }: { kind?: string; tpl?: string }) {
  const t = useT(); const S = K.S; const [, setV] = useState(0); const bump = () => setV((x) => x + 1);
  const cv = useRef<HTMLCanvasElement>(null); const timer = useRef(0); const [busy, setBusy] = useState('');
  useEffect(() => {
    const st = MCx().state || {};
    K.resetPhoto();
    if (kind && K.KINDS[kind]) { S.kind = kind; S.tpl = tpl && K.T[kind].some((x: any) => x.id === tpl) ? tpl : K.T[kind][0].id; }
    else if (!S.fixed) { const d = K.EDITION_DEFAULT[st.edition]; if (d) { S.kind = d[0]; S.tpl = d[1]; } }
    if (!K.T[S.kind].some((x: any) => x.id === S.tpl)) S.tpl = K.T[S.kind][0].id;
    S.page = 0; bump();
    const away = () => { if (!location.hash.startsWith('#/edit')) closeDialog('cards'); };
    addEventListener('hashchange', away);
    return () => { removeEventListener('hashchange', away); K.resetPhoto(); };
  }, []);
  const redraw = () => {
    const c0 = cv.current; if (!c0) return;
    const [W, H] = K.pageSize(S.kind), target = 560 * Math.min(2, window.devicePixelRatio || 1);
    const c = K.render(S.page, { scale: Math.min(1, target / Math.max(W, H)) }); if (!c) return;
    c0.width = c.width; c0.height = c.height; c0.getContext('2d')!.drawImage(c, 0, 0); c.width = c.height = 0;
  };
  useEffect(() => { redraw(); });
  const KD = K.KINDS[S.kind]; const tp = K.tpl();
  S.f[S.kind] = S.f[S.kind] || {};
  const seg = (items: { id: string; name: string }[], cur: string, pick: (id: string) => void, label: string) => (
    <div className={s.seg} role="group" aria-label={t(label)}>{items.map((it) => <button key={it.id} type="button" data-v={it.id} aria-pressed={it.id === cur} onClick={() => pick(it.id)}>{t(it.name)}</button>)}</div>);
  const onPNG = async () => {
    const files: { name: string; blob: Blob }[] = []; setBusy('png');
    try { for (let i = 0; i < KD.pages.length; i++) { const c = K.render(i); const b = c && await new Promise<Blob | null>((r) => c.toBlob(r, 'image/png')); if (c) c.width = c.height = 0; if (b) files.push({ name: `momentcut-${S.kind}-${KD.pages[i].id}-${stamp()}.png`, blob: b }); } }
    finally { setBusy(''); }
    if (!files.length) { MCx().toast('만들지 못했어요. 다시 눌러 주세요'); return; }
    // phones: one share sheet with every side; elsewhere: one download per side
    if (MCx().IS_TOUCH && (navigator as any).canShare) {
      try { const fs = files.map((f) => new File([f.blob], f.name, { type: 'image/png' })); if ((navigator as any).canShare({ files: fs })) { await navigator.share({ files: fs }); return; } }
      catch (e: any) { if (e && e.name === 'AbortError') return; }
    }
    for (const f of files) { await MCx().saveBlob(f.blob, f.name); await sleep(350); }
    MCx().toast(`${KD.name} ${files.length}장을 저장했어요`);
  };
  const onPDF = async () => {
    setBusy('pdf'); let b = null;
    try { b = await K.makePDF(); } catch (e) { console.warn('[cards] pdf', e); } finally { setBusy(''); }
    if (!b) { MCx().toast('PDF를 만들지 못했어요'); return; }
    if (await MCx().saveBlob(b, `momentcut-${S.kind}-${stamp()}.pdf`)) MCx().toast('PDF를 저장했어요');
  };
  return (
    <Modal onClose={() => closeDialog('cards')} title={t('카드 만들기')} labelId="mccT" wide className={s.card}>
      <div className={s.grid}>
        <div className={s.prev}>
          <canvas ref={cv} role="img" aria-label={t('카드 미리 보기')} />
          {seg(KD.pages.map((p: any, i: number) => ({ id: String(i), name: p.name })), String(S.page), (i) => { S.page = +i; bump(); }, '면 고르기')}
          <p className={s.sub}>{KD.fold ? t(`${KD.size[0]}×${KD.size[1]}인치 접는 카드 · 펼치면 ${KD.size[0] * 2}×${KD.size[1]}인치`) : t(`${KD.size[0]}×${KD.size[1]}인치 엽서`)}</p>
        </div>
        <div className={s.form}>
          {seg(Object.keys(K.KINDS).map((k) => ({ id: k, name: K.KINDS[k].name })), S.kind, (k) => { if (k === S.kind) return; S.kind = k; S.tpl = K.T[k][0].id; S.page = 0; K.saveState(); bump(); }, '카드 종류')}
          {seg(K.T[S.kind].map((x: any) => ({ id: x.id, name: x.name })), S.tpl, (id) => { S.tpl = id; K.saveState(); bump(); }, '어떤 카드')}
          <div className={s.fields}>{KD.fields.map((k: string) => {
            const F = K.FIELD[k], cur = S.f[S.kind][k];
            const ph = F.ph ? t(F.ph) : tp[k] != null && tp[k] !== '' ? t(tp[k]) : '';
            const onIn = (v: string) => {
              S.f[S.kind][k] = K.clean(v, F.max); K.saveState();
              // jump to the side that shows this field
              const side = ({ message: 1, to: 1, from: 1, when: 1, where: 1, memo: 1, title: 0, line: 0 } as Record<string, number>)[k];
              if (side != null && side !== S.page) S.page = side;
              clearTimeout(timer.current); timer.current = window.setTimeout(bump, 140); setV((x) => x);
            };
            const wide = F.area || k === 'title' || k === 'where' || k === 'memo';
            return <label key={S.kind + k} className={wide ? s.wide : ''}>{t(F.label) + (tp[k] != null && !F.ph ? ' ' + t('(비우면 기본 문구)') : '')}
              {F.area ? <textarea maxLength={F.max} rows={3} placeholder={ph} defaultValue={cur != null ? cur : ''} onInput={(e) => onIn((e.target as HTMLTextAreaElement).value)} />
                : <input type="text" maxLength={F.max} placeholder={ph} defaultValue={cur != null ? cur : ''} onInput={(e) => onIn((e.target as HTMLInputElement).value)} />}</label>;
          })}</div>
          <div className={s.acts}>
            <button type="button" className={s.pri} disabled={busy === 'png'} onClick={onPNG}>{t('💾 PNG로 저장')}</button>
            <button type="button" className={s.sec} disabled={busy === 'pdf'} onClick={onPDF}>{t('📄 PDF로 저장')}</button>
            <button type="button" className={s.sec} onClick={() => K.print()}>{t('🖨️ 인쇄하기')}</button>
          </div>
          <p className={s.sub}>{t('300dpi로 만들어요. 접는 카드는 양면 인쇄 후 가운데를 접어요. 이 기기 안에서만 만들어요.')}</p>
        </div>
      </div>
    </Modal>
  );
}
