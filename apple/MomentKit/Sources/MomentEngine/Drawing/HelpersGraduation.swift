import Foundation

// Drawings of the graduation edition: caps, diplomas, medals, laurels, the owl and the ribbon banner.

/// Graduation cap with a tassel.
func gradCap(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#1d2440", _ tas: String = "#e8b03a", _ rot: Double = 0) {
    ctx.save(); ctx.translate(x, y); ctx.rotate(rot)
    ctx.fillStyle = shade(col, 0.8)
    ctx.beginPath(); ctx.moveTo(-s * 0.3, -s * 0.02); ctx.lineTo(-s * 0.3, s * 0.2)
    ctx.quadraticCurveTo(0, s * 0.32, s * 0.3, s * 0.2)
    ctx.lineTo(s * 0.3, -s * 0.02); ctx.closePath(); ctx.fill()
    ctx.fillStyle = col
    ctx.beginPath(); ctx.moveTo(0, -s * 0.28); ctx.lineTo(s * 0.6, -s * 0.06); ctx.lineTo(0, s * 0.14)
    ctx.lineTo(-s * 0.6, -s * 0.06); ctx.closePath(); ctx.fill()
    ctx.strokeStyle = "rgba(255,255,255,.35)"
    ctx.lineWidth = max(0.8, s * 0.012)
    ctx.stroke()
    ctx.strokeStyle = tas
    ctx.lineWidth = max(1.2, s * 0.03)
    ctx.lineCap = "round"
    ctx.beginPath(); ctx.moveTo(0, -s * 0.07)
    ctx.quadraticCurveTo(s * 0.3, -s * 0.06, s * 0.42, s * 0.02)
    ctx.lineTo(s * 0.42, s * 0.3); ctx.stroke()
    ctx.fillStyle = tas
    ctx.beginPath()
    ctx.arc(0, -s * 0.07, s * 0.04, 0, 7)
    ctx.fill()
    ctx.beginPath(); ctx.moveTo(s * 0.38, s * 0.28); ctx.lineTo(s * 0.46, s * 0.28); ctx.lineTo(s * 0.48, s * 0.44)
    ctx.lineTo(s * 0.36, s * 0.44); ctx.closePath(); ctx.fill()
    ctx.restore()
}

/// Rolled diploma with a ribbon.
func diploma(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = -0.35, _ rib: String = "#c8202f") {
    ctx.save(); ctx.translate(x, y); ctx.rotate(rot)
    let L = s, R = s * 0.12
    let g = ctx.createLinearGradient(0, -R, 0, R)
    g.addColorStop(0, "#fffaf0")
    g.addColorStop(0.5, "#f1e4c8")
    g.addColorStop(1, "#d9c8a2")
    ctx.fillStyle = g
    rr(ctx, -L / 2, -R, L, R * 2, R)
    ctx.fill()
    ctx.strokeStyle = "rgba(140,110,60,.6)"
    ctx.lineWidth = max(1, s * 0.015)
    ctx.stroke()
    ctx.fillStyle = "#e9dcc0"
    ctx.beginPath()
    ctx.ellipse(L / 2 - R * 0.4, 0, R * 0.4, R, 0, 0, 7)
    ctx.fill()
    ctx.stroke()
    ctx.beginPath()
    ctx.ellipse(L / 2 - R * 0.4, 0, R * 0.18, R * 0.5, 0, 0, 7)
    ctx.stroke()
    ctx.fillStyle = rib
    ctx.fillRect(-s * 0.06, -R * 1.05, s * 0.12, R * 2.1)
    ctx.beginPath(); ctx.moveTo(-s * 0.02, R); ctx.lineTo(-s * 0.1, R * 2.6); ctx.lineTo(-s * 0.04, R * 2.3)
    ctx.lineTo(0, R * 2.8); ctx.lineTo(s * 0.02, R); ctx.closePath(); ctx.fill()
    ctx.beginPath(); ctx.moveTo(s * 0.02, R); ctx.lineTo(s * 0.1, R * 2.5); ctx.lineTo(s * 0.05, R * 2.25)
    ctx.lineTo(s * 0.03, R * 2.7); ctx.closePath(); ctx.fill()
    ctx.fillStyle = "#e8b03a"
    ctx.beginPath()
    ctx.arc(0, R * 0.9, s * 0.05, 0, 7)
    ctx.fill()
    ctx.restore()
}

