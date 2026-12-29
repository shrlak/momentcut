# Moment Cut — React app

The React + TypeScript rewrite of Moment Cut, built so a designer can restyle everything in components.
It is ready to **replace the live vanilla site** at `shrlak.github.io/momentcut/` (see "Replacing the live site" below):
`.github/workflows/pages.yml` builds this folder and deploys it with the static pages once Pages is switched to
GitHub Actions. Until then the live site is still the repo-root `index.html` + `js/*.js`.

What is ported and what is not: **[PARITY.md](PARITY.md)**.

## Run

```sh
cd app
npm ci               # react 18, vite 7, @vitejs/plugin-react, typescript (package-lock.json)
npm run dev          # http://localhost:5173/momentcut/next/   (add ?demo for the demo camera)
npm run build:root   # the live site build: type-check + Vite build with base /momentcut/ into app/dist (+ dist/sw.js)
npm run site -- --out ../_site   # dist + the static pages, lib/, frames/ … = the folder GitHub Pages serves
npm run build:app    # the iOS app build: base /, capacitor.js first, no service worker, into app/dist-app
npm run build        # the side-by-side preview at /momentcut/next/ (noindex, no service worker)
npm run tokens       # design/tokens/tokens.json → src/styles/tokens.css (see design/tokens/README.md)
npm run extract      # re-generate src/engine/legacy/* and public/legacy/* from the live files (after the live app changes)
```

Note: the shared project folder can't hold `node_modules` symlinks; build in a local copy (`cp -r app /tmp/x && cd /tmp/x && npm ci && npm run build:root`)
— with `design/tokens/` next to it (`/tmp/design/tokens`), since `build:root` checks the tokens; pass `--root <repo>` to `tools/assemble-site.mjs` there.

## Folder map

```
app/
  index.html              page shell (fonts = the same Google Fonts as the live app)
  vite.config.ts          base path (MC_BASE), preview noindex, iOS capacitor.js, dist/sw.js
  tools/extract-engine.mjs  generates the engine from the live app (read-only on live files)
  tools/assemble-site.mjs   dist + the repo-root static files → the deployed site (workflow + local tests)
  tools/sw.template.js      the service worker; tools/sw-build.mjs fills in its precache list + version hash
  tools/tokens-to-css.mjs   design/tokens/tokens.json → src/styles/tokens.css
  public/legacy/          live service scripts, copied verbatim (backend, auth, billing, library, wallet, firebase, peerjs, qrcode)
  public/icons/           app icons (copied)
  src/
    main.tsx              loads fonts, mounts <App/>
    App.tsx               routes, header, tab bar, boot (services, music, ambience)
    router.ts             tiny hash router (#/edit …)
    styles/tokens.css     design tokens as CSS variables — GENERATED from ../design/tokens/tokens.json (restyle there / in Figma)
    styles/global.css     page background, base type
    components/           reusable UI (each has a .module.css)
      Button, Controls (Segmented, Chips, Switch, Field, Card), Sheet, Toast, Icon, Brand (wordmark/mark/hero),
      Header, TabBar, Page, StripCanvas (shows a composed 4-cut), FrameControls (count/layout + theme grid)
    screens/              one file per screen (+ .module.css)
    engine/               everything that is not UI — no styling in here
      legacy/             GENERATED (do not edit): core.js (data, layouts, canvas drawing, compose, music…), i18n, icons
      index.ts            typed engine API + editor actions
      store.ts            useEngine() — re-render on engine changes
      camera.ts           camera, countdown, shooting, session video
      export.ts           save / copy / print / QR send & receive
      account.ts          profile, phone (every country), consent, birthday Moments, promo, invite
      services.ts         loads public/legacy/* on window.MC (same server calls, storage keys, login)
      i18n.ts             t('한국어') → current language
      pwa.ts              MC.pwa: service worker registration, update prompt, install (js/pwa.js) — UI in components/PwaHost.tsx
      native.ts           iOS app glue: album save, share sheet, haptics (js/native.js) — bar in components/NativeBar.tsx
```

