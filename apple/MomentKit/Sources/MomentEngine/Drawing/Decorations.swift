import Foundation

/// The decorations around the photos: along the top edge, on two photo corners and beside the footer texts,
/// and the Moment Cut mark of the plain frames. The motifs themselves are drawn by the functions in Drawing/.

/// How many times a motif fits, but at least `least`.
private func count(_ least: Int, _ width: Double, _ step: Double) -> Int {
    max(least, Int(jsRound(width / step)))
}

/// Three arcs hanging side by side: 0 at the ends of an arc, 1 at its lowest point.
private func sag(_ u: Double) -> Double { sin(jsMod(u * 3, 1) * Double.pi) }

// MARK: top edge

func drawTop(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    let k = L.k
    let W = L.W
    let top = L.slots[0].y
    let R = mulberry32(11)
    func flags(_ y: Double, _ cols: [String]) {
        pennants(ctx, -6, W + 6, y, top * 0.22, count(8, W, 42), min(top * 0.42, 18 * k), cols)
    }
    for t in cfg.top {
        switch t {
        case "lights":
            lights(ctx, -10, W + 10, 4, min(16 * k, top * 0.35), count(6, W, 55), min(5 * k, top * 0.12))
        case "garland":
            garland(ctx, -10, W + 10, top * 0.25, top * 0.4, min(k, top / 40), R)
        case "knit":
            knitBand(ctx, W, max(2, (top - 25 * k) / 2), min(k, top / 30))
        case "bow":
            bow(ctx, W / 2, top - 4, min(22 * k, 60))
        case "moon":
            moon(ctx, W - top * 0.8, top * 0.45, min(10 * k, top * 0.3))
        case "obang":
            flags(top * 0.18, OBANG)
        case "clouds":
            let n = count(3, W, 170)
            let col = isLight(cfg) ? "rgba(179,18,31,.55)" : "rgba(242,193,78,.8)"
            for i in 0..<n {
                cloudMotif(ctx, (Double(i) + 0.5) / Double(n) * W, top * 0.5, min(top * 0.5, 26 * k), col)
            }
        case "lanterns":
            let size = min(top * 0.62, 32 * k)
            lantern(ctx, W * 0.22, top * 0.62, size)
            lantern(ctx, W * 0.78, top * 0.62, size)
        case "kites":
            let size = min(max(top * 0.5, 16 * k), 24 * k)
            kite(ctx, W * 0.12, top * 0.42, size, OBANG[0], -0.2)
            kite(ctx, W * 0.5, top * 0.42, size, OBANG[2], 0.1)
            kite(ctx, W * 0.88, top * 0.42, size, OBANG[1], 0.25)
        case "jogakbo":
            jogakbo(ctx, 0, 0, W, min(top * 0.28, 16 * k), mulberry32(11), 0.9)
        case "giwa":
            giwa(ctx, -4, W + 4, 0, min(top * 0.55, 34 * k))
        case "norigae":
            let size = min(top * 0.6, 36 * k)
            norigae(ctx, W * 0.15, top * 0.5, size, "#c8202f")
            norigae(ctx, W * 0.85, top * 0.5, size, "#2f6fd0")
        case "magpie":
            let size = min(max(top * 0.9, 26 * k), 40 * k)
            magpie(ctx, W * 0.82, top * 0.5, size)
            magpie(ctx, W * 0.18, top * 0.55, size * 0.85, true)
        case "plum":
            let size = min(k, top / 45)
            plumBranch(ctx, -8, top * 0.25, W * 0.42, top * 0.55, size, R)
            plumBranch(ctx, W + 8, top * 0.3, W * 0.66, top * 0.5, size * 0.8, R, "#ffffff")
        case "v_hearts":
            topHeartString(ctx, L, cfg)
        case "v_cupid":
            let size = min(top * 0.7, 34 * k)
            heart(ctx, W * 0.5, top * 0.5, size, "#e23a5e")
            cupidArrow(ctx, W * 0.5, top * 0.5, size * 2.6, -0.18)
        case "v_roses":
            let s = min(top * 0.9, 44 * k)
            let cols = ["#d81f45", "#f7a8bd", "#c2185b"]
            for (x0, d) in [(W * 0.06, 1.0), (W * 0.94, -1.0)] {
                for i in [2, 1, 0] {
                    let x = x0 + d * Double(i) * s * 0.55
                    let y = top * 0.42 + Double(i % 2) * s * 0.12
                    rose(ctx, x, y, s * (1 - Double(i) * 0.18), cols[i], false)
                }
            }
        case "v_bunting":
            flags(top * 0.16, ["#e23a5e", "#ffd6e0", "#ffffff", "#c2185b"])
        case "v_lights":
            topHeartLights(ctx, L)
        case "g_caps":
            let s = min(max(top * 0.7, 22 * k), 34 * k)
            let light = isLight(cfg)
            let caps = [(0.12, -0.4, 0.42), (0.3, 0.25, 0.3), (0.5, -0.15, 0.5), (0.7, 0.35, 0.32), (0.88, -0.3, 0.45)]
            for (i, (u, r, v)) in caps.enumerated() {
                let middle = i == 2
                let col = light ? (middle ? "#7b1e2b" : "#1d2440") : (middle ? "#f2c14e" : "#f4f1e8")
                let tassel = !light && middle ? "#1d2440" : "#e8b03a"
                gradCap(ctx, W * u, top * v, s * (i % 2 == 1 ? 0.8 : 1), col, tassel, r)
            }
        case "g_pennants":
            flags(top * 0.16, ["#1f4e8c", "#e8b03a", "#ffffff", "#8a2433"])
        case "g_laurel":
            let len = min(W * 0.36, 220 * k)
            let col = isLight(cfg) ? "#b8862a" : "#e8c25a"
            laurelBranch(ctx, W * 0.5 - 10 * k, top * 0.5, len, -1, col)
            laurelBranch(ctx, W * 0.5 + 10 * k, top * 0.5, len, 1, col)
            star(ctx, W * 0.5, top * 0.5, min(top * 0.3, 12 * k), col)
        case "g_banner":
            let h = min(top * 0.5, 24 * k)
            let w = min(W * 0.56, 340 * k)
            ribbonBanner(ctx, W / 2, top * 0.48, w, h, "#8a2433", "CLASS OF \(gradYear())", "#ffe7a3")
        case "g_confetti":
            confettiIn(ctx, 0, 0, W, top * 0.92, Int(jsRound(W / 12)), mulberry32(23), min(k, top / 40),
                       ["#e8b03a", "#ffe7a3", "#ffffff", "#1f4e8c", "#8a2433"])
        case "b_balloons":
            let r = min(top * 0.42, 20 * k)
            let list = [(0.07, "#ff6b8b"), (0.15, "#ffd166"), (0.85, "#7ad3ff"), (0.93, "#b892ff")]
            for (i, (u, col)) in list.enumerated() {
                let odd = i % 2 == 1
                balloon(ctx, W * u, top * (odd ? 0.44 : 0.36), r * (odd ? 0.85 : 1), col)
            }
        case "b_bunting":
            flags(top * 0.16, PARTY)
        case "b_banner":
            letterFlags(ctx, L, top, k, "HAPPY BIRTHDAY")
        case "b_streamers":
            streamers(ctx, W, top, k)
        case "b_candles":
            let n = count(5, W, 80)
            let h = min(top * 0.5, 24 * k)
            let cols = ["#7ad3ff", "#ff6b8b", "#ffd166", "#b892ff"]
            for i in 0..<n {
                candle(ctx, (Double(i) + 0.5) / Double(n) * W, top * 0.95, h * (i % 2 == 1 ? 0.85 : 1), cols[i % 4])
            }
        case "stars":
            let n = count(5, W, 90)
            for i in 0..<n {
                let x = (Double(i) + 0.5) / Double(n) * W
                let y = top * (0.35 + 0.25 * sin(Double(i) * 1.7))
                star(ctx, x, y, min(6 * k, top * 0.18) * (i % 2 == 1 ? 0.7 : 1), "#ffe08a")
            }
        default:
            break
        }
    }
}

