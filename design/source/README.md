# How the pictures and the Figma files are made

`screens/*.mjs` holds the screens, `kit.mjs` and `kit.css` the parts they share, `../tokens.json` the values.

```bash
node ../tokens/build.mjs      # tokens.json → tokens.css and the app's Tokens.swift
node tools/strips.mjs         # the real strips and sample photos (drawn by the app's own engine) → assets/
node build.mjs                # every screen → ../app/**.webp, with layout checks (add an area or a screen id to draw only that)
node flow.mjs                 # the user flows and use cases of flows/*.mjs → ../flow/*.webp, ../user-flow.md and ../use-cases.md (after build.mjs)
node figma.mjs                # → ../figma/NN-*.fig, one per area (needs @open-pencil/cli 0.19, see the first lines of the file)
node web.mjs                  # the website as it is online → ../figma/10-web.fig (walks through the real site with a local server, 6 minutes)
node join.mjs                 # all of them in one file → ../figma/momentcut.fig
node pages.mjs                # the picture tables in ../README.md
```

The iPad is always upright: 834 × 1210 (iPhone 402 × 874, Mac 1280 × 832).

`build.mjs` reports: text that is cut or leaves its sheet, touch targets under 44 (Mac 28), overlaps, text under 11, contrast under 4.5:1, missing pictures.

When a `.fig` comes back from Figma, open it, compare it with the pictures in `../app`, and carry the changes into `tokens.json` and `screens/*.mjs` first, then into `apple/MomentCut/Screens`. Do not run `figma.mjs` over a returned file before its changes are carried over.