/// Wrapped bouquet of roses.
func bouquet(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = "#3a8a50"
    for i in 0..<6 {
        let a = -Double.pi / 2 + (Double(i) / 5 - 0.5) * 1.8
        ctx.beginPath()
        ctx.ellipse(cos(a) * s * 0.32, -s * 0.1 + sin(a) * s * 0.22, s * 0.12, s * 0.05, a, 0, 7)
        ctx.fill()
    }
    ctx.fillStyle = "#fff"
    for i in 0..<14 {
        let a = Double(i) * 2.4, r = s * (0.18 + Double(i % 4) * 0.05)
        ctx.beginPath()
        ctx.arc(cos(a) * r, -s * 0.2 + sin(a) * r * 0.6, max(1, s * 0.025), 0, 7)
        ctx.fill()
    }
    let spots = [
        (-0.16, -0.24, "#e23a5e"), (0.16, -0.24, "#ffb347"), (0.0, -0.36, "#f7a8bd"), (-0.05, -0.12, "#ffb347"),
        (0.24, -0.08, "#f7a8bd"), (-0.25, -0.08, "#e23a5e"),
    ]
    for (a, b, c) in spots {
        rose(ctx, a * s, b * s, s * 0.36, c, false)
    }
    ctx.fillStyle = "#d9b38c"
    ctx.beginPath(); ctx.moveTo(-s * 0.42, -s * 0.12); ctx.lineTo(s * 0.42, -s * 0.12); ctx.lineTo(s * 0.06, s * 0.6)
    ctx.lineTo(-s * 0.06, s * 0.6); ctx.closePath(); ctx.fill()
    ctx.fillStyle = "rgba(255,255,255,.2)"
    ctx.beginPath(); ctx.moveTo(-s * 0.42, -s * 0.12); ctx.lineTo(-s * 0.08, -s * 0.12); ctx.lineTo(-s * 0.02, s * 0.6)
    ctx.lineTo(-s * 0.06, s * 0.6); ctx.closePath(); ctx.fill()
    bow(ctx, 0, s * 0.22, s * 0.14, "#c8202f")
    ctx.restore()
}

/// Medal on a two-coloured ribbon.
func medal(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#e8b03a", _ rib: [String] = ["#1f4e8c", "#c8202f"]) {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = rib[0]
    ctx.beginPath(); ctx.moveTo(-s * 0.3, -s * 0.6); ctx.lineTo(-s * 0.08, -s * 0.6); ctx.lineTo(s * 0.12, -s * 0.05)
    ctx.lineTo(-s * 0.08, -s * 0.05); ctx.closePath(); ctx.fill()
    ctx.fillStyle = rib[1]
    ctx.beginPath(); ctx.moveTo(s * 0.3, -s * 0.6); ctx.lineTo(s * 0.08, -s * 0.6); ctx.lineTo(-s * 0.12, -s * 0.05)
    ctx.lineTo(s * 0.08, -s * 0.05); ctx.closePath(); ctx.fill()
    let g = ctx.createRadialGradient(-s * 0.08, s * 0.1, s * 0.02, 0, s * 0.18, s * 0.3)
    g.addColorStop(0, shade(col, 1.35))
    g.addColorStop(1, shade(col, 0.8))
    ctx.fillStyle = g
    ctx.beginPath()
    ctx.arc(0, s * 0.18, s * 0.26, 0, 7)
    ctx.fill()
    ctx.strokeStyle = shade(col, 0.65)
    ctx.lineWidth = max(1, s * 0.03)
    ctx.beginPath()
    ctx.arc(0, s * 0.18, s * 0.2, 0, 7)
    ctx.stroke()
    star(ctx, 0, s * 0.18, s * 0.12, shade(col, 0.7))
    ctx.restore()
}

