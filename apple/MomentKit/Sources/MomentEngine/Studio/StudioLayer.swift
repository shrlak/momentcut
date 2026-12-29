import Foundation

/// Draws what the frame studio adds to a strip: own background, frame picture, logo, free texts and pinned stickers.
/// Same drawing as js/studio.js. Pictures come from `Engine.picture`: the frame picture by its id, the logo by its data URL.
public struct StudioLayer: StripLayer {
    /// Cuts the photo windows out, so that they are see-through in the finished picture (frame PNG).
    public var cutsSlots: Bool
    /// Logo and frame picture are a paid extra; `false` leaves them out.
    public var showsPictures: Bool
    /// Id of the free text that gets a dashed selection frame. nil for everything that is saved or printed.
    public var selectedText: String?
    public init(cutsSlots: Bool = false, showsPictures: Bool = true, selectedText: String? = nil) {
        self.cutsSlots = cutsSlots
        self.showsPictures = showsPictures
        self.selectedText = selectedText
    }

    public func draw(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, scale: Double, stage: LayerStage) {
        let isUnder = cfg.overlay?.pos == "under"
        switch stage {
        case .background:
            if isUnder { drawOverlay(ctx, L, cfg) }
        case .photos:
            if cutsSlots { clearSlots(ctx, L, cfg) }
            if !isUnder { drawOverlay(ctx, L, cfg) }
        case .compose:
            drawFree(ctx, L, cfg)
        case .top:
            break
        }
    }

    private func drawOverlay(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
        guard showsPictures, !isHidden(cfg, "overlay"), let id = cfg.overlay?.pictures[L.type], isOverlayID(id),
              let img = Engine.picture(id), img.pixelWidth > 0 else { return }
        ctx.drawImage(img, 0, 0, L.W, L.H)
    }

    private func drawFree(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
        for k in layerOrder(cfg) where !isHidden(cfg, k) {
            if k == "logo" {
                if showsPictures { saved(ctx) { drawLogo(ctx, L, cfg) } }
            } else if let t = textByKey(cfg, k) {
                drawText(ctx, L, t, selected: t.id == selectedText)
            } else if let p = pinByKey(cfg, k) {
                drawPin(ctx, L, p)
            }
        }
    }
}

// MARK: own background

/// The entry of `BGS` for colours and patterns the person chose.
let STUDIO_BG = Background(id: "studio", edition: nil, name: "직접 만든 배경", title: nil, text: nil, listed: true, hidden: false) { ctx, L, _, cfg, _ in
    drawFx(ctx, L, fxOf(cfg))
}

func fxOf(_ cfg: FrameConfig) -> FrameConfig.BackgroundFx { fxOf(cfg.bgFx?.json) }

/// How bright the background looks, 0…1.
func fxLum(_ fx: FrameConfig.BackgroundFx) -> Double {
    switch fx.mode {
    case "solid": lum(fx.c1)
    case "grad": (lum(fx.c1) + lum(fx.c2)) / 2
    default: lum(fx.c1) * 0.65 + lum(fx.c2) * 0.35
    }
}

/// Dark texts are readable on the frame's own background.
func isLightFx(_ cfg: FrameConfig) -> Bool { fxLum(fxOf(cfg)) > 0.6 }

func drawFx(_ ctx: Canvas2D, _ L: StripLayout, _ fx: FrameConfig.BackgroundFx) {
    let W = L.W, H = L.H
    ctx.fillStyle = fx.c1
    ctx.fillRect(0, 0, W, H)
    if fx.mode == "solid" { return }
    let a = fx.angle * .pi / 180
    if fx.mode == "grad" {
        // The angle counts like in CSS: 0° goes up, 90° right, 180° down.
        let dx = sin(a), dy = -cos(a)
        let r = abs(W / 2 * dx) + abs(H / 2 * dy)
        let g = ctx.createLinearGradient(W / 2 - dx * r, H / 2 - dy * r, W / 2 + dx * r, H / 2 + dy * r)
        g.addColorStop(0, fx.c1)
        g.addColorStop(1, fx.c2)
        ctx.fillStyle = g
        ctx.fillRect(0, 0, W, H)
        return
    }
    var sp = fx.size * L.k
    // Not too many shapes on big frames.
    while (W / sp) * (H / sp) > 9000 { sp *= 1.25 }
    ctx.fillStyle = fx.c2
    switch fx.mode {
    case "dots":
        let r = sp * 0.2
        var y = sp / 2
        var row = 0
        while y < H + sp {
            var x = row % 2 == 1 ? sp : sp / 2
            while x < W + sp {
                ctx.beginPath()
                ctx.arc(x, y, r, 0, 7)
                ctx.fill()
                x += sp
            }
            y += sp * 0.87
            row += 1
        }
    case "stripes":
        let D = hypot(W, H) / 2 + sp
        ctx.save()
        ctx.translate(W / 2, H / 2)
        ctx.rotate(a)
        var x = -D
        while x < D {
            ctx.fillRect(x, -D, sp / 2, 2 * D)
            x += sp
        }
        ctx.restore()
    default:
        ctx.globalAlpha = 0.42
        var x = 0.0
        while x < W {
            ctx.fillRect(x, 0, sp / 2, H)
            x += sp
        }
        var y = 0.0
        while y < H {
            ctx.fillRect(0, y, W, sp / 2)
            y += sp
        }
        ctx.globalAlpha = 1
    }
}

