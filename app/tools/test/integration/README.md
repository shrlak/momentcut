# integration tests (after the four areas were merged)

Run from a copy of `../together/` next to its `env.mjs` / `stub.js` (they use the in-process Worker, the backend stub and a
local PeerServer, see `../together/h.mjs`), with `NEXT=<built dist>`:

- `node integ.mjs` — the shared-file wiring: English dictionary blocks + toasts, MC.requirePro → React paywall,
  타임캡슐 banner on the start screen, 내 프레임 tiles on the frame picker, a theme over a custom frame keeps its studio
  fields, CamStage / CamPanel in the camera, MC.camShoot, 촬영 옵션 → 설정 page and back, editor `#out`, ••• sheet entries
  (메시지, 타임캡슐, 선물), 4×6 print, save format, 행사 모드 hiding, 날짜·날씨 도장 page, guest pages (?remote ?relay ?album)
  replacing the app. 393×852 and 1440×900. 2026-12-29: 46 / 46 pass.
- `node walk134.mjs <w>x<h> [ko|en] [--mobile 0|1] [--only id,…]` — reaches each of the 134 screens of
  `design/screens.json`, screenshots it to `/tmp/react-rw/walk134/shots/<w>x<h>-<lang>/` and runs the fit probe
  (`/tmp/fit-test/probe.js`: horizontal overflow, controls cut off / covered / off screen, text spilling out of buttons).
  Writes `/tmp/react-rw/walk134/<w>x<h>-<lang>.json`; in English also the dictionary misses.
- `sweep.sh` — the full walk at 393×852 (ko, en), 1440×900 and 1024×1292, and the key screens at the other iPhone / iPad /
  Split View / Mac sizes, two at a time.