## Where each screen lives

| Route / link | Screen | File |
|---|---|---|
| `#/` | 처음 화면 (일반 · 생일) | `screens/Home.tsx` |
| `#/start` | 촬영 시작 (+ 손님 폰 배너, 타임캡슐 배너) | `screens/Start.tsx` |
| `#/frame` | 프레임 고르기 (+ 내 프레임 tiles) | `screens/FramePick.tsx`, `screens/frames/MyFrameTiles.tsx` |
| `#/shoot` | 촬영 (+ 같이 찍기 / 리모컨 overlays, 포즈 · 동작 셔터) | `screens/Camera.tsx`, `screens/together/CamExtras.tsx`, `screens/extras/*` |
| `#/select` | 사진 고르기 | `screens/Select.tsx` |
| `#/edit` | 꾸미기 + 저장/QR, 낙서, 보정, 만들기 / 내 프레임, ••• (메시지, 타임캡슐, 선물, 움직이는 네컷, 더 만들기) | `screens/Editor.tsx` (+ `screens/extras`, `screens/frames/EditorTabs.tsx`, `screens/more`) |
| `?get=<id>` | 핸드폰으로 받기 | `screens/Receive.tsx` |
| `?remote=` · `?relay=` · `?album=` | 리모컨 폰 · 릴레이 친구 · 공유 앨범 (replace the app) | `screens/together/RemotePhone.tsx`, `Relay.tsx`, `SharedAlbum.tsx` |
| `?join=` · `?duo=` | 손님 폰 · 같이 찍기 손님 (inside the app) | `engine/together/guests.ts`, `duo.ts` |
| `?gift=` → `#/gift`, `?msg=` → `#/msg`, `?capsule=` | 선물 받기 · 메시지 재생 · 타임캡슐 | `screens/more/Gift.tsx`, `Message.tsx`, `Capsule.tsx` |
| `#/gallery` | 갤러리 (+ 우리 앨범) | `screens/Gallery.tsx`, `screens/more/Album.tsx` |
| `#/together` | 함께 tab | `screens/together/Together.tsx` |
| `#/relay`, `#/remote`, `#/guests`, `#/eventkit`, `#/evalbum`, `#/eventmode` | 릴레이, 폰 리모컨, 손님 폰 갤러리, 행사 맞춤, 행사 앨범, 행사 모드 | `screens/together/*` |
| `#/frames`, `#/frames/studio`, `#/market` | 프레임 tab: 내 프레임, 프레임 만들기, 프레임 마켓 | `screens/frames/*`, `screens/market/*` |
| `#/settings`, `#/settings/<page>` | 설정 (account, pricing, event, message, gift, capsule, save, sound, stamp, lang, data, info; `shoot` = 촬영 옵션, opened from the camera with `?from=cam`) | `screens/Settings.tsx`, `screens/more/settings/Panes.tsx` |
| `#/settings/account?v=profile\|wallet\|perks\|owned\|sales` | 내 계정 | `screens/Account.tsx`, `screens/market/OwnedSales.tsx` |
| `#/login` | 로그인 | `screens/Login.tsx` |
| `#/pricing` | → `#/settings/pricing` (요금제); the paywall is a sheet (`MC.requirePro`) | `screens/Pricing.tsx`, `screens/more/Paywall.tsx` |
| header ••• | 메뉴 | `screens/MenuSheet.tsx` |

Routes are registered in `App.tsx` (core screens) and in each area plug file `src/areas/<area>.tsx` (`routes`, `EN`).
Dialogs that can open on any screen are mounted once: `screens/more/MoreHost.tsx` (in the header), the together area's
`screens/together/Bridge.tsx` and the extras area's `screens/extras/Host.tsx` (own React roots).

## For the designer

- **Colours, fonts, radii, shadows, spacing**: `../design/tokens/tokens.json` (Tokens Studio for Figma can push it straight
  from Figma; see `../design/tokens/README.md`). It generates `src/styles/tokens.css`, whose `--mc-*` variables every component
  uses; edition tints are the `edition/<id>` sets (`body.ed-basic`, `body.ed-bday` …). Don't edit tokens.css by hand.