/// Graduation gown with a stole.
func gown(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#1d2440", _ stole: String = "#e8b03a") {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = col
    ctx.beginPath(); ctx.moveTo(-s * 0.16, -s * 0.45)
    ctx.quadraticCurveTo(-s * 0.38, -s * 0.4, -s * 0.42, -s * 0.1)
    ctx.lineTo(-s * 0.5, s * 0.25); ctx.lineTo(-s * 0.36, s * 0.28); ctx.lineTo(-s * 0.32, s * 0.5); ctx.lineTo(s * 0.32, s * 0.5)
    ctx.lineTo(s * 0.36, s * 0.28); ctx.lineTo(s * 0.5, s * 0.25); ctx.lineTo(s * 0.42, -s * 0.1)
    ctx.quadraticCurveTo(s * 0.38, -s * 0.4, s * 0.16, -s * 0.45)
    ctx.closePath(); ctx.fill()
    ctx.strokeStyle = "rgba(255,255,255,.3)"
    ctx.lineWidth = max(1, s * 0.012)
    ctx.stroke()
    ctx.fillStyle = "#ffffff"
    ctx.beginPath(); ctx.moveTo(-s * 0.1, -s * 0.45); ctx.lineTo(0, -s * 0.3); ctx.lineTo(s * 0.1, -s * 0.45); ctx.closePath()
    ctx.fill()
    ctx.fillStyle = stole
    for d in [-1.0, 1.0] {
        ctx.beginPath(); ctx.moveTo(d * s * 0.1, -s * 0.45); ctx.lineTo(d * s * 0.2, -s * 0.45); ctx.lineTo(d * s * 0.16, s * 0.3)
        ctx.lineTo(d * s * 0.06, s * 0.3); ctx.closePath(); ctx.fill()
    }
    ctx.strokeStyle = "rgba(255,255,255,.15)"
    for a in [-0.22, 0.22] {
        ctx.beginPath(); ctx.moveTo(a * s, -s * 0.1); ctx.lineTo(a * s * 1.2, s * 0.48); ctx.stroke()
    }
    ctx.restore()
}

/// School hand bell.
func handBell(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = -0.3) {
    ctx.save(); ctx.translate(x, y); ctx.rotate(rot)
    ctx.fillStyle = "#8a5a2b"
    rr(ctx, -s * 0.07, -s * 0.6, s * 0.14, s * 0.3, s * 0.05)
    ctx.fill()
    ctx.fillStyle = "#5a3418"
    ctx.fillRect(-s * 0.1, -s * 0.32, s * 0.2, s * 0.05)
    let g = ctx.createLinearGradient(-s * 0.4, 0, s * 0.4, 0)
    g.addColorStop(0, "#b8862a")
    g.addColorStop(0.45, "#ffe08a")
    g.addColorStop(1, "#a8761c")
    ctx.fillStyle = g
    ctx.beginPath(); ctx.moveTo(-s * 0.12, -s * 0.28)
    ctx.quadraticCurveTo(-s * 0.3, -s * 0.2, -s * 0.3, s * 0.1)
    ctx.quadraticCurveTo(-s * 0.32, s * 0.25, -s * 0.42, s * 0.3)
    ctx.lineTo(s * 0.42, s * 0.3)
    ctx.quadraticCurveTo(s * 0.32, s * 0.25, s * 0.3, s * 0.1)
    ctx.quadraticCurveTo(s * 0.3, -s * 0.2, s * 0.12, -s * 0.28)
    ctx.closePath(); ctx.fill()
    ctx.fillStyle = "#7a5410"
    ctx.beginPath()
    ctx.arc(0, s * 0.36, s * 0.07, 0, 7)
    ctx.fill()
    ctx.strokeStyle = "rgba(255,230,150,.8)"
    ctx.lineWidth = max(1, s * 0.025)
    ctx.lineCap = "round"
    for d in [-1.0, 1.0] {
        ctx.beginPath()
        ctx.arc(0, s * 0.1, s * 0.55, d > 0 ? -0.35 : Double.pi - 0.15, d > 0 ? 0.15 : Double.pi + 0.35)
        ctx.stroke()
    }
    ctx.restore()
}

