import Foundation

/// Drawings for New Year's Eve (fireworks, balloons, glasses) and for 설날 (lucky pouches, kites, hanbok, roof tiles).
/// Numbers and order of calls are those of the web engine (`app/src/engine/legacy/core.js`).

// MARK: New Year

let NY_COLS = ["#ffd166", "#ff6b8b", "#7ad3ff", "#b892ff", "#7dffb0", "#ffffff"]
let SAEKDONG = ["#e8383d", "#f6c344", "#3aa655", "#2f6fd0", "#ef7fb3", "#ffffff", "#7b4fc4"]

/// Path of one straight line, without the stroke.
private func line(_ ctx: Canvas2D, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
    ctx.beginPath()
    ctx.moveTo(x1, y1)
    ctx.lineTo(x2, y2)
}

/// Filled dot in the current colour.
private func dot(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
    ctx.beginPath()
    ctx.arc(x, y, r, 0, 7)
    ctx.fill()
}

/// Filled ellipse in the current colour.
private func oval(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rotation: Double = 0) {
    ctx.beginPath()
    ctx.ellipse(x, y, rx, ry, rotation, 0, 7)
    ctx.fill()
}

func burst(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String, _ R: Rand, _ rays: Int = 22) {
    ctx.save()
    ctx.translate(x, y)
    ctx.lineCap = "round"
    let g = ctx.createRadialGradient(0, 0, 0, 0, 0, r)
    g.addColorStop(0, col + "66")
    g.addColorStop(1, col + "00")
    ctx.fillStyle = g
    dot(ctx, 0, 0, r)
    for i in 0..<max(0, rays) {
        let a = Double(i) / Double(rays) * Double.pi * 2 + (R() - 0.5) * 0.12
        let l = r * (0.7 + R() * 0.3)
        ctx.strokeStyle = col
        ctx.globalAlpha = 0.9
        ctx.lineWidth = max(1, r * 0.035)
        line(ctx, cos(a) * r * 0.16, sin(a) * r * 0.16, cos(a) * l, sin(a) * l)
        ctx.stroke()
        ctx.globalAlpha = 1
        ctx.fillStyle = "#fff"
        dot(ctx, cos(a) * l, sin(a) * l, max(1.2, r * 0.045))
    }
    ctx.restore()
}

func confettiIn(
    _ ctx: Canvas2D, _ x0: Double, _ y0: Double, _ w: Double, _ h: Double, _ n: Int, _ R: Rand,
    _ sz: Double = 1, _ cols: [String] = NY_COLS
) {
    for i in 0..<max(0, n) {
        ctx.save()
        ctx.translate(x0 + R() * w, y0 + R() * h)
        ctx.rotate(R() * .pi)
        ctx.fillStyle = cols[i % cols.count]
        if R() < 0.6 {
            ctx.fillRect(-4 * sz, -1.6 * sz, 8 * sz, 3.2 * sz)
        } else {
            dot(ctx, 0, 0, 2.4 * sz)
        }
        ctx.restore()
    }
}

func sparkle(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String = "#fff4c2") {
    ctx.save()
    ctx.shadowColor = "rgba(255,230,150,.8)"
    ctx.shadowBlur = r * 0.8
    star(ctx, x, y, r, col, 4, 0.22)
    ctx.restore()
}

func flute(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ h: Double, _ rot: Double) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(rot)
    let w = h * 0.15
    func bowl() {
        ctx.beginPath()
        ctx.moveTo(-w, -h)
        ctx.lineTo(w, -h)
        ctx.quadraticCurveTo(w * 0.95, -h * 0.5, 0, -h * 0.42)
        ctx.quadraticCurveTo(-w * 0.95, -h * 0.5, -w, -h)
        ctx.closePath()
    }
    bowl()
    ctx.fillStyle = "rgba(255,255,255,.22)"
    ctx.fill()
    // the drink and its bubbles
    ctx.save()
    bowl()
    ctx.clip()
    let g = ctx.createLinearGradient(0, -h * 0.86, 0, -h * 0.42)
    g.addColorStop(0, "#fff0b8")
    g.addColorStop(1, "#e0a526")
    ctx.fillStyle = g
    ctx.fillRect(-w, -h * 0.86, w * 2, h * 0.5)
    ctx.fillStyle = "rgba(255,255,255,.85)"
    for i in 0..<6 {
        let across = Double(i * 37 % 10) / 10 - 0.5
        dot(ctx, across * w, -h * 0.48 - Double(i) * h * 0.06, max(0.8, h * 0.012))
    }
    ctx.restore()
    // outline, stem and foot
    ctx.strokeStyle = "rgba(255,255,255,.9)"
    ctx.lineWidth = max(1.2, h * 0.02)
    bowl()
    ctx.stroke()
    line(ctx, 0, -h * 0.42, 0, -h * 0.05)
    ctx.stroke()
    ctx.beginPath()
    ctx.ellipse(0, -h * 0.04, w * 0.85, h * 0.03, 0, 0, 7)
    ctx.fillStyle = "rgba(255,255,255,.85)"
    ctx.fill()
    ctx.restore()
}

