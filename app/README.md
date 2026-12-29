# Moment Cut — React app (preview)

The React + TypeScript rewrite of Moment Cut, built so a designer can restyle everything in components.
It lives next to the live vanilla app and **does not change it**: the live site (`../index.html`, `../js/*.js`) keeps
running on GitHub Pages at `shrlak.github.io/momentcut/`. This app builds to `dist/` for a preview at
`shrlak.github.io/momentcut/next/` (not published yet).

What is ported and what is not: **[PARITY.md](PARITY.md)**.

## Run

```sh
cd app
npm install          # react 18, vite 7, @vitejs/plugin-react, typescript
npm run dev          # http://localhost:5173/momentcut/next/   (add ?demo for the demo camera)
npm run build        # type-check + static build into app/dist (base /momentcut/next/)
npm run extract      # re-generate src/engine/legacy/* and public/legacy/* from the live files (after the live app changes)
```
Build for another path: `MC_BASE=/momentcut/ npm run build`.

Note: the shared project folder can't hold `node_modules` symlinks; build in a local copy (`cp -r app /tmp/x && cd /tmp/x && npm install && npm run build`).

## Folder map

```
app/
  index.html              page shell (fonts = the same Google Fonts as the live app)
  vite.config.ts          base path /momentcut/next/
  tools/extract-engine.mjs  generates the engine from the live app (read-only on live files)
  public/legacy/          live service scripts, copied verbatim (backend, auth, billing, library, wallet, firebase, peerjs, qrcode)
  public/icons/           app icons (copied)
  src/
    main.tsx              loads fonts, mounts <App/>
    App.tsx               routes, header, tab bar, boot (services, music, ambience)
    router.ts             tiny hash router (#/edit …)
    styles/tokens.css     ★ design tokens (colours, type, radii, shadows, spacing) — restyle here first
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
```

## Where each screen lives

| Route | Screen | File |
|---|---|---|
| `#/` | 처음 화면 (일반 · 생일) | `screens/Home.tsx` |
| `#/start` | 촬영 시작 | `screens/Start.tsx` |
| `#/frame` | 프레임 고르기 | `screens/FramePick.tsx` |
| `#/shoot` | 촬영 | `screens/Camera.tsx` |
| `#/select` | 사진 고르기 | `screens/Select.tsx` |
| `#/edit` | 꾸미기 + 저장/QR | `screens/Editor.tsx` |
| `?get=<id>` | 핸드폰으로 받기 | `screens/Receive.tsx` |
| `#/gallery` | 갤러리 | `screens/Gallery.tsx` |
| `#/settings` | 설정 | `screens/Settings.tsx` |
| `#/settings/account` | 내 계정 | `screens/Account.tsx` |
| `#/login` | 로그인 | `screens/Login.tsx` |
| `#/pricing` | 요금제 / paywall | `screens/Pricing.tsx` |
| `#/frames`, `#/market`, `#/together` | 아직 옮기는 중 | `screens/Placeholder.tsx` |
| header ••• | 메뉴 | `screens/MenuSheet.tsx` |

## For the designer

- **Colours, fonts, radii, shadows, spacing**: `src/styles/tokens.css`. Every component uses these `--mc-*` variables.
  Edition tints are the `body.ed-basic`, `body.ed-bday` … blocks at the bottom.
- **One component's look**: its `*.module.css` next to the `.tsx` (class names are local to the file).
- **Layout of a screen**: `src/screens/<Screen>.tsx` (markup) + `<Screen>.module.css`.
- **Text**: write Korean in the component, wrapped in `t('…')`; English comes from the live dictionary
  (`../js/i18n-en.js`). New Korean strings need an English entry there (or the English UI shows Korean).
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
