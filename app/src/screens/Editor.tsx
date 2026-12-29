// 꾸미기 (live s-edit): the finished strip with stickers you drag, six panels, save / QR / more.
import { useEffect, useRef, useState, type PointerEvent as RPE } from 'react';
import * as E from '../engine';
import * as X from '../engine/export';
import { useT } from '../engine/i18n';
import { navigate } from '../router';
import { Page } from '../components/Page';
import { Button } from '../components/Button';
import { Chips, Label, Switch, Field, TextInput } from '../components/Controls';
import { Sheet } from '../components/Sheet';
import { StripCanvas } from '../components/StripCanvas';
import { CountLayout, PresetGrid } from '../components/FrameControls';
import { toast } from '../components/Toast';
import { thumb } from './Camera';
import s from './Editor.module.css';

const TABS = [['frame', '프레임'], ['bg', '배경'], ['deco', '장식'], ['text', '글자'], ['photo', '사진'], ['sticker', '스티커']] as const;
type Tab = typeof TABS[number][0];

export function Editor() {
  const t = useT(); const st = E.useEngine();
  const [tab, setTab] = useState<Tab>('frame');
  const [qr, setQr] = useState(false); const [more, setMore] = useState(false);
  const out = useRef<HTMLCanvasElement>(null);
  useEffect(() => { if (!E.state.shots.length || E.state.selected.length !== E.photoCount()) { /* demo: placeholders are drawn */ } }, []);

  // keyboard: undo, save, sticker nudge (live wiring)
  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      const tag = (document.activeElement as HTMLElement | null)?.tagName; if (tag === 'INPUT' || tag === 'SELECT' || tag === 'TEXTAREA') return;
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') { e.preventDefault(); if (!E.undo()) toast(t('되돌릴 것이 없어요')); return; }
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 's') { e.preventDefault(); X.save('png').then(toast); return; }
      if (E.state.active < 0) return;
      if (e.key === 'Delete' || e.key === 'Backspace') { e.preventDefault(); E.deleteActive(); return; }
      if (e.key === 'Escape') { E.state.active = -1; E.render(); return; }
      const d = e.shiftKey ? 0.02 : 0.005, mv = ({ ArrowLeft: [-d, 0], ArrowRight: [d, 0], ArrowUp: [0, -d], ArrowDown: [0, d] } as Record<string, number[]>)[e.key];
      if (mv) { e.preventDefault(); const sx = E.state.stickers[E.state.active]; sx.x = Math.min(1, Math.max(0, sx.x + mv[0])); sx.y = Math.min(1, Math.max(0, sx.y + mv[1])); E.render(); }
    };
    addEventListener('keydown', k); return () => removeEventListener('keydown', k);
  }, []);

  // sticker drag on the strip (live "stickers")
  const drag = useRef<{ i: number; dx: number; dy: number; moved: boolean } | null>(null);
  const ptr = (e: RPE) => { const r = out.current!.getBoundingClientRect(); return { x: (e.clientX - r.left) / r.width, y: (e.clientY - r.top) / r.height }; };
  const down = (e: RPE<HTMLCanvasElement>) => {
    const p = ptr(e), i = E.hitSticker(p); E.state.active = i;
    if (i >= 0) { E.snapshot(); const sx = E.state.stickers[i]; drag.current = { i, dx: p.x - sx.x, dy: p.y - sx.y, moved: false }; out.current!.setPointerCapture(e.pointerId); }
    E.render();
  };
  const move = (e: RPE<HTMLCanvasElement>) => {
    const p = ptr(e), d = drag.current;
    if (d) { const sx = E.state.stickers[d.i]; sx.x = Math.min(1, Math.max(0, p.x - d.dx)); sx.y = Math.min(1, Math.max(0, p.y - d.dy)); d.moved = true; E.render(); }
    else out.current!.style.cursor = E.hitSticker(p) >= 0 ? 'grab' : 'default';
  };
  const up = () => { if (drag.current && !drag.current.moved) E.state.history.pop(); drag.current = null; };
  useEffect(() => {
    const c = out.current; if (!c) return; let snap = 0;
    const w = (e: WheelEvent) => {
      if (E.state.active < 0) return; e.preventDefault(); if (Date.now() - snap > 600) E.snapshot(); snap = Date.now();
      const sx = E.state.stickers[E.state.active]; if (e.shiftKey) sx.r = (sx.r || 0) + ((e.deltaY || e.deltaX) > 0 ? 0.08 : -0.08); else sx.s = Math.max(14, Math.min(320, sx.s * (e.deltaY < 0 ? 1.08 : 1 / 1.08))); E.render();
    };
    c.addEventListener('wheel', w, { passive: false }); return () => c.removeEventListener('wheel', w);
  }, []);
  const sig = JSON.stringify([st.cfg, st.stickers, st.active, st.selected]);
  const onDraw = (c: HTMLCanvasElement) => { clearTimeout((onDraw as any)._t); (onDraw as any)._t = setTimeout(() => E.ambFromCanvas(c), 350); };

  return (
    <Page width="xl" className={s.wrap}>
      <div className={s.left}>
        <StripCanvas ref={out} className={s.out + ' ' + s[st.cfg.layout]} cfg={st.cfg} images={E.images()} scale={1.5} stickers={st.stickers} active={st.active}
          bgImg={st.bgImg} deps={[sig]} onDraw={onDraw} label={t('완성된 네컷')}
          canvasProps={{ onPointerDown: down, onPointerMove: move, onPointerUp: up, onPointerCancel: up, style: { touchAction: st.active >= 0 ? 'none' : 'pan-y' } }} />
      </div>
      <div className={s.right}>
        <div className={s.tabs} role="tablist">
          {TABS.map(([id, name]) => <button key={id} role="tab" aria-selected={tab === id} className={tab === id ? s.on : ''} onClick={() => setTab(id)}>{t(name)}</button>)}
        </div>
        <div className={s.panel} role="tabpanel">
          {tab === 'frame' && <><CountLayout where="edit" /><Label>{t('프레임 테마')}</Label><PresetGrid /></>}
          {tab === 'bg' && <BgPanel />}
          {tab === 'deco' && <DecoPanel />}
          {tab === 'text' && <TextPanel />}
          {tab === 'photo' && <PhotoPanel />}
          {tab === 'sticker' && <StickerPanel />}
        </div>
        <div className={s.actions}>
          <Button variant="primary" onClick={() => setQr(true)}>📱 {t('QR로 핸드폰에 받기')}</Button>
          <Button variant="primary" onClick={() => X.save('png').then(toast)}>💾 {t('사진 저장하기 (PNG)')}</Button>
          <Button onClick={() => setMore(true)} aria-label={t('저장 · 공유 더 보기')}>•••</Button>
        </div>
      </div>
      <QrSheet open={qr} onClose={() => setQr(false)} />
      <Sheet open={more} onClose={() => setMore(false)} title={t('저장 · 공유')}>
        <div className={s.moreGrid}>
          <Button onClick={() => X.save('jpg').then(toast)}>{t('JPG로 저장')}</Button>
          <Button onClick={() => X.copyImg().then(toast)}>{t('사진 복사')}</Button>
          <Button onClick={() => X.printImg()}>{t('인쇄')}</Button>
          <Button disabled={!st.shots.length} onClick={() => { toast(t('원본 사진을 저장하고 있어요')); X.saveRaw(); }}>{t('원본 {0}장 저장', { 0: st.shots.length || E.shotCount() })}</Button>
          <Button onClick={() => { if (X.saveVideo()) toast(t('촬영 영상을 저장했어요 🎬')); else toast(t('{0}장을 한 번에 찍으면 촬영 영상이 생겨요', { 0: E.shotCount() })); }}>🎬 {t('촬영 영상 저장')}</Button>
          <Button onClick={() => { E.resetFrame(); toast(t('꾸미기를 처음 상태로 돌렸어요')); }}>{t('처음 상태로')}</Button>
          <Button onClick={() => navigate('/select')}>{t('사진 다시 고르기')}</Button>
          <Button variant="ghost" onClick={() => { if (!E.state.shots.length || confirm(t('찍은 사진이 사라져요. 처음으로 갈까요?'))) { E.homeReset(); navigate('/start'); } }}>{t('처음부터 다시')}</Button>
        </div>
      </Sheet>
    </Page>
  );
}

