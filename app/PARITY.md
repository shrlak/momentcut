# React rewrite — parity checklist

Status of every screen and feature of the live vanilla app (`../index.html` + `../js/*.js`) in this React app.
✅ ported and working · 🟡 partial · ⬜ not yet (placeholder screen "아직 옮기는 중" or missing)

Last updated: 2026-12-29 (integration of the frames, together, extras and more areas; full regression — see the end).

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
| Frame studio engine (`js/studio.js`: frame data, sanitising, `momentcut:myframes`, IndexedDB `momentcut-studio`, logo / frame picture / extra texts / pinned stickers / layers / custom background / slot hooks, frame PNG iTXt v3, share codes, edit ops) | ✅ **loaded verbatim** (`npm`-free copy step `node tools/extract-frames.mjs`) as `MC._studio`; React adds only the MC shims it expects | `public/legacy-frames/studio.js`, `src/engine/frames/studio.ts` |

**Pixel parity test** (`/tmp/design/br/rw-parity.mjs`, see README): the live app and this app export the same 2× PNG
for the same inputs — 0 differing pixels in all 6 cases (일반 아이보리 세로 with/without photos and stickers, 일반 잉크 사각형,
생일 핑크 세로 with/without photos + 필름 filter + name, 생일 밤 6컷), watermark layer included.

**Frames parity** (`/tmp/react-rw/frames-h/parity.mjs`, copy in `tools/test/frames-parity.mjs`): the same custom frames (extra texts, pinned emoji/text
stickers, layers order/lock/names, stripes/dots background, slot radius/gap/margin/border/shadow, logo, frame picture over/under, 세로 + 사각형)
drawn by both apps — preview with sample photos and the transparent frame PNG — 0 differing pixels in all 6 cases; a frame PNG made
in React opens in the live app with the same cfg (iTXt v3).

## Screens

