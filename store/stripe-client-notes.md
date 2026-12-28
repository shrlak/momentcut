# 웹 결제를 실제 결제로 켤 때 사이트(js/)에서 바꿀 것 — 2026-12-26

Spencer 결정(2026-12-26 22:31 UTC, 이 스레드): "실제 결제용 키를 사용해서 할거야". 서버는 server/stripe-setup-mac.sh 가
실제 결제 키(sk_live_)를 받으면 PAYMENT_MODE = "live", WALLET_TEST_TOPUP = "false", ENFORCE_ENTITLEMENTS = "true" 로 배포해요.
**그 스크립트는 사이트의 js/config.js 에 `PAYMENT_MODE: 'live'` 가 올라가 있지 않으면 멈춰요.** 그래서 사이트를 먼저 바꿔야 해요.

사이트를 먼저 바꿔도 괜찮은 이유: 서버가 아직 테스트 모드면 Stripe 테스트 키만 받아서 아무것도 청구되지 않아요. 순서는
사이트 → 서버(Spencer가 스크립트 실행).

## 꼭 바꿀 것

1. **js/config.js** `PAYMENT_MODE: 'test'` → `'live'`. (스크립트가 `PAYMENT_MODE: *['"]live['"]` 로 찾아요. 이 줄 모양을 유지해 주세요.)
2. **"테스트" 문구가 실제 결제 화면에 남지 않게**: js/billing.js 712행 testnote, 757행 " · 테스트" 태그, 811·813행 완료 문구,
   js/pricing.js `test`/`testNote`/`doneTest`, js/wallet.js 167·212·213행. 지금도 대부분 `testPay()` / `p.mode` 로 갈리지만,
   'live' 로 바꾼 뒤 화면을 한 번 훑어서 "실제로 청구되지 않아요" 가 어디에도 안 보이는지 확인해 주세요. 영어 UI(js/i18n-en.js)도요.
3. **테스트 코드 입력칸 숨기기**: js/billing.js 724·726행의 `mcpwCode`(테스트 코드)가 PAYMENT_MODE 와 관계없이 웹에 보여요.
   실제 결제 모드에서는 안 보이게, `redeemTestCode` 도 'live' 에서는 false 를 돌려주게 해 주세요(지금은 브라우저에서 모든 기능이 7일 열려요).
4. **로컬 무료 지급(fallback) 꺼짐 확인**: 548행 fallback 과 487행 로컬 테스트 구매가 `testPay()` 에서만 돌아요. 'live' 에서 Stripe 키가
   없을 때(503 not_configured) 무료로 열리지 않고 "결제를 준비 중이에요" 같은 문구가 나오는지 확인해 주세요.

## 권장

- 표시 모드를 상수 대신 서버에서 읽기: `/v1/entitlements` 와 `/v1/wallet-packages` 응답에 `mode: 'test'|'live'` 가 있어요.
  화면 문구를 이 값으로 고르면 서버와 사이트가 어긋날 일이 없어요(상수 PAYMENT_MODE 줄은 스크립트 확인용으로 남겨 주세요).
- 서버가 ENFORCE_ENTITLEMENTS = "true" 가 되면 친구와(듀오)는 프로(또는 옛 플러스), 행사 갤러리 방은 행사 또는 프로 계정만
  만들 수 있어요(server/src/billing.js roomAllowed). 결제 안 한 계정에서 막혔을 때 나오는 안내가 자연스러운지 봐 주세요.
- **크레딧 충전은 숨겨요** (Spencer, 2026-12-26 22:35 UTC: "충전은 일단 숨기기"). 서버는 실제 결제 모드에서 WALLET_STRIPE_TOPUP = "false"
  라서 `/v1/wallet-packages` 가 `methods.stripe: false, methods.test: false` 를 주고, 카드 충전 요청은 403 이에요. js/wallet.js 195행이 이때
  "크레딧 충전은 준비 중이에요." 를 보여 줘요. 이미 있는 크레딧으로 마켓 프레임을 사는 건 그대로 돼요. 충전 버튼·충전 안내가 다른 곳
  (홈 카드, 계정 화면, 마켓 '크레딧 부족' 안내)에 남아 있지 않은지 봐 주세요.

## Moments 충전 가격 (2026-12-27, 서버 wallet.js에 반영)

Spencer: "$1에 1모먼트", 결제 수수료를 빼고도 10%가 남게, 그리고 "원래 가격 유지"(웹 5개 $5.99, 10개 $11.99, 20개 $22.99, 50개 $56.99).
충전은 여전히 숨김(TOPUP: false)이고, 켤 때를 위해 준비만 했어요.
- 묶음 id: `moments_5`, `moments_10`, `moments_20`, `moments_50` (예전 `credits_1000/5000/10000` 대신). js/config.js `WALLET.PACKS` 를 같은 id·개수로
  바꿔 주세요. 앱 소모성 상품 id도 같고, 앱(iOS) 가격은 App Store Connect에서 정해요(제안: $6.99 / $12.99 / $25.99 / $64.99).
- `/v1/wallet-packages` 각 묶음에 `prices: { usd|krw|eur: { base, fee, total } }`(최소 단위)가 있어요. 화면에는 `total` 하나만 크게
  보여 주세요(예 "Moments 10개 · $11.99"). base 는 Moments 가치($1 × 개수), fee 는 나머지(결제·서비스 수수료)예요.
- Stripe 결제창은 한 줄("Moment Cut Moments 10개", 설명 "1 Moment = $1 · 결제·서비스 수수료 포함")이에요.
- `/v1/wallet-topup` 에 `currency: 'usd'|'krw'|'eur'` 를 보내 주세요(billing-checkout 과 같은 지역 규칙). 안 보내면 krw 예요. 금액은 서버가 정해요.
- KRW ₩9,500 / ₩18,500 / ₩36,500 / ₩89,000, EUR €6.49 / €12.49 / €23.99 / €58.99 (Spencer 2026-12-28 "더 붙여서 잡아줘", 해외 카드·환전 수수료 포함해도 10% 남게).
- 계정당 보유 한도는 300 Moments(`maxBalance`).
