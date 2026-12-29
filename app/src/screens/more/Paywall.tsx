// The paywall (live js/billing.js openPaywall / renderStatic / renderPlans / onClick), opened by MC.requirePro(feature)
// or MC.billing.open(feature): what the feature needs, the features list, the plans with their prices, and the legal
// lines. Web: buy → Stripe Checkout (engine/more/paywall.webCheckout, the waiver first in the EU/UK); without the Worker,
// the local test purchase. App: the store. 'frame' = buy one custom frame (내 프레임 만들기).
// Also: the EU/EEA/UK withdrawal-waiver box (live askWaiver), shown before web checkout.
import { useState } from 'react';
import { useT } from '../../engine/i18n';
import { useServiceChange } from '../../engine/useServices';
import { MCx } from '../../engine/services';
import * as PW from '../../engine/more/paywall';
import { pageURL } from '../../engine/account';
import { Modal } from './parts';
import s from './Paywall.module.css';

const rank = (t: string) => Math.max(0, ['free', 'basic', 'event', 'pro'].indexOf(t));
const perMonth = (p: any, x: string) => (x && p.kind === 'sub' ? '월 ' + x : x);
const isCancel = (e: any) => !!(e && (e.userCancelled || (e.data && e.data.userCancelled) || String(e.code) === '1'));