/// Three stacked books with a cap on top.
func books(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save(); ctx.translate(x, y)
    for (i, (c, w, r)) in [("#1f4e8c", 0.9, 0.02), ("#c8202f", 0.8, -0.04), ("#3aa655", 0.86, 0.03)].enumerated() {
        ctx.save(); ctx.translate(0, -Double(i) * s * 0.16); ctx.rotate(r)
        ctx.fillStyle = "#fbf6ea"
        ctx.fillRect(-s * w / 2, -s * 0.07, s * w, s * 0.14)
        ctx.fillStyle = c
        ctx.fillRect(-s * w / 2, -s * 0.08, s * w, s * 0.04)
        ctx.fillRect(-s * w / 2, s * 0.04, s * w, s * 0.04)
        ctx.fillRect(-s * w / 2, -s * 0.08, s * 0.06, s * 0.16)
        ctx.fillStyle = "#e8b03a"
        ctx.fillRect(-s * w / 2 + s * 0.12, -s * 0.02, s * 0.18, s * 0.03)
        ctx.restore()
    }
    gradCap(ctx, s * 0.04, -s * 0.5, s * 0.5, "#1d2440", "#e8b03a", 0.12)
    ctx.restore()
}

/// One half of a laurel wreath. dir -1 mirrors it.
func laurelArc(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#d8a93b", _ dir: Double = 1) {
    ctx.save(); ctx.translate(x, y); ctx.scale(dir, 1)
    ctx.strokeStyle = col
    ctx.lineWidth = max(1, s * 0.03)
    ctx.beginPath()
    ctx.arc(s * 0.5, 0, s * 0.5, Double.pi * 0.55, Double.pi * 1.45)
    ctx.stroke()
    ctx.fillStyle = col
    for i in 0..<7 {
        let a = Double.pi * (0.6 + Double(i) * 0.13), px = s * 0.5 + cos(a) * s * 0.5, py = sin(a) * s * 0.5
        for d in [-1.0, 1.0] {
            ctx.save(); ctx.translate(px, py); ctx.rotate(a + Double.pi / 2 + d * 0.6)
            ctx.beginPath()
            ctx.ellipse(0, -s * 0.07, s * 0.035, s * 0.08, 0, 0, 7)
            ctx.fill()
            ctx.restore()
        }
    }
    ctx.restore()
}

/// Laurel wreath with radius r.
func wreath(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String = "#d8a93b") {
    laurelArc(ctx, x - r, y, r * 2, col, 1)
    laurelArc(ctx, x + r, y, r * 2, col, -1)
}

/// Lying laurel branch that starts at (x, y). dir -1 points to the left.
func laurelBranch(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ len: Double, _ dir: Double, _ col: String = "#d8a93b") {
    ctx.save(); ctx.translate(x, y); ctx.scale(dir, 1)
    ctx.strokeStyle = col
    ctx.fillStyle = col
    ctx.lineWidth = max(1, len * 0.015)
    ctx.lineCap = "round"
    ctx.beginPath(); ctx.moveTo(0, 0)
    ctx.quadraticCurveTo(len * 0.5, -len * 0.08, len, 0)
    ctx.stroke()
    for i in 1...8 {
        let u = Double(i) / 9, px = len * u, py = -len * 0.16 * u * (1 - u), sz = 1 - u * 0.4
        for d in [-1.0, 1.0] {
            ctx.save(); ctx.translate(px, py); ctx.rotate(d * 0.75 - 0.15)
            ctx.beginPath()
            ctx.ellipse(len * 0.04 * sz, 0, len * 0.05 * sz, len * 0.02 * sz, 0, 0, 7)
            ctx.fill()
            ctx.restore()
        }
    }
    ctx.restore()
}

