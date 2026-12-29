// The frame editor's tool panels (js/frametab.js pTheme · pBg · pSlot · pText · pSticker · pLogo · pArt).
// Every edit goes through the studio.js ops on the draft target F.T, or the session's own edits, with one undo step each.
import { useEffect, useRef } from 'react';
import * as core from '../../engine/legacy/core.js';
import { useT } from '../../engine/i18n';
import { useStudio, sampleImages, forEd, edOk, EDS, edInfo, rng, fontFamily } from '../../engine/frames/studio';
import * as F from '../../engine/frames/session';
import { ask } from '../../engine/frames/dialog';
import { Btn, Check, Chips, ColorBtn, CanvasCopy, FileBtn, Grow, Note, Row, Seg, Slider, Sub, TextIn, cx } from './ui';
import s from './Panels.module.css';

const X = core as any;
const tileCache = new Map<string, HTMLCanvasElement>();
function presetTile(P: any) {
  let src = tileCache.get(P.id);
  if (!src) {
    src = document.createElement('canvas');
    try { core.compose(src, { ...core.cfgFromPreset(P.id), layout: 'square', message: '', dateOn: false, brandOn: false }, sampleImages(), { scale: 0.06 }); } catch (e) { /* */ }
    tileCache.set(P.id, src);
  }
  return src;
}
function BgTile({ B, cfg }: { B: any; cfg: any }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const c = ref.current; if (!c) return; c.width = 64; c.height = 64;
    try { const x = c.getContext('2d'); if (x) { x.save(); x.scale(0.32, 0.32); B.draw(x, { W: 200, H: 200, k: 1 }, rng(3), cfg, null); x.restore(); } } catch (e) { /* */ }
  });
  return <canvas ref={ref} />;
}
function ArtBtn({ a }: { a: string }) {
  const t = useT();
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => { const c = ref.current; if (!c) return; c.width = 64; c.height = 64; try { const x = c.getContext('2d'); if (x && X.ART && X.ART[a]) { x.translate(32, 34); X.ART[a](x, 52); } } catch (e) { /* */ } }, [a]);
  const nm = (X.ART_NAMES && X.ART_NAMES[a]) || a;
  return <button type="button" className={cx(s.stk, s.art)} aria-label={t('스티커 ' + nm)} title={t(nm)} onClick={F.op(() => F.addPin({ a }))}><canvas ref={ref} /></button>;
}