export function Paywall({ feature }: { feature: string | null }) {
  const t = useT(); const b = useServiceChange('billing'); const [msg, setMsg] = useState(''); const [busy, setBusy] = useState(false); const [code, setCode] = useState('');
  if (!b) return null;
  const FEATURES = b.FEATURES || {}; const frameMode = feature === 'frame';
  const f = feature && FEATURES[feature];
  const need = frameMode || !f ? null : b.needTier(feature);
  const native = !!b.native(); const server = PW.serverMode(); const signed = PW.signedIn(); const testPay = PW.testPay();
  const showTest = !!(b.testMode && b.testMode());
  const lead = frameMode ? b.frames.note() + '이에요' : f ? `‘${f.name}’은(는) ${b.plansFor(f.tier)}으로 쓸 수 있어요` : '워터마크 없이, 더 많은 기능을 열어요';
  const left = b.frames.left();
  const status = frameMode ? `구매한 프레임 ${b.frames.bought()}개 · 남은 자리 ${left === Infinity ? '무제한' : left + '개'}` : PW.statusText();
  const store = 'Apple ID';
  const charge = native ? `결제는 구매 확인 시 ${store}로 청구돼요. ` : server ? '결제는 Stripe 결제 창에서 해요. ' : '';
  const subLegal = `베이직·프로 월 구독은 해지할 때까지 매달 자동으로 갱신되고 결제돼요. 구독 관리에서 언제든 해지할 수 있고, 해지해도 결제한 달 끝까지 쓸 수 있어요.${native ? ` 해지는 다음 갱신 24시간 전까지 ${store} 구독 설정에서 해요.` : ''}`;
  const legal = frameMode ? charge + '한 번 결제하면 프레임 하나를 계속 쓰고 고칠 수 있어요. 지우면 그 자리에 새 프레임을 저장할 수 있어요.'
    : charge + subLegal + ` 행사 이용권은 한 번 결제하고 구매한 때부터 ${b.PASS_DAYS}일 동안 쓸 수 있어요(자동 갱신 없음). 사용하지 않았다면 결제 후 7일 안에 전액 환불돼요.`;
  const list: any[] = frameMode ? [b.FRAME] : b.PLANS;
  const tierNow = b.tier();
  const tag = showTest ? ' · 테스트' : '';
  const enabled = native ? false : testPay || server;   // the app's store prices are not read here (the preview is web only)
  const close = () => PW.closePaywall();
  const toastDone = (pid: string, test: boolean) => MCx().toast(pid === b.PRODUCT_IDS.frame ? (test ? '프레임 1개를 저장할 수 있어요 (테스트)' : '프레임 1개를 저장할 수 있어요')
    : b.isSubscription(pid) ? (test ? '구독이 시작됐어요 (테스트) ✨' : '구독이 시작됐어요 ✨') : (test ? '이용권이 열렸어요 (테스트) ✨' : '이용권이 열렸어요 ✨'));
  const onBuy = async (pid: string) => {
    if (busy) return;
    if (!native) {
      if (server) {
        setBusy(true); setMsg(t('결제 창을 여는 중이에요…'));
        let mode: string;
        try { mode = await PW.webCheckout(pid); } catch (err) { console.warn('[billing] checkout', err && (err as any).code); setMsg(t(PW.webErr(err))); setBusy(false); return; }
        if (mode === 'redirect') { setMsg(t('Stripe 결제 창으로 이동하고 있어요…')); return; }
        setBusy(false);
        if (mode === 'cancelled') { setMsg(''); return; }
      }
      // web without the Worker / Stripe key (test mode): the local test purchase (MC.billing.buy → testPurchase)
      let ok = false; try { ok = await b.buy(pid); } catch (e) { ok = false; }
      if (ok) { setMsg(t('테스트 결제가 끝났어요. 실제로 청구되지 않았어요.')); toastDone(pid, true); if (PW.doneFor(feature)) PW.finishPaywall(); }
      return;
    }
    setBusy(true); setMsg(t('결제 창을 여는 중이에요…'));
    try { const ok = await b.buy(pid); setMsg(t(ok ? '구매가 완료됐어요. 고마워요!' : '구매를 확인하는 중이에요. 잠시 뒤 다시 열어 주세요.')); if (ok) { toastDone(pid, false); if (PW.doneFor(feature)) PW.finishPaywall(); } }
    catch (err: any) { if (isCancel(err)) setMsg(''); else setMsg(t(err && err.code === 'NO_PRODUCT' ? '이 상품은 아직 준비 중이에요.' : '결제를 마치지 못했어요. 잠시 뒤 다시 시도해 주세요.')); }
    finally { setBusy(false); }
  };
  const redeem = async () => {
    try { if (await b.redeemTestCode(code)) { setMsg(t('테스트 코드가 적용됐어요. 7일 동안 모든 기능을 쓸 수 있어요.')); setCode(''); PW.finishPaywall(); } else setMsg(t('코드가 맞지 않아요.')); }
    catch (e) { setMsg(t('이 브라우저에서는 코드를 확인할 수 없어요.')); }
  };
  const restore = async () => {
    setBusy(true); setMsg(t('구매 내역을 확인하는 중이에요…'));
    try { const ok = await b.restore(); setMsg(t(ok || b.frames.bought() ? '구매를 복원했어요.' : '복원할 구매 내역이 없어요.')); if ((ok || b.frames.bought()) && PW.doneFor(feature)) PW.finishPaywall(); }
    catch (e) { setMsg(t('결제를 마치지 못했어요. 잠시 뒤 다시 시도해 주세요.')); } finally { setBusy(false); }
  };
  const open = (u: string) => { const a = document.createElement('a'); a.href = u; a.target = '_blank'; a.rel = 'noopener'; document.body.appendChild(a); a.click(); a.remove(); };
  const codeBox = testPay ? <div className={s.tcode}><input value={code} onChange={(e) => setCode(e.target.value)} type="text" inputMode="text" autoComplete="off" autoCapitalize="characters" spellCheck={false}
    placeholder={t('테스트 코드')} aria-label={t('테스트 코드')} onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); redeem(); } }} /><button type="button" onClick={redeem}>{t('확인')}</button></div> : null;
  return (
    <Modal onClose={close} title={t(frameMode ? '내 프레임 만들기' : 'Moment Cut 요금제')} labelId="mcpwTitle" className={s.card} z={200}>
      <p className={s.lead}>{t(lead)}</p>
      {status && <div className={s.status}>{t(status)}</div>}
      {showTest && <p className={s.testnote}>{t('테스트 결제 모드예요 · 실제로 청구되지 않아요')}</p>}
      {!frameMode && <ul className={s.feats}>{Object.entries(FEATURES).map(([id, x]: any) => <li key={id} className={id === feature ? s.on : ''}>{t(x.name)}<em>{t(`${b.TIER_NAME[x.tier]}부터`)}</em><small>{t(x.desc)}</small></li>)}</ul>}
      <div className={s.plans}>{list.map((p) => {
        const short = !!(need && p.tier && rank(p.tier) < rank(need));
        const ownIt = !!(p.tier && !frameMode && rank(tierNow) >= rank(p.tier));
        const otherSub = !ownIt && p.kind === 'sub' && PW.webSubOn();
        const note = short ? `‘${FEATURES[feature as string].name}’ 없음` : ownIt ? (tierNow === p.tier ? '이용 중' : '포함돼 있어요')
          : otherSub ? '지금 구독을 해지한 뒤 바꿀 수 있어요' : p.note + (p.devices ? ` · 기기 ${p.devices}대` : '');
        const price = native ? '준비 중' : perMonth(p, b.price(p.id)) + tag;
        return <button key={p.id} type="button" className={s.plan + (need && p.tier === need ? ' ' + s.need : '')} data-id={p.id} disabled={!enabled || short || ownIt || otherSub || busy} onClick={() => onBuy(p.id)}>
          <span><b>{t(p.title)}{p.best && <span className={s.best}>{t('추천')}</span>}</b><small>{t(p.sub)}</small></span>
          <span className={s.p}>{t(price)}<small>{t(note)}</small></span></button>;
      })}</div>
      {!native && <div className={s.web}>{server ? t(signed ? '구독과 이용권은 로그인한 계정에 저장돼요.' : '구독하거나 구매하려면 먼저 로그인해 주세요. 구독과 이용권은 계정에 저장돼요.')
        : t(testPay ? '실제 결제는 App Store의 iPhone·iPad 앱에서 할 수 있어요.' : '웹 결제는 준비 중이에요. App Store의 iPhone·iPad 앱에서 구매할 수 있어요.')}{codeBox}</div>}
      <p className={s.msg} aria-live="polite">{msg}</p>
      <p className={s.legal}>{t(legal)}</p>
      <div className={s.links}>
        <button type="button" className={s.more} onClick={() => { close(); MCx().pricing.open(); }}>{t('요금제 자세히 보기')}</button>
        {native && <button type="button" onClick={restore}>{t('구매 복원')}</button>}
        {PW.hasManage() && <button type="button" onClick={() => b.manage()}>{t('구독 관리')}</button>}
        <button type="button" onClick={() => open(pageURL('terms.html'))}>{t('이용약관')}</button>
        <button type="button" onClick={() => open(pageURL('privacy.html'))}>{t('개인정보처리방침')}</button>
      </div>
    </Modal>
  );
}

