// 프레임 만들기 · 고치기 (js/frametab.js renderEdit): name + save bar, thumbnail rail (내 프레임 + 템플릿), layers,
// the real-size frame (Stage), and the tool panel. Fills the space between its top and the tab bar so nothing scrolls on
// a laptop or an iPad; on phones the tools (or layers) are a bottom sheet under a shorter preview.
import { useEffect, useLayoutEffect, useRef, useState } from 'react';
import * as core from '../../engine/legacy/core.js';
import { useT } from '../../engine/i18n';
import { useStudio, forEd, edOk, isPhone, framePriceLabel, onBilling, type FrameRec } from '../../engine/frames/studio';
import * as F from '../../engine/frames/session';
import { Stage } from './Stage';
import { Layers } from './Layers';
import { Panel } from './Panels';
import { IMPORT_ACCEPT } from './MyFrames';
import { CanvasCopy, FileBtn, Ico, Menu, PopHost, closePops, cx } from './ui';
import s from './Studio.module.css';

const ICONS: Record<string, string> = { theme: 'theme', bg: 'bg', slot: 'slot', text: 'text', sticker: 'sticker', logo: 'logo', art: 'art' };

function Rail() {
  const t = useT();
  const S = useStudio()!;
  const E = F.session()!;
  const list: FrameRec[] = S.loadFrames(), ed = edOk(E.cfg.edition), lay = E.cfg.layout;
  const item = (key: string, label: string, src: HTMLCanvasElement, on: boolean, onClick: () => void, cls?: string) => (
    <li key={key} className={cx(s.ritem, on && s.ron, cls)}>
      <button type="button" className={s.rbtn} aria-label={t(label)} aria-current={on ? 'true' : undefined} title={t(label)} onClick={onClick}><CanvasCopy src={src} /><span data-no-i18n="">{label}</span></button>
    </li>
  );
  return (
    <nav className={s.rail} aria-label={t('프레임 목록')}>
      <div className={s.rhead}><b>{t('내 프레임')}</b><small>{`${list.length}/${S.consts.MAX}`}</small></div>
      <ul className={s.rlist} aria-label={t('내 프레임')}>
        {!E.id && item('draft', F.resolvedName() + ' ' + t('(만드는 중)'), F.railThumb(E.cfg, null, lay), true, () => {}, s.draft)}
        {list.map((fr) => item(fr.id, fr.name, F.railThumb(fr.cfg, 'fr:' + fr.id + ':' + fr.at, lay), fr.id === E.id, () => F.open(fr.id)))}
      </ul>
      <div className={s.rhead}><b>{t('템플릿')}</b></div>
      <ul className={s.rlist} aria-label={t('템플릿')}>
        {item('blank', t('빈 프레임'), F.railThumb(F.blankCfg(ed), 'blank:' + ed, lay), false, () => F.startFrom('blank'), s.tpl)}
        {forEd(core.PRESETS, ed).map((P: any) => item('p:' + P.id, t(P.name), F.railThumb({ ...core.cfgFromPreset(P.id), message: '', dateOn: false }, 'p:' + P.id, lay), false, () => F.startFrom(P.id), s.tpl))}
      </ul>
      <div className={s.racts}><FileBtn label="PNG 불러오기" accept={IMPORT_ACCEPT} onFile={(f) => F.importAny(f)} /></div>
    </nav>
  );
}

