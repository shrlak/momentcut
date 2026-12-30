# MomentEngine

Draws the photo strip. The code is a port of the web app's engine (`app/src/engine/legacy/core.js`, `official-art.js`); function and
option names are the same, so a drawing is found by its name in both. It knows nothing about screens and also builds on Linux.

```swift
Engine.makeCanvas = { CGCanvas(width: $0, height: $1) }   // once, at the start of the app
let canvas = CGCanvas(width: 1, height: 1)                 // compose sets the size
compose(canvas, cfgFromPreset("mc_ivory", "basic"), photos, scale: 2, stickers: stickers)
```

## Which file draws what

| File in `Drawing/` | Draws |
| --- | --- |
| `Compose` | the whole strip in order: background, photos with borders, official art, decorations, texts, stickers |
| `Decorations` | top edge, photo corners, footer decorations, the Moment Cut mark and footer |
| `Filters` | the photo filters, as pixel math |
| `Backgrounds` | the list of all backgrounds `BGS`, and shared painting helpers |
| `BackgroundsPlain`, `…Xmas`, `…NewYear`, `…Valentine`, `…Graduation`, `…Birthday` | the backgrounds of one edition |
| `HelpersCommon` | snow, stars, trees, lights, bells, gifts |
| `HelpersNewYear`, `…Valentine`, `…Graduation`, `…Birthday` | the small drawings of one edition |
| `StickerArt` | the drawn stickers: key → drawing, name, edition |
| `OfficialArt`, `OfficialFrames` | 공식 프레임: the motifs, and the frames with their texts |

| File in `Model/` | Holds |
| --- | --- |
| `FrameConfig` | everything that describes one frame, `Sticker`, `StripLayout`, and the settings in `Engine` |
| `Catalog` | the option lists of the editor: filters, fonts, decorations, borders, stickers |
| `Presets` | the finished frame designs |
| `Editions` | the editions, their start values, opening of a stored frame |
| `Layouts` | the strip layouts: photo places, footer, number of photos |
| `Dates` | printed dates, season windows, texts that depend on the year |
| `Ambience`, `BackgroundColors` | the page colours that follow the chosen frame |

| File in `Canvas/` | Is |
| --- | --- |
| `Canvas2D` | the drawing surface, with the names of the web canvas |
| `CGCanvas` | the same on Core Graphics: what the app uses |
| `RecordingCanvas` | writes the calls down, for the comparison |
| `JS` | numbers and random values exactly as in JavaScript; the drawings depend on the last digit |

`Audio/` is the music player.

## Before you change a drawing

Change the web app too, or the strips differ between web and app. Then run the comparison: `apple/tools/engine-parity/README.md`.
`Engine.webFooterBug` belongs to that comparison only; the app leaves it `false`.