/// Hearts on a string.
private func topHeartString(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    let k = L.k
    let top = L.slots[0].y
    let n = count(7, L.W, 60)
    let size = min(top * 0.42, 16 * k)
    func point(_ u: Double) -> (Double, Double) {
        (-6 + (L.W + 12) * u, top * 0.18 + sag(u) * top * 0.22)
    }
    ctx.save()
    ctx.strokeStyle = isLight(cfg) ? "rgba(194,24,91,.5)" : "rgba(255,255,255,.7)"
    ctx.lineWidth = max(1, 1.5 * k)
    ctx.beginPath()
    for i in 0...60 {
        let (x, y) = point(Double(i) / 60)
        if i > 0 { ctx.lineTo(x, y) } else { ctx.moveTo(x, y) }
    }
    ctx.stroke()
    ctx.restore()
    let cols = ["#e23a5e", "#ff8fab", "#ffffff"]
    for i in 0..<n {
        let (x, y) = point((Double(i) + 0.5) / Double(n))
        heart(ctx, x, y + size * 0.45, size, cols[i % 3])
    }
}

/// Heart-shaped light bulbs with a glow.
private func topHeartLights(_ ctx: Canvas2D, _ L: StripLayout) {
    let k = L.k
    let top = L.slots[0].y
    let n = count(6, L.W, 55)
    let size = min(top * 0.3, 12 * k)
    let depth = min(16 * k, top * 0.35)
    func x(_ u: Double) -> Double { -10 + (L.W + 20) * u }
    func y(_ u: Double) -> Double { 4 + sag(u) * depth }
    ctx.save()
    ctx.strokeStyle = "rgba(255,255,255,.55)"
    ctx.lineWidth = max(1, 1.2 * k)
    ctx.beginPath()
    for i in 0...60 {
        let u = Double(i) / 60
        if i > 0 { ctx.lineTo(x(u), y(u)) } else { ctx.moveTo(x(u), y(u)) }
    }
    ctx.stroke()
    let cols = ["#ff6b8b", "#ffd166", "#ffffff", "#ff8fab"]
    for i in 0..<n {
        let u = (Double(i) + 0.5) / Double(n)
        let a = x(u)
        let b = y(u) + size * 0.9
        let col = cols[i % 4]
        let glow = ctx.createRadialGradient(a, b, 0, a, b, size * 1.8)
        glow.addColorStop(0, col + "99")
        glow.addColorStop(1, col + "00")
        ctx.fillStyle = glow
        ctx.beginPath()
        ctx.arc(a, b, size * 1.8, 0, 7)
        ctx.fill()
        heart(ctx, a, b, size, col == "#ffffff" ? "#fff0f4" : col, false)
    }
    ctx.restore()
}

