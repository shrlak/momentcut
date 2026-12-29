// The built-in 설정 pages that live in js/shell.js itself: 저장 (기본 저장 형식), 소리, 언어 (js/i18n.js), 데이터, 정보,
// and 촬영 옵션 (no row; the camera opens it). 계정 = screens/Account.tsx, 요금제 = screens/Pricing.tsx; 사진 속 메시지,
// 선물 링크, 타임캡슐 = their own files next to this one.
import { useEffect, useState } from 'react';
import * as E from '../../../engine';
import { useT, lang, setLang } from '../../../engine/i18n';
import { useServiceChange } from '../../../engine/useServices';
import { MCx } from '../../../engine/services';
import { saveFormat, setSaveFormat } from '../../../engine/more/compat';
import { confirmBox } from '../../../engine/more/ui';
import { settingsChanged } from '../../../engine/more/settings';
import { pageURL } from '../../../engine/account';
import { navigate } from '../../../router';
import { StripCanvas } from '../../../components/StripCanvas';
import { toast } from '../../../components/Toast';
import { MCard, KV, Row, Hint, Lead } from '../parts';
import { ShootOptionCards } from '../../extras/ShootOptions';
import s from './Panes.module.css';

export const fmtBytes = (n: number) => (n >= 1e9 ? (n / 1e9).toFixed(1) + 'GB' : n >= 1e6 ? Math.round(n / 1e6) + 'MB' : Math.max(1, Math.round(n / 1e3)) + 'KB');

/** a segmented choice that looks like the live .seg */
export function Seg<V extends string | number>({ items, value, onPick, label }: { items: [V, string][]; value: V; onPick: (v: V) => void; label: string }) {
  const t = useT();
  return <div className={s.seg} role="group" aria-label={t(label)}>{items.map(([v, x]) => <button key={String(v)} type="button" data-v={v} aria-pressed={v === value} className={v === value ? s.on : ''} onClick={() => onPick(v)}>{t(x)}</button>)}</div>;
}

export function SavePane() {
  const t = useT(); const [f, setF] = useState(saveFormat());
  return <MCard title={t('기본 저장 형식')}>
    <p>{t('꾸미기 화면의 큰 저장 버튼이 이 형식으로 저장해요.')}</p>
    <Seg label="기본 저장 형식" items={[['png', 'PNG (선명하게)'], ['jpg', 'JPG (가볍게)']]} value={f} onPick={(v) => { setSaveFormat(v); setF(v); toast(t(v === 'jpg' ? '이제 JPG로 저장해요' : '이제 PNG로 저장해요')); }} />
  </MCard>;
}

export function SoundPane() {
  const t = useT(); const st = E.useEngine();
  return <MCard title={t('카운트다운')}>
    <label className={s.check}><input type="checkbox" checked={!!st.sound} onChange={(e) => { E.state.sound = e.target.checked; E.savePrefs(); E.bump(); settingsChanged(); }} /> {t('카운트다운 소리')}</label>
    <p>{t('배경 음악은 촬영 분위기를 위해 늘 함께 나와요.')}</p>
  </MCard>;
}

export function LangPane() {
  const t = useT(); const L = lang();
  return <MCard>
    <div className={s.lseg} role="group" aria-label="Language · 언어">
      <button type="button" lang="ko" aria-pressed={L === 'ko'} onClick={() => { setLang('ko'); settingsChanged(); }}>한국어</button>
      <button type="button" lang="en" aria-pressed={L === 'en'} onClick={() => { setLang('en'); settingsChanged(); }}>English</button>
    </div>
    <p className={s.note}>{t('사진에 직접 적은 글자는 바뀌지 않아요.')}</p>
  </MCard>;
}

