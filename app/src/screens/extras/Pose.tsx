// 포즈 가이드 · 포즈 미션 (live js/pose.js). Poses (SVG), order, missions, results and the "미션 이름" photo layer are the
// live code (engine/extras/gen/pose.gen.js). Here: PoseCard (the card on the camera preview during the countdown — port
// of update()), MissionBox (editor result box), PoseOptions / MissionOptions (설정 > 촬영 cards).
import { useEffect, useRef, useState } from 'react';
import * as E from '../../engine';
import * as Cam from '../../engine/camera';
import { useT } from '../../engine/i18n';
import { useExtras } from '../../engine/extras';
import { useRoute } from '../../router';
import { toast } from '../../components/Toast';
import { commonStyles as c } from './common';
import s from './Pose.module.css';

export function PoseCard() {
  const t = useT(); const X = useExtras(); const st = E.useEngine(); const route = useRoute(); const Po = X.pose;
  const shown = useRef(''); const [anim, setAnim] = useState(0);
  const P = Po ? Po.P() : null;
  const active = !!P && (P.on || P.mission) && route === '/shoot' && String(Cam.live.count || '').trim() !== '';
  let key = '', node: { kind: 'pose' | 'mission'; n: number; icon: string; name: string; cap: string } | null = null;
  if (active && Po) {
    const n = Cam.live.shotNo || 1;
    if (P.mission) { const m = Po.missionFor(n); Po.M.rec[n - 1] = m.id; key = 'm' + n + ':' + m.id; node = { kind: 'mission', n, icon: Po.missionIcon(m), name: m.name, cap: m.cap }; }
    else { const p = Po.forShot(n); key = n + ':' + p.id; node = { kind: 'pose', n, icon: Po.svg(p.id), name: p.name, cap: p.cap }; }
  }
  useEffect(() => { if (!key) { shown.current = ''; return; } if (key !== shown.current) { shown.current = key; if (!Po.reduceMotion()) setAnim((a) => a + 1); } }, [key]);
  if (!node) return null;
  const label = node.kind === 'mission' ? t('{0}번 컷 미션', { 0: node.n }) : t('{0}번 컷 포즈', { 0: node.n });
  return (<>
    <div key={anim} className={s.card + (node.kind === 'mission' ? ' ' + s.mission : '') + (st.demo ? ' ' + s.demo : '') + (anim ? ' ' + s.in : '')} aria-hidden="true">
      <span className={s.n}>{label}</span>
      <span className={s.ic} dangerouslySetInnerHTML={{ __html: node.icon }} />
      <b>{t(node.name)}</b><small>{t(node.cap)}</small>
    </div>
    <div className="vh" aria-live="polite">{label}: {t(node.name)} {t(node.cap)}</div>
  </>);
}

/** 🎯 미션 성공 n/m — tap a cut to mark it (live renderMissionBox, in #slotEdit). */
export function MissionBox() {
  const t = useT(); const X = useExtras(); const st = E.useEngine(); const Po = X.pose;
  if (!Po || document.body.classList.contains('mc-framegen')) return null;
  const r = Po.results(); if (!(r.total > 0)) return null;
  const sel = st.selected || [];
  return (
    <div className={s.mbox} role="group" aria-labelledby="mcpMboxT">
      <div className={s.badge + (r.done === r.total ? ' ' + s.all : '')} role="status" aria-live="polite">
        <b id="mcpMboxT">{t('🎯 미션 성공 {0}/{1}', { 0: r.done, 1: r.total })}</b><span>{t(Po.cheer(r.done, r.total))}</span></div>
      <div className={s.mlist}>
        {r.ids.map((id: string | null, i: number) => {
          if (!id) return null; const m = Po.MISSIONS[id]; if (!m) return null;
          const on = Po.M.done.has(i), inPhoto = sel.includes(i);
          return <button key={i} type="button" className={s.mchip + (on ? ' ' + s.on : '') + (inPhoto ? ' ' + s.sel : '')} aria-pressed={on}
            aria-label={`${t('{0}번 컷', { 0: i + 1 })} ${t(m.name)}${inPhoto ? t(', 사진에 들어간 컷') : ''}: ${on ? t('성공') : t('아직')}`} onClick={() => Po.markDone(i)}>
            <span className={s.k}>{on ? '✓' : String(i + 1)}</span>{t(m.name)}</button>;
        })}
      </div>
      <label className={c.check}><input type="checkbox" checked={!!Po.P().stick} onChange={(e) => { Po.setSticker(e.target.checked); toast(t(e.target.checked ? '사진에 미션 이름을 넣었어요' : '사진에서 미션 이름을 뺐어요')); }} /> {t('사진에 미션 이름 넣기')}</label>
    </div>
  );
}

