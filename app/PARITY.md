# React rewrite — parity checklist

Status of every screen and feature of the live vanilla app (`../index.html` + `../js/*.js`) in this React app.
✅ ported and working · 🟡 partial · ⬜ not yet (placeholder screen "아직 옮기는 중" or missing)

Last updated: 2026-12-28 (session 1).

## How the engine is shared (read first)

| Part | How | Where |
|---|---|---|
| Data (editions, presets, backgrounds, decorations, stickers, fonts, date formats), layouts 4·6·9컷, all canvas drawing + `compose()`, filters, music synth, page ambience | ✅ **generated verbatim** from `../index.html` by `npm run extract` | `src/engine/legacy/core.js` |
| 공식 프레임 art (`frames/official-art.js`) | ✅ copied verbatim | `src/engine/legacy/official-art.js` |
| i18n dictionary + translator (`js/i18n-en.js`, core of `js/i18n.js`) | ✅ generated (no DOM pass; components call `t()`) | `src/engine/legacy/i18n-*.js`, `src/engine/i18n.ts` |
| Icons (`js/shell.js` set) + brand sprite | ✅ generated | `src/engine/legacy/icons.js` |
| Service modules: config, backend-config, firebase, backend, auth, billing, library, wallet, qrcode, peerjs, gifenc | ✅ copied verbatim to `public/legacy/`, loaded as classic scripts on the same `window.MC` | `src/engine/services.ts` |
| Camera, shooting sequence, session video | ✅ hand-ported (same capture size, mirror, MediaRecorder codecs, overlay text) | `src/engine/camera.ts` |
| Save PNG/JPG, copy, print, originals, video, QR send/receive (PeerJS, same wire format) | ✅ hand-ported | `src/engine/export.ts` |
| Editor actions (preset, background, chips, text, birthday, filter, order, stickers, undo) | ✅ hand-ported | `src/engine/index.ts` |
| Account calls (profile, photo, consent, birthday Moments, promo, invite, all-country phone) | ✅ hand-ported from `js/account.js` | `src/engine/account.ts` |

**Pixel parity test** (`/tmp/design/br/rw-parity.mjs`, see README): the live app and this app export the same 2× PNG
for the same inputs — 0 differing pixels in all 6 cases (일반 아이보리 세로 with/without photos and stickers, 일반 잉크 사각형,
생일 핑크 세로 with/without photos + 필름 filter + name, 생일 밤 6컷), watermark layer included.

## Screens