| Screen (live id) | Status | React file | Notes |
|---|---|---|---|
| Home edition picker (`s-edition`) — 일반 + 생일 only | ✅ | `screens/Home.tsx` | no 1.3 s loading bar |
| Start (`s-intro`) — sample strips, 시작, edition + 바꾸기, #slotIntro | ✅ | `screens/Start.tsx` | #slotIntro: 손님 폰 banner (?join=) then the 타임캡슐이 열렸어요 card |
| Frame picker (`s-frame`) — 4/6/9컷, 세로/가로/사각형, themes, 내 프레임 tiles | ✅ | `screens/FramePick.tsx`, `screens/frames/MyFrameTiles.tsx` | locks via MC.billing.presetLocked (a locked theme opens the paywall, then applies after an unlock, live unlockThen). 내 프레임 (live #stPreMine) right above 이 프레임으로 촬영하기. A theme applied on top of a custom frame keeps its logo / frame picture / custom background / extra texts / pinned stickers / layers / slot tweaks (live guardPresetTiles); 직접 만든 배경 turns the pattern on and picks text colours from it (guardBgTiles) |
| Camera (`s-cam`) — countdown, 8/10/12 shots, manual mode, Space/Esc, retake one, demo camera, options (mirror, guide, sound, filter, camera select), session video | ✅ | `screens/Camera.tsx` | `<video id="video">` + `Cam.pressShutter()` / `MC.camPress()` (the live #shootBtn) for 동작 셔터 and remote shutters; slots `stage` (overlays) and `cam` (options sheet: ⚙︎ 촬영 옵션 + summary, other areas' items) in `engine/extras/slots.ts`; MC.openCamera/shootAll/cancelShooting/startRec/stopRec/renderThumbs… set on MC for the other areas; `MC.camShoot` (폰 리모컨, 같이 찍기). Renders the together area's `CamStage` (after `<video>`) and `CamPanel` (above the shutter row). ⚙︎ 촬영 옵션 → `#/settings/shoot?from=cam` (설정 page 촬영 옵션 with the extras' ShootOptionCards; ‹ 카메라 goes back) |
| Select (`s-select`) — pick in order, 앞의 N장 / 랜덤 / 지우기, 이 컷만 다시 | ✅ | `screens/Select.tsx` | |
| Editor (`s-edit`) — 프레임 · 배경 · 장식 · 글자 · 사진 · 스티커 panels, sticker drag / wheel / keys, undo | ✅ | `screens/Editor.tsx` | strip canvas is `#out` (message.js QR plate, studio text drag). ••• sheet in the live order: 촬영 영상, JPG/PNG, 복사, 인쇄, 원본, 처음 상태로, 다시 고르기, 처음부터 다시, then #slotEdit: 움직이는 네컷, ✨ 더 만들기, 🎯 미션, 💌 사진 속 메시지 box, ⏳ 1년 뒤에 다시 찍기 + 🎁 선물 링크 row. 행사 모드 hides 처음부터 다시 / 원본 (live #againBtn, #rawBtn) and the message / capsule / gift entries. 손님 폰 (?join=) shows 🎉 행사 갤러리로 보내기 under the save buttons (live puts it first in the collapsed ••• group) |
| Editor 낙서 (`js/doodle.js`) | ✅ | `screens/extras/Doodle.tsx`, engine `engine/extras/gen/doodle.gen.js` | engine verbatim (tools/extract-extras.mjs): strokes, pen pressure, brush, highlighter, eraser, undo/redo (Ctrl/⌘+Z, Shift+Z, Ctrl+Y, Esc), 'top' layer on #out + exports; pixel test 0 diff |
| Editor 만들기 / 내 프레임 tabs (`js/studio.js` buildMakeTab / buildMineTab) | ✅ | `screens/frames/EditorTabs.tsx` (mounted by `Editor.tsx`) | 프레임 그림 · 색 직접 고르기 · 사진 칸 · 글자 더 넣기 (drag on the strip, selection box) · 프레임 스티커 고정 · 로고; save / list / PNG / share code (live element ids `stName`, `stCode` kept so studio.js runs verbatim) |
| Editor 보정·배경 바꾸기 (`js/photofx.js`) | ✅ | `screens/extras/PhotoFx.tsx`, `engine/extras/gen/photofx.gen.js` | engine verbatim: skin/bright/contrast, segmentation (MediaPipe loaded from the live site's `lib/mediapipe/` — `MP_BASE` in engine/extras/index.ts, no 20 MB copy), scenes, blur, own picture; pixel test 0 diff (보정, scenes, cut-out over scene / blur) |
| Save / share — PNG, JPG, copy, print, originals, video, QR to phone | ✅ | `Editor.tsx` + `engine/export.ts` | saved 4-cuts go to the on-device gallery (MC.library). The big save button and Ctrl/⌘+S follow 설정 > 저장 (JPG ⇄ PNG swap, live shell.js applySaveFormat). 인쇄 = `MC.printImg()` = the live 4×6 print (js/event.js printPhoto: a vertical strip twice side by side) |
| Moving GIF / flipbook (`js/motion.js`, `js/flipbook.js`) | ✅ | `screens/extras/Motion.tsx`, `Flipbook.tsx`, `More.tsx` | engines verbatim (ring buffer from `#video`, GIF/live clip, QR files hook, flip book scene/curl); 움직이는 네컷 GIF byte-identical, flipbook frame 0 diff; ✨ 더 만들기 = `MC.editorMore` (same add() API, `slots.editorMore`) |
| Receive on phone (`?get=`, `s-receive`) | ✅ | `screens/Receive.tsx` | tested only for build/route, not a real P2P transfer |
| Bottom tabs 촬영 · 프레임 · 갤러리 · 함께 · 설정 (`js/shell.js`) | ✅ | `components/TabBar.tsx` | full width below 901 px, floating pill from 901 px (live + compact.js rules); hidden while shooting, in 행사 모드 and on the 선물 / 메시지 link pages |
| Header (logo → home, ••• menu, home, account) | ✅ | `components/Header.tsx`, `screens/MenuSheet.tsx` | 행사 / PRO / 베이직 chip (wide screens; in the ••• menu on phones), ⚙️, 전체 화면, account avatar (photo / initial; signed out → auth.js sheet). Mounts `screens/more/MoreHost.tsx` (all "more" dialogs) |
| 설정 (`s-settings`) — 계정, 요금제, 행사 모드, 사진 속 메시지, 선물 링크, 타임캡슐, 저장, 소리, 날짜·날씨 도장, 언어, 데이터, 정보, 촬영 옵션 (no row) | ✅ | `screens/Settings.tsx`, `screens/more/settings/Panes.tsx`, registry `engine/more/settings.ts` | same groups / orders / values; ≥ 901 px: fixed left list (sticky, scrolls inside itself only on short windows) + scrolling page; iPad portrait: 2 columns; phones: list → page with ‹ 설정. Other areas add pages with `registerSettingsPage` or `MC.shell.addSettingsSection` (stamp comes from extras' `slots.settings`). 앱 (PWA) row hidden: no MC.pwa in the preview |
| 로그인 (`js/auth.js` sheet) | ✅ | `screens/Login.tsx` + the verbatim auth.js sheet (skinned by `screens/more/AuthSheet.css`, English via `engine/more/authskin.ts`) | Google, Kakao; Apple off as on live. Buttons do `MC.auth.open(); MC.auth.signIn(p)` like live shell |
| 내 계정 > 프로필 (one-time lock 이름·생일·이메일, all-country phone with flag + code box, photo, consent) | ✅ | `screens/Account.tsx` ProfileView | tested with the real Worker: same `profile-update` body and lock confirm as live |
| 내 계정 > Moments | ✅ | `Account.tsx` WalletView | balance, 판매 수익, history with kind labels (생일 / 초대 선물 / 테스트), refundable top-ups list (`W.refund`), invite link; top-up hidden as live. Same text as live (tested) |
| 내 계정 > 혜택 (promo code, invite link) | ✅ | `Account.tsx` PerksView | |
| 내 계정 > 구매 · 판매 (`js/market.js` renderOwned/renderSales) | ✅ | `screens/market/OwnedSales.tsx` (`OwnedView`, `SalesView`) | market-list owned → 내 프레임에 넣기; market-sales summary, my listings (보기 → detail), recent sales. Seller name / agreement are asked in 올리기 (as live) |
| 생일 5 Moments toast (birthday-check) | ✅ | `engine/account.ts` | after a real sign-in (after the invite claim) and when the profile opens, as live; 30-day rule is the server's |
| Paywall / 요금제 (`js/billing.js`, `js/pricing.js`) | ✅ | `screens/more/Paywall.tsx`, `screens/Pricing.tsx`, `engine/more/paywall.ts`, `engine/more/pricing.ts` | MC.requirePro / MC.billing.open → React paywall; plans, region currency (KRW / USD / EUR), event pass, 내 프레임 price, restore, 구독 관리, test code. EU/UK waiver is a React dialog before `billing-checkout` (same body: productId, currency, withdrawalWaiverAt). Edge: PAYMENT_MODE test + Worker without Stripe key falls back to billing.buy, which asks billing.js's own waiver again (not reachable with PAYMENT_MODE live) |
| Consent sheet after first sign-in (`js/account.js askConsent`) | ✅ | `Account.tsx` ConsentSheet via `engine/more/compat.ts` | once per account (`momentcut:consent-asked:<uid>`, set when answered), waits while shooting / 행사 |
| Invite claim on first sign-in (`?invite=`) | ✅ | `engine/account.ts` inviteRoute / claimInvite | `momentcut:invite` (30 days), param removed, `invite-claim` after the first real sign-in (tested with the Worker: 5 + 5 Moments) |
| 갤러리 (`js/library.js`, shell 갤러리 tab) | ✅ | `screens/Gallery.tsx` | grid, viewer (‹ ›, keys, 저장, 공유 where the browser can, viewer actions e.g. 📚 앨범에 넣기, 지우기), 선택 → 모두 고르기 / 지우기 (live has no multi-download), move 로그인 전 사진 → 계정, capsule note, 우리 앨범 strip |
| 프레임 tab — 내 프레임 grid, frame studio (`js/frametab.js`) | ✅ | `screens/frames/*` (`FramesTab`, `MyFrames`, `Studio`, `Stage`, `Panels`, `Layers`, `Dialog`), `engine/frames/session.ts` | `#/frames`, `#/frames/studio`. Grid (4·6·9컷 preview shape, PNG / share-code import, draft banner, ⋯ 이름 바꾸기 · 복제 · PNG · 공유 코드 · 지우기, 이 프레임으로 찍기, 다음 촬영 badge), editor (rail, layers: hide/lock/rename/reorder/dup/delete, real-size stage with zoom/pinch/1:1, 7 tool groups, undo/redo, drag & drop, unsaved guard, draft in `momentcut:frametab:draft`), purchase gate ₩4,900/$4.99 via `MC.billing.frames` (billing.js's own sheet), phone bottom sheet |
| 프레임 마켓 + 공식 프레임 (`js/market.js`) | ✅ | `screens/market/*`, `engine/frames/market.ts` | `#/market` (switch 내 프레임 ↔ 프레임 마켓 remembered in `momentcut:market:v1`). Browse/sort/search/edition, 공식 프레임 row (static files copied to `public/legacy-frames/frames/`), detail + live preview per shape, buy with Moments / free, like, review, report, hide seller, seller 고치기 · 내리기, admin; 올리기 (price 0 or 1 Moment, seller agreement, own-work check, raw `market-upload`). Same Worker routes and bodies |
| 함께 tab (`s-together`, js/shell.js) — 친구와 · 행사 · 더 즐기기 cards, same visibility rules (친구와 only with 프로, 행사 모드 only signed in, 행사 앨범 once an event exists, none in 행사 모드) | ✅ | `screens/together/Together.tsx` | other areas add cards with `addTogetherCard()` (`engine/together/cards.ts`) and extras' `slots.homeMore` (포즈 미션, 반려동물) are shown too |
| 👯 친구와 원격 촬영 (`js/duo.js`) — 방 만들기 / 코드 입력 / ?duo= link, combined 4:3 picture (host left), cfg/count/label/flash/cam sync, shots + bg image sent to the guest, server rooms or local `mcduo-` code, ~1 Mbps cap | ✅ | `engine/together/duo.ts`, `screens/together/DuoSheet.tsx`, `CamExtras.tsx` | **wire-compatible, tested both ways against the live app** (React host ↔ live guest, live host ↔ React guest; local code and server rooms): 8 composite 1600×1200 shots arrive on both sides. Camera overlay (`CamStage`) and status / 폰으로 셔터 panel (`CamPanel`) are rendered by Camera.tsx itself (no portals); `MC.camShoot` = the shutter |
| 🔗 릴레이 네컷 (`js/relay.js`) — hub, create (frame/shape/title/multi), relay page (slots, cut camera 1–3 tries, share/QR, host close/reopen/delete/remove cut), finished photo save/decorate, 한 기기로 돌려 찍기, ?relay= guest page | ✅ | `engine/together/relay.ts`, `screens/together/Relay.tsx`, `RelayCam.tsx` | same Worker routes / bodies / `momentcut:relay:v1`; tested React host + live friend and live host + React friend through the real Worker |
| 📱 폰 리모컨 (`js/remote.js`) — camera dialog with QR / 6-digit code, phone page (?remote= or 함께 › 폰을 리모컨으로 + code): shutter, stop, retake last, timer, n/8, countdown | ✅ | `engine/together/remote.ts`, `screens/together/RemoteHost.tsx`, `RemotePhone.tsx` | **tested both ways against the live app** (8 shots driven from the phone, timer change) + code entry with a server room |
| 📲 손님 폰 촬영 + 슬라이드쇼 (`js/gallery.js`) — host QR gallery, grid, lightbox, fullscreen slideshow, 모두 저장; guest ?join= banner + 행사 갤러리로 보내기 in the editor | ✅ | `engine/together/guests.ts`, `screens/together/GuestGallery.tsx` | **tested both ways against the live app** (peer id QR and server room code). The guest opens on the start screen with the banner (live setEdition → s-intro), GuestBanner is rendered by Start.tsx, GuestSend by Editor.tsx |
| 🔒 행사 모드 (`js/event.js`) — setup (PIN ×2, idle 30/60/120 s, 프레임 고정), PIN to leave / turn off, idle countdown back to start, no back, chrome hidden; 이어서 하기 (IndexedDB recovery); 4×6 print (strip ×2) | ✅ | `engine/together/event.ts`, `screens/together/EventMode.tsx` (+ page `#/eventmode`) | DOM-button guards became route guards; same `momentcut:event` / PIN hash (a PIN set in one app opens the other). Print: the editor's 인쇄 calls `MC.printImg` = the live 4×6 print |
| 💐 행사 맞춤 + 🖼️ 행사 앨범 + 공유 앨범 (`js/eventkit.js`) — wizard with live previews, 내 행사 list, collect finished 4-cuts / guest photos into `ev:<id>`, viewer, slideshow, ZIP, online album (create/upload/auto/delete), ?album= guest page | ✅ | `engine/together/eventkit.ts` + `legacy/eventkit-core.js` (generated by `tools/extract-together.mjs`), `screens/together/EventKit.tsx`, `EvAlbum.tsx`, `SharedAlbum.tsx`, `Viewer.tsx` | frame pictures **0 differing pixels** vs live (5 layouts); needs MC._studio from the 프레임 area (loaded on demand) |
| 우리 앨범 (`js/ouralbum.js`), 메시지 QR (`js/message.js`), 선물 (`js/gift.js`), 타임캡슐 (`js/capsule.js`), 카드 (`js/cards.js`) | ✅ | `screens/more/Album.tsx`, `Message.tsx`, `Gift.tsx`, `Capsule.tsx`, `Cards.tsx`; engines verbatim in `engine/more/legacy/*` (tools/extract-more.mjs) | MC.ourAlbum / message / gift / capsule / cards APIs; receivers `?gift=` → `#/gift`, `?msg=` → `#/msg` (no tab bar, quiet music), `?capsule=` → opens the capsule. Editor entries (MessageBox, CapsuleButton, 선물 링크) are mounted by Editor.tsx; the 타임캡슐 banner by Start.tsx (live home card in #slotIntro). 우리 앨범 overlay uses the app background (live falls back to a dark navy: missing token) |
| Pose guide, gesture shutter, tilt, outfit, stamp, pet (`js/pose.js` … `js/pet.js`) | ✅ | `screens/extras/Pose.tsx`, `Gesture.tsx`, `Tilt.tsx`, `Outfit.tsx`, `Stamp.tsx`, `Pet.tsx`, `ShootOptions.tsx` | engines verbatim; pose/mission card + gesture chip on the camera picture, 🎯 미션 box in the editor ••• sheet, 설정 > 촬영 cards (`<ShootOptionCards/>`, page `#/settings/shoot`), 함께 > 더 즐기기 cards in `slots.homeMore`, 도장 controls in `slots.settings`; stamp / tilt / pet stickers 0 diff |
| Native iOS bridge (`js/native.js`, Capacitor) | ✅ | `engine/native.ts`, `components/NativeBar.tsx`, `engine/export.ts` | album save ("Moment Cut", Recents fallback, permission toast), "앨범에 저장했어요 · 공유하기" bar + Share, `navigator.share({files})` and `<a download>` → album, haptic on every shot, `MC.saveBlob` / `shareBlob` / `MC.native`, `html.mc-native` (safe areas, no 전체 화면). `export.saveBlob` saves natively when `isNative()`. Build: `npm run build:app` (base /, capacitor.js first). Tested with a stub Capacitor (`tools/test/golive/native.mjs`); the real app needs `mobile/scripts/copy-web.mjs` changed (see go-live notes) |
| PWA / service worker (`sw.js`, `js/pwa.js`) | ✅ | `engine/pwa.ts`, `components/PwaHost.tsx`, `screens/more/settings/AppPane.tsx`, `tools/sw.template.js` + `sw-build.mjs` | same MC.pwa API, install prompt / iPhone + in-app-browser help sheet, 설정 > 앱 (live drawApp texts), "새 버전이 있어요 · 새로고침" (confirm while shooting), `?nosw=1`. New worker at the same URL/scope with the live rules (same-origin GET only, pages network-first, API/Firebase/PeerJS/TURN/fonts bypassed); precache = index.html + `assets/` + legacy scripts + pages + manifest/icons (never `lib/mediapipe`), VERSION = hash of the precached files, old `momentcut-` caches deleted on activate. Registered only by the root build (not the /next/ preview or the iOS app). Takeover from the live sw.js tested (`tools/test/golive/takeover.mjs`) |
| Static pages about/photos/pricing/privacy/terms/support | ➖ | — | stay as the live HTML pages; the app links to them |
| English UI | ✅ | `engine/i18n.ts` | the live dictionary with **all** its blocks (the later `window.MC_I18N_EN` blocks are merged with their `{0}` patterns), plus `i18n-extra.ts` and each area's `EN`; toasts are translated (Toast.tsx `t()`), so the live modules' Korean toasts read in English. Misses found by the English walk are listed at the end |
| Page ambience (colours follow the frame / finished strip) | ✅ | `App.tsx`, `Editor.tsx` | |
| Music follows the frame | ✅ | engine (verbatim) | starts on the first tap away from home |
| Seasonal page particles (snow, petals, confetti) | ✅ | `engine/extras/gen/snow.gen.js` | index.html "page snow" verbatim on a `#snow` canvas behind the app (z-index −1, hidden for reduced motion and print, as live) |

## Regression after the integration (2026-12-29, one build of the whole app)

| Test | Result |
|---|---|
| `npx tsc --noEmit -p .` | clean |
| Core pixel parity (`tools/test/rw-parity.mjs`, 6 strips) | 6 / 6 identical (0 differing pixels) |
| Extras parity (`tools/test/extras/parity-x.mjs` + `cmp.py`, 12 outputs) | 11 PNGs 0 diff, 움직이는 네컷 GIF byte-identical |
| Frames parity (`tools/test/frames-parity.mjs`) | 12 / 12 PASS (0 diff) + React frame PNG opens in live with the same cfg |
| Frames functional (func 393 + 1440, editor tabs, market, English) | 22 + 22 + 9 + 10 PASS, 0 console errors |
| Together cross-app (duo, remote, relay, guests, event + eventkit, card list) | all `ok: true` both ways (React ⇄ live), 0 errors |
| More (settings rows/routes, gift/msg/capsule receivers, consent, login, invite, paywall + EU waiver, gallery + album, wallet = live text, profile lock = live body) | all as live, 0 errors |
| Extras (walk 393 / 1440 / 393 en, camera, func) | pass; the only console line is MediaPipe's "Created TensorFlow Lite XNNPACK delegate" info (same on live) |
| Integration (`tools/test/integration/integ.mjs`, 393 + 1440) | 46 / 46 PASS |
| 134-screen walk (`tools/test/integration/walk134.mjs`) | 393×852 ko 131 reached + 3 n/a, en 131 + 3, 1440×900 130 + 4, iPad Pro 13 1024×1292 130 + 4, 1133×670 130 + 4 — 0 missed. Table: `/tmp/react-rw/walk134.md` |
| Fit sweep (50 key screens; iPhone SE / 16 / 16 Pro Max, iPad mini p+l, iPad Pro 13 p+l, Split View 320 / 507, Mac 800×600 / 1280×800 / 1440×900 / 1920×1080; ko + en) | 0 horizontal overflow, nothing cut off, 0 console errors. Remaining probe lines are not layout faults: the open ⋯ menu covering its own card, and controls that the probe can't reach without scrolling the page (checked by hand: they scroll clear of the tab bar) |

n/a screens (preview build): 06 홈 화면에 추가 안내 and 121 설정 > 앱 (need the PWA — reached on the root build, see Go-live), 152 pricing.html (stays a static page),
02 헤더 ⋯ 메뉴 on ≥ 561 px (설정 / 전체 화면 are header buttons there, as live).

## Go-live (2026-12-29)

Prepared: PWA + new service worker, iOS glue, root build (`npm run build:root`: title "Moment Cut", no noindex, live
canonical / OG / manifest tags, MediaPipe from `./lib/mediapipe`), `tools/assemble-site.mjs`, `.github/workflows/pages.yml`,
design tokens from `design/tokens/tokens.json`. Results on the assembled site served at `/momentcut/`: see the table below.

Still to do outside app/:
1. **GitHub**: Settings → Pages → Source: **GitHub Actions**, then push to `main`.
2. **iOS app**: `mobile/scripts/copy-web.mjs` must build `app/` with `npm run build:app` and assemble `mobile/www` with
   `node ../app/tools/assemble-site.mjs --dist ../app/dist-app --out www --native`, then copy
   `node_modules/@capacitor/core/dist/capacitor.js` to `www/capacitor.js` (the Vite index.html already loads `./capacitor.js`
   before the bundle; no `js/config.js` / `js/native.js` tag injection any more), then `npx cap sync ios` and rebuild.
3. Repo `.gitignore`: `_site/`, `app/node_modules/`, `app/dist/`, `app/dist-app/` (app/.gitignore covers the app ones).

Results on the assembled site (`/tmp/react-rw/site`, built with `npm run build:root` + `tools/assemble-site.mjs`, served at
`/momentcut/`; a CI-like clean checkout → `npm ci` → workflow steps gives a byte-identical `_site`):

| Test | Result |
|---|---|
| Integration (`integ.mjs`, `SITE=`, 393 + 1440) | 46 / 46 PASS, 0 console errors |
| 134-screen walk | 393×852 ko 133 reached + 1 n/a (152 pricing.html), en 133 + 1, 1440×900 ko 132 + 2 (also 02 ⋯ menu ≥ 561 px) — 0 missed; 06 홈 화면에 추가 안내 and 121 설정 > 앱 now reached |
| Fit sweep, 50 key screens (iPhone SE 375×567, 320 / 1106 Split View, iPad 1024×1292 + 1133×670, Mac 800×600 / 1920×1080, 1440×900 en) | all reached, 0 missed, 0 console errors; probe lines only the known non-faults (open ⋯ menu over its own card on 95, controls below the fold on 35 / 72) |
| Core pixel parity (`golive/rw-parity-site.mjs`, live `/live/momentcut/` vs site `/momentcut/`) | 6 / 6 identical (0 differing pixels) |
| Takeover from the live sw.js (`golive/takeover.mjs`) | 23 / 23 PASS: old prompt → 1 tap → React; plain reload → React, its prompt activates the new worker; `momentcut-2026-12-28.3` cache deleted, only `momentcut-v2-<hash>` left; 4 / 4 localStorage keys, gallery (1 item + blob), saved frame, login record kept; offline reload from the precache |
| iOS glue + install help (`golive/native.mjs`) | 10 / 10 PASS |
| Tokens round trip (`tools/tokens-to-css.mjs`) | 133 / 133 existing values identical (+ 3 new `--mc-fw-*`), byte-identical on regeneration, legacy `value/type` format gives the same bytes |
