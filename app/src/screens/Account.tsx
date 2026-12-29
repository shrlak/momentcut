// 설정 > 계정 (live js/shell.js drawAccount + js/account.js "내 정보" card + js/wallet.js renderPanel).
//  · not configured: one calm line
//  · signed out: the login buttons (each opens js/auth.js's sheet, which shows progress and errors, and signs in)
//  · signed in: who (provider mark + name) · 로그아웃 · 계정 관리 · 삭제, then 내 정보 with five views, one at a time:
//    프로필 (내 요금제 · Moments · photo + 이름 · 전화번호 · 생일 · 연락용 이메일 · 소식 받기) · Moments (잔액 · 환불할 수 있는 충전 ·
//    내역, 충전 hidden as live) · 혜택 (프로모 코드 · 친구 초대) · 구매 · 판매 (src/screens/market/OwnedSales.tsx).
// 이름 · 생일 · 연락용 이메일 are saved once (server answers 409 'locked' after that); 전화번호 any country (E.164).
import { useEffect, useMemo, useRef, useState, useSyncExternalStore } from 'react';
import * as A from '../engine/account';
import { useT } from '../engine/i18n';
import { MCx } from '../engine/services';
import { useUser, useServiceChange } from '../engine/useServices';
import { Button } from '../components/Button';
import { toast } from '../components/Toast';
import { OwnedView, SalesView } from './market/OwnedSales';
import { MCard, Calm, Row, Modal } from './more/parts';
import s from './Account.module.css';

type View = 'profile' | 'wallet' | 'perks' | 'owned' | 'sales';
const VIEWS: View[] = ['profile', 'wallet', 'perks', 'owned', 'sales'];
const viewOf = (): View => { const v = new URLSearchParams(location.hash.split('?')[1] || '').get('v') as View; return VIEWS.includes(v) ? v : 'profile'; };
const setViewURL = (v: View) => { history.replaceState(history.state, '', '#/settings/account' + (v === 'profile' ? '' : '?v=' + v)); dispatchEvent(new HashChangeEvent('hashchange')); };

/** The 계정 settings page. */
export function Account() {
  const t = useT(); const user = useUser(); const Au = MCx().auth;
  if (!A.configured() || !Au) return <MCard><Calm>{t('로그인은 준비하고 있어요. 지금은 로그인하지 않아도 모든 기능을 쓸 수 있어요.')}</Calm></MCard>;
  if (!A.isReal(user)) {
    const provs: { id: string; button: string }[] = Au.providers ? Au.providers() : [];
    return (
      <MCard>
        <p>{t('로그인하면 이 기기 갤러리가 계정별로 나뉘고, 구독과 이용권을 다른 기기에서도 쓸 수 있어요. 로그인하지 않아도 촬영은 그대로 할 수 있어요.')}</p>
        <div className={s.login}>{provs.map((p) => (
          // auth.js's own sheet shows progress and errors; signIn() opens the popup inside this same click
          <button key={p.id} type="button" className={s.pbtn + ' ' + (s['p_' + p.id] || '')} onClick={() => { Au.open(); Au.signIn(p.id); }}>
            <span className={s.pic} aria-hidden="true" dangerouslySetInnerHTML={{ __html: Au.icon ? Au.icon(p.id) : '' }} />{t(p.button)}</button>))}</div>
      </MCard>
    );
  }
  const p = (Au.providerOf && Au.providerOf(user)) || 'user';
  const lbl = (Au.providers ? Au.providers() : []).find((x: any) => x.id === p);
  return (<>
    <MCard>
      <div className={s.me}><span className={s.mav + ' ' + (s['p_' + p] || '')} aria-hidden="true" dangerouslySetInnerHTML={{ __html: Au.icon ? Au.icon(p) : '' }} />
        <span className={s.who}><b>{Au.nameOf ? Au.nameOf(user) : t('내 계정')}</b><small>{lbl ? t('{0}로 로그인했어요', { 0: t(lbl.label) }) : t('로그인했어요')}</small></span></div>
      <Row><Button onClick={() => Au.signOut()}>{t('로그아웃')}</Button><Button onClick={() => Au.open()}>{t('계정 관리 · 삭제')}</Button></Row>
    </MCard>
    <MCard><MyInfo key={user.id} /></MCard>
  </>);
}

