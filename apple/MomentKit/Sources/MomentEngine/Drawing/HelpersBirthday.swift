import Foundation

// Drawings of the birthday edition: cake, candles, party hats, poppers, ice cream and the letter garland.

/// Colours of the birthday confetti, flags and sprinkles.
let PARTY = ["#ff6b8b", "#ffd166", "#7ad3ff", "#b892ff", "#7dffb0"]

/// Candle flame with a glow.
func flame(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
    ctx.save()
    let g = ctx.createRadialGradient(x, y, 0, x, y, r * 2.4)
    g.addColorStop(0, "rgba(255,220,120,.55)")
    g.addColorStop(1, "rgba(255,200,80,0)")
    ctx.fillStyle = g
    ctx.beginPath()
    ctx.arc(x, y, r * 2.4, 0, 7)
    ctx.fill()
    ctx.fillStyle = "#ffb020"
    ctx.beginPath(); ctx.moveTo(x, y - r * 1.6)
    ctx.quadraticCurveTo(x + r, y - r * 0.2, x, y + r * 0.6)
    ctx.quadraticCurveTo(x - r, y - r * 0.2, x, y - r * 1.6)
    ctx.fill()
    ctx.fillStyle = "#fff3c4"
    ctx.beginPath()
    ctx.ellipse(x, y, r * 0.35, r * 0.6, 0, 0, 7)
    ctx.fill()
    ctx.restore()
}

/// Striped candle that stands on y.
func candle(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ h: Double, _ col: String) {
    ctx.save()
    let w = h * 0.22
    ctx.fillStyle = col
    ctx.fillRect(x - w / 2, y - h, w, h)
    ctx.strokeStyle = "rgba(255,255,255,.75)"
    ctx.lineWidth = max(1, w * 0.25)
    for i in 0..<3 {
        ctx.beginPath(); ctx.moveTo(x - w / 2, y - h + h * (0.25 + Double(i) * 0.3))
        ctx.lineTo(x + w / 2, y - h + h * (0.1 + Double(i) * 0.3)); ctx.stroke()
    }
    ctx.strokeStyle = "#333"
    ctx.lineWidth = max(0.8, w * 0.12)
    ctx.beginPath(); ctx.moveTo(x, y - h); ctx.lineTo(x, y - h - w * 0.4); ctx.stroke()
    flame(ctx, x, y - h - w * 0.9, w * 0.5)
    ctx.restore()
}

/// Two-tier cake that stands on y. With an age the digits stand on top, otherwise three candles.
func cake(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ age: String? = "") {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = "rgba(233,226,245,.95)"
    ctx.beginPath()
    ctx.ellipse(0, 0, s * 0.55, s * 0.08, 0, 0, 7)
    ctx.fill()
    func tier(_ w: Double, _ h: Double, _ yb: Double, _ col: String, _ ic: String) {
        ctx.fillStyle = col
        ctx.fillRect(-w / 2, yb - h, w, h)
        ctx.beginPath()
        ctx.ellipse(0, yb, w / 2, w * 0.08, 0, 0, Double.pi)
        ctx.fill()
        ctx.fillStyle = ic
        ctx.beginPath()
        ctx.ellipse(0, yb - h, w / 2, w * 0.08, 0, 0, 7)
        ctx.fill()
        ctx.beginPath(); ctx.moveTo(-w / 2, yb - h)
        for i in 1...8 {
            let xx = -w / 2 + Double(i) * w / 8, d = (i % 2 != 0 ? 0.38 : 0.2) * h
            ctx.quadraticCurveTo(xx - w / 16, yb - h + d * 1.25, xx, yb - h + d * 0.2)
        }
        ctx.lineTo(w / 2, yb - h - w * 0.02); ctx.lineTo(-w / 2, yb - h - w * 0.02); ctx.closePath(); ctx.fill()
    }
    tier(s * 0.9, s * 0.3, -s * 0.02, "#f7a8bd", "#fff6ea")
    tier(s * 0.6, s * 0.24, -s * 0.32, "#ffd6e0", "#fffaf2")
    for i in 0..<18 {
        ctx.save(); ctx.translate((Double((i * 37) % 18) / 18 - 0.45) * s * 0.8, -s * (0.08 + Double((i * 13) % 10) / 10 * 0.17))
        ctx.rotate(Double(i))
        ctx.fillStyle = PARTY[i % 5]
        ctx.fillRect(-s * 0.02, -s * 0.006, s * 0.04, s * 0.012)
        ctx.restore()
    }
    let top = -s * 0.56
    let a = Array((age ?? "").unicodeScalars.filter { ("0"..."9").contains($0) }.prefix(3))
    if !a.isEmpty {
        let n = a.count, fs = s * 0.3
        ctx.font = js(fs) + "px 'Jua', 'Apple SD Gothic Neo', sans-serif"
        ctx.textAlign = "center"
        ctx.textBaseline = "alphabetic"
        ctx.lineJoin = "round"
        for i in 0..<n {
            let cx = (Double(i) - Double(n - 1) / 2) * fs * 0.62
            ctx.lineWidth = fs * 0.12
            ctx.strokeStyle = "#ffffff"
            ctx.strokeText(String(a[i]), cx, top + s * 0.02)
            ctx.fillStyle = ["#ff6b8b", "#7ad3ff", "#b892ff"][i % 3]
            ctx.fillText(String(a[i]), cx, top + s * 0.02)
            flame(ctx, cx, top - fs * 0.9, s * 0.03)
        }
    } else {
        for (dx, c) in [(-0.16, "#7ad3ff"), (0.0, "#ff6b8b"), (0.16, "#ffd166")] {
            candle(ctx, dx * s, top + s * 0.03, s * 0.2, c)
        }
    }
    ctx.restore()
}