// MARK: logo

/// Where a logo may be, and to which side of that box it keeps.
struct LogoBox {
    enum Side { case left, middle, right }
    var x: Double, y: Double, w: Double, h: Double
    var side: Side
    /// Only at the top of the strip: the height it is centred in.
    var top: Double?
}

/// Makes the text smaller like the footer does and returns the width it then has.
private func fitW(_ ctx: Canvas2D, _ tpl: String, _ size: Double, _ text: String, _ maxW: Double) -> Double {
    fitFont(ctx, tpl, size, text, maxW)
    return min(ctx.measureText(text), maxW)
}

/// Width the footer texts really use, so that a logo beside them never covers them.
private func usedTextW(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) -> Double {
    let k = L.k, maxW = L.W * 0.62
    let font = TITLE_FONTS.first { $0.id == cfg.titleFont } ?? TITLE_FONTS[0]
    var used = 0.0
    let title = jsTrim(cfg.titleText)
    if !title.isEmpty { used = max(used, fitW(ctx, font.f, 44 * k * font.m, title, maxW)) }
    let line = [jsTrim(cfg.message), cfg.dateOn ? dateStr(cfg.dateFmt) : ""].filter { !$0.isEmpty }.joined(separator: "  ·  ")
    if !line.isEmpty {
        used = max(used, fitW(ctx, "{s}px 'Jua', 'Apple SD Gothic Neo', 'Malgun Gothic', sans-serif", 18 * k, line, maxW))
    }
    if cfg.brandOn {
        let own = jsTrim(cfg.brandText)
        ctx.font = "\(js(10 * k))px 'Jua', sans-serif"
        used = max(used, min(maxW, ctx.measureText(spacedBrand(own.isEmpty ? edition(cfg.edition).brand : own))))
    }
    return min(used, maxW)
}

/// Bottom left and right: beside the footer texts. Bottom middle: under the title and the line, where the brand text would be.
/// Top middle: the upper margin; a big logo may cover a little of the first photo.
func logoBox(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, _ pos: String) -> LogoBox {
    let f = L.footer, k = L.k, W = L.W
    let m = max(0, L.slots[0].x)
    let pad = 8 * k
    if pos == "tc" {
        let top = max(L.slots[0].y, 12 * k)
        return LogoBox(x: W * 0.25, y: 6 * k, w: W * 0.5, h: max(24 * k, top + L.slots[0].h * 0.08 - 6 * k), side: .middle, top: top)
    }
    if pos == "bc" {
        let hasTitle = !jsTrim(cfg.titleText).isEmpty
        let hasLine = !jsTrim(cfg.message).isEmpty || cfg.dateOn
        var y0 = f.y
        if hasLine { y0 += f.h * (hasTitle ? L.ty[1] : L.ty[0]) + 7 * k } else if hasTitle { y0 += f.h * L.ty[0] + 14 * k } else { y0 += pad }
        let y1 = f.y + f.h - 5 * k
        if y1 - y0 < 22 * k { y0 = y1 - 22 * k }
        return LogoBox(x: W * 0.25, y: y0, w: W * 0.5, h: y1 - y0, side: .middle)
    }
    let used = usedTextW(ctx, L, cfg)
    let bw = max(20 * k, min(W * 0.3, (W - used) / 2 - m - pad))
    let isLeft = pos == "bl"
    return LogoBox(x: isLeft ? m : W - m - bw, y: f.y + pad, w: bw, h: f.h - 2 * pad, side: isLeft ? .left : .right)
}

private func drawLogo(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    guard let lg = cfg.logo, let img = Engine.picture(lg.src), img.pixelWidth > 0, img.pixelHeight > 0 else { return }
    let size = clamp(lg.size, 0.3, 1, 0.7)
    let opacity = clamp(lg.opacity, 0.2, 1, 1)
    let B = logoBox(ctx, L, cfg, POS_IDS.contains(lg.pos) ? lg.pos : "br")
    let s = min(B.w / img.pixelWidth, B.h / img.pixelHeight) * size
    let dw = img.pixelWidth * s, dh = img.pixelHeight * s
    let x = switch B.side {
    case .left: B.x
    case .middle: B.x + (B.w - dw) / 2
    case .right: B.x + B.w - dw
    }
    let y = B.top.map { max(B.y, ($0 - dh) / 2) } ?? B.y + (B.h - dh) / 2
    ctx.globalAlpha = opacity
    ctx.drawImage(img, x, y, dw, dh)
    ctx.globalAlpha = 1
}