/** 내 정보: five views, one at a time (little scrolling); ← → move between the tabs. */
function MyInfo() {
  const t = useT();
  const view = useSyncExternalStore((f) => { addEventListener('hashchange', f); return () => removeEventListener('hashchange', f); }, viewOf);
  const seg = useRef<HTMLDivElement>(null);
  const label: Record<View, string> = { profile: t('프로필'), wallet: A.CREDIT(), perks: t('혜택'), owned: t('구매'), sales: t('판매') };
  const keys = (e: React.KeyboardEvent) => {
    const d = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0; if (!d) return; e.preventDefault();
    const n = VIEWS[(VIEWS.indexOf(view) + d + VIEWS.length) % VIEWS.length]; setViewURL(n);
    setTimeout(() => seg.current?.querySelector<HTMLElement>(`[data-v="${n}"]`)?.focus(), 0);
  };
  return (
    <div className={s.mcac}>
      <h3 className={s.h}>{t('내 정보')}</h3>
      <div ref={seg} className={s.seg} role="tablist" aria-label={t('내 계정')} onKeyDown={keys}>
        {VIEWS.map((v) => <button key={v} type="button" role="tab" id={'mcacT-' + v} data-v={v} aria-controls="mcacBody" aria-selected={view === v} tabIndex={view === v ? 0 : -1} onClick={() => setViewURL(v)}>{label[v]}</button>)}
      </div>
      <div id="mcacBody" role="tabpanel" aria-labelledby={'mcacT-' + view}>
        {view === 'profile' && <ProfileView />}
        {view === 'wallet' && <WalletView />}
        {view === 'perks' && <PerksView />}
        {view === 'owned' && <OwnedView />}
        {view === 'sales' && <SalesView />}
      </div>
    </div>
  );
}

/* ---------------- 프로필 ---------------- */
function PlanSummary({ go }: { go: (v: View) => void }) {
  const t = useT(); const b = useServiceChange('billing'); const W = useServiceChange('wallet');
  let name = '무료', note = '워터마크가 작게 들어가요.';
  try {
    const st = b && b.state ? b.state() : null;
    if ((window as any).MC_CONFIG && (window as any).MC_CONFIG.ALL_FREE) { name = '모든 기능 무료'; note = '지금은 모든 기능을 무료로 써요.'; }
    else if (st && st.tier === 'pro' && st.lifetime) { name = '프로 평생 이용'; note = '프로모 코드로 열었어요. 끝나는 날이 없어요.'; }
    else if (st && st.active) {
      name = st.tier === 'free' && st.plus ? '이전 플러스 구독' : (b.PLAN_NAME && b.PLAN_NAME[st.tier]) || st.tier;
      const sub = st.sub && st.sub.active ? st.sub : null; const end = sub && sub.until ? sub.until : st.until || st.plusUntil; const d = end ? new Date(end) : null;
      note = d ? `${d.getMonth() + 1}월 ${d.getDate()}일${sub && sub.renews ? '에 자동 갱신돼요.' : '까지 쓸 수 있어요.'}` : '';
    }
  } catch (e) { /* billing not loaded */ }
  const manageOK = !!(b && b.manageAvailable && b.manageAvailable());
  const ws = W && W.state ? W.state() : null; const topup = !!(W && W.topupOn && W.topupOn());
  return (
    <div className={s.sum}>
      <div className={s.box}><h4>{t('내 요금제')}</h4>
        <div className={s.pl}><b>{t(name)}</b>{note && <span className={s.hint + ' ' + s.note}>{t(note)}</span>}</div>
        <div className={s.lrow}><button type="button" className={s.link} onClick={() => MCx().pricing.open()}>{t('요금제 보기')}</button>
          {manageOK && <button type="button" className={s.link} onClick={() => { try { b.manage(); } catch (e) { /* */ } }}>{t('구독 관리')}</button>}</div>
      </div>
      {W && W.available && W.available() && <div className={s.box}><h4>{A.CREDIT()}</h4>
        <b>{ws && ws.balance != null ? A.fmtM(ws.balance) : t('불러오는 중이에요…')}</b>
        <div className={s.lrow}><button type="button" className={s.link} onClick={() => go('wallet')}>{topup ? t('충전 · 내역') : t('{0} 내역', { 0: A.CREDIT() })}</button>
          {A.perksOn() && <button type="button" className={s.link} onClick={() => go('perks')}>{t('친구 초대')}</button>}</div>
      </div>}
    </div>
  );
}

