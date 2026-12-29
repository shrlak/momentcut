import Foundation

/// Small drawings used by many frames: snow, stars, trees, lights, bells, gifts. Every function draws at the given place in the
/// size of the last length argument. Numbers and order of calls are those of the web engine (`app/src/engine/legacy/core.js`).

func snowflake(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String, _ lw: Double? = nil) {
    ctx.save()
    ctx.translate(x, y)
    ctx.strokeStyle = col
    if let lw, lw != 0 { ctx.lineWidth = lw } else { ctx.lineWidth = max(1.2, r / 6) }
    ctx.lineCap = "round"
    for _ in 0..<6 {
        ctx.rotate(.pi / 3)
        ctx.beginPath()
        ctx.moveTo(0, 0); ctx.lineTo(0, -r)
        ctx.moveTo(0, -r * 0.55); ctx.lineTo(r * 0.28, -r * 0.8)
        ctx.moveTo(0, -r * 0.55); ctx.lineTo(-r * 0.28, -r * 0.8)
        ctx.stroke()
    }
    ctx.restore()
}

func star(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String, _ pts: Int = 5, _ inner: Double = 0.45) {
    ctx.beginPath()
    for i in 0..<pts * 2 {
        let a = -Double.pi / 2 + Double(i) * Double.pi / Double(pts)
        let rad = i % 2 != 0 ? r * inner : r
        ctx.lineTo(x + cos(a) * rad, y + sin(a) * rad)
    }
    ctx.closePath()
    ctx.fillStyle = col
    ctx.fill()
}

func tree(
    _ ctx: Canvas2D, _ x: Double, _ y: Double, _ h: Double, _ col: String,
    _ trunk: String = "#6b3f22", _ deco: Bool = true, _ rand: Rand = { Double.random(in: 0..<1) }
) {
    let w = h * 0.62
    ctx.save()
    ctx.fillStyle = trunk
    ctx.fillRect(x - h * 0.06, y - h * 0.12, h * 0.12, h * 0.12)
    ctx.fillStyle = col
    for i in 0..<3 {
        let ty = y - h * 0.12 - Double(i) * h * 0.25
        let tw = w * (1 - Double(i) * 0.22)
        ctx.beginPath()
        ctx.moveTo(x - tw / 2, ty); ctx.lineTo(x + tw / 2, ty); ctx.lineTo(x, ty - h * 0.42)
        ctx.closePath()
        ctx.fill()
    }
    if deco {
        let cols = ["#ff4d5e", "#ffd166", "#7ad3ff", "#fff"]
        for i in 0..<7 {
            let yy = y - h * 0.2 - rand() * h * 0.55
            let height = (y - h * 0.12 - yy) / (h * 0.88)
            let spread = (1 - height) * w * 0.38
            ctx.fillStyle = cols[i % 4]
            ctx.beginPath()
            ctx.arc(x + (rand() * 2 - 1) * spread, yy, max(1.6, h * 0.035), 0, 7)
            ctx.fill()
        }
        star(ctx, x, y - h * 0.92, h * 0.09, "#ffd166")
    }
    ctx.restore()
}

func holly(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = 0) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(rot)
    func leaf(_ a: Double) {
        let L = s * 1.3, W = s * 0.42
        ctx.save()
        ctx.rotate(a)
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.bezierCurveTo(L * 0.2, -W, L * 0.45, -W * 1.2, L * 0.5, -W * 0.55)
        ctx.quadraticCurveTo(L * 0.62, -W * 1.05, L * 0.75, -W * 0.5)
        ctx.quadraticCurveTo(L * 0.9, -W * 0.9, L, 0)
        ctx.quadraticCurveTo(L * 0.9, W * 0.9, L * 0.75, W * 0.5)
        ctx.quadraticCurveTo(L * 0.62, W * 1.05, L * 0.5, W * 0.55)
        ctx.bezierCurveTo(L * 0.45, W * 1.2, L * 0.2, W, 0, 0)
        ctx.fillStyle = "#2f7a45"
        ctx.fill()
        ctx.strokeStyle = "#1f5530"
        ctx.lineWidth = s * 0.05
        ctx.beginPath()
        ctx.moveTo(s * 0.1, 0); ctx.lineTo(L * 0.92, 0)
        ctx.stroke()
        ctx.restore()
    }
    leaf(-2.5)
    leaf(-0.6)
    let berries: [(Double, Double)] = [(0, 0), (s * 0.28, -s * 0.12), (s * 0.12, s * 0.24)]
    for (bx, by) in berries {
        ctx.beginPath()
        ctx.arc(bx, by, s * 0.2, 0, 7)
        ctx.fillStyle = "#d62839"
        ctx.fill()
        ctx.beginPath()
        ctx.arc(bx - s * 0.06, by - s * 0.06, s * 0.06, 0, 7)
        ctx.fillStyle = "rgba(255,255,255,.6)"
        ctx.fill()
    }
    ctx.restore()
}

