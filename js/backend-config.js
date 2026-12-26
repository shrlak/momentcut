// Moment Cut backend configuration: Firebase Auth (free Spark plan) + one Cloudflare Worker (free plan) for TURN,
// rooms, Kakao login and account deletion. Loaded before js/backend.js and js/auth.js.
// Only PUBLIC values go here. A Firebase web "apiKey" is an identifier, not a secret (it ships in every Firebase web
// app); access is controlled by Firebase Auth and by the Worker. NEVER put the service-account private key, the
// Cloudflare TURN token, the Google/Kakao client secrets or the RevenueCat webhook secret here — those live only in
// Worker secrets (see firebase/README.md).
//
// While FIREBASE.apiKey / FIREBASE.projectId / API_BASE are 'REPLACE_ME', the app runs without a backend:
// no login button, rooms use the old local codes, and TURN uses METERED_FALLBACK below.
(() => {
  'use strict';
  window.MC_BACKEND = Object.freeze({
    // Firebase console → Project settings (⚙) → General → Your apps → Web app → SDK setup and configuration → Config
    FIREBASE: Object.freeze({
      apiKey: 'AIzaSyBKC5DSprbo_emTEYU-cz2IEewFc9bwSC0',
      authDomain: 'moment-cut.firebaseapp.com',
      projectId: 'moment-cut',
      appId: '1:957020074855:web:bd145465fe68f7d628b5c2'
    }),
    // The Cloudflare Worker (server/), e.g. 'https://moment-cut-api.<your-subdomain>.workers.dev' (no trailing slash)
    API_BASE: 'https://moment-cut-api.spencerkim1235.workers.dev',

    // Login providers shown in the 로그인 sheet, in this order. Apple must stay on iOS (App Store guideline 4.8).
    PROVIDERS: Object.freeze(['google']),   // Apple skipped (Spencer, 2026-12-26). Kakao off until the server has a Firebase service-account key; then add 'kakao'

    // Native (Capacitor) login callback. Must match the Worker's NATIVE_REDIRECT, iOS Info.plist CFBundleURLSchemes and
    // the Android intent filter (mobile/android/app/src/main/AndroidManifest.xml).
    NATIVE_SCHEME: 'momentcut',
    NATIVE_REDIRECT: 'momentcut://auth/callback',
    // Web return address for Kakao login. null = the app's own address (MC.appBase()). Must be in the Worker's WEB_RETURN_URLS.
    WEB_REDIRECT: null,

    // Devices sign in anonymously (silently, the first time a server feature is used) so the server can rate-limit
    // TURN and room requests per user. Firebase → Authentication → Sign-in method → Anonymous must be enabled.
    ANONYMOUS_SIGNIN: true,

    // TEMPORARY TURN fallback, used ONLY while the backend above is not configured.
    // Set to null to turn the old Metered relay off entirely (then: STUN only until the backend is configured).
    // Once the backend is configured this is never used, even if non-null: TURN credentials come from the server.
    METERED_FALLBACK: Object.freeze({
      username: 'c342095f20888062c1b34f73',
      credential: 'zmEik/veqsB0VlWX'
    }),

    // Client-side request timeout for Worker calls (ms).
    TIMEOUT_MS: 12000,

    // Verbose console logs ([backend] …) for debugging.
    DEBUG: false
  });
})();