func balloon(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String) {
    ctx.save()
    ctx.strokeStyle = "rgba(255,255,255,.7)"
    ctx.lineWidth = max(1, r * 0.05)
    ctx.beginPath()
    ctx.moveTo(x, y + r * 1.05)
    ctx.bezierCurveTo(x + r * 0.35, y + r * 1.6, x - r * 0.35, y + r * 2.1, x + r * 0.1, y + r * 2.7)
    ctx.stroke()
    let g = ctx.createRadialGradient(x - r * 0.35, y - r * 0.4, r * 0.1, x, y, r * 1.1)
    g.addColorStop(0, shade(col, 1.5))
    g.addColorStop(1, col)
    ctx.fillStyle = g
    oval(ctx, x, y, r * 0.86, r)
    ctx.beginPath()
    ctx.moveTo(x, y + r * 0.95)
    ctx.lineTo(x - r * 0.12, y + r * 1.12)
    ctx.lineTo(x + r * 0.12, y + r * 1.12)
    ctx.closePath()
    ctx.fillStyle = col
    ctx.fill()
    ctx.fillStyle = "rgba(255,255,255,.55)"
    oval(ctx, x - r * 0.32, y - r * 0.38, r * 0.14, r * 0.26, -0.5)
    ctx.restore()
}

func pennants(_ ctx: Canvas2D, _ x1: Double, _ x2: Double, _ y: Double, _ sag: Double, _ n: Int, _ size: Double, _ cols: [String]) {
    func pt(_ t: Double) -> (Double, Double) {
        let seg = jsMod(t * 2, 1)
        return (x1 + (x2 - x1) * t, y + sin(seg * .pi) * sag)
    }
    ctx.save()
    ctx.strokeStyle = "rgba(255,255,255,.8)"
    ctx.lineWidth = max(1, size * 0.08)
    ctx.beginPath()
    for i in 0...60 {
        let (a, b) = pt(Double(i) / 60)
        if i > 0 { ctx.lineTo(a, b) } else { ctx.moveTo(a, b) }
    }
    ctx.stroke()
    for i in 0..<max(0, n) {
        let (a, b) = pt((Double(i) + 0.5) / Double(n))
        ctx.fillStyle = cols[i % cols.count]
        ctx.beginPath()
        ctx.moveTo(a - size * 0.5, b); ctx.lineTo(a + size * 0.5, b); ctx.lineTo(a, b + size * 1.1)
        ctx.closePath()
        ctx.fill()
    }
    ctx.restore()
}

func streamers(_ ctx: Canvas2D, _ W: Double, _ top: Double, _ k: Double) {
    ctx.save()
    ctx.lineCap = "round"
    for (n, c) in ["#ffd166", "#ff6b8b", "#7ad3ff", "#b892ff"].enumerated() {
        let j = Double(n)
        ctx.strokeStyle = c
        ctx.lineWidth = max(2, 3 * k)
        ctx.beginPath()
        var x = 0.0
        while x <= W {
            let wave = sin(x / (28 * k) + j * 1.3) * top * 0.12
            let y = top * (0.25 + j * 0.15) + wave
            if x != 0 { ctx.lineTo(x, y) } else { ctx.moveTo(x, y) }
            x += 6
        }
        ctx.stroke()
    }
    ctx.restore()
}

func clockIcon(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
    ctx.save()
    ctx.translate(x, y)
    ctx.shadowColor = "rgba(255,230,150,.6)"
    ctx.shadowBlur = r * 0.6
    ctx.fillStyle = "#fffaf0"
    dot(ctx, 0, 0, r)
    ctx.shadowBlur = 0
    ctx.strokeStyle = "#c9922a"
    ctx.lineWidth = max(1.2, r * 0.12)
    ctx.stroke()
    ctx.fillStyle = "#2a1a00"
    for i in 0..<12 {
        let a = Double(i) / 12 * Double.pi * 2
        dot(ctx, sin(a) * r * 0.75, -cos(a) * r * 0.75, max(0.6, r * (i % 3 != 0 ? 0.05 : 0.09)))
    }
    ctx.strokeStyle = "#2a1a00"
    ctx.lineCap = "round"
    ctx.lineWidth = max(1, r * 0.11)
    line(ctx, 0, 0, -r * 0.06, -r * 0.5)
    ctx.stroke()
    ctx.lineWidth = max(0.8, r * 0.07)
    line(ctx, 0, 0, -r * 0.05, -r * 0.72)
    ctx.stroke()
    ctx.restore()
}

func saekdongBand(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
    let bh = h / Double(SAEKDONG.count)
    for (i, c) in SAEKDONG.enumerated() {
        ctx.fillStyle = c
        ctx.fillRect(x, y + Double(i) * bh, w, bh + 0.5)
    }
}

// MARK: 설날

let OBANG = ["#1f4e8c", "#c8202f", "#f2c14e", "#ffffff", "#2b2b2b"]

func pouch(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String, _ trim: String = "#f2c14e") {
    ctx.save()
    ctx.translate(x, y)
    // bag
    ctx.beginPath()
    ctx.moveTo(-s * 0.28, -s * 0.42)
    ctx.bezierCurveTo(-s * 0.75, -s * 0.2, -s * 0.62, s * 0.5, 0, s * 0.5)
    ctx.bezierCurveTo(s * 0.62, s * 0.5, s * 0.75, -s * 0.2, s * 0.28, -s * 0.42)
    ctx.closePath()
    let g = ctx.createLinearGradient(-s * 0.5, 0, s * 0.5, 0)
    g.addColorStop(0, shade(col, 0.8))
    g.addColorStop(0.45, shade(col, 1.15))
    g.addColorStop(1, shade(col, 0.75))
    ctx.fillStyle = g
    ctx.fill()
    // gathered top
    ctx.beginPath()
    ctx.moveTo(-s * 0.3, -s * 0.42)
    ctx.quadraticCurveTo(0, -s * 0.34, s * 0.3, -s * 0.42)
    ctx.lineTo(s * 0.2, -s * 0.6)
    ctx.quadraticCurveTo(0, -s * 0.66, -s * 0.2, -s * 0.6)
    ctx.closePath()
    ctx.fillStyle = shade(col, 0.9)
    ctx.fill()
    // cord
    ctx.strokeStyle = trim
    ctx.lineWidth = max(1.5, s * 0.05)
    ctx.beginPath()
    ctx.moveTo(-s * 0.3, -s * 0.42)
    ctx.quadraticCurveTo(0, -s * 0.34, s * 0.3, -s * 0.42)
    ctx.stroke()
    ctx.beginPath()
    ctx.moveTo(-s * 0.05, -s * 0.4)
    ctx.quadraticCurveTo(-s * 0.2, -s * 0.15, -s * 0.12, s * 0.05)
    ctx.moveTo(s * 0.05, -s * 0.4)
    ctx.quadraticCurveTo(s * 0.2, -s * 0.15, s * 0.12, s * 0.05)
    ctx.stroke()
    ctx.fillStyle = trim
    ctx.beginPath()
    ctx.arc(-s * 0.12, s * 0.07, s * 0.045, 0, 7)
    ctx.arc(s * 0.12, s * 0.07, s * 0.045, 0, 7)
    ctx.fill()
    ctx.font = "\(js(s * 0.36))px 'Song Myung','Jua',serif"
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx.fillText("복", 0, s * 0.24)
    ctx.restore()
}