function PTheme() {
  const t = useT();
  const S = useStudio()!; const E = F.session()!; const c = E.cfg, ed = edOk(c.edition);
  const eds = EDS().map((e) => [e, (edInfo(e).emoji ? edInfo(e).emoji + ' ' : '') + (edInfo(e).name || e)] as [string, string]);
  return (
    <div className={s.pg}>
      <Sub>에디션</Sub>
      <Seg label="에디션" className={s.eds} items={eds} value={c.edition} onPick={(v) => { F.hist(); F.setFrameEdition(v); }} />
      <Sub>테마</Sub>
      <div className={s.tiles} role="group" aria-label={t('테마')}>
        {forEd(core.PRESETS, ed).map((P: any) => (
          <button key={P.id} type="button" className={c.preset === P.id ? s.on : ''} aria-pressed={c.preset === P.id} aria-label={t('테마 {0}', { 0: t(P.name) })} title={t(P.name)}
            onClick={() => { F.hist(); F.applyTheme(P.id); }}><CanvasCopy src={presetTile(P)} /><span>{t(P.name)}</span></button>
        ))}
      </div>
      <Row><Btn onClick={F.op(() => S.ops.plainFrame(F.T))}>{t('기본 장식·글자 끄기')}</Btn></Row>
      <Note>글자·로고·그림·스티커는 테마를 바꿔도 그대로예요.</Note>
    </div>
  );
}
function PBg() {
  const t = useT();
  const S = useStudio()!; const E = F.session()!; const c = E.cfg, ed = edOk(c.edition);
  const list = forEd(core.BGS, ed).filter((B: any) => !B.hidden && B.listed !== false);
  const fx = S.fxOf(c), studioOn = c.bg === 'studio', m = fx.mode;
  return (
    <div className={s.pg}>
      <Sub>배경</Sub>
      <div className={s.bgs} role="group" aria-label={t('배경')}>
        {list.map((B: any) => <button key={B.id} type="button" className={c.bg === B.id ? s.on : ''} aria-pressed={c.bg === B.id} title={t(B.name)} aria-label={t('배경 {0}', { 0: t(B.name) })}
          onClick={() => { F.hist(); F.setBg(B.id); }}><BgTile B={B} cfg={c} /></button>)}
      </div>
      <Sub>직접 만들기</Sub>
      <div className={s.fx}>
        <Seg label="직접 만든 배경 무늬" items={S.consts.FX_MODES.map((x: any) => [x.id, x.name] as [string, string])} value={studioOn ? m : ''} onPick={(v) => { F.hist(); S.ops.setFx({ mode: v }, F.T); }} />
        <Row><ColorBtn label="색 1" value={fx.c1} onPick={(v) => S.ops.setFx({ c1: v }, F.T)} /><ColorBtn label="색 2" value={fx.c2} onPick={(v) => S.ops.setFx({ c2: v }, F.T)} /></Row>
        {studioOn && (m === 'grad' || m === 'stripes') && <Slider label="방향" min={0} max={360} step={5} value={fx.angle} onInput={(v) => S.ops.setFx({ angle: v }, F.T)} unit="°" />}
        {studioOn && ['dots', 'stripes', 'check'].includes(m) && <Slider label="무늬 크기" min={8} max={80} step={1} value={fx.size} onInput={(v) => S.ops.setFx({ size: v }, F.T)} />}
      </div>
      <Sub>{c.bg === 'custom' ? '단색 배경과 글자 색' : '글자와 사진 테두리 색'}</Sub>
      <Row>
        {c.bg === 'custom' && <ColorBtn label="배경" value={c.bgColor} onPick={(v) => { F.draftCfg().bgColor = v; F.setBg('custom'); }} />}
        <ColorBtn label="제목" value={c.titleColor} onPick={(v) => S.ops.setCore('titleColor', v, F.T)} />
        <ColorBtn label="문구" value={c.textColor} onPick={(v) => S.ops.setCore('textColor', v, F.T)} />
        <ColorBtn label="테두리" value={c.borderColor} onPick={(v) => S.ops.setCore('borderColor', v, F.T)} />
      </Row>
    </div>
  );
}
function PSlot() {
  const t = useT();
  const S = useStudio()!; const c = F.session()!.cfg, caps = S.caps();
  return (
    <div className={s.pg}>
      <div className={s.subrow}><Sub>사진 테두리</Sub><ColorBtn label="테두리 색" value={c.borderColor} onPick={(v) => S.ops.setCore('borderColor', v, F.T)} /></div>
      <Chips label="사진 테두리" items={X.BORDERS || []} isOn={(v) => c.border === v} onPick={(v) => F.setKey('border', v)} />
      {caps.slots && <>
        <div className={s.subrow}><Sub>사진 칸 다듬기</Sub><Btn className={s.mini} onClick={F.op(() => S.ops.resetSlots(F.T))}>{t('처음대로')}</Btn></div>
        <Slider label="모서리" min={0} max={60} step={1} value={Number.isFinite(c.slotRadius) ? c.slotRadius : (c.border === 'round' ? 11 : 0)} onInput={(v) => S.ops.setSlot('slotRadius', v, F.T)} />
        <Slider label="사진 간격" min={0} max={60} step={1} value={Number.isFinite(c.slotGap) ? c.slotGap : S.baseGap(c.layout)} onInput={(v) => S.ops.setSlot('slotGap', v, F.T)} />
        <Slider label="바깥 여백" min={-50} max={60} step={1} value={Number.isFinite(c.slotMargin) ? c.slotMargin : 0} onInput={(v) => S.ops.setSlot('slotMargin', v, F.T)} />
        <Slider label="그림자" min={0} max={100} step={5} value={Math.round((Number.isFinite(c.slotShadow) ? c.slotShadow : 0) * 100)} onInput={(v) => S.ops.setSlot('slotShadow', v / 100, F.T)} unit="%" />
        <Row><Grow><Slider label="사진 선" min={0} max={12} step={1} value={c.slotBorder ? c.slotBorder.w : 0} onInput={(v) => S.ops.setSlotBorder({ w: v }, F.T)} /></Grow>
          <ColorBtn label="선 색" value={c.slotBorder ? c.slotBorder.c : '#ffffff'} onPick={(v) => S.ops.setSlotBorder({ c: v }, F.T)} /></Row>
      </>}
    </div>
  );
}
function PText() {
  const t = useT();
  const S = useStudio()!; const E = F.session()!; const c = E.cfg;
  const inRef = useRef<HTMLInputElement>(null);
  const focusNew = useRef(false);
  useEffect(() => { if (focusNew.current && inRef.current) { focusNew.current = false; try { inRef.current.focus(); inRef.current.select(); } catch (e) { /* */ } } });
  const Fn: any[] = core.TITLE_FONTS || [];
  const seg = <Seg label="글자 종류" className={s.subseg} items={[['main', '제목·문구'], ['more', '글자 더 넣기']]} value={E.sub.text} onPick={(v) => F.setSub('text', v)} />;
  if (E.sub.text === 'main') {
    const dates = forEd(X.DATE_FMTS || [], edOk(c.edition));
    return (
      <div className={s.pg}>
        {seg}
        <Row><Grow><TextIn label="제목" value={c.titleText} onChange={(v) => F.setKey('titleText', v)} max={22} ph="제목 (비우면 없어요)" /></Grow>
          <ColorBtn label="색" value={c.titleColor} onPick={(v) => S.ops.setCore('titleColor', v, F.T)} /></Row>
        <Chips label="제목 글꼴" className={s.fonts} items={Fn.map((f) => ({ id: f.id, name: f.name, font: fontFamily(f.f) }))} isOn={(v) => c.titleFont === v} onPick={(v) => F.setKey('titleFont', v)} />
        <Row><Grow><TextIn label="문구" value={c.message} onChange={(v) => F.setKey('message', v)} max={28} ph="문구 (비우면 없어요)" /></Grow>
          <ColorBtn label="색" value={c.textColor} onPick={(v) => S.ops.setCore('textColor', v, F.T)} /></Row>
        <Row><Check label="날짜" checked={c.dateOn} onChange={(v) => F.setKey('dateOn', v)} />
          <Grow><select className={s.select} aria-label={t('날짜 모양')} value={c.dateFmt} disabled={!c.dateOn} onChange={(e) => { F.hist(); c.dateFmt = e.target.value; c.dateOn = true; F.T.soon(); }}>
            {dates.map((d: any) => <option key={d.id} value={d.id}>{t(d.name)}</option>)}</select></Grow></Row>
        <Row><Check label="작은 글씨" checked={c.brandOn} onChange={(v) => F.setKey('brandOn', v)} />
          <Grow><TextIn label="작은 글씨" value={c.brandText} onChange={(v) => F.setKey('brandText', v)} max={30} ph="MOMENT CUT" /></Grow></Row>
      </div>
    );
  }
  // extra texts (studio.js texts)
  const arr: any[] = Array.isArray(c.texts) ? c.texts : [];
  const id = F.T.sel, tx = arr.find((x) => x.id === id);
  const set = (p: any) => S.ops.setTxt(p, true, F.T, id);
  const list = (
    <div className={cx(s.chipsRow, s.txlist)} role="group" aria-label={t('넣은 글자')}>
      {arr.map((x, i) => { const on = !!(E.sel && E.sel.kind === 'text' && E.sel.id === x.id); return <button key={x.id} type="button" data-no-i18n="" className={on ? s.on : ''} aria-pressed={on} onClick={() => F.setSel({ kind: 'text', id: x.id })}>{x.t.trim() || t(`글자 ${i + 1}`)}</button>; })}
      <Btn disabled={arr.length >= S.consts.MAX_TEXTS} onClick={F.op(() => { S.ops.addText(F.T); focusNew.current = true; F.draw(); })}>{t('+ 글자 추가')}</Btn>
    </div>
  );
  if (!tx) return <div className={s.pg}>{seg}{list}<Note>{arr.length ? '고칠 글자를 고르거나 미리보기에서 글자를 눌러요.' : `원하는 곳에 글자를 넣어요. 최대 ${S.consts.MAX_TEXTS}개까지예요.`}</Note></div>;
  return (
    <div className={s.pg}>
      {seg}{list}
      <TextIn inputRef={inRef} label="넣을 글자" className={s.txin} value={tx.t} onChange={(v) => set({ t: v })} max={40} ph="넣을 글자" />
      <Row><Grow><select className={s.select} aria-label={t('글꼴')} value={tx.font} onChange={(e) => { F.hist(); set({ font: e.target.value }); }}>{Fn.map((f) => <option key={f.id} value={f.id}>{t(f.name)}</option>)}</select></Grow>
        <ColorBtn label="글자" value={tx.c || '#ffffff'} onPick={(v) => set({ c: v })} />
        <ColorBtn label="외곽선" value={tx.o || '#000000'} onPick={(v) => set({ o: v, ow: tx.ow ? undefined : 2 })} /></Row>
      <Slider label="크기" min={8} max={120} step={1} value={Math.round(tx.size || 24)} onInput={(v) => set({ size: v })} />
      <Slider label="외곽선" min={0} max={12} step={1} value={tx.ow || 0} onInput={(v) => set({ ow: v })} />
      <Slider label="기울기" min={-90} max={90} step={1} value={Math.round(tx.r || 0)} onInput={(v) => set({ r: v })} unit="°" />
      <Row><Btn onClick={F.op(() => { S.ops.dupText(F.T, id); F.draw(); })}>{t('복제')}</Btn>
        <Btn kind="danger" onClick={F.op(() => { S.ops.delText(F.T, id); F.draw(); })}>{t('지우기')}</Btn>
        <Btn kind="primary" onClick={() => F.setSel(null)}>{t('다 했어요')}</Btn></Row>
    </div>
  );
}
function PSticker() {
  const t = useT();
  const S = useStudio()!; const E = F.session()!; const c = E.cfg, ed = edOk(c.edition);
  const part = E.sub.sticker;
  const seg = <Seg label="장식 종류" className={s.subseg} items={[['top', '위 장식'], ['corner', '모서리'], ['bottom', '아래 장식'], ['pins', '스티커']]} value={part} onPick={(v) => F.setSub('sticker', v)} />;
  if (part === 'top') return <div className={s.pg}>{seg}<Chips label="위 장식 (여러 개)" items={forEd(X.TOPS, ed)} isOn={(v) => (c.top || []).includes(v)} onPick={(v) => F.toggleTop(v)} /><Note>여러 개를 함께 켤 수 있어요.</Note></div>;
  if (part === 'corner') return <div className={s.pg}>{seg}<Chips label="모서리 장식" items={forEd(X.CORNERS, ed)} isOn={(v) => c.corner === v} onPick={(v) => F.setKey('corner', v)} /></div>;
  if (part === 'bottom') return <div className={s.pg}>{seg}<Chips label="아래 장식" items={forEd(X.BOTTOMS, ed)} isOn={(v) => c.bottom === v} onPick={(v) => F.setKey('bottom', v)} /></div>;
  const sp = F.selPin();
  if (sp) {
    return (
      <div className={s.pg}>
        {seg}
        <div className={s.selbox}>
          <Sub>고른 스티커</Sub>
          <Slider label="크기" min={20} max={320} step={2} value={Math.round(sp.s || 70)} onInput={(v) => F.setPin({ s: v })} />
          <Slider label="기울기" min={-45} max={45} step={1} value={Math.round((sp.r || 0) * 180 / Math.PI)} onInput={(v) => F.setPin({ r: v * Math.PI / 180 })} unit="°" />
          <Row><Btn onClick={F.op(() => { const q = F.selPin(); if (q) F.addPin({ ...q }); })}>{t('복제')}</Btn>
            <Btn kind="danger" onClick={F.op(F.delPin)}>{t('지우기')}</Btn>
            <Btn kind="primary" onClick={() => F.setSel(null)}>{t('다 했어요')}</Btn></Row>
        </div>
        <Note>미리보기에서 끌어 옮기고, 방향키로 조금씩 움직여요.</Note>
      </div>
    );
  }
  const arts = Object.keys(X.ART || {}).filter((a) => (X.ART_ED || {})[a] === ed);
  const pal = arts.length ? (E.sub.pal || 'art') : 'emoji';
  return (
    <div className={s.pg}>
      {seg}
      {arts.length > 0 && <Seg label="스티커 종류" className={s.subseg} items={[['art', '그림 스티커'], ['emoji', '이모지']]} value={pal} onPick={(v) => F.setSub('pal', v)} />}
      <div className={s.stks} role="group" aria-label={t('붙일 스티커')}>
        {pal === 'art' ? arts.map((a) => <ArtBtn key={a} a={a} />)
          : (edInfo(ed).stickers || []).map((e: string) => <button key={e} type="button" className={s.stk} aria-label={t('스티커 ' + e)} onClick={F.op(() => F.addPin({ e }))}>{e}</button>)}
      </div>
      <div className={s.note}>{t(`프레임 스티커 ${F.pins().length}/${S.consts.MAX_PINS} · 누르면 붙고, 미리보기에서 눌러 고쳐요.`)}</div>
      {F.pins().length > 0 && <Row><Btn kind="danger" onClick={async () => {
        if (await ask('프레임 스티커를 모두 지울까요?', '', [['yes', '모두 지우기', 'primary'], ['no', '취소', 'secondary']]) !== 'yes') return;
        F.clearPins();
      }}>{t('스티커 모두 지우기')}</Btn></Row>}
    </div>
  );
}
function PLogo() {
  const t = useT();
  const S = useStudio()!; const c = F.session()!.cfg, lg = c.logo;
  const p = lg && lg.pos;
  return (
    <div className={s.pg}>
      <Row><FileBtn label={lg ? '로고 바꾸기' : '로고 파일 고르기'} accept="image/png,image/jpeg" onFile={(f) => { F.hist(); S.ops.logoFromFile(f, F.T).then(() => F.draw()); }} />
        {lg && <Btn kind="danger" onClick={F.op(() => { S.ops.removeLogo(F.T); F.draw(); })}>{t('로고 빼기')}</Btn>}</Row>
      <Note>PNG나 JPG를 올려 주세요. 배경이 투명한 PNG가 가장 깔끔해요.</Note>
      {lg && <>
        <Sub>위치</Sub>
        <Seg label="로고 위치" items={S.consts.POS.map((x: any) => [x.id, x.name] as [string, string])} value={lg.pos} onPick={(v) => { F.hist(); S.ops.setPos(v, F.T); }} />
        <Slider label="크기" min={30} max={100} step={5} value={Math.round((lg.size || 0.7) * 100)} onInput={(v) => S.ops.setLogo({ size: v / 100 }, F.T)} unit="%" />
        <Slider label="투명도" min={20} max={100} step={5} value={Math.round((lg.opacity || 1) * 100)} onInput={(v) => S.ops.setLogo({ opacity: v / 100 }, F.T)} unit="%" />
        <Note>{p === 'bc' ? '제목과 문구 아래, 맨 아래 작은 글씨 자리에 들어가요.' : p === 'tc' ? '맨 위 여백에 들어가요. 크게 하면 첫 사진에 살짝 겹쳐요.' : '제목 옆 빈 자리에 들어가서 글자를 가리지 않아요.'}</Note>
      </>}
    </div>
  );
}
function PArt() {
  const t = useT();
  const S = useStudio()!; const c = F.session()!.cfg, caps = S.caps(), ov = c.overlay || {}, lay = c.layout, LN = S.consts.LAY_NAME;
  return (
    <div className={s.pg}>
      <Note>{`${LN[lay]} 모양에 쓸 프레임 그림이에요. 미리보기 모양을 바꾸면 모양마다 따로 넣을 수 있어요.`}</Note>
      <Row><Btn onClick={() => S.ops.downloadTemplate(F.T)}>{t(`템플릿 받기 (${LN[lay]})`)}</Btn>
        <FileBtn label={ov[lay] ? '그림 바꾸기' : '그림 고르기'} accept="image/png,image/webp,image/jpeg" onFile={(f) => { F.hist(); S.ops.overlayFromFile(f, F.T).then(() => F.draw()); }} />
        {ov[lay] && <Btn kind="danger" onClick={F.op(() => { S.ops.removeOverlay(F.T); F.draw(); })}>{t('그림 빼기')}</Btn>}</Row>
      <div className={s.have}>{S.consts.LAYOUTS.map((l: string) => <span key={l} className={ov[l] ? s.on : ''}>{t(`${LN[l]} ${ov[l] ? '있음' : '없음'}`)}</span>)}</div>
      {caps.layer && <>
        <Sub>그림 위치</Sub>
        <Seg label="그림 위치" items={[['over', '사진 위에'], ['under', '사진 아래에']]} value={c.overlay && c.overlay.pos === 'under' ? 'under' : 'over'} onPick={(v) => { F.hist(); S.ops.setOverlayPos(v, F.T); }} />
      </>}
      <Row><Btn onClick={F.op(() => S.ops.plainFrame(F.T))}>{t('기본 장식·글자 끄기')}</Btn></Row>
      <Note>템플릿을 받아 사진 칸을 투명하게 비운 PNG를 만들어 올려 주세요.</Note>
    </div>
  );
}
export function Panel({ group }: { group: string }) {
  const P = ({ theme: PTheme, bg: PBg, slot: PSlot, text: PText, sticker: PSticker, logo: PLogo, art: PArt } as Record<string, () => JSX.Element>)[group] || PTheme;
  return <P />;
}