/** 데이터: gallery photos on this device (all accounts), saved frames, storage used; 오래 보관 · 갤러리 모두 지우기 · 저장한 프레임 지우기 */
export function DataPane() {
  const t = useT(); const lib = useServiceChange('library'); const [d, setD] = useState<{ n: number; frames: number; usage: number; quota: number; kept: boolean } | null>(null);
  const studio = () => (MCx() as any)._studio;
  const load = async () => {
    const L = lib; const n = L && L.available ? await L.count({ all: true }) : 0;
    const frames = studio() && studio().count ? studio().count() : 0;
    const est = L ? await L.estimate() : { usage: 0, quota: 0 }; const kept = L ? await L.persisted() : false;
    setD({ n, frames, usage: est.usage, quota: est.quota, kept });
  };
  useEffect(() => { load().catch(() => setD({ n: 0, frames: 0, usage: 0, quota: 0, kept: false })); }, [lib]);
  if (!d) return <MCard><p>{t('불러오는 중이에요…')}</p></MCard>;
  return <MCard>
    <KV k={t('갤러리 사진 (이 기기)')}>{t('{0}장', { 0: d.n })}</KV>
    <KV k={t('저장한 프레임')}>{t('{0}개', { 0: d.frames })}</KV>
    {d.quota > 0 && <KV k={t('쓰는 공간')}>{`${fmtBytes(d.usage)} / ${t('약')} ${fmtBytes(d.quota)}`}</KV>}
    <Row className={s.mt}>
      {lib && lib.available && !d.kept && navigator.storage && (navigator.storage as any).persist && <button type="button" className={s.sec} onClick={async () => { const ok = await lib.persist(); toast(t(ok ? '이 기기가 사진을 지우지 않고 보관해요' : '브라우저가 요청을 받아 주지 않았어요')); load(); }}>{t('오래 보관 요청하기')}</button>}
      <button type="button" className={s.sec + ' ' + s.danger} disabled={!d.n} onClick={async () => {
        if (!(await confirmBox(t('갤러리 사진 {0}장을 모두 지울까요?', { 0: d.n }), t('이 기기에 보관된 모든 계정의 갤러리 사진을 지워요. 되돌릴 수 없어요. 사진첩에 저장한 사진은 그대로 남아요.'), t('모두 지우기'), true))) return;
        await lib.clear({ all: true }); toast(t('갤러리를 비웠어요')); load();
      }}>{t('갤러리 모두 지우기')}</button>
      <button type="button" className={s.sec + ' ' + s.danger} disabled={!d.frames} onClick={async () => {
        if (!(await confirmBox(t('저장한 프레임 {0}개를 지울까요?', { 0: d.frames }), t('내 프레임 목록과 프레임 그림을 지워요. 지금 쓰고 있는 프레임은 그대로예요.'), t('지우기'), true))) return;
        const r = studio().clearFrames(); if (r !== false) toast(t('저장한 프레임을 지웠어요')); load();
      }}>{t('저장한 프레임 지우기')}</button>
    </Row>
    {d.kept && <Hint>{t('이 기기가 갤러리를 지우지 않고 보관하도록 설정돼 있어요.')}</Hint>}
  </MCard>;
}
/** the 데이터 row's value: "사진 N장" (counts every account on this device) */
let dataCount: number | null = null;
export function dataValue() {
  const L = MCx().library;
  if (L && L.available && L.count) L.count({ all: true }).then((n: number) => { if (n !== dataCount) { dataCount = n; settingsChanged(); } }).catch(() => {});
  return dataCount == null ? '' : `사진 ${dataCount}장`;
}

export function InfoPane() {
  const t = useT(); const C = (window as any).MC_CONFIG || {}; const ver = C.APP_VERSION || C.version || '';
  return <MCard>
    <KV k={t('버전')}>{ver ? ver + (C.BUILD ? ` (${C.BUILD})` : '') : '—'}</KV>
    <div className={s.links}>
      <a href={pageURL('about.html')} target="_blank" rel="noopener">{t('Moment Cut 소개')}</a>
      <a href={pageURL('photos.html')} target="_blank" rel="noopener">{t('내 사진 (웹 페이지)')}</a>
      <a href={pageURL('privacy.html')} target="_blank" rel="noopener">{t('개인정보처리방침')}</a>
      <a href={pageURL('terms.html')} target="_blank" rel="noopener">{t('이용약관')}</a>
      <a href={pageURL('support.html')} target="_blank" rel="noopener">{t('고객 지원')}</a>
    </div>
  </MCard>;
}