/** EU/EEA/UK: one unticked box; 결제하기 only once it is ticked (Directive 2011/83/EU art. 16(m); UK CCR 2013 reg. 37). */
export function WaiverDialog({ productId, resolve }: { productId: string; resolve: (at: number | null) => void }) {
  const t = useT(); const b = MCx().billing; const [at, setAt] = useState<number | null>(null);
  const name = productId === b.PRODUCT_IDS.frame ? b.FRAME.title : (b.PLANS.find((p: any) => p.id === productId) || {}).title || '';
  return (
    <Modal onClose={() => resolve(null)} title={t('결제 전에 확인해 주세요')} labelId="mcpwWvT" className={s.wv} z={230}>
      <p className={s.lead + ' ' + s.left}>{t(`${name ? name + '은(는) ' : ''}결제하면 바로 열리는 디지털 서비스예요.`)}</p>
      <label className={s.wvbox}><input type="checkbox" checked={!!at} onChange={(e) => setAt(e.target.checked ? Date.now() : null)} />
        <span>{t('지금 바로 이용을 시작하는 데 동의하며, 이로써 14일 청약철회권을 잃는다는 것을 알아요')}</span></label>
      <div className={s.wvbtns}><button type="button" className={s.sec} onClick={() => resolve(null)}>{t('취소')}</button>
        <button type="button" className={s.pri} disabled={!at} onClick={() => { if (at) resolve(at); }}>{t('결제하기')}</button></div>
    </Modal>
  );
}
