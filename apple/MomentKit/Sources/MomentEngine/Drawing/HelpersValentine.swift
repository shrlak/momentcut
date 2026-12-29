import Foundation

// Drawings of the Valentine edition: hearts, roses, chocolates, letters and the teddy bear.

/// Outline of a heart, s wide, around (x, y).
func heartPath(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    let w = s / 2
    ctx.beginPath(); ctx.moveTo(x, y + s * 0.35)
    ctx.bezierCurveTo(x - s * 0.1, y + s * 0.25, x - w, y + s * 0.05, x - w, y - s * 0.15)
    ctx.bezierCurveTo(x - w, y - s * 0.42, x - s * 0.12, y - s * 0.5, x, y - s * 0.25)
    ctx.bezierCurveTo(x + s * 0.12, y - s * 0.5, x + w, y - s * 0.42, x + w, y - s * 0.15)
    ctx.bezierCurveTo(x + w, y + s * 0.05, x + s * 0.1, y + s * 0.25, x, y + s * 0.35)
    ctx.closePath()
}

/// Heart with a soft gradient and an optional highlight.
func heart(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#e23a5e", _ shine: Bool = true) {
    ctx.save()
    heartPath(ctx, x, y, s)
    let g = ctx.createLinearGradient(x - s / 2, y - s / 2, x + s / 2, y + s / 2)
    g.addColorStop(0, shade(col, 1.22))
    g.addColorStop(1, shade(col, 0.82))
    ctx.fillStyle = g
    ctx.fill()
    if shine {
        ctx.fillStyle = "rgba(255,255,255,.45)"
        ctx.beginPath()
        ctx.ellipse(x - s * 0.24, y - s * 0.2, s * 0.07, s * 0.11, -0.6, 0, 7)
        ctx.fill()
    }
    ctx.restore()
}

/// Rose seen from the front, with an optional stem.
func rose(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#d81f45", _ stem: Bool = true) {
    ctx.save(); ctx.translate(x, y)
    if stem {
        ctx.strokeStyle = "#2f7a45"
        ctx.lineWidth = max(1.5, s * 0.06)
        ctx.lineCap = "round"
        ctx.beginPath(); ctx.moveTo(0, s * 0.15)
        ctx.quadraticCurveTo(s * 0.08, s * 0.55, -s * 0.02, s * 0.95)
        ctx.stroke()
        ctx.fillStyle = "#3a8a50"
        for (d, t) in [(1.0, 0.5), (-1.0, 0.68)] {
            ctx.save(); ctx.translate(s * 0.03, s * t); ctx.rotate(d * 0.9)
            ctx.beginPath()
            ctx.ellipse(d * s * 0.13, 0, s * 0.14, s * 0.06, 0, 0, 7)
            ctx.fill()
            ctx.restore()
        }
    }
    for i in 0..<5 {
        let a = Double(i) / 5 * Double.pi * 2 - Double.pi / 2
        ctx.fillStyle = shade(col, 0.84)
        ctx.beginPath()
        ctx.ellipse(cos(a) * s * 0.17, sin(a) * s * 0.15 - s * 0.05, s * 0.2, s * 0.16, a, 0, 7)
        ctx.fill()
    }
    ctx.fillStyle = col
    ctx.beginPath()
    ctx.arc(0, -s * 0.06, s * 0.22, 0, 7)
    ctx.fill()
    ctx.strokeStyle = shade(col, 0.6)
    ctx.lineWidth = max(1, s * 0.03)
    ctx.beginPath()
    for i in 0...40 {
        let a = Double(i) / 40 * Double.pi * 4.2, r = s * 0.2 * (1 - Double(i) / 46)
        ctx.lineTo(cos(a) * r, -s * 0.06 + sin(a) * r * 0.85)
    }
    ctx.stroke()
    ctx.restore()
}

/// Heart-shaped box of chocolates with a bow.
func chocoBox(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = "#7a1033"
    heartPath(ctx, 0, 0, s)
    ctx.fill()
    ctx.save()
    heartPath(ctx, 0, 0, s * 0.86)
    ctx.clip()
    ctx.fillStyle = "#4a1a12"
    ctx.fillRect(-s, -s, 2 * s, 2 * s)
    let spots = [
        (-0.22, -0.18), (0.22, -0.18), (0.0, -0.02), (-0.2, 0.1),
        (0.2, 0.1), (0.0, 0.22), (-0.36, -0.04), (0.36, -0.04),
    ]
    for (i, (a, b)) in spots.enumerated() {
        ctx.fillStyle = "#c9922a"
        ctx.beginPath()
        ctx.arc(a * s, b * s, s * 0.085, 0, 7)
        ctx.fill()
        ctx.fillStyle = ["#5a2e1a", "#3a1a10", "#7a4a2e"][i % 3]
        ctx.beginPath()
        ctx.arc(a * s, b * s, s * 0.065, 0, 7)
        ctx.fill()
        ctx.strokeStyle = "rgba(255,230,200,.5)"
        ctx.lineWidth = max(0.8, s * 0.012)
        ctx.beginPath(); ctx.moveTo(a * s - s * 0.03, b * s)
        ctx.quadraticCurveTo(a * s, b * s - s * 0.03, a * s + s * 0.03, b * s)
        ctx.stroke()
    }
    ctx.restore()
    bow(ctx, s * 0.2, -s * 0.3, s * 0.16, "#e23a5e")
    ctx.restore()
}