func knot(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#c8202f") {
    ctx.save()
    ctx.translate(x, y)
    ctx.strokeStyle = col
    ctx.lineWidth = max(1.5, s * 0.08)
    ctx.lineCap = "round"
    line(ctx, 0, -s * 0.7, 0, -s * 0.35)
    ctx.stroke()
    let loops: [(Double, Double)] = [(0, -0.32), (-0.22, -0.1), (0.22, -0.1), (0, 0.12)]
    for (dx, dy) in loops {
        ctx.beginPath()
        ctx.ellipse(dx * s, dy * s, s * 0.14, s * 0.14, .pi / 4, 0, 7)
        ctx.stroke()
    }
    ctx.fillStyle = "#f2c14e"
    dot(ctx, 0, s * 0.3, s * 0.08)
    ctx.lineWidth = max(1, s * 0.03)
    for n in -3...3 {
        let i = Double(n)
        line(ctx, i * s * 0.025, s * 0.36, i * s * 0.045, s * 0.95)
        ctx.stroke()
    }
    ctx.restore()
}

func plumFlower(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String = "#ffb3c6") {
    ctx.save()
    ctx.translate(x, y)
    ctx.fillStyle = col
    for i in 0..<5 {
        let a = Double(i) / 5 * Double.pi * 2 - Double.pi / 2
        dot(ctx, cos(a) * r * 0.55, sin(a) * r * 0.55, r * 0.48)
    }
    ctx.fillStyle = "#fff2b0"
    dot(ctx, 0, 0, r * 0.28)
    ctx.fillStyle = "#c0392b"
    for i in 0..<6 {
        let a = Double(i) / 6 * Double.pi * 2
        dot(ctx, cos(a) * r * 0.32, sin(a) * r * 0.32, max(0.6, r * 0.06))
    }
    ctx.restore()
}

func plumBranch(
    _ ctx: Canvas2D, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ k: Double, _ R: Rand, _ col: String = "#ffb3c6"
) {
    ctx.save()
    ctx.strokeStyle = "#4a2e22"
    ctx.lineCap = "round"
    ctx.lineWidth = max(2, 4 * k)
    let mx = (x1 + x2) / 2
    let my = min(y1, y2) - (abs(x2 - x1) * 0.08)
    let bend = my + 18 * k
    ctx.beginPath()
    ctx.moveTo(x1, y1)
    ctx.quadraticCurveTo(mx, bend, x2, y2)
    ctx.stroke()
    // six points on the branch: every second one gets a twig, all get a flower
    var pts: [(Double, Double)] = []
    for i in 1...6 {
        let t = Double(i) / 7, u = 1 - t
        let px = u * u * x1 + 2 * u * t * mx + t * t * x2
        let py = u * u * y1 + 2 * u * t * bend + t * t * y2
        pts.append((px, py))
    }
    ctx.lineWidth = max(1.2, 2 * k)
    for (i, (px, py)) in pts.enumerated() where i % 2 != 0 {
        ctx.beginPath()
        ctx.moveTo(px, py)
        let dx = (R() - 0.3) * 24 * k
        let dy = (R() - 0.5) * 20 * k
        ctx.lineTo(px + dx, py + dy)
        ctx.stroke()
    }
    for (i, (px, py)) in pts.enumerated() {
        let dx = (R() - 0.5) * 10 * k
        let dy = (R() - 0.5) * 10 * k
        let r = (5 + R() * 4) * k
        plumFlower(ctx, px + dx, py + dy, r, i % 3 != 0 ? col : "#ffffff")
    }
    ctx.restore()
}

func cloudMotif(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String) {
    ctx.save()
    ctx.translate(x, y)
    ctx.strokeStyle = col
    ctx.lineWidth = max(1.2, s * 0.07)
    ctx.lineCap = "round"
    func curl(_ cx: Double, _ cy: Double, _ r: Double, _ dir: Double) {
        ctx.beginPath()
        for n in 0...40 {
            let i = Double(n)
            let a = i / 40 * Double.pi * 2.6 * dir
            let radius = r * (1 - i / 52)
            ctx.lineTo(cx + cos(a) * radius, cy + sin(a) * radius)
        }
        ctx.stroke()
    }
    curl(-s * 0.3, 0, s * 0.28, 1)
    curl(s * 0.25, -s * 0.08, s * 0.22, -1)
    ctx.beginPath()
    ctx.moveTo(-s * 0.6, s * 0.25)
    ctx.quadraticCurveTo(0, s * 0.42, s * 0.7, s * 0.2)
    ctx.stroke()
    ctx.restore()
}

