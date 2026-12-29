import Foundation

/// Puts a whole strip together: background, photos, decorations, texts, stickers.

/// The places in the drawing order where other features draw on the strip.
public enum LayerStage: Sendable {
    /// after the background, under the photos
    case background
    /// after the photos, under decorations and texts
    case photos
    /// after the texts, under the stickers
    case compose
    /// over everything
    case top
}

/// Something that draws on the strip at one or more stages (frame studio, watermark, doodles …).
/// It is called once per stage, between save() and restore(), in layout units.
public protocol StripLayer {
    func draw(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, scale: Double, stage: LayerStage)
}

public let EMOJI_FONT = "'Apple Color Emoji','Segoe UI Emoji','Noto Color Emoji',sans-serif"

// MARK: pieces

private let phLock = NSLock()
nonisolated(unsafe) private var phCache: [Int: Canvas2D] = [:]

/// Forgets the drawn placeholders. Needed after `Engine.makeCanvas` changed.
public func resetPlaceholders() {
    phLock.lock()
    phCache = [:]
    phLock.unlock()
}

/// Stands in for a photo that is not there yet: a figure on a pastel ground.
public func placeholder(_ i: Int) -> any CanvasImage {
    phLock.lock()
    defer { phLock.unlock() }
    if let done = phCache[i] { return done }
    let c = Engine.makeCanvas(400, 300)
    c.fillStyle = ["#f0c9cf", "#c9dcef", "#cfe8d4", "#f6e2b6"][i % 4]
    c.fillRect(0, 0, 400, 300)
    c.fillStyle = "rgba(255,255,255,.55)"
    c.beginPath()
    c.arc(200, 128, 52, 0, 7)
    c.fill()
    c.beginPath()
    c.ellipse(200, 300, 110, 90, 0, 0, 7)
    c.fill()
    phCache[i] = c
    return c
}

/// Sets the font (`tpl` with "{s}" for the size) and makes it smaller until the text fits. Returns the size.
@discardableResult
func fitFont(_ ctx: Canvas2D, _ tpl: String, _ size: Double, _ text: String, _ maxW: Double) -> Double {
    var s = size
    ctx.font = tpl.replacingOccurrences(of: "{s}", with: js(s))
    while s > 8 && ctx.measureText(text) > maxW {
        s *= 0.92
        ctx.font = tpl.replacingOccurrences(of: "{s}", with: js(s))
    }
    return s
}

/// `v.toFixed(3)` for numbers from 0 to 1.
private func fixed3(_ v: Double) -> String {
    let scaled = v * 1000
    let isExact = (-scaled).addingProduct(v, 1000) == 0
    // printf sends an exact half to the even neighbour, JavaScript sends it up.
    if isExact && scaled - scaled.rounded(.down) == 0.5 { return String(format: "%.3f", (scaled + 0.5) / 1000) }
    return String(format: "%.3f", v)
}

/// One photo with its border. The studio's radius, shadow and extra border take the second way.
func drawPhoto(_ ctx: Canvas2D, _ img: any CanvasImage, _ s: StripLayout.Slot, _ cfg: FrameConfig, _ L: StripLayout? = nil) {
    let b = cfg.border
    let col = cfg.borderColor
    let radius = cfg.slotRadius.flatMap { $0.isFinite ? max(0, $0) : nil }
    let shadow = cfg.slotShadow.flatMap { $0.isFinite ? min(1, max(0, $0)) : nil } ?? 0
    let line = cfg.slotBorder.flatMap { $0.w.isFinite && $0.w > 0 && isHexColor($0.c) ? $0 : nil }
    if radius != nil || shadow > 0 || line != nil {
        drawStudioPhoto(ctx, img, s, cfg, k: L?.k ?? 1, radius: radius, shadow: shadow, line: line)
        return
    }

    if b == "white" {
        ctx.fillStyle = col
        ctx.fillRect(s.x - 8, s.y - 8, s.w + 16, s.h + 16)
    }
    if b == "card" {
        ctx.save()
        ctx.shadowColor = "rgba(40,25,10,.3)"
        ctx.shadowBlur = 14
        ctx.shadowOffsetY = 5
        ctx.fillStyle = col
        ctx.fillRect(s.x - 6, s.y - 6, s.w + 12, s.h + 12)
        ctx.restore()
    }
    if b == "round" {
        rr(ctx, s.x - 7, s.y - 7, s.w + 14, s.h + 14, 16)
        ctx.fillStyle = col
        ctx.fill()
    }
    ctx.save()
    if b == "round" {
        rr(ctx, s.x, s.y, s.w, s.h, 11)
        ctx.clip()
    }
    drawCover(ctx, img, s)
    ctx.restore()
    if b == "line" {
        ctx.strokeStyle = col
        ctx.lineWidth = 4
        ctx.strokeRect(s.x - 2, s.y - 2, s.w + 4, s.h + 4)
    }
    if b == "dash" {
        ctx.save()
        ctx.strokeStyle = col
        ctx.lineWidth = 3
        ctx.setLineDash([10, 7])
        ctx.strokeRect(s.x - 8, s.y - 8, s.w + 16, s.h + 16)
        ctx.restore()
        ctx.strokeStyle = col
        ctx.lineWidth = 2
        ctx.strokeRect(s.x, s.y, s.w, s.h)
    }
}

