// 요금제 / paywall: plans and prices from js/config.js + js/billing.js (MC.billing.PLANS, price, buy). Prices are not changed here.
import { useT } from '../engine/i18n';
import { useServiceChange, useUser } from '../engine/useServices';
import { isReal } from '../engine/account';
import { navigate } from '../router';
import { Page, Title } from '../components/Page';
import { Card } from '../components/Controls';
import { Button } from '../components/Button';
import { toast } from '../components/Toast';
import s from './Pricing.module.css';

export function Pricing() {
  const t = useT(); const B = useServiceChange('billing'); const user = useUser();
  if (!B) return <Page width="md"><Title>{t('요금제')}</Title><Card><p>{t('불러오는 중이에요…')}</p></Card></Page>;
  const st = B.state ? B.state() : null; const cfg = (window as any).MC_CONFIG || {}; const feats = cfg.FEATURES || {};
  const tierRank = ['free', 'basic', 'event', 'pro'];
  const buy = async (id: string) => {
    if (!B.native() && B.server && B.server.on && B.server.on() && !isReal(user)) { toast(t('로그인이 필요해요.')); navigate('/login'); return; }
    try { const ok = await B.buy(id); if (ok) toast(t('결제가 끝났어요')); } catch (e: any) { toast(B.errText ? B.errText(e) : t('결제하지 못했어요')); }
  };
  return (
    <Page width="lg">
      <Title sub={t('촬영과 꾸미기는 언제나 무료예요. 매일 쓰면 월 구독을, 행사 하루에는 7일 이용권을 골라요.')}>{t('요금제')}</Title>
      {st && st.active && <p className={s.now}>{t('지금 플랜')}: <b>{t((B.PLAN_NAME && B.PLAN_NAME[st.tier]) || st.tier)}</b></p>}
      <div className={s.plans}>
        {(B.PLANS || []).map((p: any) => (
          <Card key={p.id} className={s.plan + (p.best ? ' ' + s.best : '')}>
            {p.best && <span className={s.badge}>{t('추천')}</span>}
            <h3>{t(p.title)}</h3>
            <b className={s.price}>{B.price(p.id)}</b>
            <p className={s.sub}>{t(p.sub)}</p>
            <ul className={s.feats}>{Object.entries(feats).filter(([, f]: any) => tierRank.indexOf(f.tier) <= tierRank.indexOf(p.tier)).map(([k, f]: any) => <li key={k}>✓ {t(f.name)}</li>)}</ul>
            <small className={s.note}>{t(p.note)} · {t('기기 {0}대', { 0: p.devices })}</small>
            <Button variant={p.best ? 'primary' : 'secondary'} block disabled={!!(st && st.tier === p.tier && st.active)} onClick={() => buy(p.id)}>
              {st && st.tier === p.tier && st.active ? t('사용 중') : p.kind === 'sub' ? t('구독하기') : t('구매하기')}</Button>
          </Card>
        ))}
      </div>
      {B.FRAME && <p className={s.frame}>{t(B.FRAME.title)} · {B.price(B.FRAME.id)} — {t(B.FRAME.sub)}</p>}
      {B.manageAvailable && B.manageAvailable() && <Button variant="link" onClick={() => B.manage()}>{t('구독 관리')}</Button>}
    </Page>
  );
}
