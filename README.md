# Moment Cut

**한국어** · [English](#english)

웹과 iPhone·iPad에서 찍는 네컷 포토부스예요. 여러 장을 찍고, 마음에 드는 컷을 고르고, 프레임으로 꾸며서 저장하거나 QR로 폰에 받아요.

- 웹: **https://shrlak.github.io/momentcut/** (설치 없이 브라우저에서 바로 — 컴퓨터, 폰, 태블릿)
- 앱: **iPhone · iPad용 iOS 앱** (App Store 출시 준비 중). 네이티브 앱은 iOS 하나뿐이고, 다른 기기는 웹(홈 화면에 추가 가능)으로 써요.
- 소개 [about.html](https://shrlak.github.io/momentcut/about.html) · 요금제 [pricing.html](https://shrlak.github.io/momentcut/pricing.html) · 고객지원 [support.html](https://shrlak.github.io/momentcut/support.html) · [개인정보 처리방침](https://shrlak.github.io/momentcut/privacy.html) · [이용약관](https://shrlak.github.io/momentcut/terms.html)

## 에디션
🎄 크리스마스 · 🪁 설날 · 💘 발렌타인 · 🎓 졸업 · 🎂 생일. 에디션마다 프레임, 스티커, 음악(저작권이 끝난 곡과 직접 만든 곡)이 달라요. 장식 없는 기본 프레임(단색 + 로고 + 날짜)도 있어요.

## 주요 기능
- **촬영**: 웹캠·폰·아이패드 카메라, 타이머, 4컷·6컷·9컷, 필터와 보정, 배경 바꾸기, 포즈 가이드, 폰으로 셔터, 움직이는 네컷(GIF), 촬영 영상
- **프레임**: 기본·에디션 프레임, **프레임 만들기**(레이어, PNG 올리기, 글자·스티커·로고), 공유 코드로 주고받기
- **프레임 마켓**: 프레임을 올리고 받기. 유료 프레임은 **Moments**(1 Moment = $1)로 사요. 친구 초대·프로모 코드로 Moments를 받아요
- **친구와 같이 찍기**: 서로 다른 기기 두 대가 코드로 만나 한 프레임에 같이 찍어요(WebRTC). 릴레이 네컷도 있어요
- **행사 모드**: 무인 키오스크, 자동 초기화, 행사 로고·이름 프레임, 손님이 QR로 사진을 받아 가는 갤러리·행사 앨범
- **갤러리**: 기기 안 갤러리, 우리 앨범·공유 앨범, 사진 속 목소리·영상 메시지(QR)
- **한국어 / English**: 화면과 안내 페이지 모두
- **요금제**: 촬영·꾸미기·저장은 무료. **베이직 월 구독**, **프로 월 구독**, **행사 7일 이용권**(한 번 결제, 자동 갱신 없음), 내 프레임은 하나씩 결제. 가격은 [요금제](https://shrlak.github.io/momentcut/pricing.html)에서 지역 통화(₩/$/€)로 보여요

## 기술 스택
| 영역 | 사용 |
|---|---|
| 웹 | 정적 사이트(GitHub Pages), 빌드 없는 바닐라 JS 모듈(`js/`), 서비스 워커(`sw.js`)로 PWA |
| 로그인 | Firebase Authentication (Google, 카카오; 익명 로그인) |
| 서버 | Cloudflare Worker(`server/`) + D1 + KV, Cloudflare Realtime TURN |
| 결제 | 웹: Stripe Checkout(호스팅 결제창) · 앱: Apple 인앱 결제(RevenueCat) |
| 앱 | Capacitor로 감싼 iOS 앱(`mobile/`, iPhone·iPad 하나의 앱) |
| 기기 간 연결 | WebRTC (PeerJS 신호, TURN 중계) |

## 폴더 구조
```
index.html            앱 본체 (촬영·꾸미기 코어)
js/                   기능 모듈 (shell, billing, wallet, market, auth, i18n …) — 확장 API는 js/API.md
lib/                  내장 라이브러리 (Firebase SDK, PeerJS, QR, GIF …)
frames/               공식 프레임
about.html · pricing.html · photos.html · support.html · privacy.html · terms.html   안내·법적 페이지
site/                 안내 페이지용 CSS·이미지
sw.js · manifest.webmanifest · icons/   PWA
server/               Cloudflare Worker (src/, migrations*/, test/, wrangler.toml)
mobile/               Capacitor iOS 앱 (mobile/README.md)
store/                App Store 제출 자료와 체크리스트
dist/                 그 밖의 배포 경로 (PWA, Microsoft Store, Mac, 자기 도메인)
firebase/             로그인·서버 설정 안내 (firebase/README.md)
```

## 로컬에서 실행
카메라는 https나 `localhost`에서만 켜져요. 저장소 폴더에서 아무 정적 서버나 띄우면 돼요.
```bash
python3 -m http.server 8080      # 그다음 http://localhost:8080/
```
카메라 없이 보려면 주소 끝에 `?demo`를 붙여요. 서버(`js/backend-config.js`)가 설정되지 않아도 촬영·꾸미기·저장은 그대로 돼요.

## 배포
- **웹**: `main` 브랜치에 올리면 GitHub Pages가 자동으로 배포해요 (Settings › Pages › Deploy from a branch, `main` / root). `lib/`·`icons/`를 바꾸면 `sw.js`의 `VERSION`을 올려요.
- **서버** (`server/` 폴더):
  ```bash
  npx wrangler d1 migrations apply moment-cut --remote
  npx wrangler d1 migrations apply moment-cut-album --remote
  npx wrangler d1 migrations apply moment-cut-market --remote
  npx wrangler d1 migrations apply moment-cut-social --remote
  npx wrangler deploy
  ```
  비밀값은 `npx wrangler secret put …`으로만 넣어요 (저장소에 넣지 않아요). 자세한 설정은 `firebase/README.md`, `store/stripe-setup.md`.
- **iOS 앱**: `mobile/README.md` (Mac + Xcode, `npm run sync`, TestFlight → App Store). 제출 준비는 `store/checklist.md`.

## 테스트
```bash
cd server && npm test
```

---

<a id="english"></a>
## English

Moment Cut is a 4-cut photo booth for the web and for iPhone and iPad. Take a series of shots, pick your favourite cuts, decorate them with a frame, then save them or send them to your phone with a QR code.

- Web: **https://shrlak.github.io/momentcut/** (no install; works in the browser on computers, phones and tablets)
- App: **iOS app for iPhone and iPad** (App Store release in preparation). iOS is the only native app; every other device uses the website (which can be added to the home screen).
- [About](https://shrlak.github.io/momentcut/about.html) · [Pricing](https://shrlak.github.io/momentcut/pricing.html) · [Support](https://shrlak.github.io/momentcut/support.html) · [Privacy](https://shrlak.github.io/momentcut/privacy.html) · [Terms](https://shrlak.github.io/momentcut/terms.html)

### Editions
🎄 Christmas · 🪁 Seollal (Korean New Year) · 💘 Valentine's · 🎓 Graduation · 🎂 Birthday. Each edition has its own frames, stickers and music (public-domain tunes and original pieces). A plain basic frame (solid colour + logo + date) is always there.

### Features
- **Shooting**: webcam, phone or iPad camera, timer, 4 / 6 / 9 cuts, filters and retouch, background replace, pose guide, phone as a remote shutter, moving 4-cut (GIF), session video
- **Frames**: built-in and edition frames, **frame maker** (layers, PNG upload, text, stickers, logo), share codes
- **Frame market**: list and get frames; paid frames cost **Moments** (1 Moment = $1); invites and promo codes give Moments
- **Shoot together**: two devices meet with a code and shoot into one frame (WebRTC); Relay 4-cut
- **Event mode**: unattended kiosk, auto reset, event logo/name frames, guest QR gallery and event album
- **Galleries**: on-device gallery, Our album / shared albums, voice and video messages inside photos (QR)
- **Korean / English** UI and pages
- **Plans**: shooting, decorating and saving are free. **Basic monthly**, **Pro monthly**, and the **Event 7-day pass** (one payment, no renewal); custom frames are bought one at a time. Prices show in your region's currency (₩/$/€) on the [pricing page](https://shrlak.github.io/momentcut/pricing.html).

### Tech stack
Static site on GitHub Pages with build-free vanilla JS modules (`js/`) and a service worker (PWA) · Firebase Authentication (Google, Kakao, anonymous) · Cloudflare Worker (`server/`) with D1, KV and Realtime TURN · Stripe Checkout on the web · Apple in-app purchases through RevenueCat in the app · Capacitor for the iOS app (`mobile/`, one universal iPhone + iPad app) · WebRTC (PeerJS signalling) between devices.

### Repository layout
See the tree above: `index.html` (core app), `js/` (feature modules; extension API in `js/API.md`), `lib/` (vendored libraries), `frames/`, the info and legal pages, `server/` (Worker), `mobile/` (iOS app), `store/` (App Store submission), `dist/` (other distribution: PWA, Microsoft Store, Mac, custom domain), `firebase/` (sign-in and server setup).

### Run locally
The camera only works on https or `localhost`. Serve the folder with any static server, e.g. `python3 -m http.server 8080`, then open `http://localhost:8080/`. Add `?demo` to try it without a camera. Without a configured backend (`js/backend-config.js`) shooting, decorating and saving still work.

### Deploy
- **Web**: push to `main`; GitHub Pages deploys automatically. Bump `VERSION` in `sw.js` when `lib/` or `icons/` change.
- **Server** (in `server/`): `npx wrangler d1 migrations apply <database> --remote` for `moment-cut`, `moment-cut-album`, `moment-cut-market` and `moment-cut-social`, then `npx wrangler deploy`. Secrets go in with `npx wrangler secret put …` only, never in the repo. Details: `firebase/README.md`, `store/stripe-setup.md`.
- **iOS app**: see `mobile/README.md` (Mac + Xcode, `npm run sync`, TestFlight, App Store) and `store/checklist.md`.

### Tests
`cd server && npm test`