/// Trophy cup.
func trophy(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#e8b03a") {
    ctx.save(); ctx.translate(x, y)
    let g = ctx.createLinearGradient(-s * 0.3, 0, s * 0.3, 0)
    g.addColorStop(0, shade(col, 0.8))
    g.addColorStop(0.5, shade(col, 1.3))
    g.addColorStop(1, shade(col, 0.75))
    ctx.strokeStyle = shade(col, 0.85)
    ctx.lineWidth = max(1.5, s * 0.05)
    for d in [-1.0, 1.0] {
        ctx.beginPath()
        ctx.arc(d * s * 0.28, -s * 0.22, s * 0.12, -Double.pi / 2, Double.pi / 2, d < 0)
        ctx.stroke()
    }
    ctx.fillStyle = g
    ctx.beginPath(); ctx.moveTo(-s * 0.3, -s * 0.38); ctx.lineTo(s * 0.3, -s * 0.38)
    ctx.quadraticCurveTo(s * 0.3, 0, 0, s * 0.05)
    ctx.quadraticCurveTo(-s * 0.3, 0, -s * 0.3, -s * 0.38)
    ctx.fill()
    ctx.fillRect(-s * 0.05, 0, s * 0.1, s * 0.2)
    ctx.fillRect(-s * 0.18, s * 0.2, s * 0.36, s * 0.07)
    ctx.fillStyle = "#5a3418"
    ctx.fillRect(-s * 0.24, s * 0.27, s * 0.48, s * 0.13)
    star(ctx, 0, -s * 0.2, s * 0.09, "#fff4c2")
    ctx.restore()
}

/// Owl with a graduation cap.
func owl(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = "#8a6a4a"
    ctx.beginPath()
    ctx.ellipse(0, s * 0.08, s * 0.32, s * 0.4, 0, 0, 7)
    ctx.fill()
    ctx.fillStyle = "#e8d3b0"
    ctx.beginPath()
    ctx.ellipse(0, s * 0.2, s * 0.2, s * 0.25, 0, 0, 7)
    ctx.fill()
    for d in [-1.0, 1.0] {
        ctx.fillStyle = "#6b4f36"
        ctx.beginPath()
        ctx.ellipse(d * s * 0.3, s * 0.1, s * 0.08, s * 0.22, d * 0.25, 0, 7)
        ctx.fill()
        ctx.fillStyle = "#fff"
        ctx.beginPath()
        ctx.arc(d * s * 0.13, -s * 0.1, s * 0.11, 0, 7)
        ctx.fill()
        ctx.fillStyle = "#2a1a10"
        ctx.beginPath()
        ctx.arc(d * s * 0.12, -s * 0.09, s * 0.05, 0, 7)
        ctx.fill()
        ctx.fillStyle = "#fff"
        ctx.beginPath()
        ctx.arc(d * s * 0.1, -s * 0.11, s * 0.015, 0, 7)
        ctx.fill()
    }
    ctx.fillStyle = "#f2a33a"
    ctx.beginPath(); ctx.moveTo(-s * 0.04, -s * 0.02); ctx.lineTo(s * 0.04, -s * 0.02); ctx.lineTo(0, s * 0.06); ctx.closePath()
    ctx.fill()
    ctx.strokeStyle = "#f2a33a"
    ctx.lineWidth = max(1, s * 0.03)
    for a in [-0.1, 0.1] {
        ctx.beginPath(); ctx.moveTo(a * s, s * 0.47); ctx.lineTo(a * s, s * 0.53); ctx.stroke()
    }
    gradCap(ctx, 0, -s * 0.32, s * 0.48, "#1d2440", "#e8b03a", -0.1)
    ctx.restore()
}