/// Striped party hat.
func partyHat(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#7ad3ff", _ rot: Double = 0) {
    ctx.save(); ctx.translate(x, y); ctx.rotate(rot)
    ctx.beginPath(); ctx.moveTo(0, -s * 0.5); ctx.lineTo(s * 0.32, s * 0.35)
    ctx.quadraticCurveTo(0, s * 0.45, -s * 0.32, s * 0.35)
    ctx.closePath()
    ctx.fillStyle = col
    ctx.fill()
    ctx.save(); ctx.clip()
    ctx.strokeStyle = "rgba(255,255,255,.75)"
    ctx.lineWidth = s * 0.07
    for i in -3..<4 {
        ctx.beginPath(); ctx.moveTo(-s, Double(i) * s * 0.22 - s * 0.3); ctx.lineTo(s, Double(i) * s * 0.22 + s * 0.1)
        ctx.stroke()
    }
    ctx.restore()
    ctx.fillStyle = "#ffd166"
    for i in 0..<8 {
        let a = Double(i) / 8 * Double.pi * 2
        ctx.beginPath()
        ctx.ellipse(cos(a) * s * 0.06, -s * 0.52 + sin(a) * s * 0.06, s * 0.05, s * 0.02, a, 0, 7)
        ctx.fill()
    }
    ctx.fillStyle = "#ff6b8b"
    ctx.beginPath()
    ctx.ellipse(0, s * 0.37, s * 0.34, s * 0.06, 0, 0, 7)
    ctx.fill()
    ctx.restore()
}

/// Cupcake with sprinkles and a cherry.
func cupcake(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ ic: String = "#ffb3c6") {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = "#7ad3ff"
    ctx.beginPath(); ctx.moveTo(-s * 0.3, 0); ctx.lineTo(s * 0.3, 0); ctx.lineTo(s * 0.22, s * 0.38)
    ctx.lineTo(-s * 0.22, s * 0.38); ctx.closePath(); ctx.fill()
    ctx.strokeStyle = "rgba(255,255,255,.6)"
    ctx.lineWidth = max(1, s * 0.025)
    for i in -2...2 {
        ctx.beginPath(); ctx.moveTo(Double(i) * s * 0.11, 0); ctx.lineTo(Double(i) * s * 0.08, s * 0.38); ctx.stroke()
    }
    ctx.fillStyle = ic
    for (a, b, w, h) in [(0.0, -0.02, 0.34, 0.14), (0.0, -0.16, 0.26, 0.12), (0.0, -0.28, 0.16, 0.1)] {
        ctx.beginPath()
        ctx.ellipse(a * s, b * s, w * s, h * s, 0, 0, 7)
        ctx.fill()
    }
    ctx.fillStyle = "#d81f45"
    ctx.beginPath()
    ctx.arc(0, -s * 0.4, s * 0.07, 0, 7)
    ctx.fill()
    ctx.strokeStyle = "#3a8a50"
    ctx.lineWidth = max(1, s * 0.02)
    ctx.beginPath(); ctx.moveTo(0, -s * 0.46)
    ctx.quadraticCurveTo(s * 0.04, -s * 0.52, s * 0.08, -s * 0.54)
    ctx.stroke()
    let cols = ["#ffd166", "#7ad3ff", "#b892ff", "#ffffff"]
    for i in 0..<10 {
        ctx.save(); ctx.translate((jsMod(Double(i) * 0.41, 1) - 0.5) * s * 0.5, -s * (0.02 + jsMod(Double(i) * 0.27, 1) * 0.26))
        ctx.rotate(Double(i) * 1.3)
        ctx.fillStyle = cols[i % 4]
        ctx.fillRect(-s * 0.025, -s * 0.008, s * 0.05, s * 0.016)
        ctx.restore()
    }
    ctx.restore()
}