function ProfileView() {
  const t = useT();
  const [d, setD] = useState<A.ProfileData | null>(null); const [err, setErr] = useState(''); const [msg, setMsg] = useState(''); const [busy, setBusy] = useState(false);
  const [name, setName] = useState(''); const [bday, setBday] = useState(''); const [email, setEmail] = useState('');
  const def = useMemo(() => A.defaultCountry(), []); const [iso, setIso] = useState(def); const [nat, setNat] = useState('');
  const [legacyMk, setLegacyMk] = useState<boolean | null>(null);
  const [confirm, setConfirm] = useState<[string, string][] | null>(null); const resolver = useRef<(v: boolean) => void>();
  const [photo, setPhoto] = useState(''); const file = useRef<HTMLInputElement>(null);
  const apply = (r: A.ProfileData) => { setD({ ...r }); const sp = A.splitPhone(r.profile.phone, def); setIso(sp.iso); setNat(sp.nat); setPhoto(r.profile.photo || ''); };
  const load = (force = false) => A.loadProfile(force).then((r) => { apply(r); A.birthdayCheck(toast); }).catch((e) => setErr(A.errText(e)));
  useEffect(() => { load(); }, []);
  const countries = useMemo(() => A.countries(), []);
  if (err) return <Calm>{err}</Calm>;
  if (!d) return <p className={s.calm}>{t('불러오는 중이에요…')}</p>;
  const p = d.profile, login = d.login || {}, lk = p.locked || { name: !!p.name, birthday: !!p.birthday, contactEmail: !!p.contactEmail };
  const gift = (d.birthday && d.birthday.credits) || 5; const ONCE = t('한 번 저장하면 바꿀 수 없어요.');
  const provName = (MCx().auth && MCx().auth.nameOf ? MCx().auth.nameOf(MCx().auth.user()) : '').replace(/^내 계정$/, '');
  const ask = (items: [string, string][]) => new Promise<boolean>((r) => { resolver.current = r; setConfirm(items); });
  const close = (v: boolean) => { setConfirm(null); resolver.current?.(v); };
  const save = async () => {
    const patch: Record<string, unknown> = {}, locking: [string, string][] = [];
    if (!lk.name && name.trim()) { patch.name = name; locking.push([t('이름'), name.trim()]); }
    if (!lk.birthday && bday) { patch.birthday = bday; locking.push([t('생일'), A.bdayText(bday)]); }
    if (!lk.contactEmail && email.trim()) { patch.contactEmail = email; locking.push([t('연락용 이메일'), email.trim()]); }
    const ph = A.composePhone(iso, nat); if (ph !== (p.phone || '')) patch.phone = ph;
    if (legacyMk != null && legacyMk !== !!p.marketing) patch.marketing = legacyMk;
    if (!Object.keys(patch).length) { setMsg(t('바뀐 내용이 없어요.')); return; }
    if (locking.length && !(await ask(locking))) { setMsg(''); return; }
    setBusy(true); setMsg(t('저장하는 중이에요…'));
    try { await A.updateProfile(patch); setName(''); setBday(''); setEmail(''); apply(await A.loadProfile()); setMsg(t('저장했어요.')); }
    catch (e: any) { if (e && e.code === 'locked') { try { apply(await A.loadProfile(true)); } catch (x) { /* */ } } setMsg(A.errText(e)); }
    finally { setBusy(false); }
  };
  const once = (label: string, locked: boolean, shown: string, input: JSX.Element, hint?: string) => locked
    ? <div className={s.f} role="group" aria-label={label}>{label}<div className={s.ro}>{shown}</div></div>
    : <label className={s.f}>{label}{input}<span className={s.hint}>{hint || ONCE}</span></label>;
  return (<>
    <PlanSummary go={setViewURL} />
    {/* phones: photo + name, 생일, 이메일, 전화번호 in one column; wider: (photo + name | 전화번호) and (생일 | 이메일) */}
    <div className={s.grid}>
      <div className={s.top}>
        <div className={s.avwrap}>
          <button type="button" className={s.avbtn} aria-label={t('사진 바꾸기')} title={t('사진 바꾸기')} onClick={() => file.current?.click()}>
            <span className={s.av} aria-hidden="true" style={photo ? { backgroundImage: `url("${photo}")` } : undefined}>{photo ? '' : '🙂'}</span></button>
          {photo && <button type="button" className={s.link + ' ' + s.avdel} onClick={async () => { try { await A.setPhoto(null); setPhoto(''); setMsg(t('사진을 지웠어요.')); } catch (e) { setMsg(A.errText(e)); } }}>{t('사진 지우기')}</button>}
          <input ref={file} type="file" accept="image/*" hidden onChange={async (e) => { const f = e.target.files && e.target.files[0]; e.target.value = ''; if (!f) return; setMsg(t('사진을 올리는 중이에요…')); try { setPhoto(await A.setPhoto(f)); setMsg(t('프로필 사진을 바꿨어요.')); } catch (er: any) { setMsg(er && er.code === 'too_large' && !er.status ? t('사진을 줄이지 못했어요. 다른 사진으로 해 주세요.') : A.errText(er)); } }} />
        </div>
        {once(t('이름'), lk.name, p.name, <input className={s.in} type="text" maxLength={30} autoComplete="name" value={name} placeholder={provName || t('이름')} onChange={(e) => setName(e.target.value)} />)}
      </div>
      <div className={s.f + ' ' + s.phf} role="group" aria-label={t('전화번호 (선택)')}>{t('전화번호 (선택)')}
        <div className={s.ph}>
          <span className={s.cc}><span aria-hidden="true">{A.flag(iso)} +{A.dialOf(iso)}</span>
            <select aria-label={t('국가 번호')} autoComplete="tel-country-code" value={iso} onChange={(e) => setIso(e.target.value)}>{countries.map((c) => <option key={c.iso} value={c.iso}>{A.flag(c.iso)} {c.name} +{c.dial}</option>)}</select></span>
          <input className={s.in} type="tel" inputMode="tel" maxLength={24} autoComplete="tel-national" value={nat} placeholder={A.PHONE_HINT[iso] || ''} aria-label={t('전화번호')} onChange={(e) => setNat(e.target.value)} />
        </div>
        <span className={s.hint}>{t('적은 경우에만 저장해요. 문자 인증은 하지 않아요.')}</span>
      </div>
      {once(t('생일 (선택)'), lk.birthday, A.bdayText(p.birthday), <input className={s.in} type="date" value={bday} max={new Date().toISOString().slice(0, 10)} onChange={(e) => setBday(e.target.value)} />, `${ONCE} ${t('생일마다 {0}를 선물로 드려요.', { 0: A.fmtM(gift) })}`)}
      {once(t('연락용 이메일 (선택)'), lk.contactEmail, p.contactEmail, <input className={s.in} type="email" maxLength={120} autoComplete="email" inputMode="email" value={email} placeholder={login.email || 'me@example.com'} onChange={(e) => setEmail(e.target.value)} />)}
    </div>
    <ConsentBox p={p} onLegacy={setLegacyMk} />
    <div className={s.save}>
      <Button variant="primary" className={s.saveBtn} disabled={busy} onClick={save}>{t('저장')}</Button>
      <a href={A.pageURL('privacy.html#profile')} target="_blank" rel="noopener">{t('어떤 정보를 왜 저장하나요?')}</a>
      {(lk.name || lk.birthday || lk.contactEmail) && <a href={A.pageURL('support.html')} target="_blank" rel="noopener">{t('저장한 정보 바꾸기 문의')}</a>}
    </div>
    <p className={s.msg} role="status" aria-live="polite">{msg}</p>
    {confirm && <Modal onClose={() => close(false)} title={t('이대로 저장할까요?')} labelId="mcacLkT" z={215}>
      <p className={s.calm}>{t('아래 정보는 한 번 저장하면 바꾸거나 지울 수 없어요. 바꾸려면 고객센터에 문의해야 해요.')}</p>
      <ul className={s.lk} role="list">{confirm.map(([k, v]) => <li key={k}><span>{k}</span><b>{v}</b></li>)}</ul>
      <div className={s.mrow}><Button onClick={() => close(false)}>{t('취소')}</Button><Button variant="primary" data-autofocus onClick={() => close(true)}>{t('저장하기')}</Button></div>
    </Modal>}
  </>);
}