export function PoseOptions() {
  const t = useT(); const X = useExtras(); E.useEngine(); const Po = X.pose;
  if (!Po) return null;
  const P = Po.P(), ed = Po.poseEd(E.state.edition);
  const ids: string[] = P.order === 'random' ? Po.list(ed) : Po.SEQ[ed].concat(Po.list(ed).filter((k: string) => !Po.SEQ[ed].includes(k)));
  return (
    <div className={c.body}>
      <label className={c.check}><input type="checkbox" checked={P.on} onChange={(e) => { Po.setOn(e.target.checked); toast(t(e.target.checked ? '포즈 가이드를 켰어요. 카운트다운 동안 포즈를 알려 줘요' : '포즈 가이드를 껐어요')); }} /> {t('카운트다운 동안 포즈를 알려 줘요')}</label>
      <div className={c.small}>{t('화면 오른쪽 위에만 보이고 사진에는 들어가지 않아요.')}</div>
      <div className={c.seg} role="group" aria-label={t('포즈 순서')}>
        {[['seq', '순서대로'], ['random', '랜덤']].map(([v, n]) => <button key={v} type="button" aria-pressed={P.order === v} onClick={() => { Po.setOrder(v); toast(t(v === 'random' ? '포즈를 랜덤으로 보여 줘요' : '포즈를 순서대로 보여 줘요')); }}>{t(n)}</button>)}
      </div>
      <ul className={s.grid} role="img" aria-label={t('포즈 목록') + ': ' + ids.map((k) => t(Po.POSES[k].name)).join(', ')}>
        {ids.map((id, i) => { const p = Po.POSES[id]; return <li key={id} className={p.ed ? s.ed : ''}><span dangerouslySetInnerHTML={{ __html: Po.svg(id) }} />
          <span>{(P.order === 'seq' && i < Po.SEQ[ed].length ? (i + 1) + '. ' : '') + t(p.name).replace(/[!~]$/, '')}</span></li>; })}
      </ul>
      <div className={c.small}>{t('금색 테두리는 지금 에디션에만 있는 포즈예요.')}</div>
    </div>
  );
}
export function MissionOptions() {
  const t = useT(); const X = useExtras(); E.useEngine(); const Po = X.pose;
  if (!Po) return null;
  const P = Po.P(); const ids: string[] = Po.missions();
  return (
    <div className={c.body}>
      <label className={c.check}><input type="checkbox" checked={P.mission} onChange={(e) => { Po.setMission(e.target.checked); toast(t(e.target.checked ? '포즈 미션을 켰어요! 컷마다 미션이 나와요' : '포즈 미션을 껐어요')); }} /> {t('컷마다 무작위 미션을 내 줘요')}</label>
      <div className={c.small}>{t('카운트다운 동안 화면 오른쪽 위에 미션이 나와요. 켜 두면 포즈 가이드 대신 보여요. 꾸미기 화면에서 성공한 컷을 눌러 점수를 매겨요.')}</div>
      <ul className={s.mgrid} role="img" aria-label={t('미션 목록') + ': ' + ids.map((k) => t(Po.MISSIONS[k].name)).join(', ')}>
        {ids.map((id) => { const m = Po.MISSIONS[id]; return <li key={id} className={m.ed ? s.ed : ''}>{(m.icon && !m.pose ? m.icon + ' ' : '') + t(m.name)}</li>; })}
      </ul>
      <div className={c.small}>{t('금색 테두리는 지금 에디션에만 있는 미션이에요.')}</div>
    </div>
  );
}