func kite(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#c8202f", _ rot: Double = 0) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(rot)
    let w = s, h = s * 1.3
    ctx.fillStyle = "#fbf6ea"
    ctx.fillRect(-w / 2, -h / 2, w, h)
    ctx.fillStyle = col
    ctx.fillRect(-w / 2, -h / 2, w, h * 0.16)
    dot(ctx, 0, -h * 0.32, w * 0.12)
    // bamboo sticks
    ctx.strokeStyle = "rgba(90,60,30,.7)"
    ctx.lineWidth = max(1, s * 0.03)
    ctx.strokeRect(-w / 2, -h / 2, w, h)
    ctx.beginPath()
    ctx.moveTo(-w / 2, -h / 2); ctx.lineTo(w / 2, h / 2)
    ctx.moveTo(w / 2, -h / 2); ctx.lineTo(-w / 2, h / 2)
    ctx.moveTo(0, -h / 2); ctx.lineTo(0, h / 2)
    ctx.stroke()
    // hole and string
    ctx.fillStyle = "rgba(120,170,230,.9)"
    dot(ctx, 0, h * 0.02, w * 0.17)
    ctx.strokeStyle = "rgba(90,60,30,.5)"
    ctx.beginPath()
    ctx.moveTo(0, h / 2)
    ctx.quadraticCurveTo(w * 0.4, h * 0.9, w * 0.1, h * 1.3)
    ctx.stroke()
    ctx.restore()
}

func lantern(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    ctx.strokeStyle = "#5a3b1a"
    ctx.lineWidth = max(1, s * 0.04)
    line(ctx, 0, -s * 0.9, 0, -s * 0.45)
    ctx.stroke()
    ctx.fillStyle = "#2f6fd0"
    rr(ctx, -s * 0.3, -s * 0.48, s * 0.6, s * 0.12, s * 0.04)
    ctx.fill()
    let g = ctx.createRadialGradient(0, 0, s * 0.05, 0, 0, s * 0.5)
    g.addColorStop(0, "#ff8a7a")
    g.addColorStop(1, "#c8202f")
    ctx.fillStyle = g
    rr(ctx, -s * 0.34, -s * 0.36, s * 0.68, s * 0.6, s * 0.12)
    ctx.fill()
    ctx.fillStyle = "#2f6fd0"
    rr(ctx, -s * 0.3, s * 0.24, s * 0.6, s * 0.12, s * 0.04)
    ctx.fill()
    ctx.strokeStyle = "rgba(242,193,78,.8)"
    ctx.beginPath()
    ctx.moveTo(-s * 0.17, -s * 0.36); ctx.lineTo(-s * 0.17, s * 0.24)
    ctx.moveTo(s * 0.17, -s * 0.36); ctx.lineTo(s * 0.17, s * 0.24)
    ctx.stroke()
    // tassel
    ctx.strokeStyle = "#c8202f"
    ctx.lineWidth = max(1, s * 0.03)
    for n in -2...2 {
        let i = Double(n)
        line(ctx, i * s * 0.03, s * 0.36, i * s * 0.05, s * 0.72)
        ctx.stroke()
    }
    ctx.restore()
}

func yut(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    for (i, dx) in [-0.5, -0.17, 0.17, 0.5].enumerated() {
        ctx.save()
        ctx.translate(dx * s * 0.55, 0)
        ctx.rotate((Double(i) - 1.5) * 0.12)
        ctx.fillStyle = i == 3 ? "#7a4a24" : "#f1dcb2"
        rr(ctx, -s * 0.08, -s * 0.5, s * 0.16, s, s * 0.07)
        ctx.fill()
        ctx.strokeStyle = "#7a4a24"
        ctx.lineWidth = max(1, s * 0.025)
        ctx.stroke()
        if i != 3 {
            ctx.strokeStyle = "#5a3418"
            for j in -1...1 {
                let yy = Double(j) * s * 0.25
                ctx.beginPath()
                ctx.moveTo(-s * 0.045, yy - s * 0.045); ctx.lineTo(s * 0.045, yy + s * 0.045)
                ctx.moveTo(s * 0.045, yy - s * 0.045); ctx.lineTo(-s * 0.045, yy + s * 0.045)
                ctx.stroke()
            }
        }
        ctx.restore()
    }
    ctx.restore()
}