/// Closed envelope with a heart as its seal.
func loveLetter(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#fff4f1") {
    ctx.save(); ctx.translate(x, y)
    let w = s, h = s * 0.66
    ctx.fillStyle = col
    rr(ctx, -w / 2, -h / 2, w, h, s * 0.04)
    ctx.fill()
    ctx.strokeStyle = "rgba(180,60,90,.5)"
    ctx.lineWidth = max(1, s * 0.02)
    ctx.stroke()
    ctx.beginPath(); ctx.moveTo(-w / 2, -h / 2); ctx.lineTo(0, h * 0.08); ctx.lineTo(w / 2, -h / 2); ctx.stroke()
    ctx.beginPath(); ctx.moveTo(-w / 2, h / 2); ctx.lineTo(-w * 0.1, 0); ctx.moveTo(w / 2, h / 2); ctx.lineTo(w * 0.1, 0)
    ctx.stroke()
    heart(ctx, 0, h * 0.06, s * 0.26, "#d81f45")
    ctx.restore()
}

/// Cupid's arrow.
func cupidArrow(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = -0.5) {
    ctx.save(); ctx.translate(x, y); ctx.rotate(rot)
    ctx.strokeStyle = "#8a5a2b"
    ctx.lineWidth = max(1.5, s * 0.045)
    ctx.lineCap = "round"
    ctx.beginPath(); ctx.moveTo(-s * 0.55, 0); ctx.lineTo(s * 0.45, 0); ctx.stroke()
    ctx.fillStyle = "#c9922a"
    ctx.beginPath(); ctx.moveTo(s * 0.6, 0); ctx.lineTo(s * 0.42, -s * 0.08); ctx.lineTo(s * 0.42, s * 0.08); ctx.closePath()
    ctx.fill()
    ctx.fillStyle = "#ff8fab"
    for d in [-1.0, 1.0] {
        ctx.beginPath(); ctx.moveTo(-s * 0.55, 0); ctx.lineTo(-s * 0.62, d * s * 0.1); ctx.lineTo(-s * 0.44, d * s * 0.1)
        ctx.lineTo(-s * 0.38, 0); ctx.closePath(); ctx.fill()
    }
    ctx.restore()
}

/// Heart-shaped padlock.
func loveLock(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save(); ctx.translate(x, y)
    ctx.strokeStyle = "#c9cfd8"
    ctx.lineWidth = s * 0.09
    ctx.lineCap = "round"
    ctx.beginPath(); ctx.moveTo(-s * 0.18, 0); ctx.lineTo(-s * 0.18, -s * 0.18)
    ctx.arc(0, -s * 0.18, s * 0.18, Double.pi, 0)
    ctx.lineTo(s * 0.18, 0); ctx.stroke()
    heart(ctx, 0, s * 0.12, s * 0.7, "#e8b03a")
    ctx.fillStyle = "#5a3a10"
    ctx.beginPath()
    ctx.arc(0, s * 0.06, s * 0.05, 0, 7)
    ctx.fill()
    ctx.fillRect(-s * 0.02, s * 0.06, s * 0.04, s * 0.12)
    ctx.restore()
}

/// Teddy bear that holds a heart.
func teddy(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save(); ctx.translate(x, y)
    let B = "#b07a4a", D = "#8a5a32", L = "#e8c9a0"
    ctx.fillStyle = B
    for (a, b) in [(-0.24, -0.42), (0.24, -0.42)] {
        ctx.beginPath()
        ctx.arc(a * s, b * s, s * 0.11, 0, 7)
        ctx.fill()
    }
    ctx.beginPath()
    ctx.ellipse(0, s * 0.18, s * 0.3, s * 0.3, 0, 0, 7)
    ctx.fill()
    ctx.beginPath()
    ctx.arc(0, -s * 0.22, s * 0.26, 0, 7)
    ctx.fill()
    ctx.fillStyle = L
    for (a, b) in [(-0.24, -0.42), (0.24, -0.42)] {
        ctx.beginPath()
        ctx.arc(a * s, b * s, s * 0.055, 0, 7)
        ctx.fill()
    }
    ctx.beginPath()
    ctx.ellipse(0, -s * 0.14, s * 0.12, s * 0.09, 0, 0, 7)
    ctx.fill()
    for (a, b) in [(-0.22, 0.44), (0.22, 0.44)] {
        ctx.fillStyle = B
        ctx.beginPath()
        ctx.ellipse(a * s, b * s, s * 0.13, s * 0.1, 0, 0, 7)
        ctx.fill()
        ctx.fillStyle = L
        ctx.beginPath()
        ctx.ellipse(a * s, b * s + s * 0.01, s * 0.07, s * 0.055, 0, 0, 7)
        ctx.fill()
    }
    ctx.fillStyle = "#2a1a10"
    ctx.beginPath()
    ctx.arc(-s * 0.1, -s * 0.26, s * 0.03, 0, 7)
    ctx.arc(s * 0.1, -s * 0.26, s * 0.03, 0, 7)
    ctx.fill()
    ctx.beginPath()
    ctx.ellipse(0, -s * 0.17, s * 0.045, s * 0.032, 0, 0, 7)
    ctx.fill()
    ctx.strokeStyle = "#2a1a10"
    ctx.lineWidth = max(1, s * 0.02)
    ctx.lineCap = "round"
    ctx.beginPath(); ctx.moveTo(0, -s * 0.14); ctx.lineTo(0, -s * 0.1); ctx.moveTo(-s * 0.05, -s * 0.1)
    ctx.quadraticCurveTo(0, -s * 0.06, s * 0.05, -s * 0.1)
    ctx.stroke()
    ctx.fillStyle = "rgba(240,120,140,.45)"
    ctx.beginPath()
    ctx.arc(-s * 0.17, -s * 0.16, s * 0.035, 0, 7)
    ctx.arc(s * 0.17, -s * 0.16, s * 0.035, 0, 7)
    ctx.fill()
    heart(ctx, 0, s * 0.16, s * 0.34, "#e23a5e")
    ctx.fillStyle = D
    for (a, b) in [(-0.2, 0.1), (0.2, 0.1)] {
        ctx.beginPath()
        ctx.ellipse(a * s, b * s, s * 0.08, s * 0.11, a < 0 ? -0.5 : 0.5, 0, 7)
        ctx.fill()
    }
    ctx.restore()
}