// MARK: free texts and pinned stickers

/// Font, height and width of a free text in layout units.
func textMetrics(_ t: FrameConfig.FreeText, _ L: StripLayout, _ ctx: Canvas2D) -> (font: String, px: Double, w: Double) {
    let F = fontOf(t.font)
    let px = clamp(t.size, 6, 160, 24) * L.k * F.m
    let font = F.f.replacingOccurrences(of: "{s}", with: js(px))
    ctx.font = font
    return (font, px, ctx.measureText(t.t))
}

private func drawText(_ ctx: Canvas2D, _ L: StripLayout, _ t: FrameConfig.FreeText, selected: Bool) {
    if jsTrim(t.t).isEmpty { return }
    let m = textMetrics(t, L, ctx)
    ctx.save()
    ctx.translate(clamp(t.x, 0, 1, 0.5) * L.W, clamp(t.y, 0, 1, 0.5) * L.H)
    ctx.rotate(clamp(t.r, -180, 180, 0) * .pi / 180)
    ctx.font = m.font
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    let ow = clamp(t.ow, 0, 12, 0)
    if ow > 0 {
        ctx.lineJoin = "round"
        ctx.lineWidth = ow * L.k * 2
        ctx.strokeStyle = hexOr(t.o, "#000000")
        ctx.strokeText(t.t, 0, 0)
    }
    ctx.fillStyle = hexOr(t.c, "#ffffff")
    ctx.fillText(t.t, 0, 0)
    if selected {
        ctx.setLineDash([6 * L.k, 4 * L.k])
        ctx.lineWidth = 2 * L.k
        ctx.strokeStyle = "#f2c14e"
        ctx.strokeRect(-m.w / 2 - 6 * L.k, -m.px * 0.62, m.w + 12 * L.k, m.px * 1.24)
    }
    ctx.restore()
}

/// Size of a pinned sticker in this layout. `k` is the drawing scale of the layout it was pinned in.
func pinSize(_ p: FrameConfig.Pin, _ L: StripLayout) -> Double { clamp(p.s, 8, 400, 70) * L.k / clamp(p.k, 0.5, 3, 1) }

private func drawPin(_ ctx: Canvas2D, _ L: StripLayout, _ st: FrameConfig.Pin) {
    let s = pinSize(st, L)
    let text = st.e ?? ""
    ctx.save()
    ctx.translate(clamp(st.x, 0, 1, 0.5) * L.W, clamp(st.y, 0, 1, 0.5) * L.H)
    ctx.rotate(clamp(st.r, -20, 20, 0))
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    if st.t == "text" {
        let c = hexOr(st.c, "#ffffff")
        ctx.font = "\(js(s))px 'Jua', 'Apple SD Gothic Neo', sans-serif"
        ctx.lineWidth = s * 0.14
        ctx.lineJoin = "round"
        ctx.strokeStyle = lum(c) > 0.55 ? "rgba(0,0,0,.45)" : "rgba(255,255,255,.9)"
        ctx.strokeText(text, 0, 0)
        ctx.fillStyle = c
        ctx.fillText(text, 0, 0)
    } else if let a = st.a, !a.isEmpty {
        drawStickerArt(ctx, a, s)
    } else {
        ctx.font = "\(js(s))px \(EMOJI_FONT)"
        ctx.fillText(text, 0, 0)
    }
    ctx.restore()
}

// MARK: see-through photo windows

private func slotPath(_ ctx: Canvas2D, _ s: StripLayout.Slot, _ radius: Double) {
    ctx.beginPath()
    if !(radius > 0) {
        ctx.rect(s.x, s.y, s.w, s.h)
        return
    }
    let r = min(radius, s.w / 2, s.h / 2)
    let right = s.x + s.w, bottom = s.y + s.h
    ctx.moveTo(s.x + r, s.y)
    ctx.lineTo(right - r, s.y)
    ctx.quadraticCurveTo(right, s.y, right, s.y + r)
    ctx.lineTo(right, bottom - r)
    ctx.quadraticCurveTo(right, bottom, right - r, bottom)
    ctx.lineTo(s.x + r, bottom)
    ctx.quadraticCurveTo(s.x, bottom, s.x, bottom - r)
    ctx.lineTo(s.x, s.y + r)
    ctx.quadraticCurveTo(s.x, s.y, s.x + r, s.y)
    ctx.closePath()
}

private func clearSlots(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    let r = cfg.slotRadius.map { max(0, $0) * L.k } ?? (cfg.border == "round" ? 11 : 0)
    ctx.save()
    ctx.globalCompositeOperation = "destination-out"
    ctx.fillStyle = "#000"
    for s in L.slots {
        slotPath(ctx, s, r)
        ctx.fill()
    }
    ctx.restore()
}