func tteokguk(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    ctx.fillStyle = "rgba(0,0,0,.18)"
    oval(ctx, 0, s * 0.34, s * 0.5, s * 0.08)
    // brass bowl and soup
    let g = ctx.createLinearGradient(-s * 0.6, 0, s * 0.6, 0)
    g.addColorStop(0, "#c9922a")
    g.addColorStop(0.5, "#f6d77c")
    g.addColorStop(1, "#b07a1c")
    ctx.fillStyle = g
    ctx.beginPath()
    ctx.moveTo(-s * 0.6, -s * 0.05)
    ctx.quadraticCurveTo(-s * 0.55, s * 0.32, 0, s * 0.34)
    ctx.quadraticCurveTo(s * 0.55, s * 0.32, s * 0.6, -s * 0.05)
    ctx.closePath()
    ctx.fill()
    ctx.fillStyle = "#f7efdc"
    oval(ctx, 0, -s * 0.05, s * 0.6, s * 0.15)
    // rice cakes
    let cakes: [(Double, Double)] = [(-0.3, -0.06), (-0.08, -0.1), (0.15, -0.04), (0.32, -0.08), (0.02, 0)]
    for (i, (dx, dy)) in cakes.enumerated() {
        ctx.fillStyle = "#ffffff"
        ctx.strokeStyle = "#ddd2bb"
        ctx.lineWidth = 1
        oval(ctx, dx * s, dy * s, s * 0.1, s * 0.045, Double(i) * 0.6)
        ctx.stroke()
    }
    // egg and spring onion
    ctx.fillStyle = "#f4c430"
    ctx.fillRect(-s * 0.18, -s * 0.14, s * 0.16, s * 0.025)
    ctx.fillRect(s * 0.05, 0, s * 0.15, s * 0.025)
    ctx.fillStyle = "#4f9a3c"
    let onions: [(Double, Double)] = [(-0.2, 0.02), (0.22, -0.12), (0, -0.12)]
    for (dx, dy) in onions { dot(ctx, dx * s, dy * s, s * 0.02) }
    // steam
    ctx.strokeStyle = "rgba(255,255,255,.6)"
    ctx.lineWidth = max(1, s * 0.025)
    for dx in [-0.15, 0.05, 0.25] {
        ctx.beginPath()
        ctx.moveTo(dx * s, -s * 0.24)
        ctx.quadraticCurveTo(dx * s + s * 0.06, -s * 0.34, dx * s, -s * 0.44)
        ctx.stroke()
    }
    ctx.restore()
}

func sheep(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    ctx.fillStyle = "#6b5a4e"
    let legs: [(Double, Double)] = [(-0.25, 0.42), (-0.08, 0.45), (0.12, 0.45), (0.28, 0.42)]
    for (dx, dy) in legs { ctx.fillRect(dx * s - s * 0.03, dy * s - s * 0.12, s * 0.06, s * 0.16) }
    // wool
    ctx.fillStyle = "#ffffff"
    ctx.strokeStyle = "rgba(150,140,130,.6)"
    ctx.lineWidth = max(1, s * 0.02)
    let wool: [(Double, Double)] = [(-0.3, 0.1), (-0.1, 0), (0.12, 0.02), (0.3, 0.12), (0.1, 0.25), (-0.15, 0.25), (0, 0.12)]
    for (dx, dy) in wool {
        dot(ctx, dx * s, dy * s, s * 0.18)
        ctx.stroke()
    }
    ctx.fillStyle = "#fff"
    let curls: [(Double, Double, Double)] = [(-0.36, -0.14, 0.1), (-0.48, -0.06, 0.09), (-0.24, -0.18, 0.08)]
    for (dx, dy, r) in curls {
        dot(ctx, dx * s, dy * s, r * s)
        ctx.stroke()
    }
    // face, ears, eyes, cheeks
    ctx.fillStyle = "#f3e2cf"
    oval(ctx, -s * 0.42, 0, s * 0.12, s * 0.15, 0.2)
    ctx.stroke()
    ctx.fillStyle = "#e8c9b0"
    oval(ctx, -s * 0.56, -s * 0.02, s * 0.07, s * 0.035, -0.5)
    oval(ctx, -s * 0.29, -s * 0.04, s * 0.07, s * 0.035, 0.5)
    ctx.fillStyle = "#3a2e28"
    ctx.beginPath()
    ctx.arc(-s * 0.46, 0, s * 0.018, 0, 7)
    ctx.arc(-s * 0.38, 0, s * 0.018, 0, 7)
    ctx.fill()
    ctx.fillStyle = "rgba(240,120,140,.6)"
    ctx.beginPath()
    ctx.arc(-s * 0.5, s * 0.06, s * 0.025, 0, 7)
    ctx.arc(-s * 0.34, s * 0.06, s * 0.025, 0, 7)
    ctx.fill()
    ctx.restore()
}

func coin(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
    ctx.save()
    ctx.translate(x, y)
    let g = ctx.createRadialGradient(-r * 0.3, -r * 0.3, r * 0.1, 0, 0, r)
    g.addColorStop(0, "#f8dc8a")
    g.addColorStop(1, "#a8761c")
    ctx.fillStyle = g
    ctx.beginPath()
    ctx.arc(0, 0, r, 0, 7)
    ctx.rect(r * 0.28, -r * 0.28, -r * 0.56, r * 0.56)
    ctx.fill("evenodd")
    ctx.strokeStyle = "#7a5410"
    ctx.lineWidth = max(1, r * 0.07)
    ctx.beginPath()
    ctx.arc(0, 0, r * 0.9, 0, 7)
    ctx.stroke()
    ctx.strokeRect(-r * 0.28, -r * 0.28, r * 0.56, r * 0.56)
    ctx.fillStyle = "#7a5410"
    ctx.font = "\(js(r * 0.42))px 'Song Myung',serif"
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    let signs: [(String, Double, Double)] = [("常", 0, -0.6), ("平", 0, 0.62), ("通", 0.62, 0), ("寶", -0.62, 0)]
    for (c, dx, dy) in signs { ctx.fillText(c, dx * r, dy * r) }
    ctx.restore()
}

func jegi(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    let cols = ["#c8202f", "#f2c14e", "#2f6fd0", "#3aa655", "#ffffff"]
    for i in 0..<14 {
        let a = -Double.pi / 2 + (Double(i) / 13 - 0.5) * 1.6
        ctx.strokeStyle = cols[i % 5]
        ctx.lineWidth = max(1.5, s * 0.06)
        ctx.lineCap = "round"
        ctx.beginPath()
        ctx.moveTo(0, s * 0.15)
        ctx.quadraticCurveTo(cos(a) * s * 0.3, s * 0.15 + sin(a) * s * 0.3, cos(a) * s * 0.55, s * 0.1 + sin(a) * s * 0.75)
        ctx.stroke()
    }
    ctx.fillStyle = "#f3ead6"
    oval(ctx, 0, s * 0.22, s * 0.2, s * 0.12)
    ctx.strokeStyle = "#b39a6b"
    ctx.lineWidth = max(1, s * 0.03)
    ctx.stroke()
    coin(ctx, 0, s * 0.3, s * 0.11)
    ctx.restore()
}