/// Macaron seen from the side, r is half its width.
func macaron(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String = "#ffb3c6") {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = shade(col, 0.9)
    ctx.beginPath()
    ctx.ellipse(0, r * 0.3, r, r * 0.42, 0, 0, 7)
    ctx.fill()
    ctx.fillStyle = "#fff6ea"
    ctx.fillRect(-r * 0.92, -r * 0.08, r * 1.84, r * 0.26)
    ctx.fillStyle = col
    ctx.beginPath()
    ctx.ellipse(0, -r * 0.22, r, r * 0.42, 0, 0, 7)
    ctx.fill()
    ctx.fillStyle = "rgba(255,255,255,.4)"
    ctx.beginPath()
    ctx.ellipse(-r * 0.35, -r * 0.36, r * 0.25, r * 0.09, -0.2, 0, 7)
    ctx.fill()
    ctx.restore()
}

/// Candy heart with a short word on it.
func candyHeart(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String, _ txt: String) {
    heart(ctx, x, y, s, col, false)
    ctx.save()
    ctx.fillStyle = "rgba(160,40,70,.75)"
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    _ = fitFont(ctx, "{s}px 'Jua', sans-serif", s * 0.2, txt, s * 0.62)
    ctx.fillText(txt, x, y - s * 0.04)
    ctx.restore()
}

/// Lipstick kiss.
func kiss(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#d81f45") {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = col
    ctx.beginPath(); ctx.moveTo(-s * 0.5, 0)
    ctx.bezierCurveTo(-s * 0.3, -s * 0.3, -s * 0.1, -s * 0.28, 0, -s * 0.12)
    ctx.bezierCurveTo(s * 0.1, -s * 0.28, s * 0.3, -s * 0.3, s * 0.5, 0)
    ctx.quadraticCurveTo(s * 0.2, -s * 0.02, 0, s * 0.02)
    ctx.quadraticCurveTo(-s * 0.2, -s * 0.02, -s * 0.5, 0)
    ctx.fill()
    ctx.beginPath(); ctx.moveTo(-s * 0.5, s * 0.03)
    ctx.quadraticCurveTo(-s * 0.2, s * 0.08, 0, s * 0.06)
    ctx.quadraticCurveTo(s * 0.2, s * 0.08, s * 0.5, s * 0.03)
    ctx.bezierCurveTo(s * 0.3, s * 0.4, -s * 0.3, s * 0.4, -s * 0.5, s * 0.03)
    ctx.fill()
    ctx.fillStyle = "rgba(255,255,255,.35)"
    ctx.beginPath()
    ctx.ellipse(-s * 0.15, s * 0.18, s * 0.1, s * 0.035, 0.1, 0, 7)
    ctx.fill()
    ctx.restore()
}

/// Heart with wings.
func wingHeart(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save(); ctx.translate(x, y)
    for d in [-1.0, 1.0] {
        ctx.save(); ctx.scale(d, 1)
        ctx.fillStyle = "#ffffff"
        ctx.strokeStyle = "rgba(150,170,200,.7)"
        ctx.lineWidth = max(1, s * 0.015)
        for i in 0..<3 {
            ctx.beginPath()
            ctx.ellipse(s * (0.32 + Double(i) * 0.08), -s * (0.1 - Double(i) * 0.07), s * (0.2 - Double(i) * 0.03), s * 0.075, -0.5 + Double(i) * 0.25, 0, 7)
            ctx.fill()
            ctx.stroke()
        }
        ctx.restore()
    }
    heart(ctx, 0, 0, s * 0.5, "#e23a5e")
    ctx.restore()
}
