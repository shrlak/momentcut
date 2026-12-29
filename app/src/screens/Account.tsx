// 내 계정 (live 설정 > 계정, js/account.js): 프로필 · Moments · 혜택 · 구매 · 판매.
// 이름 · 생일 · 연락용 이메일 are saved once (server answers 409 'locked' after that); 전화번호 any country (E.164).
import { useEffect, useMemo, useRef, useState } from 'react';
import * as A from '../engine/account';
import { useT } from '../engine/i18n';
import { MCx } from '../engine/services';
import { useUser, useServiceChange } from '../engine/useServices';
import { navigate } from '../router';
import { Page, Title } from '../components/Page';
import { Card, Field, TextInput, Segmented, Switch } from '../components/Controls';
import { Button } from '../components/Button';
import { Sheet } from '../components/Sheet';
import { toast } from '../components/Toast';
import s from './Account.module.css';

type View = 'profile' | 'wallet' | 'perks' | 'owned' | 'sales';
export function Account() {
  const t = useT(); const user = useUser(); const [view, setView] = useState<View>('profile');
  useEffect(() => { if (user && !A.isReal(user)) navigate('/login', true); }, [user]);
  if (!A.configured()) return <Page width="sm"><Title>{t('내 계정')}</Title><Card><p>{t('로그인은 준비 중이에요.')}</p></Card></Page>;
  if (!A.isReal(user)) return <Page width="sm"><Title>{t('내 계정')}</Title><Card><p>{t('로그인이 필요해요.')}</p><Button variant="primary" onClick={() => navigate('/login')}>{t('로그인')}</Button></Card></Page>;
  return (
    <Page width="md">
      <Title>{t('내 계정')}</Title>
      <Segmented label={t('내 계정')} value={view} onChange={setView} options={[
        { v: 'profile', label: t('프로필') }, { v: 'wallet', label: A.CREDIT() }, { v: 'perks', label: t('혜택') }, { v: 'owned', label: t('구매') }, { v: 'sales', label: t('판매') }]} />
      {view === 'profile' && <ProfileView />}
      {view === 'wallet' && <WalletView />}
      {view === 'perks' && <PerksView />}
      {(view === 'owned' || view === 'sales') && <Card><p className={s.calm}>🚧 {t('아직 옮기는 중')} — {view === 'owned' ? t('받은 · 산 프레임') : t('판매자 정보 · 판매 내역')}</p></Card>}
      <div className={s.foot}><Button variant="link" onClick={() => MCx().auth.signOut()}>{t('로그아웃')}</Button>
        <Button variant="link" onClick={() => MCx().auth.confirmDelete ? MCx().auth.confirmDelete() : MCx().auth.deleteAccount()}>{t('계정 삭제')}</Button></div>
    </Page>
  );
}