/// Prize rosette with a short text, or a star when there is no text.
func rosette(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#1f4e8c", _ txt: String = "") {
    ctx.save(); ctx.translate(x, y)
    ctx.fillStyle = col
    for d in [-1.0, 1.0] {
        ctx.beginPath(); ctx.moveTo(d * s * 0.05, s * 0.1); ctx.lineTo(d * s * 0.22, s * 0.62); ctx.lineTo(d * s * 0.12, s * 0.54)
        ctx.lineTo(d * s * 0.04, s * 0.66); ctx.lineTo(-d * s * 0.05, s * 0.12); ctx.closePath(); ctx.fill()
    }
    ctx.fillStyle = shade(col, 1.3)
    ctx.beginPath()
    for i in 0..<24 {
        let a = Double(i) / 24 * Double.pi * 2, r = i % 2 != 0 ? s * 0.3 : s * 0.36
        ctx.lineTo(cos(a) * r, sin(a) * r)
    }
    ctx.closePath(); ctx.fill()
    ctx.fillStyle = "#fffaf0"
    ctx.beginPath()
    ctx.arc(0, 0, s * 0.22, 0, 7)
    ctx.fill()
    if !txt.isEmpty {
        ctx.fillStyle = col
        ctx.font = "700 " + js(s * 0.26) + "px 'Playfair Display',Georgia,serif"
        ctx.textAlign = "center"
        ctx.textBaseline = "middle"
        ctx.fillText(txt, 0, s * 0.01)
    } else {
        star(ctx, 0, s * 0.01, s * 0.14, col)
    }
    ctx.restore()
}

/// Pencil.
func pencil(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = -0.6) {
    ctx.save(); ctx.translate(x, y); ctx.rotate(rot)
    let w = s * 0.12
    ctx.fillStyle = "#f6c344"
    ctx.fillRect(-s * 0.4, -w / 2, s * 0.65, w)
    ctx.fillStyle = "#e0a526"
    ctx.fillRect(-s * 0.4, w * 0.15, s * 0.65, w * 0.35)
    ctx.fillStyle = "#f1dcb2"
    ctx.beginPath(); ctx.moveTo(s * 0.25, -w / 2); ctx.lineTo(s * 0.42, 0); ctx.lineTo(s * 0.25, w / 2); ctx.closePath()
    ctx.fill()
    ctx.fillStyle = "#333"
    ctx.beginPath(); ctx.moveTo(s * 0.37, -w * 0.15); ctx.lineTo(s * 0.42, 0); ctx.lineTo(s * 0.37, w * 0.15); ctx.closePath()
    ctx.fill()
    ctx.fillStyle = "#c9cfd8"
    ctx.fillRect(-s * 0.46, -w / 2, s * 0.07, w)
    ctx.fillStyle = "#ff8fab"
    rr(ctx, -s * 0.54, -w / 2, s * 0.09, w, w * 0.3)
    ctx.fill()
    ctx.restore()
}

/// Ribbon with folded ends and a text, centred on (cx, cy).
func ribbonBanner(_ ctx: Canvas2D, _ cx: Double, _ cy: Double, _ w: Double, _ h: Double, _ col: String, _ txt: String, _ tc: String = "#ffffff") {
    ctx.save()
    ctx.fillStyle = shade(col, 0.7)
    for d in [-1.0, 1.0] {
        ctx.beginPath(); ctx.moveTo(cx + d * w * 0.42, cy - h * 0.3); ctx.lineTo(cx + d * (w * 0.5 + h * 0.6), cy - h * 0.3)
        ctx.lineTo(cx + d * (w * 0.5 + h * 0.3), cy + h * 0.2); ctx.lineTo(cx + d * (w * 0.5 + h * 0.6), cy + h * 0.7)
        ctx.lineTo(cx + d * w * 0.42, cy + h * 0.7); ctx.closePath(); ctx.fill()
    }
    ctx.fillStyle = col
    ctx.fillRect(cx - w / 2, cy - h / 2, w, h)
    ctx.fillStyle = "rgba(255,255,255,.18)"
    ctx.fillRect(cx - w / 2, cy - h / 2, w, h * 0.18)
    if !txt.isEmpty {
        ctx.fillStyle = tc
        ctx.textAlign = "center"
        ctx.textBaseline = "middle"
        _ = fitFont(ctx, "700 {s}px 'Playfair Display', Georgia, serif", h * 0.55, txt, w * 0.9)
        ctx.fillText(txt, cx, cy + h * 0.04)
    }
    ctx.restore()
}