- **One component's look**: its `*.module.css` next to the `.tsx` (class names are local to the file).
- **Layout of a screen**: `src/screens/<Screen>.tsx` (markup) + `<Screen>.module.css`.
- **Text**: write Korean in the component, wrapped in `t('…')`; English comes from the live dictionary
  (`../js/i18n-en.js`, every block, merged by `engine/i18n.ts`). A new Korean string needs an English entry in
  `engine/i18n-extra.ts` or the area's `EN` map (or the English UI shows Korean).
- **Don't restyle the photo strip in CSS** — it is drawn on canvas by the engine (`compose()`); frames and decorations
  are engine data. CSS only sizes the canvas box (`StripCanvas className`).
- Things that must stay: 44 px minimum touch targets, the 5 bottom tabs, the strip preview being the visual focus.

## How the engine stays identical to the live app

`tools/extract-engine.mjs` copies the non-UI sections of the live `index.html` script verbatim into
`src/engine/legacy/core.js` (the UI sections are rewritten in React). The service modules are copied verbatim into
`public/legacy/`. So frames, canvas output, server calls, localStorage keys (`merrycut:v1`, `merrycut:cfg:<edition>`,
`momentcut:lang`, …) and IndexedDB (`momentcut-library`) are the live app's.
Because the preview is on the same origin, it **shares the live app's data and login** in the same browser.

Parity test: `/tmp/design/br/rw-parity.mjs` exports the same frames + synthetic photos + stickers from both apps
and compares the PNGs pixel by pixel (Pillow); `/tmp/design/br/rw-walk.mjs <w>x<h> [en]` walks home → frame → shoot
(demo camera) → select → editor panels → settings/login/pricing/gallery and fails on console errors.
Copies are in `tools/test/` (run them from a folder that has `@sparticuz/chromium` installed, e.g. `/tmp/design/br`; they
expect the Google Fonts cache in `/tmp/design/fonts` and the build in `/tmp/react-rw/work/dist` — set `NEXT=` to change it).

## Replacing the live site

Everything is prepared; the switch is a repository setting plus a push:

1. **Settings → Pages → Build and deployment → Source: GitHub Actions** (instead of "Deploy from a branch").
2. Push to `main`: `.github/workflows/pages.yml` runs `tokens-to-css`, `npm ci` + `npm run build:root` in `app/`, then
   `tools/assemble-site.mjs --out _site` (dist + about/photos/pricing/privacy/terms/support pages, `lib/` incl. MediaPipe,
   `frames/`, `icons/`, `site/`, the `js/` files those pages load, robots, sitemap, og-image, manifest — never server/,
   mobile/, store/, design/, firebase/, app sources or the old index.html / sw.js) and deploys `_site`.

How returning visitors move over: the new `sw.js` has the same URL and scope as the old one, so browsers install it as an
update. A page that is still the old app shows its own "새 버전이 있어요 · 새로고침" prompt (one tap → React app); a plain
reload already gets the React index.html (the old worker serves pages network-first) and the React app's own prompt then
activates the new worker, which deletes the old `momentcut-…` caches. localStorage / IndexedDB / the login are untouched
(same origin). Tested in `tools/test/golive/takeover.mjs`. GitHub Pages caches pages for up to 10 minutes, so a visitor can
see the old app for that long after a deploy. Debug: `?nosw=1` unregisters the worker and clears its caches (as before).

The iOS app: `npm run build:app`, then `node app/tools/assemble-site.mjs --dist app/dist-app --out mobile/www --native`,
copy `@capacitor/core/dist/capacitor.js` into `mobile/www/`, `npx cap sync ios` (what `mobile/scripts/copy-web.mjs` must do;
see the go-live notes in PARITY.md). Tests: `tools/test/integration/README.md`, `tools/test/golive/README.md`.
