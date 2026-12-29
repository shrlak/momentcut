# extras tests (낙서, 보정·배경, 움직이는 네컷, 플립북, 입체, 도장, 반려동물, 옷 색, 포즈, 동작 셔터)

Run from a folder whose node_modules has `@sparticuz/chromium` (e.g. copy this folder next to `../rw-test.mjs` into `/tmp/design/br/…`),
with `NEXT=<built dist>`:

- `node parity-x.mjs` — same synthetic shots + extension state in the live app and this app; writes PNG/GIF pairs to
  `/tmp/react-rw/parity-extras/`; `python3 cmp.py` compares them (doodle, 보정, scenes, cut-out over scene/blur, stamp,
  motion GIF bytes, tilt, flipbook frame, pet stickers). 2026-12-29: all 0 diff / byte-identical.
- `node walk.mjs 393x852 [en]` — shoot (demo camera) → editor → 낙서 stroke, 만들기/내 프레임, 사진 (배경 흐리게), ••• sheet,
  움직이는 네컷, 더 만들기 → each maker, #/settings/shoot; screenshots to `/tmp/react-rw/shots-extras/`, fails on console errors.
- `node cam.mjs 393x852 next|live` — pose card during the countdown, gesture chip, pet sound cue, options sheet.
- `node func.mjs` — mission card/box, pet sticker row, doodle Ctrl+Z / Shift+Z / Esc, gesture model load.