/** 광고성 정보 수신 동의 (문자 · 이메일, both optional and off until ticked): each box saves the moment it changes. */
function ConsentBox({ p, onLegacy }: { p: A.Profile; onLegacy: (v: boolean) => void }) {
  const t = useT(); const [c, setC] = useState<A.Consent | null>(null); const [msg, setMsg] = useState(''); const [err, setErr] = useState(''); const [busy, setBusy] = useState('');
  const [legacy, setLegacy] = useState(!!p.marketing);
  useEffect(() => { A.loadConsent().then(setC).catch((e) => setErr(A.errText(e))); }, []);
  const set = async (k: 'sms' | 'email', v: boolean) => {
    setBusy(k); setMsg(t('저장하는 중이에요…'));
    try { const r = await A.saveConsent({ [k]: v }); setC(r); setMsg(A.consentResult(r)); } catch (e) { setMsg(A.errText(e)); } finally { setBusy(''); }
  };
  const TEXT = { sms: t('광고성 정보 문자(SMS) 수신 동의 (선택)'), email: t('광고성 정보 이메일 수신 동의 (선택)') };
  return (
    <div className={s.cons}><h4>{t('소식 받기')}</h4>
      {err ? <p className={s.calm}>{err}</p> : !c ? <p className={s.calm}>{t('불러오는 중이에요…')}</p>
        : c === 'legacy' ? <label className={s.check}><input type="checkbox" checked={legacy} onChange={(e) => { setLegacy(e.target.checked); onLegacy(e.target.checked); }} />
            <span>{t('이벤트·새 기능 소식 받기 (선택)')}<br /><span className={s.hint}>{p.marketingAt ? t('마지막 변경 {0}', { 0: new Date(p.marketingAt).toLocaleDateString('ko-KR') }) : t('언제든 끌 수 있어요.')}</span></span></label>
        : <>
          <div className={s.chk2}>{(['sms', 'email'] as const).map((k) => (
            <label key={k} className={s.check}><input type="checkbox" checked={!!c[k].on} disabled={busy === k} onChange={(e) => set(k, e.target.checked)} />
              <span>{TEXT[k]}{c[k].at ? <><br /><span className={s.hint}>{A.consentHint(c[k])}</span></> : null}</span></label>))}</div>
          <p className={s.calm}>{t('문자는 프로필의 전화번호로, 이메일은 연락용 이메일(없으면 로그인 이메일)로 보내요. 체크를 풀면 바로 그만 받아요.')}</p>
          {msg && <p className={s.msg} role="status" aria-live="polite">{msg}</p>}
        </>}
    </div>
  );
}