export function Studio() {
  const t = useT();
  const S = useStudio();
  const E = F.useFT();
  const root = useRef<HTMLDivElement>(null), tools = useRef<HTMLDivElement>(null);
  const [host, setHost] = useState<HTMLElement | null>(null);
  const [layersOn, setLayersOn] = useState(false);
  const [sheetMin, setSheetMin] = useState(false);
  const [drop, setDrop] = useState(false);
  const [, setN] = useState(0);
  useEffect(() => onBilling(() => setN((x) => x + 1)), []);
  // edit mode fills the space between its top and the tab bar
  const fit = () => {
    const r = root.current; if (!r) return;
    const top = r.getBoundingClientRect().top + (window.scrollY || 0);
    // the bottom tab bar (a fixed <nav>)
    let bar = 0;
    for (const nav of Array.from(document.querySelectorAll('nav'))) {
      if (getComputedStyle(nav).position !== 'fixed') continue;
      const b = nav.getBoundingClientRect();
      if (b.bottom >= (window.innerHeight || 800) - 30) bar = Math.max(bar, (window.innerHeight || 800) - b.top);
    }
    const hh = Math.max(isPhone() ? 380 : 460, Math.round((window.innerHeight || 800) - top - bar - (bar ? 18 : 14)));
    r.style.setProperty('--ft-h', hh + 'px');
    r.style.setProperty('--ft-bar', bar + 'px');
  };
  useLayoutEffect(() => { fit(); });
  useEffect(() => {
    const on = () => fit();
    window.addEventListener('resize', on);
    const key = (e: KeyboardEvent) => {
      if (!F.session()) return;
      const z = e.key === 'z' || e.key === 'Z', y = e.key === 'y' || e.key === 'Y';
      if ((e.ctrlKey || e.metaKey) && (z || y)) {
        const a = document.activeElement as HTMLInputElement | null;
        if (a && /^(INPUT|TEXTAREA|SELECT)$/.test(a.tagName) && a.type !== 'range') return;
        e.preventDefault();
        if (y || e.shiftKey) F.redo(); else F.undo();
      }
    };
    window.addEventListener('keydown', key);
    return () => { window.removeEventListener('resize', on); window.removeEventListener('keydown', key); F.storeDraft(); closePops(); };
  }, []);
  useEffect(() => { setHost(tools.current); }, [E && E.group]);
  if (!S || !E) return null;
  const dirty = F.isDirty(), price = framePriceLabel();
  const dirtyText = !E.id ? (price ? `새 프레임 · 저장할 때 ${price}` : '새 프레임') : dirty ? '저장 안 됨' : '저장됨';
  const hasFiles = (e: React.DragEvent) => { try { return [...(e.dataTransfer && e.dataTransfer.types || [])].includes('Files'); } catch (x) { return false; } };
  const groupKey = (e: React.KeyboardEvent) => {
    const i = F.GROUPS.findIndex((x) => x[0] === E.group);
    const n = e.key === 'ArrowRight' ? i + 1 : e.key === 'ArrowLeft' ? i - 1 : e.key === 'Home' ? 0 : e.key === 'End' ? F.GROUPS.length - 1 : null;
    if (n == null) return;
    e.preventDefault();
    const g = F.GROUPS[(n + F.GROUPS.length) % F.GROUPS.length][0];
    F.setGroup(g);
    setTimeout(() => { try { (root.current?.querySelector('#ftG-' + g) as HTMLElement)?.focus(); } catch (x) { /* */ } }, 0);
  };
  return (
    <div ref={root} className={cx(s.ft, s.editing, layersOn && s.showlayers, sheetMin && s.sheetmin, drop && s.drop)} data-drop={t('여기에 놓으면 프레임 PNG를 불러와요')}
      onDragOver={(e) => { if (!hasFiles(e)) return; e.preventDefault(); try { e.dataTransfer.dropEffect = 'copy'; } catch (x) { /* */ } setDrop(true); }}
      onDragLeave={(e) => { if (!e.relatedTarget || !root.current?.contains(e.relatedTarget as Node)) setDrop(false); }}
      onDrop={(e) => { if (!hasFiles(e)) return; e.preventDefault(); setDrop(false); const f = e.dataTransfer.files && e.dataTransfer.files[0]; if (f) F.importAny(f); }}>
      <div className={s.edit}>
        <div className={s.top}>
          <button type="button" className={s.back} aria-label={t('내 프레임으로 돌아가기')} onClick={() => F.leave()}><span aria-hidden="true">‹</span><span className={s.lg}>{t('내 프레임')}</span></button>
          <div className={s.namebox}>
            <input type="text" className={s.name} maxLength={30} aria-label={t('프레임 이름')} placeholder={E.defName || t('프레임 이름')} value={E.name} data-no-i18n=""
              onChange={(e) => F.setName(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); (e.target as HTMLInputElement).blur(); } }} />
            <span className={cx(s.dirty, !!(E.id && dirty) && s.warn)} aria-live="polite">{t(dirtyText)}</span>
          </div>
          <div className={s.saves}>
            <div className={s.hist}>
              <button type="button" className={cx(s.btnSm, s.undo)} aria-label={t('되돌리기')} title={t('되돌리기 (Ctrl+Z)')} disabled={!E.undo.length} onClick={F.undo}><Ico id="undo" /><span className={s.lgUndo}>{t('되돌리기')}</span></button>
              <button type="button" className={cx(s.btnSm, s.redo)} aria-label={t('다시 하기')} title={t('다시 하기 (Ctrl+Shift+Z)')} disabled={!E.redo.length} onClick={F.redo}><Ico id="redo" /></button>
            </div>
            <Menu label={t('PNG로 저장')} className={s.pngbox} btnClass={cx(s.btnSm, s.png)} menuClass={s.pngMenu}
              items={[['프레임 PNG (사진 칸 투명)', () => F.savePng(false)], ['미리보기 PNG (샘플 사진)', () => F.savePng(true)]]}>
              <Ico id="png" /><span className={s.lgPng}>{t('PNG로 저장')}</span>
            </Menu>
            <button type="button" className={cx(s.btnSm, s.cancel)} onClick={() => F.leave()}>{t('취소')}</button>
            {E.id && <button type="button" className={cx(s.btnSm, s.savenew)} onClick={() => F.save(true)}><span className={s.lgNew}>{t('새 프레임으로 저장')}</span><span className={s.smNew}>{t('새로 저장')}</span></button>}
            <button type="button" className={s.save} onClick={() => F.save(false)}>{t('저장')}</button>
          </div>
        </div>
        <div className={s.body}>
          <Rail />
          <Layers className={s.layersArea} onClose={() => setLayersOn(false)} />
          <Stage showLayers={layersOn} onLayers={() => setLayersOn(!layersOn)} />
          <div ref={tools} className={s.tools}>
            <button type="button" className={s.handle} aria-label={t('도구 접기·펴기')} aria-expanded={!sheetMin} onClick={() => setSheetMin(!sheetMin)}><span /></button>
            <div className={s.groups} role="tablist" aria-label={t('꾸미기 도구')} onKeyDown={groupKey}>
              {F.GROUPS.map(([g, l]) => <button key={g} type="button" role="tab" id={'ftG-' + g} aria-selected={E.group === g} tabIndex={E.group === g ? 0 : -1} aria-controls="ftPanel"
                className={E.group === g ? s.gon : ''} onClick={() => { setLayersOn(false); F.setGroup(g); }}><Ico id={ICONS[g]} size={22} /><span>{t(l)}</span></button>)}
            </div>
            <PopHost.Provider value={host}>
              <div className={s.panel} id="ftPanel" role="tabpanel" tabIndex={-1} aria-labelledby={'ftG-' + E.group}><Panel group={E.group} /></div>
            </PopHost.Provider>
          </div>
        </div>
      </div>
    </div>
  );
}
