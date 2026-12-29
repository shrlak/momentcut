# Comparison of the drawing engine with the web app

`MomentEngine` is a port of `app/src/engine/legacy/core.js` and `official-art.js`. `run.mjs` proves that both draw the same picture.

## What it proves

1. `engine-probe` (Swift, `MomentKit/Tools/engine-probe`) draws every case on a `RecordingCanvas`, which writes the canvas calls down.
2. `run.mjs` plays these calls on a real canvas in Chromium and lets the web engine draw the same case beside it.
3. Every pixel is compared. A case is "identical" when the size is the same and no colour channel differs by more than 1 of 255.

Text widths come from the browser, so both sides use the same fonts. The date is fixed to 2026-12-29 14:20 in Seoul.

It does **not** prove how `CGCanvas` paints on iPhone and Mac (Apple's fonts, shadows, edges), nor what other features draw through
`StripLayer`. Look at those on a device.

| Cases | File | What |
| --- | --- | --- |
| helper cases (`--fn`) | `helpers-*.mjs` and `Helpers*.swift` with the same calls | single drawings, backgrounds, stickers, official frames, dates, layouts, filters, default texts |
| compose cases | `cases.mjs` | whole strips: all presets, editions × layouts, every decoration, date form, border and font, official frames, stickers, studio options |

## How to run it

Needs Node, Playwright with Chromium, and Swift. Each line takes up to about a minute; the lines can run side by side.

```sh
cd apple/tools/engine-parity
node run.mjs --fn
node run.mjs --only preset-,gap-
node run.mjs --only layout-,official-,border-
node run.mjs --only top-,corner-,bottom-,font-,colour-,stickers,studio-bg
node run.mjs --only date-
node run.mjs --footer --only preset-mc,layout-,official-,stickers
```

- `--only a,b` takes the cases whose name contains one of the texts. The four compose lines together are all of them; the output says "x of all y".
- `--keep <folder>` keeps the recorded calls and, for a case that differs, `<case>.web.png` and `<case>.swift.png`. The folder is emptied first.
- `--package <folder>` takes another copy of `MomentKit`.

A new helper case needs the same name and the same calls in a `helpers-*.mjs` and in the Swift file beside it.

## The one wanted difference

In the web app's `drawMcBrand` the line `ctx.font=font(fs)` hangs behind a `//` comment, so "Moment Cut" in the footer is drawn in
10px sans-serif. The app draws it in the intended font and size. For the comparison the probe sets `Engine.webFooterBug = true` and
repeats the mistake. `--footer` goes the other way: it repairs the served copy of the web code and compares the footer the app really draws.
When the web app is repaired, remove the flag and `--footer`.

## Last result (2026-12-29, Linux, Chromium)

| Run | Identical |
| --- | --- |
| helper cases | 554 of 554 |
| compose cases | 375 of 375 (144 + 88 + 135 + 8) |
| `--footer`, the line above | 106 of 106 |

`music.mjs` compares the music player; its own first lines explain it.

`studio.mjs` compares the frame studio: checking of frames from outside, editing, sizes, and with `--files` the frame files in both directions (website, app, website). Its pictures are the `studio-` cases of `run.mjs`.