// MARK: photo corners

/// The corner decoration sits on the first photo's top left and, turned, on the last photo's bottom right corner.
func drawCorners(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    if cfg.corner == "none" { return }
    let first = L.slots[0]
    let last = L.slots[L.slots.count - 1]
    drawCorner(ctx, cfg, L.k, first.x + 4, first.y + 4, false)
    drawCorner(ctx, cfg, L.k, last.x + last.w - 4, last.y + last.h - 4, true)
}

private func drawCorner(_ ctx: Canvas2D, _ cfg: FrameConfig, _ k: Double, _ x: Double, _ y: Double, _ turned: Bool) {
    /// `a` layout units to the right of the corner, or `b` for the turned one
    func px(_ b: Double, _ a: Double) -> Double { x + (turned ? b : a) * k }
    func py(_ b: Double, _ a: Double) -> Double { y + (turned ? b : a) * k }
    func pick<T>(_ b: T, _ a: T) -> T { turned ? b : a }
    switch cfg.corner {
    case "holly":
        holly(ctx, x, y, 30 * k, pick(Double.pi, 0) + 0.2)
    case "snowflake":
        ctx.save()
        ctx.shadowColor = "rgba(0,0,0,.25)"
        ctx.shadowBlur = 4
        snowflake(ctx, x, y, 22 * k, "#ffffff", 3 * k)
        ctx.restore()
    case "star":
        ctx.save()
        ctx.shadowColor = "rgba(0,0,0,.3)"
        ctx.shadowBlur = 5
        star(ctx, x, y, 20 * k, "#ffd166")
        ctx.restore()
    case "ornament":
        ornament(ctx, px(-10, 10), py(-14, 20), 14 * k, pick("#2f7a45", "#d62839"))
    case "bell":
        bellIcon(ctx, px(-8, 8), py(-8, 10), 20 * k)
    case "pouch":
        pouch(ctx, px(-14, 14), py(-16, 18), 36 * k, pick("#2f6fd0", "#c8202f"))
    case "knot":
        knot(ctx, px(-12, 12), py(-34, 22), 30 * k, pick("#2f6fd0", "#c8202f"))
    case "plum":
        plumFlower(ctx, x, y, 12 * k)
        plumFlower(ctx, px(-18, 18), py(-8, 8), 7 * k, "#ffffff")
        plumFlower(ctx, px(-6, 6), py(-20, 20), 6 * k)
    case "coin":
        coin(ctx, px(-14, 14), py(-14, 14), 13 * k)
        coin(ctx, px(-30, 30), py(-4, 4), 9 * k)
    case "fan":
        fan(ctx, px(-18, 18), py(-12, 16), 40 * k, pick("#2f6fd0", "#c8202f"), pick(Double.pi * 0.75, -0.4))
    case "tal":
        tal(ctx, px(-16, 16), py(-18, 20), 34 * k)
    case "cloud":
        cloudMotif(ctx, px(-14, 14), py(-10, 12), 28 * k, "rgba(255,230,160,.95)")
    case "v_heart":
        heart(ctx, px(-14, 14), py(-12, 12), 30 * k, pick("#ff8fab", "#e23a5e"))
        heart(ctx, px(-34, 34), py(-2, 2), 14 * k, "#ffffff")
    case "v_rose":
        rose(ctx, px(-16, 16), py(-30, 14), 40 * k, pick("#f7a8bd", "#d81f45"))
    case "v_arrow":
        heart(ctx, px(-18, 18), py(-18, 18), 30 * k, "#e23a5e")
        cupidArrow(ctx, px(-18, 18), py(-18, 18), 58 * k, pick(Double.pi * 0.8, -0.6))
    case "v_lock":
        loveLock(ctx, px(-16, 16), py(-22, 22), 40 * k)
    case "v_wings":
        wingHeart(ctx, px(-26, 26), py(-16, 16), 46 * k)
    case "g_cap":
        gradCap(ctx, px(-22, 22), py(-14, 14), 48 * k, isLight(cfg) ? "#1d2440" : "#f4f1e8", "#e8b03a", pick(0.25, -0.25))
    case "g_laurel":
        wreath(ctx, px(-20, 20), py(-20, 20), 18 * k, "#d8a93b")
    case "g_medal":
        medal(ctx, px(-16, 16), py(-24, 26), 44 * k)
    case "g_diploma":
        diploma(ctx, px(-26, 26), py(-18, 16), 60 * k, pick(0.5, -0.5))
    case "g_rosette":
        rosette(ctx, px(-18, 18), py(-26, 18), 40 * k, pick("#8a2433", "#1f4e8c"))
    case "b_balloon":
        balloon(ctx, px(-14, 14), py(-44, 16), 18 * k, pick("#7ad3ff", "#ff6b8b"))
        balloon(ctx, px(-34, 34), py(-36, 26), 13 * k, "#ffd166")
    case "b_hat":
        partyHat(ctx, px(-16, 16), py(-20, 20), 40 * k, pick("#b892ff", "#7ad3ff"), pick(0.35, -0.35))
    case "b_gift":
        gift(ctx, px(-20, 20), py(-2, 36), 34 * k, 28 * k, pick("#7ad3ff", "#ff6b8b"), "#ffd166")
    case "b_cupcake":
        cupcake(ctx, px(-18, 18), py(-22, 24), 42 * k)
    case "b_popper":
        popper(ctx, px(-16, 16), py(-16, 16), 50 * k, pick(-Double.pi / 4, Double.pi * 0.75))
    default:
        break
    }
}