private func drawStudioPhoto(_ ctx: Canvas2D, _ img: any CanvasImage, _ s: StripLayout.Slot, _ cfg: FrameConfig,
                             k: Double, radius: Double?, shadow: Double, line: FrameConfig.SlotBorder?) {
    let b = cfg.border
    let col = cfg.borderColor
    let r = radius.map { $0 * k } ?? (b == "round" ? 11 : 0)
    let pad: Double = ["white": 8, "card": 6, "round": 7][b] ?? 0
    /// The photo's outline, `p` further out.
    func box(_ p: Double) {
        rr(ctx, s.x - p, s.y - p, s.w + 2 * p, s.h + 2 * p, r > 0 ? r + p : 0)
    }

    ctx.save()
    if shadow > 0 {
        ctx.shadowColor = "rgba(0,0,0,\(fixed3(0.5 * shadow)))"
        ctx.shadowBlur = 26 * k * shadow
        ctx.shadowOffsetY = 9 * k * shadow
    } else if b == "card" {
        ctx.shadowColor = "rgba(40,25,10,.3)"
        ctx.shadowBlur = 14
        ctx.shadowOffsetY = 5
    }
    if pad > 0 {
        box(pad)
        ctx.fillStyle = col
        ctx.fill()
    } else if shadow > 0 {
        box(0)
        ctx.fillStyle = "#000"
        ctx.fill()
    }
    ctx.restore()

    ctx.save()
    box(0)
    ctx.clip()
    drawCover(ctx, img, s)
    if let line {
        box(0)
        ctx.strokeStyle = line.c
        ctx.lineWidth = min(line.w, 30) * k * 2
        ctx.stroke()
    }
    ctx.restore()

    if b == "line" {
        box(2)
        ctx.strokeStyle = col
        ctx.lineWidth = 4
        ctx.stroke()
    }
    if b == "dash" {
        ctx.save()
        box(8)
        ctx.strokeStyle = col
        ctx.lineWidth = 3
        ctx.setLineDash([10, 7])
        ctx.stroke()
        ctx.restore()
        box(0)
        ctx.strokeStyle = col
        ctx.lineWidth = 2
        ctx.stroke()
    }
}

/// "HAPPY NEW YEAR" → "H A P P Y   N E W   Y E A R". Text with small letters, Korean or double spaces stays as it is.
func spacedBrand(_ t: String) -> String {
    let plain = !t.isEmpty && t.unicodeScalars.allSatisfy { (0x20...0x7e).contains($0.value) && !("a"..."z").contains($0) }
    if !plain || t.contains("  ") { return t }
    let words = t.split(separator: " ", omittingEmptySubsequences: false)
    return words.map { $0.map(String.init).joined(separator: " ") }.joined(separator: "   ")
}

// MARK: stickers

/// Half the width of a sticker's selection frame.
public func stickerHalfW(_ st: Sticker) -> Double {
    if let a = st.a, !a.isEmpty { return st.s * 0.55 }
    if st.t != "text" { return st.s * 0.62 }
    let ctx = Engine.makeCanvas(1, 1)
    ctx.font = "\(js(st.s))px 'Jua', sans-serif"
    return max(ctx.measureText(st.e ?? "") / 2 + st.s * 0.12, st.s * 0.62)
}

private func drawSticker(_ ctx: Canvas2D, _ st: Sticker, _ L: StripLayout, selected: Bool) {
    ctx.save()
    ctx.translate(st.x * L.W, st.y * L.H)
    ctx.rotate(st.r)
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    let text = st.e ?? ""
    if st.t == "text" {
        let col = st.c ?? "#ffffff"
        ctx.font = "\(js(st.s))px 'Jua', 'Apple SD Gothic Neo', sans-serif"
        ctx.lineWidth = st.s * 0.14
        ctx.strokeStyle = lum(col) > 0.55 ? "rgba(0,0,0,.45)" : "rgba(255,255,255,.9)"
        ctx.lineJoin = "round"
        ctx.strokeText(text, 0, 0)
        ctx.fillStyle = col
        ctx.fillText(text, 0, 0)
    } else if let a = st.a, !a.isEmpty {
        (ART[a] ?? PET_ART[a])?(ctx, st.s)
    } else {
        ctx.font = "\(js(st.s))px \(EMOJI_FONT)"
        ctx.fillText(text, 0, 0)
    }
    if selected {
        let w = stickerHalfW(st)
        ctx.strokeStyle = "#f2c14e"
        ctx.setLineDash([6, 4])
        ctx.lineWidth = 2
        ctx.strokeRect(-w, -st.s * 0.62, w * 2, st.s * 1.24)
    }
    ctx.restore()
}

