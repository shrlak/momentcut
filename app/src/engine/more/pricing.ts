// 요금제 table data — a port of js/pricing.js (rows, prices, plan names, notes) without its DOM.
// Prices and the feature → plan table come from window.MC_CONFIG (js/config.js, loaded verbatim); nothing here charges.
// One currency per visitor from where they are (MC.billing.currency() / MC_REGION: KRW / EUR / USD), no toggle.
import { MCx } from '../services';

const CFG = () => (window as any).MC_CONFIG || {};
export const DAYS = () => CFG().PASS_DAYS || 7;
const DEV = () => CFG().DEVICES || { free: 1, basic: 1, event: 3, pro: 5 };
export const ID = () => { const P = CFG().PRODUCTS || {}; return { basic: P.BASIC_MONTHLY || 'basic_monthly', event: P.PASS_EVENT || 'pass_event_7d', pro: P.PRO_MONTHLY || 'pro_monthly', frame: P.CUSTOM_FRAME || 'custom_frame' } as Record<string, string>; };
export const TIERS = ['free', 'basic', 'event', 'pro'] as const;
export type Tier = typeof TIERS[number];
export const SUB: Record<string, boolean> = { basic: true, event: false, pro: true };
const FEATS = () => CFG().FEATURES || {};
export const rank = (t: string) => Math.max(0, (TIERS as readonly string[]).indexOf(t));

/** The live T.ko strings (Korean; screens pass them through t()). */
export const L = {
  title: '요금제', lead: '촬영과 꾸미기는 언제나 무료예요. 매일 쓰면 월 구독을, 행사 하루에는 7일 이용권을 골라요.',
  cols: { free: '무료', basic: '베이직 월', event: '행사 7일', pro: '프로 월' } as Record<string, string>,
  names: { free: '무료', basic: '베이직 월 구독', event: '행사 7일 이용권', pro: '프로 월 구독' } as Record<string, string>,
  subs: () => ({ free: '언제나', basic: '월 구독', event: `${DAYS()}일 이용권`, pro: '월 구독' }) as Record<string, string>,
  best: '추천', feature: '기능',
  shoot: '촬영·꾸미기·QR로 받기', mark: '워터마크', markFree: '작게 들어가요', none: '없음',
  frames: '기본 프레임·스티커', half: '절반', all: '모두',
  devices: '기기 수', deviceN: (n: number) => `${n}대`, period: '결제', always: '계속 무료', monthly: '매달 자동 갱신', once: () => `한 번 · ${DAYS()}일`, price: '가격', free: '무료',
  perMonth: (p: string) => `월 ${p}`,
  subRenew: '베이직·프로 월 구독은 해지할 때까지 매달 자동으로 갱신되고 결제돼요. 구독 관리에서 언제든 해지할 수 있고, 해지해도 결제한 달 끝까지 쓸 수 있어요.',
  passOnce: () => `행사 이용권은 한 번만 결제하고 ${DAYS()}일 동안 써요. 자동으로 갱신되지 않아요.`,
  frameTitle: '내 프레임 (직접 만든 프레임)', frameLine: (p: string) => `기본 프레임은 무료, 직접 만든 프레임은 하나에 ${p}이에요.`,
  frameMore: '한 번 결제하면 그 프레임을 계속 쓰고 고칠 수 있어요. 구독·이용권과 따로예요.',
  refund: '사용하지 않았다면 결제 후 7일 안에 전액 환불돼요.',
  curNote: (c: string) => ({ KRW: '가격은 원(₩)으로 보여요.', USD: '가격은 미국 달러($)로 보여요.', EUR: '가격은 유로(€)로 보여요.' } as Record<string, string>)[c] || '',
  store: 'iPhone·iPad 앱에서는 Apple App Store로 결제하고, 환불도 App Store에서 요청해요. 앱에는 App Store 가격(세금 포함)이 표시돼요.',
  buy: '구매', subscribe: '구독하기', test: '테스트 결제', own: '이용 중', incl: '포함돼 있어요', soon: '준비 중', buyFrame: '프레임 1개 구매', frameLeft: (n: number) => `저장할 수 있는 새 프레임 ${n}개`,
  otherSub: '지금 구독을 해지한 뒤 바꿀 수 있어요', manage: '구독 관리', restore: '구매 복원', restoring: '구매 내역을 확인하는 중이에요…',
  restored: '구매를 복원했어요.', nothing: '복원할 구매 내역이 없어요.',
  redirect: 'Stripe 결제 창으로 이동하고 있어요…', subState: (name: string, d: string, renews: boolean) => `${name} 이용 중 · ${d}${renews ? '에 갱신' : '까지'}`,
  testNote: '테스트 결제 모드예요 · 실제로 청구되지 않아요', done: '결제가 끝났어요', doneTest: '테스트 결제가 끝났어요. 실제로 청구되지 않았어요.',
  fail: '결제를 마치지 못했어요. 잠시 뒤 다시 시도해 주세요.', web: '실제 결제는 App Store의 iPhone·iPad 앱에서 할 수 있어요.',
  soonMsg: '이 상품은 아직 준비 중이에요.', yes: '있어요', no: '없어요',
};

