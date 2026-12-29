// The post-shoot editor's 만들기 and 내 프레임 tabs (js/studio.js buildMakeTab / buildMineTab), on the LIVE target
// (MC._studio.LIVE = the cfg of the strip being decorated). Editor.tsx mounts them:
//   <EditorMakeTab canvas={() => outCanvasRef.current} />   — texts drag on that canvas while this tab is open
//   <EditorMineTab />
// The inputs keep the live element ids (stName, stCode) because studio.js's saveCurrent / copyShareCode / loadShareCode /
// frameData read them, so those run verbatim.
import { useEffect, useRef, useState, type ReactNode } from 'react';
import * as core from '../../engine/legacy/core.js';
import { useT } from '../../engine/i18n';
import { useEngine } from '../../engine/store';
import { toast } from '../../components/Toast';
import { useStudio, clamp, layoutOf, sampleImages, frameFree, MC, type FrameRec } from '../../engine/frames/studio';
import * as F from '../../engine/frames/session';
import { ask } from '../../engine/frames/dialog';
import { FtDialogHost } from './Dialog';
import { Btn, CanvasCopy, FileBtn, Note, Row, cx, uiStyles as u } from './ui';
import s from './EditorTabs.module.css';

function Det({ title, sum, open, children }: { title: string; sum?: string; open?: boolean; children: ReactNode }) {
  const t = useT();
  return <details className={s.det} open={open}><summary>{t(title)}<small>{sum ? t(sum) : ''}</small></summary><div className={s.in}>{children}</div></details>;
}
function Range({ label, min, max, step, value, onInput }: { label: string; min: number; max: number; step: number; value: number; onInput: (v: number) => void }) {
  const t = useT();
  return <label className={s.range}><span>{t(label)}</span><input type="range" min={min} max={max} step={step} value={value} aria-label={t(label)} onChange={(e) => onInput(+e.target.value)} /><b>{value}</b></label>;
}
function Col({ label, value, onInput, disabled }: { label: string; value: string; onInput: (v: string) => void; disabled?: boolean }) {
  const t = useT();
  return <label>{t(label)}<input type="color" aria-label={t(label)} value={value} disabled={disabled} onChange={(e) => onInput(e.target.value)} /></label>;
}
function ChipRow({ items, on, onPick }: { items: { id: string; name: string }[]; on: (v: string) => boolean; onPick: (v: string) => void }) {
  const t = useT();
  return <div className={u.chips}>{items.map((it) => <button key={it.id} type="button" className={on(it.id) ? u.on : ''} aria-pressed={on(it.id)} onClick={() => onPick(it.id)}>{t(it.name)}</button>)}</div>;
}
const hexOr = (v: string, d: string) => (typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v) ? v.toLowerCase() : d);
const LINK_NOTE = ['샘플 사진으로 넓게 보며 만들고 내 프레임에 저장해요.', '저장한 프레임을 크게 보며 고치고 관리해요.'];