// MARK: the strip

/// Draws a strip. The canvas gets the layout's size times `scale`.
/// - Parameters:
///   - images: the photos in order; missing ones are drawn as placeholders
///   - active: index of the selected sticker, -1 for none (printing)
///   - bgImage: the picture for the background "image"
///   - layers: other features that draw on the strip
public func compose(_ canvas: Canvas2D, _ cfg: FrameConfig, _ images: [any CanvasImage], scale: Double = 1, stickers: [Sticker] = [],
                    active: Int = -1, bgImage: (any CanvasImage)? = nil, layers: [StripLayer] = []) {
    let L = getLayout(cfg.layout, cfg)
    let ctx = canvas
    canvas.resize(width: Int(jsRound(L.W * scale)), height: Int(jsRound(L.H * scale)))
    ctx.setTransform(scale, 0, 0, scale, 0, 0)
    func run(_ stage: LayerStage) {
        for layer in layers {
            saved(ctx) { layer.draw(ctx, L, cfg, scale: scale, stage: stage) }
        }
    }

    let BG = BGS.first { $0.id == cfg.bg } ?? BGS[0]
    BG.draw(ctx, L, mulberry32(cfg.bg.utf16.count * 991 + Int(L.W)), cfg, bgImage)
    run(.background)
    for (i, s) in L.slots.enumerated() {
        drawPhoto(ctx, i < images.count ? images[i] : placeholder(i), s, cfg, L)
    }
    run(.photos)
    officialOver(ctx, L, cfg)
    drawTop(ctx, L, cfg)
    drawCorners(ctx, L, cfg)
    if cfg.bg == "candy" { drawFooterCard(ctx, L) }
    drawBottom(ctx, L, cfg)
    drawFooterTexts(ctx, L, cfg)
    run(.compose)
    for (i, st) in stickers.enumerated() {
        drawSticker(ctx, st, L, selected: i == active)
    }
    run(.top)
}

/// White card behind the footer texts, so that they can be read on the candy stripes.
private func drawFooterCard(_ ctx: Canvas2D, _ L: StripLayout) {
    let f = L.footer
    let k = L.k
    let x = L.slots[0].x - 8
    ctx.save()
    ctx.shadowColor = "rgba(0,0,0,.18)"
    ctx.shadowBlur = 10
    ctx.fillStyle = "#fff"
    rr(ctx, x, f.y + 10 * k, L.W - 2 * x, f.h - 24 * k, 16 * k)
    ctx.fill()
    ctx.restore()
}

/// Title, line with the date, and brand. The plain frames (bottom "mcbrand") have their own footer instead.
private func drawFooterTexts(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    let f = L.footer
    let k = L.k
    let cx = L.W / 2
    let maxW = L.W * 0.62
    ctx.textAlign = "center"
    ctx.textBaseline = "alphabetic"
    if cfg.bottom == "mcbrand" { return }

    let title = jsTrim(cfg.titleText)
    if !title.isEmpty {
        let font = TITLE_FONTS.first { $0.id == cfg.titleFont } ?? TITLE_FONTS[0]
        ctx.fillStyle = cfg.titleColor
        fitFont(ctx, font.f, 44 * k * font.m, title, maxW)
        ctx.fillText(title, cx, f.y + f.h * L.ty[0])
    }
    let line = [jsTrim(cfg.message), cfg.dateOn ? dateStr(cfg.dateFmt) : ""].filter { !$0.isEmpty }.joined(separator: "  ·  ")
    if !line.isEmpty {
        ctx.fillStyle = cfg.textColor
        fitFont(ctx, "{s}px 'Jua', 'Apple SD Gothic Neo', 'Malgun Gothic', sans-serif", 18 * k, line, maxW)
        ctx.fillText(line, cx, f.y + f.h * (title.isEmpty ? L.ty[0] : L.ty[1]))
    }
    if cfg.brandOn {
        ctx.fillStyle = cfg.textColor
        ctx.globalAlpha = 0.6
        let own = jsTrim(cfg.brandText)
        let brand = spacedBrand(own.isEmpty ? edition(cfg.edition).brand : own)
        fitFont(ctx, "{s}px 'Jua', sans-serif", 10 * k, brand, L.W * 0.92)
        ctx.fillText(brand, cx, f.y + f.h * L.ty[2])
        ctx.globalAlpha = 1
    }
}
