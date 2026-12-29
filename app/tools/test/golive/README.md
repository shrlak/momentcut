# go-live tests (the React build served as the live site at /momentcut/)

Build and assemble first (from a build copy with node_modules, see app/README.md):
`npm run build:root && node tools/assemble-site.mjs --out /tmp/react-rw/site` (and for the iOS checks
`npm run build:app && node tools/assemble-site.mjs --dist dist-app --out /tmp/react-rw/www-test --native`).
Run from a folder that has `@sparticuz/chromium` (e.g. `/tmp/design/br`).

- `takeover.mjs` — serves the LIVE vanilla site (repo root + its `sw.js`) at `http://localhost:9555/momentcut/`, lets the old
  worker install, seeds a saved frame / gallery item / settings / a stand-in Firebase login record through the live modules,
  then serves `$SITE` at the same origin + path. Scenario A: the old page's own js/pwa.js prompt → one tap → React.
  Scenario B: a plain reload already shows React, its prompt switches the worker. Checks old `momentcut-` caches are gone,
  every localStorage key and IndexedDB record kept, 설정 > 앱, an offline reload from the precache, the precache lists.
- `native.mjs` — the iOS build with a stub `window.Capacitor` (Media / Share / Haptics record their calls): album save from
  저장, `<a download>`, `MC.saveBlob`, the saved bar + 공유하기, the haptic hook, no worker, no 전체 화면; then the web build
  with an iPhone UA: 설정 > 앱 → 📲 앱으로 설치 → the 홈 화면에 추가하기 steps (ko + en).
- `rw-parity-site.mjs` (+ `rw-test-site.mjs`) — the core pixel parity (6 strips) between the live app at `/live/momentcut/`
  and the site at `/momentcut/`; compare the PNGs in `/tmp/react-rw/golive/parity` (0 differing pixels expected).
- The integration suite and the 134-screen walk / fit sweep run unchanged with `SITE=/tmp/react-rw/site` (the harness
  `../together/h.mjs` then serves the site at `/momentcut/` and the live app at `/live/momentcut/`).