/** 만들기 — frame picture, colours, photo slots, extra texts (drag on the strip), pinned stickers, logo. */
export function EditorMakeTab({ canvas }: { canvas?: () => HTMLCanvasElement | null }) {
  const t = useT();
  const st = useEngine();
  const S = useStudio();
  const [, setN] = useState(0);
  const re = () => setN((x) => x + 1);
  // studio.js draws the dashed box around the selected text only on #out while 만들기 is open (its makeOpen() check)
  useEffect(() => {
    const c = canvas && canvas();
    let setId = false;
    if (c && !c.id) { c.id = 'out'; setId = true; }
    MC.render && MC.render();
    return () => { if (setId && c && c.id === 'out') c.removeAttribute('id'); if (S) S.select(''); MC.render && MC.render(); };
  }, [!!S]);   // eslint-disable-line react-hooks/exhaustive-deps
  // drag extra texts on the strip (js/studio.js bindDrag)
  useEffect(() => {
    const out = canvas && canvas();
    if (!out || !S) return;
    let drag: { id: string; dx: number; dy: number } | null = null;
    const ptr = (e: PointerEvent) => { const r = out.getBoundingClientRect(); return { x: (e.clientX - r.left) / r.width, y: (e.clientY - r.top) / r.height }; };
    const down = (e: PointerEvent) => {
      const p = ptr(e), tx = S.hitText(p);
      if (!tx) { if (sel()) { S.select(''); re(); MC.render(); } return; }   // let the editor handle stickers
      e.stopImmediatePropagation(); e.preventDefault();
      S.select(tx.id); drag = { id: tx.id, dx: p.x - tx.x, dy: p.y - tx.y };
      try { out.setPointerCapture(e.pointerId); } catch (x) { /* */ }
      setOpenTx(true); re(); MC.render();
    };
    const move = (e: PointerEvent) => {
      if (!drag) return;
      e.stopImmediatePropagation();
      const tx = (core.state.cfg.texts || []).find((x: any) => x.id === drag!.id);
      if (!tx) { drag = null; return; }
      const p = ptr(e);
      tx.x = clamp(p.x - drag.dx, 0, 1); tx.y = clamp(p.y - drag.dy, 0, 1);
      MC.render(); re();
    };
    const end = (e: PointerEvent) => { if (!drag) return; e.stopImmediatePropagation(); drag = null; re(); };
    out.addEventListener('pointerdown', down, true); out.addEventListener('pointermove', move, true);
    out.addEventListener('pointerup', end, true); out.addEventListener('pointercancel', end, true);
    return () => { out.removeEventListener('pointerdown', down, true); out.removeEventListener('pointermove', move, true); out.removeEventListener('pointerup', end, true); out.removeEventListener('pointercancel', end, true); };
  }, [!!S, canvas && canvas()]);   // eslint-disable-line react-hooks/exhaustive-deps
  const [openTx, setOpenTx] = useState(false);
  if (!S) return null;
  const L = S.LIVE, c = st.cfg, ops = S.ops, caps = S.caps(), LN = S.consts.LAY_NAME;
  const sel = () => (S.LIVE.sel as string) || '';
  const ov = c.overlay || {}, lay = c.layout, fx = S.fxOf(c), fxOn = c.bg === 'studio';
  const texts: any[] = Array.isArray(c.texts) ? c.texts : [];
  const cur = texts.find((x) => x.id === sel());
  const setTxt = (p: any) => { ops.setTxt(p, false, L); re(); };
  const pins = (c.frameStickers || []).length, live = (st.stickers || []).length;
  const lg = c.logo;
  const ovNote = S.consts.LAYOUTS.filter((l: string) => { try { return core.photoCount(l) === core.photoCount(lay); } catch (e) { return true; } }).map((l: string) => `${LN[l]} ${ov[l] ? '있음' : '없음'}`).join(' · ') +
    (ov[lay] && !caps.layer ? ' · 그림은 사진 위에 놓여요.' : ov[lay] && ov.pos === 'under' ? ' · 그림이 사진 아래에 깔려요.' : ov[lay] ? ' · 그림이 사진 위에 놓여요.' : '');
  const slotSet = SLOT(c);
  return (
    <section className={s.tab}>
      <div id="s-edit" hidden><i className="tab on" data-t="make" /></div>
      <div className={s.ftlink}>
        <Btn onClick={() => MC.frameTab.open('new')}>{t('프레임 탭에서 크게 만들기') + ' →'}</Btn>
        <Note>{LINK_NOTE[0]}</Note>
      </div>
      <Det title="프레임 그림 올리기" sum={ov[lay] ? '넣음' : ''} open>
        <div className={s.btns}>
          <Btn onClick={() => ops.downloadTemplate()}>{t(`템플릿 받기 (${LN[lay]})`)}</Btn>
          <FileBtn label="그림 고르기" accept="image/png,image/webp,image/jpeg" onFile={(f) => ops.overlayFromFile(f).then(re)} />
          <Btn disabled={!ov[lay]} onClick={() => { ops.removeOverlay(); re(); }}>{t('그림 빼기')}</Btn>
        </div>
        <div className={s.small}>{t(ovNote)}</div>
        {caps.layer && <><div className={s.sub}>{t('그림 위치')}</div>
          <ChipRow items={[{ id: 'over', name: '사진 위에' }, { id: 'under', name: '사진 아래에' }]} on={(v) => v === (ov.pos === 'under' ? 'under' : 'over')} onPick={(v) => { ops.setOverlayPos(v); re(); }} /></>}
        <div className={s.btns}><Btn onClick={() => { ops.plainFrame(); re(); }}>{t('기본 장식·글자 끄기')}</Btn></div>
        <div className={s.small}>{t('템플릿을 받아 사진 칸을 투명하게 비운 PNG를 만들어 올려 주세요. 모양(세로·가로·사각형)마다 따로 넣을 수 있어요.')}</div>
      </Det>
      <Det title="색 직접 고르기" sum={fxOn ? (S.consts.FX_MODES.find((m: any) => m.id === fx.mode) || {}).name : ''}>
        <div className={s.sub}>{t('배경')}</div>
        <ChipRow items={S.consts.FX_MODES} on={(v) => fxOn && v === fx.mode} onPick={(v) => { ops.setFx({ mode: v }); re(); }} />
        <div className={s.colors}><Col label="색 1" value={fx.c1} onInput={(v) => ops.setFx({ c1: v })} /><Col label="색 2" value={fx.c2} disabled={fx.mode === 'solid'} onInput={(v) => ops.setFx({ c2: v })} /></div>
        {(fx.mode === 'grad' || fx.mode === 'stripes') && <Range label="방향" min={0} max={360} step={5} value={fx.angle} onInput={(v) => ops.setFx({ angle: v })} />}
        {['dots', 'stripes', 'check'].includes(fx.mode) && <Range label="무늬 크기" min={8} max={80} step={1} value={fx.size} onInput={(v) => ops.setFx({ size: v })} />}
        <div className={s.sub}>{t('글자와 테두리')}</div>
        <div className={s.colors}>
          <Col label="제목" value={hexOr(c.titleColor, '#ffffff')} onInput={(v) => ops.setCore('titleColor', v)} />
          <Col label="문구" value={hexOr(c.textColor, '#ffffff')} onInput={(v) => ops.setCore('textColor', v)} />
          <Col label="사진 테두리" value={hexOr(c.borderColor, '#ffffff')} onInput={(v) => ops.setCore('borderColor', v)} />
        </div>
        <div className={s.small}>{t('색을 바꾸면 배경 탭의 "직접 만든 배경"으로 바뀌어요.')}</div>
      </Det>
      {caps.slots && <Det title="사진 칸 다듬기" sum={S.consts.SLOT_KEYS.some((k: string) => c[k] != null) ? '바꿈' : ''}>
        <Range label="모서리" min={0} max={60} step={1} value={slotSet.r} onInput={(v) => ops.setSlot('slotRadius', v)} />
        <Range label="사진 간격" min={0} max={60} step={1} value={Number.isFinite(c.slotGap) ? c.slotGap : S.baseGap(c.layout)} onInput={(v) => ops.setSlot('slotGap', v)} />
        <Range label="바깥 여백" min={-50} max={60} step={1} value={Number.isFinite(c.slotMargin) ? c.slotMargin : 0} onInput={(v) => ops.setSlot('slotMargin', v)} />
        <Range label="사진 선" min={0} max={12} step={1} value={c.slotBorder ? c.slotBorder.w : 0} onInput={(v) => ops.setSlotBorder({ w: v })} />
        <div className={s.colors}><Col label="선 색" value={c.slotBorder ? c.slotBorder.c : '#ffffff'} onInput={(v) => ops.setSlotBorder({ c: v })} /></div>
        <Range label="그림자" min={0} max={100} step={5} value={Math.round((Number.isFinite(c.slotShadow) ? c.slotShadow : 0) * 100)} onInput={(v) => ops.setSlot('slotShadow', v / 100)} />
        <div className={s.btns}><Btn onClick={() => { ops.resetSlots(); re(); }}>{t('처음대로')}</Btn></div>
        <div className={s.small}>{t('간격과 여백을 바꾸면 사진 크기가 맞춰 바뀌어요. 프레임 그림을 쓴다면 템플릿을 다시 받아 주세요.')}</div>
      </Det>}
      <details className={s.det} open={openTx || undefined} onToggle={(e) => setOpenTx((e.target as HTMLDetailsElement).open)}>
        <summary>{t('글자 더 넣기')}<small>{texts.length ? t(texts.length + '개') : ''}</small></summary>
        <div className={s.in}>
          <div className={s.txtlist}>{texts.map((x, i) => <button key={x.id} type="button" className={cx(u.btn, u.secondary, u.sm, x.id === sel() && u.on)} aria-pressed={x.id === sel()} data-no-i18n=""
            onClick={() => { S.select(x.id); re(); MC.render(); }}>{(x.id === sel() ? '✓ ' : '') + (x.t.trim() || t(`글자 ${i + 1}`))}</button>)}</div>
          <div className={s.btns}><Btn disabled={texts.length >= S.consts.MAX_TEXTS} onClick={() => { ops.addText(); re(); }}>{t('+ 글자 추가')}</Btn></div>
          {cur && <div className={s.txted}>
            <input type="text" id="stTxIn" className={u.text} maxLength={40} placeholder={t('넣을 글자')} value={cur.t} data-no-i18n="" onChange={(e) => { ops.setTxt({ t: e.target.value }, true, L); re(); }} />
            <div className={s.sub}>{t('글꼴')}</div>
            <ChipRow items={(core.TITLE_FONTS || []).map((f: any) => ({ id: f.id, name: f.name }))} on={(v) => cur.font === v} onPick={(v) => setTxt({ font: v })} />
            <Range label="크기" min={8} max={120} step={1} value={Math.round(cur.size)} onInput={(v) => setTxt({ size: v })} />
            <div className={s.colors}><Col label="글자 색" value={cur.c} onInput={(v) => setTxt({ c: v })} /><Col label="외곽선 색" value={cur.o} onInput={(v) => setTxt({ o: v, ow: !cur.ow ? 2 : undefined })} /></div>
            <Range label="외곽선" min={0} max={12} step={1} value={cur.ow} onInput={(v) => setTxt({ ow: v })} />
            <Range label="가로 위치" min={0} max={100} step={1} value={Math.round(cur.x * 100)} onInput={(v) => setTxt({ x: v / 100 })} />
            <Range label="세로 위치" min={0} max={100} step={1} value={Math.round(cur.y * 100)} onInput={(v) => setTxt({ y: v / 100 })} />
            <Range label="기울기" min={-90} max={90} step={1} value={Math.round(cur.r)} onInput={(v) => setTxt({ r: v })} />
            <div className={s.btns}><Btn onClick={() => { ops.dupText(); re(); }}>{t('복제')}</Btn><Btn onClick={() => { ops.delText(); re(); }}>{t('이 글자 지우기')}</Btn></div>
          </div>}
          <div className={s.small}>{t('미리보기에서 글자를 끌어서 옮길 수도 있어요. 최대 5개까지 넣을 수 있어요.')}</div>
        </div>
      </details>
      <Det title="프레임 스티커" sum={pins ? pins + '개' : ''}>
        <div className={s.small}>{t(pins ? `고정된 스티커 ${pins}개 · 지금 붙인 스티커 ${live}개` : `고정된 스티커가 없어요. 스티커 탭에서 붙인 스티커 ${live}개를 고정할 수 있어요.`)}</div>
        <div className={s.btns}>
          <Btn disabled={!live} onClick={() => { S.pinStickers(); re(); }}>{t('붙인 스티커 고정하기')}</Btn>
          <Btn disabled={!pins} onClick={() => { S.unpinStickers(); re(); }}>{t('고정 풀기')}</Btn>
          <Btn disabled={!pins} onClick={async () => {
            if (await ask('고정한 스티커를 모두 지울까요?', '', [['yes', '지우기', 'primary'], ['no', '취소', 'secondary']]) !== 'yes') return;
            delete core.state.cfg.frameStickers; MC.render(); re(); toast(t('고정 스티커를 지웠어요'));
          }}>{t('고정 스티커 지우기')}</Btn>
        </div>
        <div className={s.small}>{t('고정한 스티커는 프레임에 함께 저장되고, 새로 찍을 때도 그대로 붙어 있어요.')}</div>
      </Det>
      <Det title="로고 넣기" sum={lg ? '넣음' : ''}>
        <div className={s.btns}>
          <FileBtn label="로고 파일 고르기" accept="image/png,image/jpeg" onFile={(f) => ops.logoFromFile(f).then(re)} />
          <Btn disabled={!lg} onClick={() => { ops.removeLogo(); re(); }}>{t('로고 빼기')}</Btn>
        </div>
        <div className={s.small}>{t('PNG나 JPG를 올려 주세요. 배경이 투명한 PNG가 가장 깔끔해요.')}</div>
        {lg && <>
          <div className={s.sub}>{t('로고 위치')}</div>
          <ChipRow items={S.consts.POS} on={(v) => lg.pos === v} onPick={(v) => { ops.setPos(v); re(); }} />
          <Range label="크기" min={30} max={100} step={5} value={Math.round(clamp(+lg.size || 0.7, 0.3, 1) * 100)} onInput={(v) => { ops.setLogo({ size: v / 100 }); re(); }} />
          <Range label="투명도" min={20} max={100} step={5} value={Math.round(clamp(+lg.opacity || 1, 0.2, 1) * 100)} onInput={(v) => { ops.setLogo({ opacity: v / 100 }); re(); }} />
          <div className={s.small}>{t(lg.pos === 'bc' ? '제목과 문구 아래, 맨 아래 작은 글씨 자리에 들어가요.' + (lay === 'strip' ? ' 세로 프레임에서는 작게 보여요.' : '')
            : lg.pos === 'tc' ? '맨 위 여백에 들어가요. 크게 하면 첫 사진에 살짝 겹쳐요.' : '제목 옆 빈 자리에 들어가서 글자를 가리지 않아요.')}</div>
        </>}
      </Det>
      <FtDialogHost />
    </section>
  );
}
function SLOT(c: any) { return { r: Number.isFinite(c.slotRadius) ? c.slotRadius : (c.border === 'round' ? 11 : 0) }; }