function BgPanel() {
  const t = useT(); const st = E.useEngine(); const file = useRef<HTMLInputElement>(null);
  return (<>
    <div className={s.bgs}>
      {E.forEd(E.BGS).filter((B: any) => !B.hidden && B.listed !== false).map((B: any) => (
        <button key={B.id} type="button" className={st.cfg.bg === B.id ? s.on : ''} aria-pressed={st.cfg.bg === B.id} onClick={() => E.setBg(B.id)}>
          <BgTile id={B.id} /><span>{t(B.name)}</span></button>
      ))}
    </div>
    <div className={s.row2}>
      <Field label={t('내 색으로')}><input type="color" value={st.cfg.bgColor} onChange={(e) => E.setBgColor(e.target.value)} className={s.color} /></Field>
      <Field label={t('사진으로 배경')}><Button size="sm" onClick={() => file.current?.click()}>{t('사진 고르기')}</Button>
        <input ref={file} type="file" accept="image/*" hidden onChange={(e) => { const f = e.target.files && e.target.files[0]; e.target.value = ''; if (f) E.setBgImage(f, () => toast(t('이 사진은 열 수 없어요'))); }} /></Field>
    </div>
  </>);
}
function BgTile({ id }: { id: string }) {
  const ref = useRef<HTMLCanvasElement>(null); const st = E.useEngine();
  useEffect(() => {
    const c = ref.current; const B = E.BGS.find((b: any) => b.id === id); if (!c || !B) return;
    const x = c.getContext('2d')!; x.clearRect(0, 0, 90, 90); x.save(); x.scale(0.45, 0.45); try { B.draw(x, { W: 200, H: 200, k: 1 }, E.mulberry32(3), E.state.cfg, null); } catch (e) { /* */ } x.restore();
  }, [id, st.cfg.bgColor]);
  return <canvas ref={ref} width={90} height={90} />;
}
function DecoPanel() {
  const t = useT(); const st = E.useEngine(); const c = st.cfg;
  const L = (arr: any[]) => arr.map((o) => ({ id: o.id, name: t(o.name) }));
  return (<>
    <Label>{t('위 장식')}</Label><Chips items={L(E.forEd(E.TOPS))} isOn={(id) => c.top.includes(id)} onPick={(v) => E.pickChip('top', v)} />
    <Label>{t('모서리')}</Label><Chips items={L(E.forEd(E.CORNERS))} isOn={(id) => c.corner === id} onPick={(v) => E.pickChip('corner', v)} />
    <Label>{t('아래 장식')}</Label><Chips items={L(E.forEd(E.BOTTOMS))} isOn={(id) => c.bottom === id} onPick={(v) => E.pickChip('bottom', v)} />
    <Label>{t('사진 테두리')}</Label><Chips items={L(E.BORDERS)} isOn={(id) => c.border === id} onPick={(v) => E.pickChip('border', v)} />
    <Field label={t('테두리 색')}><input type="color" className={s.color} value={c.borderColor} onChange={(e) => E.setBorderColor(e.target.value)} /></Field>
  </>);
}
function TextPanel() {
  const t = useT(); const st = E.useEngine(); const c = st.cfg;
  return (<>
    {st.edition === 'bday' && <div className={s.row2}>
      <Field label={t('주인공 이름')}><TextInput value={c.bdayName || ''} maxLength={8} onChange={(e) => E.setBirthday(e.target.value, c.bdayAge || '')} /></Field>
      <Field label={t('나이')}><TextInput value={c.bdayAge || ''} inputMode="numeric" onChange={(e) => E.setBirthday(c.bdayName || '', e.target.value)} /></Field>
    </div>}
    <Field label={t('제목')}><TextInput value={c.titleText} onChange={(e) => E.setCfg({ titleText: e.target.value })} /></Field>
    <Field label={t('한 줄 문구')}><TextInput value={c.message} onChange={(e) => E.setCfg({ message: e.target.value })} /></Field>
    <Label>{t('제목 글꼴')}</Label><Chips items={E.TITLE_FONTS.map((f: any) => ({ id: f.id, name: t(f.name) }))} isOn={(id) => c.titleFont === id} onPick={(v) => E.pickChip('titleFont', v)} />
    <div className={s.row2}>
      <Field label={t('제목 색')}><input type="color" className={s.color} value={c.titleColor} onChange={(e) => E.setCfg({ titleColor: e.target.value })} /></Field>
      <Field label={t('글자 색')}><input type="color" className={s.color} value={c.textColor} onChange={(e) => E.setCfg({ textColor: e.target.value })} /></Field>
    </div>
    <Switch checked={c.dateOn} onChange={(v) => E.setCfg({ dateOn: v })}>{t('날짜 넣기')}</Switch>
    <Chips items={E.forEd(E.DATE_FMTS).map((f: any) => ({ id: f.id, name: t(f.name) }))} isOn={(id) => c.dateFmt === id} onPick={(v) => E.pickChip('dateFmt', v)} />
    <Switch checked={c.brandOn} onChange={(v) => E.setCfg({ brandOn: v })}>{t('아래 작은 글씨')}</Switch>
    <TextInput value={c.brandText ?? ''} aria-label={t('아래 작은 글씨')} onChange={(e) => E.setCfg({ brandText: e.target.value, ...(e.target.value.trim() && !c.brandOn ? { brandOn: true } : {}) })} />
  </>);
}
function PhotoPanel() {
  const t = useT(); const st = E.useEngine();
  return (<>
    <Label>{t('필터')}</Label><Chips items={E.FILTERS.map((f: any) => ({ id: f.id, name: t(f.name) }))} isOn={(id) => st.cfg.filter === id} onPick={(v) => E.setFilter(v)} />
    <Label>{t('사진 순서')} · <span className={s.muted}>{t('두 장을 차례로 누르면 자리가 바뀌어요')}</span></Label>
    <div className={s.order}>
      {st.selected.map((si, pos) => (
        <button key={pos} type="button" className={pos === st.orderPick ? s.on : ''} onClick={() => { if (E.state.orderPick < 0) { E.state.orderPick = pos; E.bump(); } else { const a = E.state.orderPick; E.state.orderPick = -1; E.swapOrder(a, pos); } }}>
          {st.shots[si] && <img src={thumb(st.shots[si])} alt="" />}<span>{pos + 1}</span></button>
      ))}
      {!st.selected.length && <p className={s.muted}>{t('사진을 찍으면 여기서 순서를 바꿀 수 있어요')}</p>}
    </div>
  </>);
}
function StickerPanel() {
  const t = useT(); const st = E.useEngine(); const { arts, emoji } = E.stickersFor(st.edition);
  const [txt, setTxt] = useState(''); const [col, setCol] = useState('#ffffff');
  const k = E.getLayout(st.cfg.layout).k; const dis = st.active < 0;
  const lock = (kind: string, i: number, n: number, add: () => void) => () => { if (E.itemLocked(kind, i, n)) { Promise.resolve(E.MC.requirePro(kind)).then((ok: boolean) => ok && add()); } else add(); };
  return (<>
    <div className={s.stk}>
      {arts.map((a, i) => <button key={a} type="button" aria-label={t('스티커') + ' ' + t(E.ART_NAMES[a] || a)} title={t(E.ART_NAMES[a] || a)} onClick={lock('stickers', i, arts.length, () => E.addSticker({ a, s: 110 * k }))}><ArtTile a={a} /></button>)}
      {emoji.map((e, i) => <button key={e} type="button" aria-label={t('스티커') + ' ' + e} onClick={lock('stickers', i, emoji.length, () => E.addSticker({ e }))}>{e}</button>)}
    </div>
    <div className={s.txtRow}>
      <TextInput value={txt} placeholder={t('글자 스티커')} onChange={(e) => setTxt(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter' && txt.trim()) { E.addSticker({ t: 'text', e: txt.trim(), c: col, s: 46 * k }); setTxt(''); } }} />
      <input type="color" className={s.color} value={col} onChange={(e) => setCol(e.target.value)} aria-label={t('글자 색')} />
      <Button size="sm" onClick={() => { if (!txt.trim()) return; E.addSticker({ t: 'text', e: txt.trim(), c: col, s: 46 * k }); setTxt(''); }}>{t('넣기')}</Button>
    </div>
    <div className={s.stCtl}>
      <Button size="sm" disabled={dis} onClick={() => E.modSticker((x) => { x.s = Math.max(14, x.s / 1.15); })}>{t('작게')}</Button>
      <Button size="sm" disabled={dis} onClick={() => E.modSticker((x) => { x.s = Math.min(320, x.s * 1.15); })}>{t('크게')}</Button>
      <Button size="sm" disabled={dis} onClick={() => E.modSticker((x) => { x.r = (x.r || 0) - Math.PI / 12; })}>⟲</Button>
      <Button size="sm" disabled={dis} onClick={() => E.modSticker((x) => { x.r = (x.r || 0) + Math.PI / 12; })}>⟳</Button>
      <Button size="sm" disabled={dis} onClick={E.stickerToFront}>{t('맨 앞으로')}</Button>
      <Button size="sm" disabled={dis} onClick={E.duplicateSticker}>{t('복제')}</Button>
      <Button size="sm" disabled={dis} onClick={E.deleteActive}>{t('지우기')}</Button>
      <Button size="sm" variant="ghost" onClick={() => { if (E.clearStickers()) toast(t('되돌리려면 Ctrl+Z')); }}>{t('모두 지우기')}</Button>
    </div>
  </>);
}
function ArtTile({ a }: { a: string }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => { const x = ref.current?.getContext('2d'); if (!x) return; x.clearRect(0, 0, 64, 64); x.save(); x.translate(32, 34); try { E.ART[a](x, 54); } catch (e) { /* */ } x.restore(); }, [a]);
  return <canvas ref={ref} width={64} height={64} />;
}
function QrSheet({ open, onClose }: { open: boolean; onClose: () => void }) {
  const t = useT(); const ref = useRef<HTMLCanvasElement>(null); const [status, setStatus] = useState('');
  useEffect(() => { if (open && ref.current) X.openShare(ref.current, setStatus); }, [open]);
  return (
    <Sheet open={open} onClose={onClose} title={t('핸드폰으로 받기')}>
      <p className={s.muted}>{t('핸드폰 카메라로 QR을 찍으면 사진과 촬영 영상이 핸드폰으로 바로 와요. 서버에 남지 않아요.')}</p>
      <canvas ref={ref} width={260} height={260} className={s.qr} />
      <p role="status" className={s.qrStatus}>{status}</p>
    </Sheet>
  );
}
