// Moment Cut app configuration (loaded first, before billing.js).
// RevenueCat public SDK keys are meant to ship inside the app (appl_… / goog_…). Never put a secret (sk_…) key here.
// Replace the REPLACE_ME values after creating the RevenueCat project (see mobile/README.md).
(() => {
  'use strict';
  window.MC_CONFIG = Object.freeze({
    APP_VERSION: '1.0.0',
    BUILD: 1,

    // RevenueCat → Project settings → API keys → public app-specific keys
    REVENUECAT_IOS_KEY: 'REPLACE_ME',      // starts with appl_
    REVENUECAT_ANDROID_KEY: 'REPLACE_ME',  // starts with goog_

    // RevenueCat entitlement identifiers. Only entitlements WITH an expiry (the monthly subscriptions) are trusted on the
    // device; the 행사 7일 이용권 is non-renewing, so its end is worked out from the purchase date (see js/billing.js).
    // 'plus' is the old 플러스 subscription (still read, never sold).
    ENTITLEMENTS: Object.freeze({ PRO: 'pro', EVENT: 'event', BASIC: 'basic', PLUS: 'plus' }),

    // Store product identifiers (must match App Store Connect / Play Console exactly).
    //   basic_monthly, pro_monthly: auto-renewing monthly subscriptions (iOS "Auto-Renewable Subscription", one
    //     subscription group "Moment Cut"; Android subscriptions; web: Stripe Checkout mode=subscription).
    //     RevenueCat entitlements 'basic' and 'pro'.
    //   pass_event_7d: the 행사 7일 이용권 — one payment, no renewal (iOS "Non-Renewing Subscription", Android one-time
    //     product; web: Stripe Checkout mode=payment).
    //   custom_frame: one frame you made yourself (consumable).
    PRODUCTS: Object.freeze({
      BASIC_MONTHLY: 'basic_monthly',
      PASS_EVENT: 'pass_event_7d',
      PRO_MONTHLY: 'pro_monthly',
      CUSTOM_FRAME: 'custom_frame',
      // old ids, never sold again but still read so earlier (test) purchases keep working
      PASS_BASIC: 'pass_basic_7d', PASS_PRO: 'pass_pro_7d', PLUS_MONTHLY: 'plus_monthly', EVENT_PASS: 'event_pass_7d', PRO_YEARLY: 'pro_yearly'
    }),
    // what an old product still opens: 7-day passes by tier; plus_monthly = the old 플러스 (PLUS.FEATURES below)
    LEGACY_PASSES: Object.freeze({ event_pass_7d: 'event', pass_basic_7d: 'basic', pass_pro_7d: 'pro' }),
    LEGACY_SUBS: Object.freeze({ plus_monthly: 'plus', pro_yearly: 'pro' }),
    // monthly subscriptions → the tier they open
    SUBSCRIPTIONS: Object.freeze({ basic_monthly: 'basic', pro_monthly: 'pro' }),

    PASS_DAYS: 7,
    EVENT_PASS_DAYS: 7,
    // RevenueCat offering to show (null = the "current" offering set in the RevenueCat dashboard)
    OFFERING_ID: null,

    // Prices shown on the web / pricing page (the app shows the real localized store price instead).
    // Minor units: KRW in won, USD and EUR in cents. One currency per visitor, picked from where they are
    // (window.MC_REGION below: Korea → KRW, Europe → EUR, everyone else → USD). Change here, in server/src/billing.js
    // PRODUCTS (server/test/billing.test.mjs fails when they differ) and in App Store Connect / Play Console together.
    // EUR amounts are PLACEHOLDERS (Spencer gave KRW and USD prices only): €9.99 / €12.99 / €14.99 / €4.99.
    PRICES: Object.freeze({
      basic_monthly: Object.freeze({ KRW: 9900, USD: 999, EUR: 999 }),     // per month
      pass_event_7d: Object.freeze({ KRW: 12900, USD: 1299, EUR: 1299 }),  // once, 7 days
      pro_monthly: Object.freeze({ KRW: 15000, USD: 1499, EUR: 1499 }),    // per month
      custom_frame: Object.freeze({ KRW: 4900, USD: 499, EUR: 499 })       // once, per frame
    }),
    CURRENCIES: Object.freeze(['KRW', 'USD', 'EUR']),
    // The old Moment Cut 플러스 (plus_monthly, no longer sold): what a running one still opens.
    PLUS: Object.freeze({
      ID: 'plus_monthly',
      FEATURES: Object.freeze(['nomark', 'frames', 'stickers', 'duo', 'relay', 'remote'])
    }),
    // Feature → the smallest plan that has it (js/billing.js MC.requirePro / MC.entitled, js/pricing.js table).
    // tiers: 'basic' (베이직 월 구독) < 'event' (행사 7일 이용권) < 'pro' (프로 월 구독). Custom frames are sold one by
    // one (custom_frame) and are not in any plan.
    FEATURES: Object.freeze({
      nomark: Object.freeze({ tier: 'basic', name: '워터마크 없음', desc: '사진과 영상에 Moment Cut 표시가 없어요' }),
      frames: Object.freeze({ tier: 'basic', name: '모든 프레임', desc: '에디션마다 모든 기본 프레임' }),
      stickers: Object.freeze({ tier: 'basic', name: '모든 스티커', desc: '에디션마다 모든 스티커' }),
      studio: Object.freeze({ tier: 'event', name: '로고·행사 이름 프레임', desc: '내 로고와 행사 이름을 넣은 프레임' }),
      event: Object.freeze({ tier: 'event', name: '행사 모드', desc: '무인 촬영, 자동 초기화, 키오스크 화면' }),
      gallery: Object.freeze({ tier: 'event', name: '손님 폰 갤러리', desc: '행사 사진을 손님이 QR로 바로 받아 가요' }),
      duo: Object.freeze({ tier: 'pro', name: '친구와 같이 찍기', desc: '서로 다른 폰 두 대로 한 프레임에 같이 찍어요' }),
      relay: Object.freeze({ tier: 'pro', name: '릴레이 네컷', desc: '링크로 친구들이 한 컷씩 채워요' }),
      remote: Object.freeze({ tier: 'pro', name: '폰을 리모컨으로', desc: '다른 폰으로 셔터를 눌러요' }),
      album: Object.freeze({ tier: 'pro', name: '우리 앨범·공유 앨범', desc: '사진을 모아 앨범으로 나눠요' })
    }),
    // Devices one plan may be used on (shown in the plan table).
    DEVICES: Object.freeze({ free: 1, basic: 1, event: 3, pro: 5, plus: 1 }),
    // Of each edition's frames and stickers, this share stays free (the first ones in the list; rounded up).
    FREE_SHARE: 0.5,

    // 'live' (Spencer, 2026-12-26: "실제 결제용 키를 사용해서 할거야"): web buy buttons open Stripe Checkout through the
    // Worker for a signed-in account; nothing is granted on this browser alone, the 테스트 코드 field is gone, and when the
    // Worker has no Stripe key yet the paywall says "결제를 준비 중이에요". The words shown (test notes or not) follow the
    // Worker's own answer (/v1/entitlements → mode), so the site and the server never disagree on screen.
    // 'test' = the old behaviour: "테스트 결제", and without the Worker (or its Stripe key) a local grant on this browser.
    // server/stripe-setup-mac.sh looks for the line below in exactly this shape. Keep it on one line.
    // In the iOS/Android app purchases always go through Apple / Google (RevenueCat), whatever this says.
    PAYMENT_MODE: 'live',

    // true = every paid feature is free (owner's call, 2026-12-26). false = week 1: watermark, locked frames, passes.
    ALL_FREE: false,

    // small "Moment Cut" mark on exported photos / the session video while no pass is active
    FREE_WATERMARK: true,

    // Web-only test unlock (all paid features for TEST_UNLOCK_DAYS days, stored in localStorage).
    // SHA-256 (hex) of the trimmed, upper-cased code.
    TEST_UNLOCK_SHA256: '9ab98b0b066fc9e45c62e4ee8b84f7409ab8f8b69ca80e322cda73500da90b1c',
    TEST_UNLOCK_DAYS: 7,

    // The name of the app's credits, shown everywhere (Spencer, 2026-12-27: "Moments로 할게"). The same brand word in
    // Korean and English: "5 Moments", "Moments 내역". To rename, change it here AND the CREDIT_NAME line at the top of
    // the last block in js/i18n-en.js (the English strings are keyed by the Korean text).
    CREDIT_NAME: 'Moments',

    // 친구 초대 · 프로모 코드 (server/src/promo.js). These are only what the app SHOWS; the server decides
    // (INVITE_CREDITS / INVITE_MAX in server/wrangler.toml [vars]). 1 Moment = $1 (Spencer, 2026-12-27), so 5 Moments = "$5 per friend"
    // (Spencer: "$5 credit per friend"); with 1 Moment = ₩1 on the old top-up price, $5 would be about 7,000 — pick the real
    // number and set it in both places.
    INVITES: Object.freeze({ ENABLED: true, CREDITS_PER_FRIEND: 5, MAX_FRIENDS: 5, PARAM: 'invite' }),

    // Moments (js/wallet.js) and 프레임 마켓 (js/market.js); see server/MARKET.md before changing anything here.
    CREDITS: Object.freeze({
      // false = buying Moments (충전) is hidden everywhere (Spencer, 2026-12-26: "충전은 일단 숨기기"). Moments already held,
      // from invites, still buy market frames.
      TOPUP: false,
      // In the iOS/Android app credits can ONLY be bought with Apple In-App Purchase / Google Play Billing (RevenueCat
      // consumables). false = the app shows "앱에서 충전은 준비 중이에요" instead of the store buttons. Turn on after the
      // consumable products below exist in App Store Connect / Play Console and in the RevenueCat offering.
      NATIVE_PURCHASES: false,
      // Consumable store product ids = the server's credit package ids (server/src/wallet.js DEFAULT_PACKAGES / CREDIT_PACKAGES).
      // Moments bundles (Spencer 2026-12-27: "원래 가격 유지" = these prices, each leaves him ~10% after fees).
      // web = Stripe price in cents (USD); app = App Store / Google Play price tier (USD) to pick in the consoles.
      PACKS: Object.freeze([
        Object.freeze({ id: 'moments_5', credits: 5, web: 599, app: 699 }),
        Object.freeze({ id: 'moments_10', credits: 10, web: 1199, app: 1299 }),
        Object.freeze({ id: 'moments_20', credits: 20, web: 2299, app: 2599 }),
        Object.freeze({ id: 'moments_50', credits: 50, web: 5699, app: 6499 })
      ])
    }),
    MARKET: Object.freeze({
      ENABLED: true,                  // false hides 프레임 마켓 entirely
      PRICE_STEPS: Object.freeze([0, 1])   // 무료 or 1 Moment per frame (Spencer, 2026-12-27; 1 Moment = $1)
    }),

    // Store pages for "구독 관리"
    MANAGE_SUBSCRIPTIONS_IOS: 'https://apps.apple.com/account/subscriptions',
    MANAGE_SUBSCRIPTIONS_ANDROID: 'https://play.google.com/store/account/subscriptions',
    ANDROID_PACKAGE: 'com.shrlak.momentcut'
  });
})();

