// 내 프레임 grid (js/frametab.js renderGrid): saved frames drawn with sample photos, new from the current theme or blank,
// PNG / share-code import, an unsaved-draft banner, per-frame 고치기 · 이 프레임으로 찍기 · ⋯ menu.
import { useEffect, useState } from 'react';
import { useT } from '../../engine/i18n';
import { state } from '../../engine/store';
import { useStudio, sampleImages, frameHint, frameTags, onBilling, reduceMotion, type FrameRec } from '../../engine/frames/studio';
import * as F from '../../engine/frames/session';
import { LayControls } from './LayControls';
import { Btn, DrawCanvas, FileBtn, Menu, Note, cx, uiStyles as u } from './ui';
import s from './MyFrames.module.css';

export const IMPORT_ACCEPT = 'image/png,.png,image/jpeg,image/webp,.json,application/json';

function Card({ fr, inUse, lay, flash }: { fr: FrameRec; inUse: boolean; lay: string; flash: boolean }) {
  const t = useT();
  const S = useStudio()!;
  const sc = lay === 'strip' || lay === 'wide' || lay === 'grid6w' ? 0.2 : lay === 'grid6' ? 0.24 : 0.3;
  return (
    <li className={cx(s.card, inUse && s.on, flash && s.flash)} data-id={fr.id} ref={(el) => { if (el && flash) { try { el.scrollIntoView({ block: 'nearest', behavior: reduceMotion() ? 'auto' : 'smooth' }); } catch (e) { /* */ } } }}>
      <button type="button" className={s.thumb} aria-label={t(fr.name + ' 고치기')} onClick={() => F.open(fr.id)}>
        <DrawCanvas dep={fr.id + fr.at + lay + S.count()} draw={(c) => S.renderPreview(c, fr.cfg, { scale: sc, layout: lay, images: sampleImages() })} />
      </button>
      <div className={s.meta}>
        <b data-no-i18n="">{fr.name}</b>
        <small>{t(frameTags(fr).join(' · '))}</small>
        {inUse && <span className={s.badge}>{t('다음 촬영에 쓰는 중')}</span>}
      </div>
      <div className={s.acts}>
        <Btn onClick={() => F.open(fr.id)}>{t('고치기')}</Btn>
        <Btn kind="primary" className={s.shoot} onClick={() => F.shootWith(fr)}>{t('이 프레임으로 찍기')}</Btn>
        <Menu label={t(fr.name + ' 더 보기')} btnClass={s.more} className={s.moreBox} menuClass={s.menu} items={[
          ['이름 바꾸기', () => F.renameFrame(fr)],
          ['복제', () => F.duplicateFrame(fr)],
          ['PNG로 저장', () => S.exportFrame(fr)],
          ['공유 코드 복사', () => S.copyShareCode(fr)],
          ['지우기', () => F.deleteFrame(fr), true],
        ]}>⋯</Menu>
      </div>
    </li>
  );
}

export function MyFrames() {
  const t = useT();
  const S = useStudio();
  F.useFT();
  const [, setN] = useState(0);
  useEffect(() => onBilling(() => setN((x) => x + 1)), []);
  if (!S) return <p className={s.loading}>{t('불러오는 중이에요…')}</p>;
  const list: FrameRec[] = S.loadFrames(), live = S.sig(state.cfg);
  const lay = F.getGridLay();
  const E = F.session();
  const draft = E ? { id: E.id, name: E.name || E.defName || '', cfg: E.cfg, baseSig: E.baseSig, baseName: E.baseName, baseOv: E.baseOv, hold: [...E.hold] } : F.readDraft();
  const hint = frameHint();
  return (
    <div className={s.gridv}>
      <div className={s.ghead}>
        <div className={s.gtitle}>
          <h2 id="ftTitle">{t('내 프레임')}</h2>
          <p>{t('{0}/{1}개 · 만든 프레임을 고치거나 바로 찍어요 · 저장한 PNG를 끌어 놓으면 다시 고칠 수 있어요', { 0: list.length, 1: S.consts.MAX })}</p>
          {hint && <p className={s.pricehint}>{t(hint)}</p>}
        </div>
        <div className={s.gact}>
          <LayControls value={lay} onPick={F.setGridLay} label="미리보기" />
          <FileBtn label="PNG 불러오기" accept={IMPORT_ACCEPT} onFile={(f) => F.importAny(f)} />
          <Btn onClick={() => F.importCode()}>{t('공유 코드')}</Btn>
        </div>
      </div>
      {draft && (
        <div className={s.draft} role="status">
          <span>{t(`저장하지 않은 프레임 "${draft.name || '새 프레임'}"이 있어요.`)}</span>
          <Btn kind="primary" onClick={() => { if (E) F.open(); else F.resumeDraft(draft); }}>{t('이어서 고치기')}</Btn>
          <Btn onClick={() => { if (E) F.leave(); else F.discardDraft(draft); }}>{t('버리기')}</Btn>
        </div>
      )}
      <ul className={s.cards} aria-labelledby="ftTitle">
        <li className={s.newCol}>
          <button type="button" className={s.newbtn} onClick={() => F.open('new')}><b>{t('+ 지금 테마로 만들기')}</b><small>{t('다음 촬영에 쓰는 프레임에서 시작해요')}</small></button>
          <button type="button" className={cx(s.newbtn, s.alt)} onClick={() => F.open('blank')}><b>{t('□ 빈 프레임에서 시작')}</b><small>{t('장식 없이 처음부터 만들어요')}</small></button>
        </li>
        {list.map((fr) => <Card key={fr.id} fr={fr} inUse={S.sig(fr.cfg) === live} lay={lay} flash={F.flashed() === fr.id} />)}
      </ul>
      {!list.length && <Note className={s.empty}>아직 저장한 프레임이 없어요. 위에서 새 프레임을 만들어 보세요.</Note>}
    </div>
  );
}
void u;
