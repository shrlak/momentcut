import Foundation

// Every background a frame can have, and the small painting helpers they share.
// To add one: write a `bg…` function in the file of its edition and add a row to that file's list.

/// All backgrounds in the order the pickers show them.
public let BGS: [Background] = BGS_XMAS + BGS_NY + BGS_VAL + BGS_GRAD + BGS_BDAY + BGS_PLAIN + officialBackgrounds() + [STUDIO_BG] + BGS_OWN

/// The person's own colour or photo. Always last in the list.
let BGS_OWN: [Background] = [
    Background(id: "custom", edition: nil, name: "단색", title: nil, text: nil, listed: true, hidden: false) { ctx, L, _, cfg, _ in
        paintAll(ctx, L, cfg.bgColor)
    },
    Background(id: "image", edition: nil, name: "내 사진", title: "#ffffff", text: "#f3f3f3", listed: true, hidden: true) { ctx, L, _, _, picture in
        guard let picture else {
            paintAll(ctx, L, "#333")
            return
        }
        drawCover(ctx, picture, StripLayout.Slot(x: 0, y: 0, w: L.W, h: L.H))
        paintAll(ctx, L, "rgba(0,0,0,.18)")
    },
]

/// Fills the area with the middle of the picture, without stretching it.
func drawCover(_ ctx: Canvas2D, _ img: any CanvasImage, _ s: StripLayout.Slot) {
    let ir = img.pixelWidth / img.pixelHeight
    let sr = s.w / s.h
    if ir > sr {
        let sh = img.pixelHeight
        let sw = sh * sr
        ctx.drawImage(img, (img.pixelWidth - sw) / 2, 0, sw, sh, s.x, s.y, s.w, s.h)
    } else {
        let sw = img.pixelWidth
        let sh = sw / sr
        ctx.drawImage(img, 0, (img.pixelHeight - sh) / 2, sw, sh, s.x, s.y, s.w, s.h)
    }
}

// MARK: - Shared by the background files

typealias BackgroundPainter = (_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) -> Void

/// A row of the lists: a background that needs neither the settings nor a photo.
func background(_ id: String, _ edition: String?, _ name: String, _ title: String, _ text: String, _ paint: @escaping BackgroundPainter) -> Background {
    Background(id: id, edition: edition, name: name, title: title, text: text, listed: true, hidden: false) { ctx, L, R, _, _ in
        paint(ctx, L, R)
    }
}

/// Fills the whole strip.
func paintAll(_ ctx: Canvas2D, _ L: StripLayout, _ paint: any CanvasPaint) {
    ctx.fillStyle = paint
    ctx.fillRect(0, 0, L.W, L.H)
}

/// Fills the whole strip with a gradient from top to bottom.
func paintDown(_ ctx: Canvas2D, _ L: StripLayout, _ top: String, _ bottom: String) {
    let g = ctx.createLinearGradient(0, 0, 0, L.H)
    g.addColorStop(0, top)
    g.addColorStop(1, bottom)
    paintAll(ctx, L, g)
}

/// Fills the whole strip with a gradient from corner to corner; the colours are spread evenly.
func paintDiagonal(_ ctx: Canvas2D, _ L: StripLayout, _ colors: [String]) {
    let g = ctx.createLinearGradient(0, 0, L.W, L.H)
    for (i, color) in colors.enumerated() {
        g.addColorStop(Double(i) / Double(colors.count - 1), color)
    }
    paintAll(ctx, L, g)
}

/// A filled circle in the current colour.
func paintDot(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
    ctx.beginPath()
    ctx.arc(x, y, r, 0, 7)
    ctx.fill()
}

/// A line in the current stroke colour.
func paintLine(_ ctx: Canvas2D, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
    ctx.beginPath()
    ctx.moveTo(x1, y1)
    ctx.lineTo(x2, y2)
    ctx.stroke()
}

/// A band from x0…x1 at the top edge to the same width moved by `shift` at the bottom edge.
func paintSlant(_ ctx: Canvas2D, _ L: StripLayout, _ x0: Double, _ x1: Double, _ shift: Double) {
    ctx.beginPath()
    ctx.moveTo(x0, 0)
    ctx.lineTo(x1, 0)
    ctx.lineTo(x1 + shift, L.H)
    ctx.lineTo(x0 + shift, L.H)
    ctx.closePath()
    ctx.fill()
}

/// Upright bars, every `step` from `start` on.
func paintColumns(_ ctx: Canvas2D, _ L: StripLayout, _ start: Double, _ step: Double, _ width: Double) {
    steps(start, L.W, step) { x, _ in ctx.fillRect(x, 0, width, L.H) }
}

/// Level bars, every `step` from `start` on.
func paintRows(_ ctx: Canvas2D, _ L: StripLayout, _ start: Double, _ step: Double, _ height: Double) {
    steps(start, L.H, step) { y, _ in ctx.fillRect(0, y, L.W, height) }
}

/// Counts 0, 1, 2 … while the number is below `limit`, which may be a fraction ("one per 2500 square pixels").
func times(_ limit: Double, _ body: (Int) -> Void) {
    var i = 0
    while Double(i) < limit {
        body(i)
        i += 1
    }
}

/// Goes from `start` in steps while below `end`. The step is added up, not multiplied, so that fractions land where the web app puts them.
func steps(_ start: Double, _ end: Double, _ step: Double, _ body: (_ value: Double, _ index: Int) -> Void) {
    var v = start
    var i = 0
    while v < end {
        body(v, i)
        v += step
        i += 1
    }
}