// MARK: Moment Cut mark

/// The mark: a small tilted strip with four cuts and a heart, as in the app icon.
func drawMcMark(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ h: Double, _ ink: String, _ paper: String, _ heart: String) {
    let w = h * 0.56
    let r = h * 0.07
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(-0.157)
    ctx.fillStyle = ink
    rr(ctx, -w / 2, -h / 2, w, h, r)
    ctx.fill()

    let m = w * 0.1
    let cw = w - 2 * m
    let top = -h / 2 + h * 0.055
    let ch = h * 0.168
    let g = h * 0.042
    ctx.fillStyle = paper
    for i in 0..<4 {
        rr(ctx, -cw / 2, top + Double(i) * (ch + g), cw, ch, h * 0.02)
        ctx.fill()
    }

    let hy = top + ch + g + ch * 0.5
    let hs = ch * 0.36
    ctx.fillStyle = heart
    ctx.beginPath()
    ctx.moveTo(0, hy + hs * 0.95)
    ctx.bezierCurveTo(-hs * 1.9, hy - hs * 0.25, -hs * 0.85, hy - hs * 1.45, 0, hy - hs * 0.45)
    ctx.bezierCurveTo(hs * 0.85, hy - hs * 1.45, hs * 1.9, hy - hs * 0.25, 0, hy + hs * 0.95)
    ctx.fill()
    ctx.beginPath()
    ctx.arc(0, h / 2 - h * 0.075, h * 0.033, 0, 7)
    ctx.fill()
    ctx.restore()
}