func candyCane(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ h: Double, _ rot: Double = 0) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(rot)
    let w = h * 0.16
    func path() {
        ctx.beginPath()
        ctx.moveTo(0, h / 2)
        ctx.lineTo(0, -h / 2 + h * 0.18)
        ctx.arc(-h * 0.18, -h / 2 + h * 0.18, h * 0.18, 0, .pi, true)
    }
    ctx.lineCap = "round"
    ctx.lineWidth = w
    ctx.strokeStyle = "#fff"
    path()
    ctx.stroke()
    ctx.lineCap = "butt"
    ctx.strokeStyle = "#d62839"
    ctx.lineWidth = w * 0.5
    ctx.setLineDash([w * 0.55, w * 0.75])
    path()
    ctx.stroke()
    ctx.setLineDash([])
    ctx.restore()
}

func gingerman(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    // head, body, arms and legs
    ctx.fillStyle = "#8a4f2a"
    ctx.beginPath()
    ctx.arc(0, -s * 0.62, s * 0.25, 0, 7)
    ctx.fill()
    rr(ctx, -s * 0.26, -s * 0.42, s * 0.52, s * 0.6, s * 0.18)
    ctx.fill()
    ctx.beginPath()
    ctx.lineCap = "round"
    ctx.lineWidth = s * 0.18
    ctx.strokeStyle = "#8a4f2a"
    ctx.moveTo(-s * 0.2, -s * 0.32); ctx.lineTo(-s * 0.48, -s * 0.12)
    ctx.moveTo(s * 0.2, -s * 0.32); ctx.lineTo(s * 0.48, -s * 0.12)
    ctx.moveTo(-s * 0.14, s * 0.1); ctx.lineTo(-s * 0.28, s * 0.5)
    ctx.moveTo(s * 0.14, s * 0.1); ctx.lineTo(s * 0.28, s * 0.5)
    ctx.stroke()
    // face
    ctx.fillStyle = "#fff"
    let eyes: [(Double, Double)] = [(-0.09, -0.66), (0.09, -0.66)]
    for (a, b) in eyes {
        ctx.beginPath()
        ctx.arc(a * s, b * s, s * 0.035, 0, 7)
        ctx.fill()
    }
    ctx.strokeStyle = "#fff"
    ctx.lineWidth = s * 0.035
    ctx.beginPath()
    ctx.arc(0, -s * 0.6, s * 0.1, 0.3, .pi - 0.3)
    ctx.stroke()
    // buttons and icing
    ctx.fillStyle = "#d62839"
    for b in [-0.24, -0.06] {
        ctx.beginPath()
        ctx.arc(0, b * s, s * 0.045, 0, 7)
        ctx.fill()
    }
    ctx.strokeStyle = "#fff"
    ctx.lineWidth = s * 0.04
    let ends: [(Double, Double)] = [(-0.48, -0.12), (0.48, -0.12), (-0.28, 0.5), (0.28, 0.5)]
    for (a, b) in ends {
        ctx.beginPath()
        ctx.moveTo(a * s - s * 0.06, b * s - s * 0.04)
        ctx.lineTo(a * s + s * 0.06, b * s + s * 0.04)
        ctx.stroke()
    }
    ctx.restore()
}

func bow(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#d62839") {
    ctx.save()
    ctx.translate(x, y)
    ctx.fillStyle = col
    for d in [-1.0, 1.0] {
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.bezierCurveTo(d * s * 0.9, -s * 0.7, d * s * 1.1, s * 0.5, 0, 0)
        ctx.fill()
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.lineTo(d * s * 0.45, s * 0.95)
        ctx.lineTo(d * s * 0.2, s * 0.85)
        ctx.lineTo(d * s * 0.1, s * 1.0)
        ctx.closePath()
        ctx.fill()
    }
    ctx.beginPath()
    ctx.arc(0, 0, s * 0.18, 0, 7)
    ctx.fillStyle = shade(col, 0.75)
    ctx.fill()
    ctx.restore()
}

