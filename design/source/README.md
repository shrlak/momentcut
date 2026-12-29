# How the pictures and the Figma files are made

`screens/*.mjs` holds the screens, `kit.mjs` and `kit.css` the parts they share, `../tokens.json` the values.

```bash
node ../tokens/build.mjs      # tokens.json → tokens.css and the app's Tokens.swift
node tools/strips.mjs         # the real strips and sample photos (drawn by the app's own engine) → assets/
node build.mjs                # every screen → ../app/**.webp, with layout checks (add an area or a screen id to draw only that)
node figma.mjs                # → ../figma/*.fig (needs @open-pencil/cli 0.19, see the first lines of the file)
node flow.mjs --fig          # the user flow and the use case → ../flow/*.webp and ../figma/00-flow.fig (after build.mjs)
node pages.mjs                # the picture tables in ../README.md
```

`build.mjs` reports: text that is cut or leaves its sheet, touch targets under 44 (Mac 28), overlaps, text under 11, contrast under 4.5:1, missing pictures.

When a `.fig` comes back from Figma, open it, compare it with the pictures in `../app`, and carry the changes into `tokens.json` and `screens/*.mjs` first, then into `apple/MomentCut/Screens`. Do not run `figma.mjs` over a returned file before its changes are carried over.