/// "#rrggbb"
func isHexColor(_ s: String) -> Bool {
    let u = Array(s.utf8)
    guard u.count == 7, u[0] == UInt8(ascii: "#") else { return false }
    return u.dropFirst().allSatisfy { c in
        (48...57).contains(c) || (65...70).contains(c) || (97...102).contains(c)
    }
}

/// Footer of the plain frames: the mark, the wordmark and the date. Dark ink on light backgrounds, paper colour on dark ones.
///
/// The web app sets the wordmark's font only when the text has to shrink; otherwise the text keeps the font that is set at that
/// moment (10px sans-serif on a new canvas). Both apps must print the same strip, so this does the same.
func drawMcBrand(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    let f = L.footer
    let k = L.k
    let cx = L.W / 2
    let light = isLight(cfg) || (cfg.bg == "custom" && lum(cfg.bgColor) > 0.5)
    let claret = cfg.bg == "mcb_claret"
    let ink: String
    let paper: String
    let heart: String
    if light {
        ink = isHexColor(cfg.titleColor) ? cfg.titleColor : "#1f1c2b"
        paper = "#fbf6ec"
        heart = "#8a2433"
    } else {
        ink = "#fbf6ec"
        paper = claret ? "#7e2230" : cfg.bg == "mcb_black" ? "#141414" : "#1f1c2b"
        heart = claret ? "#f3c7c9" : "#d9727f"
    }
    let date = cfg.dateOn ? dateStr(cfg.dateFmt) : ""
    let wide = f.h < L.H * 0.11

    var fs = min(34 * k, f.h * (wide ? 0.34 : 0.24))
    func font(_ s: Double) -> String { "italic 700 \(js(s))px 'Playfair Display', 'Song Myung', serif" }
    if !Engine.webFooterBug { ctx.font = font(fs) }
    var tw = ctx.measureText("Moment Cut")
    let maxW = L.W * 0.7
    if tw + fs * 1.3 > maxW {
        fs *= maxW / (tw + fs * 1.3)
        ctx.font = font(fs)
        tw = ctx.measureText("Moment Cut")
    }
    let mh = fs * 1.35
    let gap = fs * 0.42
    let gw = mh * 0.56 + gap + tw
    let x0 = cx - gw / 2
    let yPart = date.isEmpty ? 0.52 : wide ? 0.42 : 0.44
    let y = f.y + f.h * yPart
    ctx.save()
    drawMcMark(ctx, x0 + mh * 0.28, y - fs * 0.32, mh, ink, paper, heart)
    ctx.fillStyle = ink
    ctx.textAlign = "left"
    ctx.textBaseline = "alphabetic"
    ctx.fillText("Moment Cut", x0 + mh * 0.56 + gap, y)
    if !date.isEmpty {
        let ds = max(9 * k, fs * 0.5)
        ctx.font = "500 \(js(ds))px 'IBM Plex Sans KR', 'Apple SD Gothic Neo', sans-serif"
        ctx.textAlign = "center"
        ctx.fillStyle = light ? (cfg.textColor.isEmpty ? "#57505d" : cfg.textColor) : "rgba(251,246,236,.78)"
        fitFont(ctx, "500 {s}px 'IBM Plex Sans KR', 'Apple SD Gothic Neo', sans-serif", ds, date, L.W * 0.8)
        ctx.fillText(date, cx, y + fs * (wide ? 1.05 : 1.2))
    }
    ctx.restore()
}