func lights(_ ctx: Canvas2D, _ x1: Double, _ x2: Double, _ y: Double, _ sag: Double, _ n: Int, _ r: Double) {
    func point(_ t: Double) -> (Double, Double) {
        let seg = jsMod(t * 3, 1)
        return (x1 + (x2 - x1) * t, y + sin(seg * .pi) * sag)
    }
    ctx.save()
    ctx.strokeStyle = "#183a26"
    ctx.lineWidth = r * 0.35
    ctx.beginPath()
    for i in 0...60 {
        let (a, b) = point(Double(i) / 60)
        if i > 0 { ctx.lineTo(a, b) } else { ctx.moveTo(a, b) }
    }
    ctx.stroke()
    let cols = ["#ff4d5e", "#ffd166", "#5ad1ff", "#7dff9a", "#ff9ef0"]
    for i in 0..<max(0, n) {
        let (bx, by) = point((Double(i) + 0.5) / Double(n))
        let c = cols[i % cols.count]
        ctx.fillStyle = "#2b2b2b"
        ctx.fillRect(bx - r * 0.35, by, r * 0.7, r * 0.5)
        let cy = by + r * 1.3
        let gr = ctx.createRadialGradient(bx, cy, 0, bx, cy, r * 2.6)
        gr.addColorStop(0, c + "aa")
        gr.addColorStop(1, c + "00")
        ctx.fillStyle = gr
        ctx.beginPath()
        ctx.arc(bx, cy, r * 2.6, 0, 7)
        ctx.fill()
        ctx.fillStyle = c
        ctx.beginPath()
        ctx.ellipse(bx, cy, r * 0.62, r * 0.95, 0, 0, 7)
        ctx.fill()
    }
    ctx.restore()
}

func garland(_ ctx: Canvas2D, _ x1: Double, _ x2: Double, _ y: Double, _ sag: Double, _ k: Double, _ R: Rand) {
    ctx.save()
    var pts: [(Double, Double)] = []
    for i in 0...80 {
        let t = Double(i) / 80, seg = jsMod(t * 4, 1)
        pts.append((x1 + (x2 - x1) * t, y + sin(seg * .pi) * sag))
    }
    let greens = ["#2f7a45", "#3f9a5a", "#23603a"]
    for (a, b) in pts {
        for green in greens {
            ctx.fillStyle = green
            ctx.beginPath()
            let cx = a + (R() - 0.5) * 6 * k
            let cy = b + (R() - 0.5) * 6 * k
            ctx.ellipse(cx, cy, 6 * k, 2.6 * k, R() * 3, 0, 7)
            ctx.fill()
        }
    }
    for (i, (a, b)) in pts.enumerated() where i % 6 == 3 {
        ctx.fillStyle = i % 12 == 3 ? "#d62839" : "#f2c14e"
        ctx.beginPath()
        ctx.arc(a, b + 2 * k, 3.6 * k, 0, 7)
        ctx.fill()
    }
    ctx.restore()
}

func knitBand(_ ctx: Canvas2D, _ W: Double, _ y: Double, _ k: Double, _ col: String = "#fff") {
    ctx.save()
    ctx.fillStyle = col
    ctx.fillRect(0, y, W, 3 * k)
    ctx.fillRect(0, y + 22 * k, W, 3 * k)
    var x = 10 * k
    while x < W {
        ctx.save()
        ctx.translate(x, y + 12.5 * k)
        ctx.rotate(.pi / 4)
        ctx.fillRect(-4 * k, -4 * k, 8 * k, 8 * k)
        ctx.restore()
        x += 24 * k
    }
    ctx.restore()
}

func ornament(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String) {
    ctx.save()
    ctx.strokeStyle = "#caa24a"
    ctx.lineWidth = r * 0.12
    ctx.beginPath()
    ctx.moveTo(x, y - r * 2.2); ctx.lineTo(x, y - r)
    ctx.stroke()
    ctx.fillStyle = "#caa24a"
    ctx.fillRect(x - r * 0.3, y - r * 1.15, r * 0.6, r * 0.3)
    let g = ctx.createRadialGradient(x - r * 0.35, y - r * 0.35, r * 0.1, x, y, r)
    g.addColorStop(0, shade(col, 1.6))
    g.addColorStop(1, col)
    ctx.fillStyle = g
    ctx.beginPath()
    ctx.arc(x, y, r, 0, 7)
    ctx.fill()
    ctx.strokeStyle = "rgba(255,255,255,.7)"
    ctx.lineWidth = r * 0.1
    ctx.beginPath()
    ctx.moveTo(x - r * 0.9, y)
    ctx.quadraticCurveTo(x, y + r * 0.35, x + r * 0.9, y)
    ctx.stroke()
    ctx.restore()
}