func paengi(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    ctx.beginPath()
    ctx.moveTo(-s * 0.42, -s * 0.15); ctx.lineTo(s * 0.42, -s * 0.15); ctx.lineTo(0, s * 0.5)
    ctx.closePath()
    let g = ctx.createLinearGradient(-s * 0.4, 0, s * 0.4, 0)
    g.addColorStop(0, "#8a5a2b")
    g.addColorStop(0.5, "#d9a464")
    g.addColorStop(1, "#7a4a20")
    ctx.fillStyle = g
    ctx.fill()
    for (i, c) in ["#c8202f", "#2f6fd0", "#f2c14e"].enumerated() {
        ctx.strokeStyle = c
        ctx.lineWidth = max(1.5, s * 0.05)
        let yy = -s * 0.02 + Double(i) * s * 0.12
        let depth = (yy + s * 0.15) / (s * 0.65)
        let w = s * 0.42 * (1 - depth)
        line(ctx, -w, yy, w, yy)
        ctx.stroke()
    }
    ctx.fillStyle = "#5a3418"
    oval(ctx, 0, -s * 0.15, s * 0.42, s * 0.08)
    ctx.fillStyle = "#d9a464"
    oval(ctx, 0, -s * 0.17, s * 0.36, s * 0.06)
    ctx.strokeStyle = "rgba(90,60,30,.6)"
    ctx.lineWidth = max(1, s * 0.025)
    ctx.beginPath()
    ctx.arc(0, s * 0.62, s * 0.25, .pi * 1.1, .pi * 1.9)
    ctx.stroke()
    ctx.restore()
}

func fan(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#c8202f", _ rot: Double = 0) {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(rot)
    let r = s * 0.6, from = -Double.pi * 0.86, to = -Double.pi * 0.14
    // paper and coloured edge
    ctx.beginPath()
    ctx.moveTo(0, s * 0.3)
    ctx.arc(0, s * 0.3, r, from, to)
    ctx.closePath()
    ctx.fillStyle = "#fbf3e2"
    ctx.fill()
    ctx.beginPath()
    ctx.arc(0, s * 0.3, r, from, to)
    ctx.arc(0, s * 0.3, r * 0.72, to, from, true)
    ctx.closePath()
    ctx.fillStyle = col
    ctx.fill()
    // ribs
    ctx.strokeStyle = "rgba(90,60,30,.55)"
    ctx.lineWidth = max(1, s * 0.02)
    for i in 0...8 {
        let a = from + Double(i) / 8 * Double.pi * 0.72
        line(ctx, 0, s * 0.3, cos(a) * r, s * 0.3 + sin(a) * r)
        ctx.stroke()
    }
    plumFlower(ctx, -s * 0.1, -s * 0.02, s * 0.07)
    plumFlower(ctx, s * 0.08, -s * 0.06, s * 0.05, "#ffffff")
    ctx.fillStyle = "#5a3418"
    dot(ctx, 0, s * 0.3, s * 0.04)
    ctx.strokeStyle = col
    ctx.lineWidth = max(1, s * 0.03)
    ctx.beginPath()
    ctx.moveTo(0, s * 0.32)
    ctx.quadraticCurveTo(s * 0.05, s * 0.5, -s * 0.02, s * 0.62)
    ctx.stroke()
    ctx.restore()
}

func tal(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    let g = ctx.createRadialGradient(-s * 0.1, -s * 0.15, s * 0.05, 0, 0, s * 0.55)
    g.addColorStop(0, "#f2d3a2")
    g.addColorStop(1, "#c99a5c")
    ctx.fillStyle = g
    oval(ctx, 0, 0, s * 0.4, s * 0.5)
    ctx.strokeStyle = "#7a5430"
    ctx.lineWidth = max(1.2, s * 0.035)
    ctx.lineCap = "round"
    // eyes and brows
    for d in [-1.0, 1.0] {
        ctx.beginPath()
        ctx.arc(d * s * 0.15, -s * 0.08, s * 0.09, .pi * 1.1, .pi * 1.9)
        ctx.stroke()
        ctx.beginPath()
        ctx.arc(d * s * 0.15, -s * 0.14, s * 0.13, .pi * 1.15, .pi * 1.85)
        ctx.stroke()
    }
    // nose, mouth, cheeks
    ctx.beginPath()
    ctx.moveTo(0, -s * 0.02)
    ctx.quadraticCurveTo(s * 0.06, s * 0.1, 0, s * 0.12)
    ctx.stroke()
    ctx.fillStyle = "#7a3a22"
    ctx.beginPath()
    ctx.moveTo(-s * 0.2, s * 0.2)
    ctx.quadraticCurveTo(0, s * 0.42, s * 0.2, s * 0.2)
    ctx.quadraticCurveTo(0, s * 0.28, -s * 0.2, s * 0.2)
    ctx.fill()
    ctx.fillStyle = "rgba(220,90,90,.35)"
    ctx.beginPath()
    ctx.arc(-s * 0.24, s * 0.1, s * 0.07, 0, 7)
    ctx.arc(s * 0.24, s * 0.1, s * 0.07, 0, 7)
    ctx.fill()
    ctx.strokeStyle = "rgba(122,84,48,.5)"
    for dx in [-0.3, 0.3] {
        ctx.beginPath()
        ctx.arc(dx * s * 0.4, -0.3 * s, s * 0.05, 0, .pi)
        ctx.stroke()
    }
    ctx.restore()
}

