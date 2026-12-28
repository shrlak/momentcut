# Moments 가격 — 2026-12-27 (Spencer)

Spencer's words: "$1에 1모먼트로 해줘. 그리고, 프레임 마켓에서 프레임 하나 구매에 1모먼트로." and, picking option 1 for the market fee:
"1번 / 단, 모먼트를 결제할 때, 원래 $1에 1모먼트인데, 내가 수수료 10%를 가져가도록 해줘"

Done in the app thread (pushed f3a145c, 727df37):
- 1 Moment = $1 of value. Friend invite = 5 Moments each (server/src/promo.js INVITE_CREDITS default 5; js/config.js INVITES.CREDITS_PER_FRIEND 5).
- Market frames: free or exactly 1 Moment (server/src/market.js MARKET_FRAME_PRICE default 1; js/config.js MARKET.PRICE_STEPS [0, 1]).
- Market fee: none — MARKET_COMMISSION_BPS = "0" in server/wrangler.toml; the seller keeps the whole Moment.

For the Stripe thread (server/src/wallet.js is yours) — buying Moments with a 10% fee:
- Price per Moment = $1.10 (value $1 + 10% fee for Spencer). Suggested packs: 5 Moments $5.50, 10 Moments $11.00, 20 Moments $22.00.
  KRW / EUR equivalents are placeholders for Spencer to confirm, e.g. ₩1,500 / €1.10 per Moment.
- wallet.js today prices packs in KRW only at 1 credit = ₩1 (DEFAULT_PACKAGES credits_1000/5000/10000, confirm check `currency === 'krw'`). It needs: per-currency prices (usd/krw/eur, same region rule as billing.js / js/config.js MC_REGION), new pack ids (e.g. moments_5/10/20), and the fee line shown at checkout ("Moments 5개 $5.00 + 수수료 10% $0.50").
- Top-up stays hidden for now (Spencer: "충전은 일단 숨기기"); this only prepares the prices.
- In the iOS app Apple takes its own cut on top for consumable purchases; app prices are set in App Store Connect (the app is iOS only).

## Update 2026-12-27 22:08 UTC — prices confirmed (replaces $1.10 each)
Spencer kept the proposed bundle prices ("원래 가격 유지"):
- Web (Stripe): moments_5 $5.99, moments_10 $11.99, moments_20 $22.99, moments_50 $56.99
- In-app (Apple, 15% small-business rate): $6.99 / $12.99 / $25.99 / $64.99
Client (pushed): js/config.js CREDITS.PACKS uses these ids; js/wallet.js shows a pack's price in pk.currency (krw in won; usd/eur in cents).
Stripe thread: make server/src/wallet.js packages match these ids/prices (USD cents; KRW/EUR per Spencer later) and send `currency` with each package.