| Screen (live id) | Status | React file | Notes |
|---|---|---|---|
| Home edition picker (`s-edition`) — 일반 + 생일 only | ✅ | `screens/Home.tsx` | no 1.3 s loading bar |
| Start (`s-intro`) — sample strips, 시작, edition + 바꾸기 | ✅ | `screens/Start.tsx` | |
| Frame picker (`s-frame`) — 4/6/9컷, 세로/가로/사각형, themes | ✅ | `screens/FramePick.tsx` | locks via MC.billing.presetLocked |
| Camera (`s-cam`) — countdown, 8/10/12 shots, manual mode, Space/Esc, retake one, demo camera, options (mirror, guide, sound, filter, camera select), session video | ✅ | `screens/Camera.tsx` | page-snow/particles not ported (⬜) |
| Select (`s-select`) — pick in order, 앞의 N장 / 랜덤 / 지우기, 이 컷만 다시 | ✅ | `screens/Select.tsx` | |
| Editor (`s-edit`) — 프레임 · 배경 · 장식 · 글자 · 사진 · 스티커 panels, sticker drag / wheel / keys, undo | ✅ | `screens/Editor.tsx` | |
| Editor 낙서 (`js/doodle.js`) | ⬜ | — | layer + compose hooks; ~360 lines |
| Editor 만들기 / 내 프레임 tabs (`js/studio.js`, `js/frametab.js`) | ⬜ | — | see 프레임 tab |
| Editor 보정·배경 바꾸기 (`js/photofx.js`) | ⬜ | — | photo hook + MediaPipe; ~870 lines |
| Save / share — PNG, JPG, copy, print, originals, video, QR to phone | ✅ | `Editor.tsx` + `engine/export.ts` | saved 4-cuts go to the on-device gallery (MC.library) |
| Moving GIF / flipbook (`js/motion.js`, `js/flipbook.js`) | ⬜ | — | files hook; ~1100 lines |
| Receive on phone (`?get=`, `s-receive`) | ✅ | `screens/Receive.tsx` | tested only for build/route, not a real P2P transfer |
| Bottom tabs 촬영 · 프레임 · 갤러리 · 함께 · 설정 (`js/shell.js`) | ✅ | `components/TabBar.tsx` | |
| Header (logo → home, ••• menu, home, account) | ✅ | `components/Header.tsx`, `screens/MenuSheet.tsx` | 행사 / pro chip not shown |
| 설정 (`s-settings`) — 계정, 촬영 defaults, 언어, 정보 | 🟡 | `screens/Settings.tsx` | no left tab rail; 저장 공간 / 기기 / 알림 sections of shell.js not ported |
| 로그인 (`js/auth.js` sheet) | ✅ | `screens/Login.tsx` | calls MC.auth.signIn (Google popup / Kakao broker); Apple off as on live |
| 내 계정 > 프로필 (one-time lock 이름·생일·이메일, all-country phone, photo, consent) | ✅ | `screens/Account.tsx` | needs a real login to test end to end |
| 내 계정 > Moments | 🟡 | `Account.tsx` WalletView | balance + history; refund list / top-up (hidden on live anyway) not ported |
| 내 계정 > 혜택 (promo code, invite link) | ✅ | `Account.tsx` PerksView | |
| 내 계정 > 구매 · 판매 (`js/market.js` renderOwned/renderSales, seller info) | ⬜ | — | |
| 생일 5 Moments toast (birthday-check) | ✅ | `engine/account.ts` | runs when the profile opens (live: also on sign-in) |
| Paywall / 요금제 (`js/billing.js`, `js/pricing.js`) | 🟡 | `screens/Pricing.tsx` | plans, prices, buy via MC.billing.buy; EU withdrawal waiver dialog still billing.js's own DOM |
| Consent sheet after first sign-in (`js/account.js askConsent`) | ⬜ | — | consent switches are in the profile |
| Invite claim on first sign-in (`?invite=`) | ⬜ | — | account.js not loaded; ~40 lines to port |
| 갤러리 (`js/library.js`, shell 갤러리 tab) | 🟡 | `screens/Gallery.tsx` | grid, view, download, delete; no multi-select / albums / capsule |
| 프레임 tab — 내 프레임, frame studio (`js/frametab.js`, `js/studio.js`) | ⬜ | placeholder | ~3,900 lines; biggest remaining piece |
| 프레임 마켓 + 공식 프레임 (`js/market.js`) | ⬜ | placeholder | ~800 lines |
| 함께 — 친구와 원격 촬영 (`js/duo.js`), 릴레이 (`js/relay.js`), 폰 리모컨 (`js/remote.js`), 손님 폰 촬영 (`js/gallery.js`) | ⬜ | placeholder | ~2,900 lines |
| 행사 모드 / event kit (`js/event.js`, `js/eventkit.js`) | ⬜ | — | ~1,870 lines |
| 우리 앨범 (`js/ouralbum.js`), 메시지 QR (`js/message.js`), 선물 (`js/gift.js`), 타임캡슐 (`js/capsule.js`), 카드 (`js/cards.js`) | ⬜ | — | ~3,000 lines |
| Pose guide, gesture shutter, tilt, outfit, stamp, pet (`js/pose.js` … `js/pet.js`) | ⬜ | — | ~2,300 lines |
| Native iOS bridge (`js/native.js`, Capacitor) | ⬜ | — | preview is web only |
| PWA / service worker (`sw.js`, `js/pwa.js`) | ⬜ by design | — | the preview registers no service worker |
| Static pages about/photos/pricing/privacy/terms/support | ➖ | — | stay as the live HTML pages; the app links to them |
| English UI | 🟡 | `engine/i18n.ts` | same dictionary; strings whose Korean wording changed in React are not in it (see I18N_MISSES in the test log) |
| Page ambience (colours follow the frame / finished strip) | ✅ | `App.tsx`, `Editor.tsx` | |
| Music follows the frame | ✅ | engine (verbatim) | starts on the first tap away from home |
| Seasonal page particles (snow, petals, confetti) | ⬜ | — | index.html "page snow", ~30 lines |

## Next steps (suggested order)
1. 프레임 tab: 내 프레임 list + studio (port `studio.js` engine parts: frame file format, storage, renderPreview; then the UI).
2. Market (needs 1), 구매 / 판매 views.
3. 낙서 + 보정 panels in the editor, moving GIF.
4. 함께 features (PeerJS rooms via MC.rooms), then 행사 모드.
5. Settings rail + remaining sections; English strings audit.