export function currency(): string {
  try { const b = MCx().billing; if (b && b.currency) return b.currency(); } catch (e) { /* */ }
  try { const R = (window as any).MC_REGION; if (R && R.currency) return R.currency(); } catch (e) { /* */ }
  return 'USD';
}
export function price(id: string, cur?: string): string {
  const p = (CFG().PRICES || {})[id]; if (!p) return '';
  cur = cur || currency();
  if (cur === 'EUR' && p.EUR != null) return '€' + (p.EUR / 100).toFixed(2);
  if (cur === 'USD' || cur === 'EUR') return '$' + (p.USD / 100).toFixed(2);
  return '₩' + String(Math.round(p.KRW)).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
}
export const planPrice = (t: string, cur?: string) => (t === 'free' ? L.free : SUB[t] ? L.perMonth(price(ID()[t], cur)) : price(ID()[t], cur));
const has = (feat: string, tier: string) => !!FEATS()[feat] && rank(tier) >= rank(FEATS()[feat].tier);
export type Cell = string | boolean;
/** [label, free, basic, event, pro]; true/false → ✓ / – */
export function rows(cur?: string): [string, Cell, Cell, Cell, Cell][] {
  const r: [string, Cell, Cell, Cell, Cell][] = [];
  r.push([L.shoot, true, true, true, true]);
  r.push([L.mark, L.markFree, L.none, L.none, L.none]);
  r.push([L.frames, L.half, L.all, L.all, L.all]);
  for (const k of ['studio', 'event', 'gallery', 'duo', 'relay', 'remote', 'album']) if (FEATS()[k]) r.push([FEATS()[k].name, ...TIERS.map((t) => t !== 'free' && has(k, t))] as any);
  r.push([L.devices, ...TIERS.map((t) => L.deviceN(DEV()[t] || 1))] as any);
  r.push([L.period, L.always, L.monthly, L.once(), L.monthly]);
  r.push([L.price, ...TIERS.map((t) => planPrice(t, cur))] as any);
  return r;
}
/** The 요금제 row's value in 설정: "무료" / "베이직 월 구독" / "행사 7일 이용권 · 1/2까지" (pricing.js value()). */
export function rowValue(): string {
  const b = MCx().billing; if (!b || !b.state) return '';
  const s = b.state();
  if (!s || !s.active) return '무료';
  if (s.tier === 'free' && s.plus) return '이전 플러스';
  if (s.tier === 'pro' && s.lifetime) return '프로 평생 이용';
  const name = (b.PLAN_NAME && b.PLAN_NAME[s.tier]) || s.tier;
  const subOn = s.sub && s.sub.active && b.SUB_TIER && b.SUB_TIER[s.sub.productId] === s.tier;
  const d = !subOn && s.until ? new Date(s.until) : null;
  return `${name}${d ? ' · ' + (d.getMonth() + 1) + '/' + d.getDate() + '까지' : ''}`;
}