// Where the visitor is → the one currency they see and pay in (no toggle; owner's rule, 2026-12-26):
// Korea → KRW, Europe (every Europe/* time zone, plus the EU's Atlantic islands, Cyprus, Ceuta, Iceland, Svalbard) → EUR,
// everyone else (the US included) → USD. The time zone decides; when it says nothing (UTC, Etc/*, none) the region of
// navigator.languages breaks the tie. Only for tests: localStorage 'mc_test_currency' = 'KRW' | 'USD' | 'EUR' overrides it
// (not shown anywhere in the UI). The iOS/Android app shows the store's own localized price instead.
(() => {
  'use strict';
  const EU_REGIONS = new Set(('AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE ' +
    'IS LI NO CH GB UK AD MC SM VA ME XK AL BA MK RS MD UA BY TR GI FO GG JE IM AX').split(' '));
  const EU_ZONES = /^(Europe\/|Atlantic\/(Canary|Madeira|Azores|Faroe|Faeroe|Reykjavik)$|Arctic\/Longyearbyen$|Asia\/(Nicosia|Famagusta)$|Africa\/Ceuta$)/;
  const US_ZONES = /^(America\/(New_York|Chicago|Denver|Los_Angeles|Phoenix|Anchorage|Juneau|Sitka|Metlakatla|Yakutat|Nome|Adak|Boise|Detroit|Menominee|Indiana\/.+|Kentucky\/.+|North_Dakota\/.+|Puerto_Rico)|Pacific\/(Honolulu|Guam|Saipan|Pago_Pago)|US\/.+)$/;
  const CUR = { KR: 'KRW', EU: 'EUR', US: 'USD', OTHER: 'USD' };
  function timeZone() { try { return String(Intl.DateTimeFormat().resolvedOptions().timeZone || ''); } catch (e) { return ''; } }
  function langRegions(tags) {
    let l = tags || [];
    if (!tags) { try { l = (navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language]).filter(Boolean); } catch (e) { l = []; } }
    return l.map((x) => { const m = String(x).match(/^[a-z]{2,3}[-_](?:[A-Za-z]{4}[-_])?([A-Za-z]{2})\b/); return m ? m[1].toUpperCase() : ''; }).filter(Boolean);
  }
  const fromRegion = (r) => (r === 'KR' ? 'KR' : r === 'US' ? 'US' : EU_REGIONS.has(r) ? 'EU' : 'OTHER');
  function region(tz, langs) {
    tz = tz == null ? timeZone() : String(tz);
    if (tz === 'Asia/Seoul' || tz === 'ROK') return 'KR';
    if (EU_ZONES.test(tz)) return 'EU';
    if (US_ZONES.test(tz)) return 'US';
    if (tz && !/^(UTC|GMT|Etc\/.*|Universal|Zulu|Factory)$/i.test(tz)) return 'OTHER';
    const rs = langRegions(langs);
    return rs.length ? fromRegion(rs[0]) : 'OTHER';
  }
  function testOverride() { try { const v = localStorage.getItem('mc_test_currency'); return v === 'KRW' || v === 'USD' || v === 'EUR' ? v : null; } catch (e) { return null; } }
  window.MC_REGION = Object.freeze({
    region: () => region(),
    currency: () => testOverride() || CUR[region()],
    _detect: (tz, langs) => CUR[region(tz, langs || [])]   // tests: (time zone, language tags)
  });
})();