/* ---------------- Moments (js/wallet.js renderPanel; 충전 hidden while CREDITS.TOPUP is false) ---------------- */
function WalletView() {
  const t = useT(); const W = useServiceChange('wallet'); const [st, setSt] = useState<any>(null); const [mode, setMode] = useState(''); const [err, setErr] = useState(''); const [msg, setMsg] = useState('');
  const load = () => Promise.all([W.refresh(), W.packages ? W.packages().catch(() => null) : null]).then(([x, pk]: any) => { if (x) setSt(x); setMode((x && x.mode) || (pk && pk.mode) || ''); }).catch((e) => setErr(W.errText ? W.errText(e) : String(e)));
  useEffect(() => {
    if (!W || !W.available || !W.available()) return;
    load();
    // on the birthday the gift shows in the history at once (birthday-check grants it, then the panel redraws)
    A.birthdayCheck(toast).then((b) => { if (b && b.justGranted) load(); });
  }, []);
  if (!W || !W.available || !W.available()) return <Calm>{t('Moment Cut {0}는 준비 중이에요.', { 0: A.CREDIT() })}</Calm>;
  if (err) return <p className={s.calm}>{err}</p>;
  if (!st) return <p className={s.calm}>{t('불러오는 중이에요…')}</p>;
  const N = A.CREDIT(); const rows = A.refundable(st); const days = st.refundDays || 7;
  const refund = async (o: any) => {
    if (!window.confirm(t('{0} 충전을 환불할까요? {1}가 그만큼 빠져요.', { 0: A.fmtM(o.credits), 1: N }))) return;
    try { await W.refund(o.orderId); setMsg(t('환불을 요청했어요.')); load(); } catch (e) { setMsg(W.errText(e)); }
  };
  return (
    <div className={s.mcw}>
      {mode && mode !== 'live' && <div className={s.test} role="note"><span aria-hidden="true">🧪</span><span><b>{t('테스트 모드')}</b> · {t('실제 결제는 되지 않아요. {0}와 거래 기록은 테스트용이에요.', { 0: N })}</span></div>}
      <div className={s.bal}>
        <div><small>{t('내 {0}', { 0: N })}</small><b>{(st.balance || 0).toLocaleString('ko-KR')}</b></div>
        <div className={s.earn}><small>{t('판매 수익 (정산 준비 중)')}</small><b>{(st.earned || 0).toLocaleString('ko-KR')}</b></div>
      </div>
      {/* no top-up for now: Moments come from 친구 초대 (설정 > 계정 > 혜택) and buy market frames */}
      <div className={s.wrow}><p className={s.calm}>{t('친구를 초대하면 {0}를 받아요. 프레임 마켓에서 프레임을 살 때 써요.', { 0: N })}</p>
        <button type="button" className={s.link} onClick={() => setViewURL('perks')}>{t('친구 초대하기')}</button></div>
      <p className={s.msg} role="status" aria-live="polite">{msg}</p>
      {rows.length > 0 && <div className={s.orders}><h3>{t('환불할 수 있는 충전')}</h3>
        <p className={s.calm}>{t('쓰지 않은 충전은 {0}일 안에 전액 환불돼요(청약철회).', { 0: days })}</p>
        {rows.map((o) => <div key={o.orderId} className={s.wrow}><span>{A.ledgerDay(o.createdAt)} · {A.fmtM(o.credits)}{o.test ? ' (' + t('테스트') + ')' : ''}</span>
          <Button size="sm" onClick={() => refund(o)}>{t('환불 요청')}</Button></div>)}</div>}
      <h3>{t('내역')}</h3>
      <ul className={s.hist} aria-label={t('{0} 내역', { 0: N })}>
        {(st.history || []).map((x: any, i: number) => { const plus = x.amount > 0; return (
          <li key={i}>
            <span>{t(A.kindOf(x))}{x.bucket === 'earned' && <span className={s.tag}>{t('수익')}</span>}{x.test && <span className={s.tag}>{t('테스트')}</span>}</span>
            <span className={s.amt + (plus ? ' ' + s.plus : '')}>{(plus ? '+' : '') + (x.amount || 0).toLocaleString('ko-KR')}</span>
            <small>{[A.ledgerDay(x.at), A.memoShown(x)].filter(Boolean).join(' · ')}</small>
            <small className={s.amt}>{x.balanceAfter != null ? t('잔액 {0}', { 0: x.balanceAfter.toLocaleString('ko-KR') }) : ''}</small>
          </li>); })}
        {!(st.history || []).length && <li><span className={s.calm}>{t('아직 내역이 없어요.')}</span></li>}
      </ul>
      <p className={s.calm}>{t('판매 수익은 {0}와 따로 쌓여요. 출금(정산)은 아직 준비 중이에요.', { 0: N })}</p>
    </div>
  );
}