/// Party popper that shoots confetti.
func popper(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = -0.6) {
    ctx.save(); ctx.translate(x, y); ctx.rotate(rot)
    ctx.strokeStyle = "#ff6b8b"
    ctx.lineWidth = max(1, s * 0.02)
    ctx.lineCap = "round"
    for a in [-0.5, 0.0, 0.5] {
        ctx.beginPath(); ctx.moveTo(0, -s * 0.22)
        ctx.quadraticCurveTo(a * s * 0.5, -s * 0.4, a * s * 0.6, -s * 0.7)
        ctx.stroke()
    }
    confettiIn(ctx, -s * 0.4, -s * 0.75, s * 0.8, s * 0.45, 22, mulberry32(7), s / 60, PARTY)
    ctx.fillStyle = "#b892ff"
    ctx.beginPath(); ctx.moveTo(-s * 0.1, -s * 0.2); ctx.lineTo(s * 0.1, -s * 0.2); ctx.lineTo(0, s * 0.4); ctx.closePath()
    ctx.fill()
    ctx.fillStyle = "#ffd166"
    ctx.beginPath(); ctx.moveTo(-s * 0.07, -s * 0.06); ctx.lineTo(s * 0.08, -s * 0.1); ctx.lineTo(s * 0.05, s * 0.02)
    ctx.lineTo(-s * 0.04, s * 0.06); ctx.closePath(); ctx.fill()
    ctx.fillStyle = "#fff"
    ctx.beginPath()
    ctx.ellipse(0, -s * 0.2, s * 0.1, s * 0.03, 0, 0, 7)
    ctx.fill()
    ctx.restore()
}

/// Ice cream cone with three scoops.
func icecream(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = "#e0a55a"
    ctx.beginPath(); ctx.moveTo(-s * 0.2, 0); ctx.lineTo(s * 0.2, 0); ctx.lineTo(0, s * 0.55); ctx.closePath(); ctx.fill()
    ctx.save(); ctx.clip()
    ctx.strokeStyle = "rgba(140,80,30,.5)"
    ctx.lineWidth = max(1, s * 0.02)
    for i in -4..<5 {
        ctx.beginPath(); ctx.moveTo(Double(i) * s * 0.1 - s * 0.3, 0); ctx.lineTo(Double(i) * s * 0.1 + s * 0.3, s * 0.6)
        ctx.moveTo(Double(i) * s * 0.1 + s * 0.3, 0); ctx.lineTo(Double(i) * s * 0.1 - s * 0.3, s * 0.6); ctx.stroke()
    }
    ctx.restore()
    for (c, a, b, r) in [("#ffd6e0", 0.0, -0.04, 0.22), ("#c8f0dc", -0.1, -0.24, 0.17), ("#fff1a8", 0.1, -0.26, 0.16)] {
        ctx.fillStyle = c
        ctx.beginPath()
        ctx.arc(a * s, b * s, r * s, 0, 7)
        ctx.fill()
    }
    ctx.fillStyle = "#d81f45"
    ctx.beginPath()
    ctx.arc(0, -s * 0.42, s * 0.05, 0, 7)
    ctx.fill()
    ctx.restore()
}