/** 촬영 옵션 (no row in the list; the camera's "⚙︎ 촬영 옵션" opens it): timer, filter, mirror, guide, sound, photos, shape, theme. */
export function ShootPane() {
  const t = useT(); const st = E.useEngine();
  const fromCam = new URLSearchParams(location.hash.split('?')[1] || '').get('from') === 'cam';
  const nP = E.photoCount(), nS = E.shotCount();
  const set = (k: 'mirror' | 'guide' | 'sound', v: boolean) => { E.state[k] = v; E.savePrefs(); E.bump(); };
  const lays: [string, string][] = (E.layoutsFor(nP) as any[]).map((l) => [l.id, l.name]);
  const presets = (E.PRESETS as any[]).filter((p) => !p.ed || p.ed === st.edition);
  const P = presets.find((p) => p.id === st.cfg.preset);
  const go = () => { if (fromCam) navigate('/shoot'); else navigate('/frame'); };
  return <>
    <Lead>{t('여기서 바꾸면 카메라 화면에도 똑같이 바뀌어요.')}</Lead>
    <div className={s.opts}>
      <div className={s.prev}><StripCanvas cfg={st.cfg} scale={st.cfg.layout === 'strip' ? 0.45 : 0.32} bgImg={st.bgImg} label={t('지금 고른 프레임 미리 보기')} deps={[st.cfg]} />
        <div className={s.small}>{[E.edName(st.edition), E.layoutName(st.cfg.layout), P ? P.name : '내가 꾸민 프레임'].map((x) => t(String(x))).join(' · ')}</div></div>
      <div>
        <MCard title={t('타이머')}><Seg label="타이머" items={[[0, '수동'], [3, '3초'], [5, '5초'], [10, '10초']]} value={st.timer} onPick={(v) => { E.state.timer = v; E.savePrefs(); E.bump(); }} />
          <div className={s.small}>{st.timer === 0 ? t('수동: 화면을 누르거나 Space를 누를 때마다 한 장씩 찍어요.') : t('{0}초마다 한 장씩, {1}장을 이어서 찍어요.', { 0: st.timer, 1: nS })}</div></MCard>
        <MCard title={t('미리 보는 필터')}><Seg label="미리 보는 필터" items={(E.FILTERS as any[]).map((f) => [f.id, f.name] as [string, string])} value={st.cfg.filter} onPick={(v) => E.setFilter(v)} />
          <div className={s.small}>{t('촬영 화면과 완성 사진에 같은 필터가 들어가요.')}</div></MCard>
        <MCard title={t('카메라')}>
          <label className={s.check}><input type="checkbox" checked={!!st.mirror} onChange={(e) => set('mirror', e.target.checked)} /> {t('거울처럼 좌우반전')}</label>
          <label className={s.check}><input type="checkbox" checked={!!st.guide} onChange={(e) => set('guide', e.target.checked)} /> {t('구도 안내선')}</label>
          <label className={s.check}><input type="checkbox" checked={!!st.sound} onChange={(e) => set('sound', e.target.checked)} /> {t('카운트다운 소리')}</label>
        </MCard>
        {/* MC.shell.addShootOption cards (src/screens/extras: 움직이는 네컷, 포즈 가이드, 동작 셔터, 반려동물 …), after 카메라 as live */}
        <ShootOptionCards />
        {(E.PHOTO_COUNTS as number[]).length > 0 && <MCard title={t('사진 수')}><Seg label="사진 수" items={(E.PHOTO_COUNTS as number[]).map((n) => [n, n + '컷'] as [number, string])} value={nP} onPick={(n) => toast(E.pickCount(n, 'pre'))} />
          <div className={s.small}>{nP === 4 ? t('{0}장을 찍고 마음에 드는 4장을 골라요.', { 0: nS }) : t('{0}장을 찍고 {1}장을 골라요. 사람이 많은 모임에 좋아요.', { 0: nS, 1: nP })}</div></MCard>}
        <MCard title={t('기본 모양')}><Seg label="기본 모양" items={lays} value={st.cfg.layout} onPick={(v) => toast(E.pickLayout(v, 'pre'))} /></MCard>
        <MCard title={t('기본 프레임 테마')}><div className={s.tiles}>{presets.map((p) => <button key={p.id} type="button" aria-pressed={p.id === st.cfg.preset} className={p.id === st.cfg.preset ? s.on : ''} aria-label={t('프레임 테마 {0}', { 0: t(p.name) })} onClick={() => E.applyPreset(p.id)}>
          <StripCanvas cfg={{ ...E.cfgFromPreset(p.id), layout: st.cfg.layout, message: '', dateOn: false, brandOn: false }} scale={st.cfg.layout === 'strip' ? 0.1 : 0.07} deps={[st.cfg.layout, st.edition]} />{t(p.name)}</button>)}</div>
          <div className={s.small}>{t('촬영 전 프레임 화면과 꾸미기 화면에서도 바꿀 수 있어요.')}</div></MCard>
        <button type="button" className={s.go} onClick={go}>{t(fromCam ? '📸 카메라로 돌아가기' : '📸 이 설정으로 촬영하기')}</button>
      </div>
    </div>
  </>;
}

/** 행사 모드 (live drawEvent): what it does, its state, and the buttons that open MC.event's own setup (together area). */
export function EventPane() {
  const t = useT(); E.useEngine(); useServiceChange('billing');
  const MC = MCx(); const ev = MC.event;
  if (!ev || typeof ev.open !== 'function') return <MCard><p>{t('이 버전에서는 행사 모드를 쓸 수 없어요.')}</p></MCard>;
  let o: any = { on: false }; try { o = ev.options ? ev.options() : { on: ev.isOn() }; } catch (e) { /* */ }
  return <MCard>
    <p className={s.p}>{t('손님이 쓰는 동안 메뉴를 숨기고, 다 찍으면 처음 화면으로 돌아가요. 끌 때는 관리자 PIN이 필요해요.')}</p>
    <KV k={t('상태')}><span className={o.on ? s.onTxt : ''}>{t(o.on ? '켜져 있어요' : '꺼져 있어요')}</span></KV>
    <KV k={t('아무도 안 쓰면 처음으로')}>{t((o.idle || 60) + '초')}</KV>
    <KV k={t('프레임 고정')}>{t(o.lock ? '고정해요' : '손님이 골라요')}</KV>
    <Row className={s.mt}>
      <button type="button" className={s.primary} onClick={() => ev.open()}>{t('🔒 행사 모드 켜기')}</button>
      {MC.gallery && MC.gallery.open && <button type="button" className={s.secondary} onClick={() => MC.gallery.open()}>{t('📲 손님 폰으로 찍기')}</button>}
    </Row>
    <p className={s.small}>{t('PIN, 시간, 프레임 고정은 켤 때 나오는 창에서 정해요. 행사 맞춤 프레임과 행사 앨범은 함께 탭에 있어요.')}</p>
  </MCard>;
}
/** 행사 모드 row value (live eventOn) */
export function eventOn() { try { const MC = MCx(); return !!(MC.event && MC.event.isOn && MC.event.isOn()) || document.body.classList.contains('mc-event'); } catch (e) { return false; } }
