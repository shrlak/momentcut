// 설정 > 요금제 (live js/pricing.js render(box, optsNow()) in the 설정 page "요금제"): the plan table on wide screens,
// plan cards on narrow ones, the running subscription with 구독 관리, the custom-frame line and the notes.
// Buy buttons run engine/more/paywall.buy → Stripe Checkout (web, after the EU/UK waiver where needed) or the store.
// Prices, plan names and texts are the live ones (MC_CONFIG); nothing is changed here.
import { useState } from 'react';
import { useT } from '../engine/i18n';
import { useServiceChange } from '../engine/useServices';
import * as P from '../engine/more/pricing';
import { buy, isRedirecting, webSubOn, hasManage } from '../engine/more/paywall';
import s from './Pricing.module.css';

export function Pricing() {
  const t = useT(); const b = useServiceChange('billing'); const [msg, setMsg] = useState(''); const [busy, setBusy] = useState(false);
  if (!b) return <p className={s.msg}>{t('불러오는 중이에요…')}</p>;
  const ID = P.ID(); const cur = P.currency(); const R = P.rows(cur); const L = P.L;
  const native = !!(b.native && b.native()); const testMode = !!(b.testMode && b.testMode());
  const tierNow = b.tier ? b.tier() : 'free';
  const own = (tier: string) => tier !== 'free' && P.rank(tierNow) >= P.rank(tier);
  const st = b.state ? b.state() : null; const sub = st && st.sub ? st.sub : null;
  const webSub = webSubOn();
  const subTier = sub && sub.active ? ({ [ID.basic]: 'basic', [ID.pro]: 'pro' } as Record<string, string>)[sub.productId] || null : null;
  const dd = (ms: number) => { const d = new Date(ms); return `${d.getMonth() + 1}월 ${d.getDate()}일`; };
  const doBuy = async (id: string) => {
    setBusy(true); setMsg('');
    let ok = false;
    try { ok = await buy(id); } catch (e: any) { if (!(e && (e.userCancelled || String(e.code) === '1'))) setMsg((b.errText && e && e.code && !native ? b.errText(e) : '') || t(L.fail)); }
    if (!ok && isRedirecting()) { setMsg(t(L.redirect)); return; }
    setBusy(false);
    if (ok) { setMsg(t(testMode ? L.doneTest : L.done)); return; }
    if (native) setMsg((m) => m || t(L.soonMsg));
  };
  const restore = async () => { setMsg(t(L.restoring)); let ok = false; try { ok = await b.restore(); } catch (e) { ok = false; } setMsg(t(ok ? L.restored : L.nothing)); };
  const buyBtn = (tier: string) => {
    if (tier === 'free') return null;
    const id = ID[tier]; const mine = own(tier);
    // the web keeps one subscription per account: switching waits until the running one is cancelled (구독 관리)
    const blocked = !mine && P.SUB[tier] && webSub;
    const verb = P.SUB[tier] ? L.subscribe : L.buy;
    const text = mine ? (tierNow === tier ? L.own : L.incl) : blocked ? L.otherSub : testMode ? `${t(verb)} · ${t(L.test)}` : verb;
    return <button type="button" className={s.buy} data-id={id} aria-label={`${t(L.names[tier])} ${t(text)}`} disabled={busy || mine || !!blocked} onClick={() => doBuy(id)}>{t(text)}</button>;
  };
  const cell = (v: P.Cell) => (v === true ? <span className={s.yes} role="img" aria-label={t(L.yes)}>✓</span> : v === false ? <span className={s.no} role="img" aria-label={t(L.no)}>–</span> : t(String(v)));
  const left = b.frames && b.frames.left ? b.frames.left() : null;
  const subs = L.subs();
  return (
    <div className={s.pr}>
      <div className={s.head}><p>{t(L.lead)}</p></div>
      {testMode && <p className={s.test}>{t(L.testNote)}</p>}
      {((subTier && sub.until) || hasManage() || native) && <div className={s.substate}>
        {subTier && sub.until ? <p>{t(L.subState(L.names[subTier], dd(sub.until), !!sub.renews))}</p> : <p />}
        <div className={s.acts}>
          {hasManage() && <button type="button" className={s.manage} onClick={() => b.manage()}>{t(L.manage)}</button>}
          {native && b.restore && <button type="button" className={s.manage} onClick={restore}>{t(L.restore)}</button>}
        </div>
      </div>}
      {/* table (wide) */}
      <div className={s.scroll} role="region" aria-label={t(L.title)} tabIndex={0}>
        <table>
          <caption className="vh">{t(L.title)}</caption>
          <thead><tr><th scope="col">{t(L.feature)}</th>{P.TIERS.map((tier) => <th key={tier} scope="col" className={tier === 'event' ? s.best : undefined}>
            {t(L.cols[tier])}{tier === 'event' && <span className={s.badge}>{t(L.best)}</span>}<small>{t(subs[tier])}</small></th>)}</tr></thead>
          <tbody>
            {R.map((r, i) => <tr key={i} className={i === R.length - 1 ? s.price : undefined}><th scope="row">{t(r[0])}</th>
              {r.slice(1).map((v, j) => <td key={j} className={P.TIERS[j] === 'event' ? s.best : undefined}>{cell(v as P.Cell)}</td>)}</tr>)}
            <tr><th scope="row" /> {P.TIERS.map((tier) => <td key={tier} className={tier === 'event' ? s.best : undefined}>{buyBtn(tier)}</td>)}</tr>
          </tbody>
        </table>
      </div>
      {/* cards (narrow) */}
      <ul className={s.cards} aria-label={t(L.title)}>
        {P.TIERS.map((tier, j) => <li key={tier} className={s.card + (tier === 'event' ? ' ' + s.bestCard : '')}>
          <h3><span>{t(L.cols[tier])} <small>{t(subs[tier])}</small>{tier === 'event' && <span className={s.badge}>{t(L.best)}</span>}</span><b>{cell(R[R.length - 1][j + 1] as P.Cell)}</b></h3>
          <ul>{R.slice(0, -1).map((r, i) => <li key={i}><span>{t(r[0])}</span>{cell(r[j + 1] as P.Cell)}</li>)}</ul>
          {buyBtn(tier)}
        </li>)}
      </ul>
      {/* custom frame */}
      <div className={s.frame}>
        <div><b>{t(L.frameTitle)} · <span>{P.price(ID.frame, cur)}</span></b>
          <p>{t(L.frameLine(P.price(ID.frame, cur)))} {t(L.frameMore)}</p>
          {left != null && left !== Infinity && <p>{t(L.frameLeft(left))}</p>}</div>
        <button type="button" className={s.buy} data-id={ID.frame} disabled={busy} onClick={() => doBuy(ID.frame)}>{testMode ? `${t(L.buyFrame)} · ${t(L.test)}` : t(L.buyFrame)}</button>
      </div>
      <ul className={s.notes}>
        <li>{t(L.subRenew)}</li><li>{t(L.passOnce())}</li><li>{t(L.refund)}</li>
        {!native && <li>{t(L.curNote(cur))}</li>}<li>{t(L.store)}</li>{testMode && <li>{t(L.web)}</li>}
      </ul>
      <p className={s.msg} aria-live="polite">{msg}</p>
    </div>
  );
}