// MARK: footer

/// The motifs left and right of the footer texts.
func drawBottom(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
    let f = L.footer
    let k = L.k
    let left = L.W * 0.12
    let right = L.W * 0.88
    /// height inside the footer, 0…1
    func at(_ part: Double) -> Double { f.y + f.h * part }
    /// size: a part of the footer height, at most `most` layout units
    func size(_ part: Double, _ most: Double) -> Double { min(f.h * part, most * k) }
    /// calls `draw` for the left and the right side: x, is right, +1 toward the middle (left) or -1 (right)
    func both(_ draw: (_ x: Double, _ isRight: Bool, _ inward: Double) -> Void) {
        draw(left, false, 1)
        draw(right, true, -1)
    }
    func presents(_ colors: [(box: String, ribbon: String)]) {
        let gw = size(0.34, 56)
        let xs = [left - gw * 0.35, left + gw * 0.55, right - gw * 0.55, right + gw * 0.35]
        for (i, c) in colors.enumerated() {
            let odd = i % 2 == 1
            gift(ctx, xs[i], at(0.85), gw * (odd ? 0.8 : 1), gw * (odd ? 0.7 : 0.9), c.box, c.ribbon)
        }
    }

    switch cfg.bottom {
    case "mcbrand":
        drawMcBrand(ctx, L, cfg)
    case "snowflakes":
        let light = isLight(cfg)
        let col = light ? "rgba(90,135,200,.85)" : "rgba(255,255,255,.9)"
        let col2 = light ? "rgba(90,135,200,.55)" : "rgba(255,255,255,.65)"
        both { x, _, inward in
            snowflake(ctx, x, at(0.42), 18 * k, col)
            snowflake(ctx, x + inward * 30 * k, at(0.75), 9 * k, col2)
        }
    case "trees":
        let h = size(0.62, 110)
        let R = mulberry32(5)
        both { x, _, _ in tree(ctx, x, at(0.82), h, "#2f8a55", "#6b3f22", true, R) }
    case "candy":
        let h = size(0.55, 90)
        both { x, isRight, _ in candyCane(ctx, x, at(0.5), h, isRight ? 0.25 : -0.25) }
    case "ginger":
        let s = size(0.42, 70)
        both { x, _, _ in gingerman(ctx, x, at(0.52), s) }
    case "holly":
        holly(ctx, left, at(0.45), 16 * k, -0.4)
        holly(ctx, right, at(0.45), 16 * k, Double.pi + 0.4)
    case "gifts":
        presents([("#d62839", "#f2c14e"), ("#2f7a45", "#ffffff"), ("#f2c14e", "#d62839"), ("#3b6fb6", "#ffffff")])
    case "snowman":
        let s = size(0.62, 100)
        both { x, _, _ in snowman(ctx, x, at(0.85), s) }
    case "pouch":
        let s = size(0.5, 80)
        both { x, isRight, _ in pouch(ctx, x, at(0.5), s, isRight ? "#2f6fd0" : "#c8202f") }
    case "yut":
        let s = size(0.5, 80)
        both { x, isRight, _ in yut(ctx, x, at(0.5), s * (isRight ? 0.9 : 1)) }
    case "tteokguk":
        let s = size(0.55, 90)
        both { x, _, _ in tteokguk(ctx, x, at(0.6), s) }
    case "plum":
        both { x, _, inward in
            plumFlower(ctx, x, at(0.42), 14 * k)
            plumFlower(ctx, x + inward * 24 * k, at(0.62), 9 * k, "#ffffff")
            plumFlower(ctx, x - inward * 12 * k, at(0.24), 7 * k)
        }
    case "kites":
        let s = size(0.3, 46)
        kite(ctx, left, at(0.42), s, OBANG[1], -0.25)
        kite(ctx, right, at(0.42), s, OBANG[0], 0.25)
    case "jegi":
        let s = size(0.55, 80)
        both { x, isRight, _ in jegi(ctx, x, at(0.45), s * (isRight ? 0.9 : 1)) }
    case "paengi":
        let s = size(0.5, 72)
        both { x, _, _ in paengi(ctx, x, at(0.45), s) }
    case "coins":
        let r = size(0.16, 22)
        both { x, _, _ in
            coin(ctx, x - r * 0.9, at(0.55), r)
            coin(ctx, x + r * 0.9, at(0.5), r * 0.85)
            coin(ctx, x, at(0.3), r * 0.9)
        }
    case "yakgwa":
        let r = size(0.2, 28)
        both { x, _, _ in
            yakgwa(ctx, x - r * 0.7, at(0.55), r)
            yakgwa(ctx, x + r * 0.8, at(0.45), r * 0.85)
        }
    case "hanbok":
        let s = size(0.6, 90)
        hanbok(ctx, left, at(0.5), s)
        hanbok(ctx, right, at(0.5), s, "#fff1a8", "#2f6fd0")
    case "magpie":
        let s = size(0.5, 70)
        magpie(ctx, left, at(0.5), s, true)
        magpie(ctx, right, at(0.5), s)
    case "envelope":
        let s = size(0.5, 80)
        both { x, isRight, _ in envelope(ctx, x, at(0.5), s * (isRight ? 0.9 : 1)) }
    case "folkgames":
        let s = size(0.45, 64)
        yut(ctx, left - s * 0.15, at(0.5), s)
        jegi(ctx, right + s * 0.05, at(0.45), s * 0.9)
    case "sheep":
        let s = size(0.5, 80)
        both { x, isRight, _ in
            ctx.save()
            if isRight {
                ctx.translate(x * 2, 0)
                ctx.scale(-1, 1)
            }
            sheep(ctx, x, at(0.5), s)
            ctx.restore()
        }
    case "saekdong":
        let h = size(0.14, 26)
        saekdongBand(ctx, 0, L.H - h, L.W, h)
    case "v_hearts":
        let s = size(0.36, 60)
        both { x, _, inward in
            heart(ctx, x, at(0.45), s, "#e23a5e")
            heart(ctx, x + inward * s * 0.62, at(0.68), s * 0.5, "#ff8fab")
            heart(ctx, x - inward * s * 0.42, at(0.2), s * 0.34, "#ffffff")
        }
    case "v_choco":
        let s = size(0.55, 90)
        both { x, _, _ in chocoBox(ctx, x, at(0.52), s) }
    case "v_roses":
        let s = size(0.42, 64)
        both { x, _, _ in
            rose(ctx, x + s * 0.3, at(0.42), s * 0.8, "#f7a8bd")
            rose(ctx, x - s * 0.25, at(0.36), s, "#d81f45")
        }
    case "v_letters":
        let s = size(0.5, 80)
        both { x, isRight, _ in
            ctx.save()
            ctx.translate(x, at(0.5))
            ctx.rotate(isRight ? 0.15 : -0.15)
            loveLetter(ctx, 0, 0, s)
            ctx.restore()
        }
    case "v_teddy":
        let s = size(0.62, 96)
        both { x, _, _ in teddy(ctx, x, at(0.5), s) }
    case "v_macaron":
        let r = size(0.14, 22)
        both { x, _, _ in
            macaron(ctx, x, at(0.68), r, "#ffb3c6")
            macaron(ctx, x, at(0.47), r * 0.92, "#c8f0dc")
            macaron(ctx, x, at(0.27), r * 0.84, "#e0c8ff")
        }
    case "v_candy":
        let s = size(0.3, 48)
        both { x, isRight, _ in
            candyHeart(ctx, x - s * 0.4, at(0.6), s, isRight ? "#c8f0dc" : "#ffc2d1", isRight ? "SWEET" : "LOVE")
            candyHeart(ctx, x + s * 0.45, at(0.5), s * 0.9, isRight ? "#ffd6a8" : "#e0c8ff", isRight ? "KISS" : "XOXO")
            candyHeart(ctx, x, at(0.26), s * 0.75, isRight ? "#ffc2d1" : "#fff1a8", isRight ? "HUG" : "BE MINE")
        }
    case "v_kiss":
        let s = size(0.34, 54)
        both { x, _, inward in
            kiss(ctx, x, at(0.45), s, "#d81f45")
            kiss(ctx, x + inward * s * 0.7, at(0.7), s * 0.6, "#ff6b8b")
        }
    case "g_diplomas":
        let s = size(0.7, 110)
        both { x, isRight, _ in diploma(ctx, x, at(0.42), s, isRight ? 0.4 : -0.4) }
    case "g_bouquets":
        let s = size(0.62, 96)
        both { x, _, _ in bouquet(ctx, x, at(0.5), s) }
    case "g_caps":
        let s = size(0.5, 80)
        let light = isLight(cfg)
        both { x, isRight, inward in
            let col = light ? (isRight ? "#7b1e2b" : "#1d2440") : (isRight ? "#f2c14e" : "#f4f1e8")
            gradCap(ctx, x, at(0.45), s, col, "#e8b03a", isRight ? 0.2 : -0.2)
            gradCap(ctx, x + inward * s * 0.75, at(0.75), s * 0.5, light ? "#1d2440" : "#f4f1e8", "#e8b03a", isRight ? -0.3 : 0.3)
        }
    case "g_books":
        let s = size(0.5, 80)
        both { x, _, _ in books(ctx, x, at(0.8), s) }
    case "g_medals":
        let s = size(0.5, 80)
        both { x, isRight, _ in medal(ctx, x, at(0.45), s, isRight ? "#c9cfd8" : "#e8b03a") }
    case "g_bells":
        let s = size(0.55, 86)
        both { x, isRight, _ in handBell(ctx, x, at(0.55), s, isRight ? 0.3 : -0.3) }
    case "g_trophy":
        let s = size(0.6, 96)
        both { x, _, _ in trophy(ctx, x, at(0.5), s) }
    case "g_owls":
        let s = size(0.6, 90)
        both { x, _, _ in owl(ctx, x, at(0.58), s) }
    case "g_gowns":
        let s = size(0.6, 96)
        both { x, isRight, _ in gown(ctx, x, at(0.55), s, isRight ? "#7b1e2b" : "#1d2440") }
    case "b_cake":
        let s = size(0.62, 100)
        both { x, _, _ in cake(ctx, x, at(0.82), s, cfg.bdayAge ?? "") }
    case "b_gifts":
        presents([("#ff6b8b", "#ffd166"), ("#7ad3ff", "#ffffff"), ("#b892ff", "#ffd166"), ("#7dffb0", "#ff6b8b")])
    case "b_balloons":
        let r = size(0.16, 26)
        both { x, isRight, _ in
            balloon(ctx, x - r * 0.9, at(0.3), r, isRight ? "#7ad3ff" : "#ff6b8b")
            balloon(ctx, x + r * 0.9, at(0.36), r * 0.9, "#ffd166")
            balloon(ctx, x, at(0.18), r * 0.85, isRight ? "#b892ff" : "#7dffb0")
        }
    case "b_cupcakes":
        let s = size(0.46, 72)
        both { x, _, _ in
            cupcake(ctx, x - s * 0.32, at(0.5), s, "#ffb3c6")
            cupcake(ctx, x + s * 0.4, at(0.56), s * 0.8, "#c8f0dc")
        }
    case "b_popper":
        let s = size(0.6, 90)
        both { x, isRight, _ in popper(ctx, x, at(0.62), s, isRight ? -0.5 : 0.5) }
    case "b_ice":
        let s = size(0.55, 86)
        both { x, _, _ in icecream(ctx, x, at(0.5), s) }
    case "b_hats":
        let s = size(0.5, 80)
        both { x, _, _ in
            partyHat(ctx, x - s * 0.3, at(0.5), s, "#7ad3ff", -0.2)
            partyHat(ctx, x + s * 0.35, at(0.56), s * 0.8, "#ff6b8b", 0.25)
        }
    case "b_confetti":
        let R = mulberry32(29)
        let w = min(L.W * 0.2, 130 * k)
        both { x, _, _ in confettiIn(ctx, x - w / 2, at(0.1), w, f.h * 0.8, 40, R, k, PARTY) }
    case "b_sparkler":
        let s = size(0.7, 110)
        both { x, isRight, _ in sparkler(ctx, x, at(0.55), s, isRight ? 0.35 : -0.35) }
    default:
        break
    }
}