func magpie(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ flip: Bool = false) {
    ctx.save()
    ctx.translate(x, y)
    if flip { ctx.scale(-1, 1) }
    // tail, body, head
    ctx.fillStyle = "#1f2633"
    ctx.beginPath()
    ctx.moveTo(s * 0.15, s * 0.02)
    ctx.lineTo(s * 0.72, s * 0.12)
    ctx.lineTo(s * 0.7, s * 0.2)
    ctx.lineTo(s * 0.12, s * 0.14)
    ctx.closePath()
    ctx.fill()
    oval(ctx, -s * 0.05, 0, s * 0.26, s * 0.15, -0.15)
    dot(ctx, -s * 0.3, -s * 0.12, s * 0.11)
    // belly and wing
    ctx.fillStyle = "#ffffff"
    oval(ctx, -s * 0.06, s * 0.06, s * 0.16, s * 0.08, -0.15)
    ctx.fillStyle = "#2f6fd0"
    oval(ctx, s * 0.05, -s * 0.03, s * 0.14, s * 0.05, -0.3)
    // beak, eye, legs
    ctx.fillStyle = "#f2c14e"
    ctx.beginPath()
    ctx.moveTo(-s * 0.4, -s * 0.13); ctx.lineTo(-s * 0.5, -s * 0.1); ctx.lineTo(-s * 0.4, -s * 0.08)
    ctx.fill()
    ctx.fillStyle = "#fff"
    dot(ctx, -s * 0.32, -s * 0.14, s * 0.025)
    ctx.strokeStyle = "#3a2e28"
    ctx.lineWidth = max(1, s * 0.03)
    ctx.beginPath()
    ctx.moveTo(-s * 0.05, s * 0.14); ctx.lineTo(-s * 0.08, s * 0.28)
    ctx.moveTo(s * 0.04, s * 0.14); ctx.lineTo(s * 0.03, s * 0.28)
    ctx.stroke()
    ctx.restore()
}

func yakgwa(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
    ctx.save()
    ctx.translate(x, y)
    ctx.fillStyle = "#9a5a1e"
    ctx.beginPath()
    for i in 0..<16 {
        let a = Double(i) / 16 * Double.pi * 2
        let radius = i % 2 != 0 ? r * 0.86 : r
        ctx.lineTo(cos(a) * radius, sin(a) * radius)
    }
    ctx.closePath()
    ctx.fill()
    let g = ctx.createRadialGradient(0, 0, r * 0.1, 0, 0, r * 0.8)
    g.addColorStop(0, "#d99a4e")
    g.addColorStop(1, "#a8641f")
    ctx.fillStyle = g
    dot(ctx, 0, 0, r * 0.74)
    ctx.strokeStyle = "rgba(90,50,15,.5)"
    ctx.lineWidth = max(1, r * 0.05)
    ctx.beginPath()
    ctx.arc(0, 0, r * 0.45, 0, 7)
    ctx.stroke()
    ctx.fillStyle = "#3d2a12"
    let seeds: [(Double, Double)] = [(0, 0), (r * 0.2, -r * 0.1), (-r * 0.18, r * 0.12)]
    for (a, b) in seeds { oval(ctx, a, b, r * 0.06, r * 0.03, 0.4) }
    ctx.restore()
}

func hanbok(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ top: String = "#f7c6d0", _ skirt: String = "#c8202f") {
    ctx.save()
    ctx.translate(x, y)
    // skirt
    ctx.fillStyle = skirt
    ctx.beginPath()
    ctx.moveTo(-s * 0.16, -s * 0.05)
    ctx.quadraticCurveTo(-s * 0.45, s * 0.3, -s * 0.42, s * 0.55)
    ctx.lineTo(s * 0.42, s * 0.55)
    ctx.quadraticCurveTo(s * 0.45, s * 0.3, s * 0.16, -s * 0.05)
    ctx.closePath()
    ctx.fill()
    ctx.fillStyle = "rgba(255,255,255,.18)"
    ctx.fillRect(-s * 0.42, s * 0.42, s * 0.84, s * 0.05)
    // jacket
    ctx.fillStyle = top
    ctx.beginPath()
    ctx.moveTo(-s * 0.2, -s * 0.32)
    ctx.lineTo(s * 0.2, -s * 0.32)
    ctx.lineTo(s * 0.24, 0)
    ctx.lineTo(-s * 0.24, 0)
    ctx.closePath()
    ctx.fill()
    func sleeve(_ d: Double) {
        ctx.beginPath()
        ctx.moveTo(d * s * 0.18, -s * 0.3)
        ctx.quadraticCurveTo(d * s * 0.5, -s * 0.28, d * s * 0.5, -s * 0.08)
        ctx.quadraticCurveTo(d * s * 0.42, s * 0.04, d * s * 0.22, -s * 0.06)
        ctx.closePath()
        ctx.fill()
        for (n, c) in SAEKDONG.prefix(4).enumerated() {
            let i = Double(n)
            ctx.fillStyle = c
            let stripe = d > 0 ? s * (0.3 + i * 0.05) : -s * (0.35 + i * 0.05)
            ctx.fillRect(stripe, -s * 0.27, s * 0.05, s * 0.26)
        }
        ctx.fillStyle = top
    }
    sleeve(-1)
    sleeve(1)
    // collar
    ctx.fillStyle = "#ffffff"
    ctx.beginPath()
    ctx.moveTo(-s * 0.07, -s * 0.32)
    ctx.lineTo(0, -s * 0.2)
    ctx.lineTo(s * 0.07, -s * 0.32)
    ctx.lineTo(s * 0.04, -s * 0.32)
    ctx.lineTo(0, -s * 0.25)
    ctx.lineTo(-s * 0.04, -s * 0.32)
    ctx.fill()
    // ribbon
    ctx.fillStyle = skirt
    oval(ctx, s * 0.02, -s * 0.14, s * 0.05, s * 0.03)
    ctx.strokeStyle = skirt
    ctx.lineWidth = max(1.5, s * 0.035)
    ctx.lineCap = "round"
    ctx.beginPath()
    ctx.moveTo(s * 0.02, -s * 0.12)
    ctx.quadraticCurveTo(s * 0.1, s * 0.02, s * 0.04, s * 0.16)
    ctx.moveTo(s * 0.03, -s * 0.12)
    ctx.quadraticCurveTo(s * 0.16, 0, s * 0.13, s * 0.12)
    ctx.stroke()
    ctx.restore()
}