/** 내 프레임 — save the decorated frame, the saved list (적용 · 이름 바꾸기 · PNG 저장 · 삭제), PNG file in/out, share code. */
export function EditorMineTab() {
  const t = useT();
  const st = useEngine();
  const S = useStudio();
  const [name, setName] = useState('');
  const [code, setCode] = useState('');
  const codeRef = useRef<HTMLTextAreaElement>(null);
  if (!S) return null;
  const list: FrameRec[] = S.loadFrames(), cur = S.sig(st.cfg), lay = st.cfg.layout;
  const bill = MC.billing && MC.billing.frames;
  const save = () => { Promise.resolve(S.saveCurrent()).then(() => setName((document.getElementById('stName') as HTMLInputElement | null)?.value || '')); };
  return (
    <section className={s.tab}>
      <div className={s.ftlink}>
        <Btn onClick={() => MC.frameTab.open()}>{t('프레임 탭에서 내 프레임 고치기') + ' →'}</Btn>
        <Note>{LINK_NOTE[1]}</Note>
      </div>
      <div className={s.sec}>
        <h3>{t('내 프레임으로 저장')}</h3>
        <div className={s.save}>
          <input type="text" id="stName" className={u.text} maxLength={30} placeholder={t('프레임 이름 (예: 우리 교회 송년회)')} value={name} data-no-i18n=""
            onChange={(e) => setName(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); save(); } }} />
          <button type="button" id="stSave" className={cx(u.btn, u.primary, u.sm)} onClick={save}>{t('저장')}</button>
        </div>
        <div className={s.small}>{t('지금 꾸민 프레임(배경·장식·글자·그림·고정 스티커·로고)을 저장해요. 사진은 저장되지 않아요.')}</div>
        {bill && bill.note && <div className={s.small}>{t(bill.note() + '이에요. 저장한 프레임을 고치는 건 무료예요.')}</div>}
        <div>
          {!list.length && <div className={s.empty}>{t('아직 저장한 프레임이 없어요.')}</div>}
          {list.map((fr) => (
            <div key={fr.id} className={cx(s.row, S.sig(fr.cfg) === cur && s.rowOn)}>
              <CanvasCopy src={(() => { const c = document.createElement('canvas'); try { core.compose(c, { ...fr.cfg, layout: lay, preset: '' }, [], { scale: lay === 'strip' ? 0.08 : 0.06 }); } catch (e) { /* */ } return c; })()} />
              <div className={s.nm}><b data-no-i18n="">{fr.name}</b><small>{[t(core.ED[core.edOk(fr.cfg.edition)]?.name || ''), ...tags(fr.cfg).map((x) => t(x))].join(' · ')}</small></div>
              <div className={s.bt}>
                <Btn onClick={() => S.applyFrame(fr)}>{t('적용')}</Btn>
                <Btn onClick={() => S.renameFrame(fr.id)}>{t('이름 바꾸기')}</Btn>
                <Btn onClick={() => S.exportFrame(fr)}>{t('PNG 저장')}</Btn>
                <Btn onClick={() => S.deleteFrame(fr.id)}>{t('삭제')}</Btn>
              </div>
            </div>
          ))}
        </div>
        <div className={s.small}>{t('적용해도 모양(세로·가로·사각형)은 지금 고른 그대로예요.')}</div>
      </div>
      <div className={s.sec}>
        <h3>{t('다른 기기로 옮기기')}</h3>
        <div className={s.btns}>
          <Btn onClick={() => { if (frameFree()) S.exportFrame(null); else toast(t('새 프레임은 내 프레임에 저장한 뒤 PNG로 받을 수 있어요.')); }}>{t('PNG로 저장')}</Btn>
          <FileBtn label="PNG 불러오기" accept="image/png,.png,.json,application/json" onFile={async (f) => {
            const r = await S.importFile(f);
            if (r && r.image) MC.frameTab.openImage(r.image, r.note);
          }} />
        </div>
        <div className={s.small}>{t('저장한 PNG에는 프레임 그림·로고와 고칠 수 있는 정보가 함께 들어가요. 다시 불러오면 그대로 고칠 수 있어요.')}</div>
      </div>
      <div className={s.sec}>
        <h3>{t('공유 코드')}</h3>
        <textarea ref={codeRef} id="stCode" className={s.code} rows={3} placeholder={t('받은 공유 코드를 여기에 붙여 넣어 주세요')} spellCheck={false} autoComplete="off" value={code} onChange={(e) => setCode(e.target.value)} />
        <div className={s.btns}>
          <Btn onClick={async () => { const x = await S.copyShareCode(); if (x) setCode(x); }}>{t('지금 프레임 코드 복사')}</Btn>
          <Btn onClick={async () => { const fr = await S.loadShareCode(); if (fr) setCode(''); }}>{t('코드로 불러오기')}</Btn>
        </div>
        <div className={s.small}>{t('짧은 글자 코드로 프레임을 보내요. 그림과 로고는 코드에 들어가지 않아요.')}</div>
      </div>
    </section>
  );
}
function tags(cfg: any) { const t: string[] = []; if (cfg.overlay) t.push('그림'); if (cfg.logo) t.push('로고'); if (cfg.texts) t.push('글자 ' + cfg.texts.length); if (cfg.frameStickers) t.push('스티커 ' + cfg.frameStickers.length); return t; }
void sampleImages; void layoutOf; void F;