/* ---------------- 혜택: 프로모 코드 · 친구 초대 (web only) ---------------- */
function PerksView() {
  const t = useT();
  if (!A.perksOn()) return <Calm>{t('프로모 코드와 친구 초대는 웹사이트에서 쓸 수 있어요.')}</Calm>;
  return <><PromoBox /><InviteBox /></>;
}
function PromoBox() {
  const t = useT(); const b = useServiceChange('billing'); const [code, setCode] = useState(''); const [msg, setMsg] = useState(''); const [busy, setBusy] = useState(false);
  const input = useRef<HTMLInputElement>(null);
  if (b && b.lifetime && b.lifetime()) return <div className={s.box + ' ' + s.perk}><h4>{t('프로모 코드')}</h4><p className={s.ok}>{t('✨ 프로를 평생 쓰고 있어요. 끝나는 날이 없어요.')}</p></div>;
  const apply = async () => {
    if (!code.trim()) { setMsg(t('코드를 입력해 주세요.')); input.current?.focus(); return; }
    setBusy(true); setMsg(t('확인하는 중이에요…'));
    try { const r = await A.redeemPromo(code.trim()); setCode(''); setMsg(''); toast(r && r.lifetime ? t('프로를 평생 쓸 수 있게 됐어요 ✨') : t('코드를 적용했어요')); }
    catch (e) { setMsg(A.promoErr(e)); } finally { setBusy(false); }
  };
  return (
    <div className={s.box + ' ' + s.perk}><h4>{t('프로모 코드')}</h4>
      <p className={s.calm}>{t('받은 코드를 적으면 바로 적용돼요. 코드 하나는 한 계정에서 한 번만 쓸 수 있어요.')}</p>
      <div className={s.code}><input ref={input} className={s.in + ' ' + s.codeIn} value={code} maxLength={32} autoComplete="off" autoCapitalize="characters" spellCheck={false} placeholder={t('코드 입력')} aria-label={t('프로모 코드')}
        onChange={(e) => setCode(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); apply(); } }} /><Button variant="primary" disabled={busy} onClick={apply}>{t('적용')}</Button></div>
      <p className={s.msg} role="status" aria-live="polite">{msg}</p>
    </div>
  );
}
function InviteBox() {
  const t = useT(); const [r, setR] = useState<any>(undefined); const [err, setErr] = useState(''); const [msg, setMsg] = useState(''); const link = useRef<HTMLInputElement>(null);
  useEffect(() => { A.loadInvite().then(setR).catch((e: any) => { setR(null); setErr(e && (e.code === 'not_found' || e.status === 404) ? t('친구 초대는 준비 중이에요.') : A.errText(e)); }); }, []);
  const INV = ((window as any).MC_CONFIG && (window as any).MC_CONFIG.INVITES) || { CREDITS_PER_FRIEND: 500, MAX_FRIENDS: 5 };
  const body = () => {
    if (r === undefined) return <p className={s.calm}>{t('불러오는 중이에요…')}</p>;
    if (err) return <p className={s.calm}>{err}</p>;
    if (!r || !r.enabled || !r.code) return <p className={s.calm}>{t('친구 초대는 준비 중이에요.')}</p>;
    const max = r.max || INV.MAX_FRIENDS || 5, per = r.perInvite != null ? r.perInvite : INV.CREDITS_PER_FRIEND, n = Math.min(r.invited || 0, max);
    const url = A.inviteURL(r.code);
    const copy = async () => { try { await navigator.clipboard.writeText(url); setMsg(t('링크를 복사했어요.')); } catch (e) { try { link.current?.focus(); link.current?.select(); } catch (x) { /* */ } setMsg(t('복사하지 못했어요. 링크를 길게 눌러 복사해 주세요.')); } };
    const share = async () => {
      const text = t('Moment Cut으로 같이 네컷 찍어요! 이 링크로 가입하면 {0}를 받아요.', { 0: A.fmtM(per) });
      try { await navigator.share({ title: 'Moment Cut', text, url }); } catch (e: any) { if (!(e && e.name === 'AbortError')) copy(); }
    };
    return (<>
      <p className={s.calm}>{t('친구가 내 링크로 처음 가입하면 친구와 나 모두 {0}를 받아요. 최대 {1}명까지예요.', { 0: A.fmtM(per), 1: max })}</p>
      <div className={s.count}><span className={s.dots} aria-hidden="true">{Array.from({ length: max }, (_, i) => <i key={i} className={i < n ? s.on : ''} />)}</span>
        <b>{t('{0}/{1}명 초대함', { 0: n, 1: max })}</b><span className={s.hint}>{t('받은 {0}', { 0: A.fmtM(r.earned || 0) })}</span></div>
      {n >= max ? <p className={s.ok}>{t('{0}명을 모두 초대했어요. 고마워요!', { 0: max })}</p>
        : <div className={s.code}><input ref={link} className={s.in + ' ' + s.ro2} type="text" readOnly value={url} aria-label={t('내 초대 링크')} onFocus={(e) => { try { e.target.select(); } catch (x) { /* */ } }} />
          <Button onClick={copy}>{t('링크 복사')}</Button>{typeof navigator !== 'undefined' && (navigator as any).share && <Button onClick={share}>{t('공유하기')}</Button>}</div>}
      <p className={s.hint}>{t('새로 가입한 계정만, 한 계정은 한 번만 세요. {0}는 프레임 마켓에서 프레임을 살 때 써요.', { 0: A.CREDIT() })}</p>
      <p className={s.msg} role="status" aria-live="polite">{msg}</p>
    </>);
  };
  return <div className={s.box + ' ' + s.perk}><h4>{t('친구 초대')}</h4>{body()}</div>;
}