func envelope(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
    ctx.save()
    ctx.translate(x, y)
    ctx.fillStyle = "#fbf3e2"
    rr(ctx, -s * 0.4, -s * 0.26, s * 0.8, s * 0.52, s * 0.04)
    ctx.fill()
    ctx.strokeStyle = "#c8202f"
    ctx.lineWidth = max(1, s * 0.03)
    ctx.stroke()
    ctx.fillStyle = "#c8202f"
    ctx.beginPath()
    ctx.moveTo(-s * 0.4, -s * 0.26); ctx.lineTo(0, s * 0.04); ctx.lineTo(s * 0.4, -s * 0.26)
    ctx.closePath()
    ctx.fill()
    ctx.fillStyle = "#c8202f"
    ctx.font = "\(js(s * 0.16))px 'Song Myung',serif"
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    ctx.fillText("세뱃돈", 0, s * 0.15)
    ctx.fillStyle = "#f2c14e"
    dot(ctx, 0, s * 0.02, s * 0.06)
    ctx.restore()
}

func norigae(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#c8202f") {
    ctx.save()
    ctx.translate(x, y)
    ctx.strokeStyle = "#f2c14e"
    ctx.lineWidth = max(1, s * 0.03)
    line(ctx, 0, -s * 0.5, 0, -s * 0.25)
    ctx.stroke()
    ctx.fillStyle = "#3aa655"
    ctx.beginPath()
    ctx.moveTo(0, -s * 0.32)
    ctx.lineTo(s * 0.12, -s * 0.18)
    ctx.lineTo(0, -s * 0.04)
    ctx.lineTo(-s * 0.12, -s * 0.18)
    ctx.closePath()
    ctx.fill()
    ctx.strokeStyle = "#f2c14e"
    ctx.stroke()
    knot(ctx, 0, s * 0.2, s * 0.42, col)
    ctx.restore()
}

/// Patchwork cloth: the rectangle is divided again and again at random places.
func jogakbo(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ R: Rand, _ alpha: Double = 1) {
    ctx.save()
    ctx.globalAlpha = alpha
    let cols = ["#c8202f", "#f2c14e", "#2f6fd0", "#3aa655", "#f7c6d0", "#fbf3e2", "#7a3e9d", "#ff8c42"]
    func split(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ d: Int) {
        if d > 3 || w < 18 || h < 18 || (d > 1 && R() < 0.3) {
            ctx.fillStyle = cols[Int(R() * Double(cols.count))]
            ctx.fillRect(x, y, w, h)
            ctx.strokeStyle = "rgba(255,255,255,.7)"
            ctx.lineWidth = 1.5
            ctx.strokeRect(x + 0.75, y + 0.75, w - 1.5, h - 1.5)
            return
        }
        if w > h {
            let c = w * (0.3 + R() * 0.4)
            split(x, y, c, h, d + 1)
            split(x + c, y, w - c, h, d + 1)
        } else {
            let c = h * (0.3 + R() * 0.4)
            split(x, y, w, c, d + 1)
            split(x, y + c, w, h - c, d + 1)
        }
    }
    split(x, y, w, h, 0)
    ctx.restore()
}

/// Edge of a tiled roof from x1 to x2.
func giwa(_ ctx: Canvas2D, _ x1: Double, _ x2: Double, _ y: Double, _ h: Double, _ col: String = "#3b4a5a") {
    ctx.save()
    ctx.fillStyle = col
    ctx.beginPath()
    ctx.moveTo(x1, y + h * 0.35)
    ctx.quadraticCurveTo((x1 + x2) / 2, y + h * 0.62, x2, y + h * 0.35)
    ctx.lineTo(x2, y)
    ctx.lineTo(x1, y)
    ctx.closePath()
    ctx.fill()
    let n = Int(max(6, jsRound((x2 - x1) / (h * 0.6))))
    for i in 0...n {
        let t = Double(i) / Double(n)
        let xx = x1 + (x2 - x1) * t
        let yy = y + h * 0.35 + sin(t * .pi) * h * 0.27
        ctx.fillStyle = shade(col, 1.3)
        dot(ctx, xx, yy, h * 0.16)
        ctx.fillStyle = shade(col, 0.8)
        dot(ctx, xx, yy, h * 0.07)
    }
    ctx.fillStyle = "#c8202f"
    ctx.fillRect(x1, y + h * 0.62 + h * 0.05, x2 - x1, h * 0.08)
    ctx.fillStyle = "#3aa655"
    ctx.fillRect(x1, y + h * 0.76, x2 - x1, h * 0.06)
    ctx.restore()
}