func bellIcon(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    let g = ctx.createLinearGradient(-s, 0, s, 0)
    g.addColorStop(0, "#e0b24a")
    g.addColorStop(0.5, "#ffe08a")
    g.addColorStop(1, "#c9932c")
    ctx.fillStyle = g
    ctx.beginPath()
    ctx.moveTo(-s * 0.15, -s * 0.8)
    ctx.quadraticCurveTo(-s * 0.6, -s * 0.7, -s * 0.6, -s * 0.1)
    ctx.lineTo(-s * 0.8, s * 0.35)
    ctx.lineTo(s * 0.8, s * 0.35)
    ctx.lineTo(s * 0.6, -s * 0.1)
    ctx.quadraticCurveTo(s * 0.6, -s * 0.7, s * 0.15, -s * 0.8)
    ctx.closePath()
    ctx.fill()
    ctx.beginPath()
    ctx.arc(0, s * 0.42, s * 0.16, 0, 7)
    ctx.fill()
    bow(ctx, 0, -s * 0.8, s * 0.35)
    ctx.restore()
}

func gift(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ col: String, _ rib: String) {
    ctx.save()
    ctx.fillStyle = col
    ctx.fillRect(x - w / 2, y - h, w, h)
    ctx.fillStyle = shade(col, 0.85)
    ctx.fillRect(x - w / 2 - w * 0.06, y - h, w * 1.12, h * 0.22)
    ctx.fillStyle = rib
    ctx.fillRect(x - w * 0.08, y - h, w * 0.16, h)
    ctx.fillRect(x - w / 2 - w * 0.06, y - h * 0.86, w * 1.12, h * 0.08)
    bow(ctx, x, y - h, w * 0.28, rib)
    ctx.restore()
}

func snowman(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.fillStyle = "#fff"
    ctx.strokeStyle = "rgba(120,140,170,.6)"
    ctx.lineWidth = s * 0.03
    let balls: [(Double, Double, Double)] = [(0, -s * 0.3, s * 0.32), (0, -s * 0.78, s * 0.22)]
    for (a, b, r) in balls {
        ctx.beginPath()
        ctx.arc(x + a, y + b, r, 0, 7)
        ctx.fill()
        ctx.stroke()
    }
    // hat and eyes
    ctx.fillStyle = "#222"
    ctx.fillRect(x - s * 0.2, y - s * 1.02, s * 0.4, s * 0.06)
    ctx.fillRect(x - s * 0.13, y - s * 1.25, s * 0.26, s * 0.24)
    ctx.beginPath()
    ctx.arc(x - s * 0.07, y - s * 0.82, s * 0.025, 0, 7)
    ctx.arc(x + s * 0.07, y - s * 0.82, s * 0.025, 0, 7)
    ctx.fill()
    // nose
    ctx.fillStyle = "#f28c28"
    ctx.beginPath()
    ctx.moveTo(x, y - s * 0.76); ctx.lineTo(x + s * 0.17, y - s * 0.73); ctx.lineTo(x, y - s * 0.7)
    ctx.fill()
    // scarf and buttons
    ctx.fillStyle = "#d62839"
    ctx.fillRect(x - s * 0.22, y - s * 0.6, s * 0.44, s * 0.07)
    ctx.fillRect(x + s * 0.08, y - s * 0.6, s * 0.08, s * 0.22)
    ctx.fillStyle = "#222"
    for b in [-0.38, -0.25] {
        ctx.beginPath()
        ctx.arc(x, y + s * b, s * 0.03, 0, 7)
        ctx.fill()
    }
    ctx.restore()
}

func moon(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
    ctx.save()
    ctx.beginPath()
    ctx.rect(x - r * 2, y - r * 2, r * 4, r * 4)
    ctx.arc(x + r * 0.5, y - r * 0.4, r * 0.9, 0, .pi * 2, true)
    ctx.clip("evenodd")
    ctx.shadowColor = "rgba(255,240,180,.6)"
    ctx.shadowBlur = r
    ctx.fillStyle = "#fff9d8"
    ctx.beginPath()
    ctx.arc(x, y, r, 0, .pi * 2)
    ctx.fill()
    ctx.restore()
}