/** The 소식 받기 sheet once after the first sign-in (js/account.js askConsent): both boxes unticked, 건너뛰기 always there. */
export function ConsentSheet({ onDone }: { onDone: (v: boolean) => void }) {
  const t = useT(); const [sms, setSms] = useState(false); const [email, setEmail] = useState(false); const [msg, setMsg] = useState(''); const [busy, setBusy] = useState(false);
  const save = async () => {
    setBusy(true); setMsg(t('저장하는 중이에요…'));
    try { const r = await A.saveConsent({ sms, email }); toast(A.consentResult(r)); onDone(true); } catch (e) { setBusy(false); setMsg(A.errText(e)); }
  };
  return (
    <Modal onClose={() => onDone(false)} title={t('소식 받기 (선택)')} labelId="mcacCsT" z={215} className={s.cs}>
      <p className={s.calm}>{t('Moment Cut의 새 에디션·이벤트·혜택 소식을 받을지 골라 주세요. 고르지 않아도 모든 기능을 그대로 써요.')}</p>
      <label className={s.check}><input type="checkbox" checked={sms} onChange={(e) => setSms(e.target.checked)} /><span>{t('광고성 정보 문자(SMS) 수신 동의 (선택)')}</span></label>
      <label className={s.check}><input type="checkbox" checked={email} onChange={(e) => setEmail(e.target.checked)} /><span>{t('광고성 정보 이메일 수신 동의 (선택)')}</span></label>
      <p className={s.hint}>{t('언제든 설정 > 계정 > 프로필에서 바꿀 수 있어요.')}</p>
      <p className={s.msg} role="status" aria-live="polite">{msg}</p>
      <div className={s.mrow}><Button onClick={() => onDone(false)}>{t('건너뛰기')}</Button><Button variant="primary" disabled={busy} onClick={save}>{t('저장')}</Button></div>
    </Modal>
  );
}