/// Burning sparkler.
func sparkler(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = 0.4) {
    ctx.save(); ctx.translate(x, y); ctx.rotate(rot)
    ctx.lineCap = "round"
    ctx.strokeStyle = "#9aa3b5"
    ctx.lineWidth = max(1.2, s * 0.03)
    ctx.beginPath(); ctx.moveTo(0, s * 0.5); ctx.lineTo(0, -s * 0.2); ctx.stroke()
    ctx.strokeStyle = "#5a4632"
    ctx.beginPath(); ctx.moveTo(0, s * 0.5); ctx.lineTo(0, s * 0.22); ctx.stroke()
    let R = mulberry32(19)
    for i in 0..<26 {
        let a = R() * Double.pi * 2, l = s * (0.12 + R() * 0.26)
        ctx.strokeStyle = i % 3 != 0 ? "#ffe08a" : "#ffffff"
        ctx.lineWidth = max(0.8, s * 0.012)
        ctx.beginPath(); ctx.moveTo(cos(a) * l * 0.25, -s * 0.22 + sin(a) * l * 0.25)
        ctx.lineTo(cos(a) * l, -s * 0.22 + sin(a) * l); ctx.stroke()
    }
    sparkle(ctx, 0, -s * 0.22, s * 0.1)
    sparkle(ctx, s * 0.26, -s * 0.42, s * 0.05)
    sparkle(ctx, -s * 0.24, -s * 0.06, s * 0.04)
    ctx.restore()
}

/// Golden crown.
func crown(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#ffd166") {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = col
    ctx.beginPath(); ctx.moveTo(-s * 0.45, s * 0.25); ctx.lineTo(-s * 0.45, -s * 0.2); ctx.lineTo(-s * 0.22, s * 0.02)
    ctx.lineTo(0, -s * 0.32); ctx.lineTo(s * 0.22, s * 0.02); ctx.lineTo(s * 0.45, -s * 0.2); ctx.lineTo(s * 0.45, s * 0.25)
    ctx.closePath(); ctx.fill()
    ctx.strokeStyle = shade(col, 0.75)
    ctx.lineWidth = max(1, s * 0.03)
    ctx.stroke()
    ctx.fillStyle = shade(col, 0.85)
    ctx.fillRect(-s * 0.45, s * 0.12, s * 0.9, s * 0.13)
    for (c, a) in [("#ff6b8b", -0.25), ("#7ad3ff", 0.0), ("#7dffb0", 0.25)] {
        ctx.fillStyle = c
        ctx.beginPath()
        ctx.arc(a * s, s * 0.185, s * 0.045, 0, 7)
        ctx.fill()
    }
    for (a, b) in [(-0.45, -0.2), (0.0, -0.32), (0.45, -0.2)] {
        ctx.fillStyle = "#ffffff"
        ctx.beginPath()
        ctx.arc(a * s, b * s, s * 0.045, 0, 7)
        ctx.fill()
    }
    ctx.restore()
}

/// Garland across the strip, one letter on each flag.
func letterFlags(_ ctx: Canvas2D, _ L: StripLayout, _ top: Double, _ k: Double, _ txt: String) {
    let txt = Array(txt), n = txt.count
    let step = min((L.W - 24) / Double(n), top * 0.72, 36 * k), fw = step * 0.86
    let x0 = L.W / 2 - Double(n - 1) / 2 * step, y0 = top * 0.1, sag = top * 0.12
    ctx.save()
    ctx.strokeStyle = "rgba(255,255,255,.8)"
    ctx.lineWidth = max(1, fw * 0.05)
    ctx.beginPath(); ctx.moveTo(-4, y0)
    ctx.quadraticCurveTo(L.W / 2, y0 + sag * 2, L.W + 4, y0)
    ctx.stroke()
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx.font = js(fw * 0.6) + "px 'Jua', sans-serif"
    for i in 0..<n {
        if txt[i] == " " { continue }
        let x = x0 + Double(i) * step, u = min(1, max(0, (x + 4) / (L.W + 8))), y = y0 + 4 * sag * u * (1 - u)
        ctx.fillStyle = PARTY[i % 5]
        ctx.beginPath(); ctx.moveTo(x - fw / 2, y); ctx.lineTo(x + fw / 2, y); ctx.lineTo(x + fw / 2, y + fw * 0.95)
        ctx.lineTo(x, y + fw * 1.2); ctx.lineTo(x - fw / 2, y + fw * 0.95); ctx.closePath(); ctx.fill()
        ctx.fillStyle = "#2a1d4a"
        ctx.fillText(String(txt[i]), x, y + fw * 0.5)
    }
    ctx.restore()
}