function ProfileView() {
  const t = useT(); const billing = useServiceChange('billing'); const wallet = useServiceChange('wallet');
  const [d, setD] = useState<A.ProfileData | null>(null); const [err, setErr] = useState(''); const [msg, setMsg] = useState('');
  const [name, setName] = useState(''); const [bday, setBday] = useState(''); const [email, setEmail] = useState('');
  const def = useMemo(() => A.defaultCountry(), []); const [iso, setIso] = useState(def); const [nat, setNat] = useState('');
  const [confirm, setConfirm] = useState<[string, string][] | null>(null); const resolver = useRef<(v: boolean) => void>();
  const [photo, setPhoto] = useState(''); const file = useRef<HTMLInputElement>(null);
  const load = (force = false) => A.loadProfile(force).then((r) => { setD(r); const sp = A.splitPhone(r.profile.phone, def); setIso(sp.iso); setNat(sp.nat); setPhoto(r.profile.photo || ''); A.birthdayCheck(toast); }).catch((e) => setErr(A.errText(e)));
  useEffect(() => { load(); }, []);
  const countries = useMemo(() => A.countries(), []);
  if (err) return <Card><p>{err}</p></Card>;
  if (!d) return <Card><p className={s.calm}>{t('불러오는 중이에요…')}</p></Card>;
  const p = d.profile, lk = p.locked || { name: !!p.name, birthday: !!p.birthday, contactEmail: !!p.contactEmail };
  const gift = (d.birthday && d.birthday.credits) || 5; const ONCE = t('한 번 저장하면 바꿀 수 없어요.');
  const st = billing && billing.state ? billing.state() : null; const ws = wallet && wallet.state ? wallet.state() : null;
  const planName = (window as any).MC_CONFIG?.ALL_FREE ? t('모든 기능 무료') : st && st.tier === 'pro' && st.lifetime ? t('프로 평생 이용') : st && st.active ? t((billing.PLAN_NAME && billing.PLAN_NAME[st.tier]) || st.tier) : t('무료');
  const ask = (items: [string, string][]) => new Promise<boolean>((r) => { resolver.current = r; setConfirm(items); });
  const save = async () => {
    const patch: Record<string, unknown> = {}, locking: [string, string][] = [];
    if (!lk.name && name.trim()) { patch.name = name; locking.push([t('이름'), name.trim()]); }
    if (!lk.birthday && bday) { patch.birthday = bday; locking.push([t('생일'), A.bdayText(bday)]); }
    if (!lk.contactEmail && email.trim()) { patch.contactEmail = email; locking.push([t('연락용 이메일'), email.trim()]); }
    const ph = A.composePhone(iso, nat); if (ph !== (p.phone || '')) patch.phone = ph;
    if (!Object.keys(patch).length) { setMsg(t('바뀐 내용이 없어요.')); return; }
    if (locking.length && !(await ask(locking))) { setMsg(''); return; }
    setMsg(t('저장하는 중이에요…'));
    try { await A.updateProfile(patch); setMsg(t('저장했어요.')); setName(''); setBday(''); setEmail(''); setD({ ...(await A.loadProfile()) }); }
    catch (e: any) { setMsg(A.errText(e)); if (e && e.code === 'locked') load(true); }
  };
  const once = (label: string, locked: boolean, shown: string, input: JSX.Element, hint?: string) => locked
    ? <div className={s.ro}><span>{label}</span><b>🔒 {shown}</b></div>
    : <Field label={label} hint={hint || ONCE}>{input}</Field>;
  return (<>
    <div className={s.sum}>
      <Card className={s.box}><small>{t('내 요금제')}</small><b>{planName}</b><Button variant="link" onClick={() => navigate('/pricing')}>{t('요금제 보기')}</Button></Card>
      {wallet && wallet.available && wallet.available() && <Card className={s.box}><small>{A.CREDIT()}</small><b>{ws && ws.balance != null ? A.fmtM(ws.balance) : t('불러오는 중이에요…')}</b></Card>}
    </div>
    <Card>
      <div className={s.top}>
        <button type="button" className={s.avBtn} onClick={() => file.current?.click()} aria-label={t('사진 바꾸기')} style={photo ? { backgroundImage: `url("${photo}")` } : undefined}>{photo ? '' : '🙂'}</button>
        <input ref={file} type="file" accept="image/*" hidden onChange={async (e) => { const f = e.target.files && e.target.files[0]; e.target.value = ''; if (!f) return; setMsg(t('사진을 올리는 중이에요…')); try { setPhoto(await A.setPhoto(f)); setMsg(t('프로필 사진을 바꿨어요.')); } catch (er) { setMsg(A.errText(er)); } }} />
        <div className={s.grow}>{once(t('이름'), lk.name, p.name, <TextInput value={name} maxLength={30} autoComplete="name" placeholder={t('이름')} onChange={(e) => setName(e.target.value)} />)}</div>
      </div>
      {photo && <Button variant="link" onClick={async () => { try { await A.setPhoto(null); setPhoto(''); setMsg(t('사진을 지웠어요.')); } catch (e) { setMsg(A.errText(e)); } }}>{t('사진 지우기')}</Button>}
      <div className={s.grid}>
        {once(t('생일 (선택)'), lk.birthday, A.bdayText(p.birthday), <TextInput type="date" value={bday} max={new Date().toISOString().slice(0, 10)} onChange={(e) => setBday(e.target.value)} />, `${ONCE} ${t('생일마다 {0}를 선물로 드려요.', { 0: A.fmtM(gift) })}`)}
        {once(t('연락용 이메일 (선택)'), lk.contactEmail, p.contactEmail, <TextInput type="email" value={email} maxLength={120} autoComplete="email" placeholder={d.login?.email || 'me@example.com'} onChange={(e) => setEmail(e.target.value)} />)}
        <Field label={t('전화번호 (선택)')} hint={t('적은 경우에만 저장해요. 문자 인증은 하지 않아요.')}>
          <div className={s.phone}>
            <span className={s.cc}><span aria-hidden="true">{A.flag(iso)} +{A.dialOf(iso)}</span>
              <select aria-label={t('국가 번호')} value={iso} onChange={(e) => setIso(e.target.value)}>{countries.map((c) => <option key={c.iso} value={c.iso}>{A.flag(c.iso)} {c.name} +{c.dial}</option>)}</select></span>
            <TextInput type="tel" inputMode="tel" maxLength={24} value={nat} placeholder={A.PHONE_HINT[iso] || ''} aria-label={t('전화번호')} onChange={(e) => setNat(e.target.value)} />
          </div>
        </Field>
      </div>
      <ConsentBox />
      <div className={s.saveRow}><Button variant="primary" onClick={save}>{t('저장')}</Button><span role="status" className={s.msg}>{msg}</span></div>
      <div className={s.links}><a href={A.pageURL('privacy.html#profile')} target="_blank" rel="noopener">{t('어떤 정보를 왜 저장하나요?')}</a>
        {(lk.name || lk.birthday || lk.contactEmail) && <a href={A.pageURL('support.html')} target="_blank" rel="noopener">{t('저장한 정보 바꾸기 문의')}</a>}</div>
    </Card>
    <Sheet open={!!confirm} onClose={() => { setConfirm(null); resolver.current?.(false); }} title={t('이대로 저장할까요?')}>
      <p className={s.calm}>{t('아래 정보는 한 번 저장하면 바꾸거나 지울 수 없어요. 바꾸려면 고객센터에 문의해야 해요.')}</p>
      <ul className={s.lk}>{(confirm || []).map(([k, v]) => <li key={k}><span>{k}</span><b>{v}</b></li>)}</ul>
      <div className={s.saveRow}><Button onClick={() => { setConfirm(null); resolver.current?.(false); }}>{t('취소')}</Button><Button variant="primary" onClick={() => { setConfirm(null); resolver.current?.(true); }}>{t('저장하기')}</Button></div>
    </Sheet>
  </>);
}
function ConsentBox() {
  const t = useT(); const [c, setC] = useState<A.Consent | null>(null); const [msg, setMsg] = useState('');
  useEffect(() => { A.loadConsent().then(setC).catch(() => setC('legacy')); }, []);
  if (!c || c === 'legacy') return null;
  const set = async (k: 'sms' | 'email', v: boolean) => { setMsg(t('저장하는 중이에요…')); try { const r = await A.saveConsent({ [k]: v }); setC(r); setMsg(t('저장했어요.')); } catch (e) { setMsg(A.errText(e)); } };
  return (
    <div className={s.cons}><small>{t('소식 받기')}</small>
      <Switch checked={!!c.sms.on} onChange={(v) => set('sms', v)}>{t('광고성 정보 문자(SMS) 수신 동의 (선택)')}</Switch>
      <Switch checked={!!c.email.on} onChange={(v) => set('email', v)}>{t('광고성 정보 이메일 수신 동의 (선택)')}</Switch>
      {msg && <span className={s.msg}>{msg}</span>}
    </div>
  );
}
function WalletView() {
  const t = useT(); const W = useServiceChange('wallet'); const st = W && W.state ? W.state() : null;
  useEffect(() => { try { W && W.refresh && W.refresh().catch(() => {}); } catch (e) { /* */ } }, []);
  if (!W || !W.available || !W.available()) return <Card><p className={s.calm}>{t('{0}는 준비 중이에요.', { 0: A.CREDIT() })}</p></Card>;
  return (
    <Card title={A.CREDIT()}>
      <b className={s.bal}>{st && st.balance != null ? A.fmtM(st.balance) : t('불러오는 중이에요…')}</b>
      <ul className={s.hist}>{((st && st.history) || []).map((x: any, i: number) => (
        <li key={i}><span>{x.memo || x.kind}</span><b className={x.amount > 0 ? s.plus : ''}>{(x.amount > 0 ? '+' : '') + (x.amount || 0).toLocaleString('ko-KR')}</b><small>{x.at ? new Date(x.at).toLocaleDateString() : ''}</small></li>))}
        {st && !(st.history || []).length && <li><span className={s.calm}>{t('아직 내역이 없어요.')}</span></li>}</ul>
    </Card>
  );
}
function PerksView() {
  const t = useT(); const [code, setCode] = useState(''); const [msg, setMsg] = useState(''); const [inv, setInv] = useState<any>(null);
  useEffect(() => { A.loadInvite().then(setInv).catch(() => setInv(null)); }, []);
  const apply = async () => { if (!code.trim()) { setMsg(t('코드를 입력해 주세요.')); return; } setMsg(t('확인하는 중이에요…')); try { const r = await A.redeemPromo(code.trim()); setCode(''); setMsg(''); toast(r && r.lifetime ? t('프로를 평생 쓸 수 있게 됐어요 ✨') : t('코드를 적용했어요')); } catch (e) { setMsg(A.promoErr(e)); } };
  return (<>
    <Card title={t('프로모 코드')}>
      <p className={s.calm}>{t('받은 코드를 적으면 바로 적용돼요. 코드 하나는 한 계정에서 한 번만 쓸 수 있어요.')}</p>
      <div className={s.code}><TextInput value={code} maxLength={32} autoCapitalize="characters" spellCheck={false} placeholder={t('코드 입력')} aria-label={t('프로모 코드')} onChange={(e) => setCode(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') apply(); }} /><Button variant="primary" onClick={apply}>{t('적용')}</Button></div>
      {msg && <p role="status" className={s.msg}>{msg}</p>}
    </Card>
    <Card title={t('친구 초대')}>
      {inv && inv.enabled === false ? <p className={s.calm}>{t('친구 초대는 준비 중이에요.')}</p> : inv && inv.code ? <>
        <p className={s.calm}>{t('친구가 내 링크로 가입하면 {0}를 드려요.', { 0: A.fmtM((inv.perInvite as number) || 5) })} ({inv.invited ?? 0}/{inv.max ?? 5}{inv.earned ? ' · +' + A.fmtM(inv.earned) : ''})</p>
        <div className={s.code}><TextInput readOnly value={A.inviteURL(inv.code)} aria-label={t('초대 링크')} /><Button onClick={() => { navigator.clipboard?.writeText(A.inviteURL(inv.code)).then(() => toast(t('링크를 복사했어요'))).catch(() => {}); }}>{t('복사')}</Button></div>
      </> : <p className={s.calm}>{t('불러오는 중이에요…')}</p>}
    </Card>
  </>);
}
