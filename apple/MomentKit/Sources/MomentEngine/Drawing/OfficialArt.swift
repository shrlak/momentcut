import Foundation

/// 공식 프레임, part 1: the drawn motifs (flowers, leaves, pumpkins …) and the layout helpers of the official holiday frames.
/// Many have the same name as a helper of the other frames but another shape, so they live in their own namespace.
/// The frames themselves are in OfficialFrames.swift. Origin: frames/official-art.js of the web app.
enum OfficialArt {
    static let TAU = Double.pi * 2

    /// Runs `body` between save() and restore().
    static func P(_ ctx: Canvas2D, _ body: () -> Void) { saved(ctx, body) }

    // MARK: motifs (centre x, y; size s)

    static func star(
        _ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String, _ n: Int = 5, _ inner: Double = 0.45, _ rot: Double = -Double.pi / 2
    ) {
        ctx.beginPath()
        for i in 0..<n * 2 {
            let a = rot + Double(i) * Double.pi / Double(n)
            let rr_ = i % 2 != 0 ? r * inner : r
            ctx.lineTo(x + cos(a) * rr_, y + sin(a) * rr_)
        }
        ctx.closePath()
        ctx.fillStyle = col
        ctx.fill()
    }

    static func sparkle(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String) {
        ctx.beginPath()
        ctx.moveTo(x, y - r)
        ctx.quadraticCurveTo(x, y, x + r, y)
        ctx.quadraticCurveTo(x, y, x, y + r)
        ctx.quadraticCurveTo(x, y, x - r, y)
        ctx.quadraticCurveTo(x, y, x, y - r)
        ctx.fillStyle = col
        ctx.fill()
    }

    static func dot(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String) {
        ctx.beginPath()
        ctx.arc(x, y, r, 0, TAU)
        ctx.fillStyle = col
        ctx.fill()
    }

    static func heart(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String) {
        let h = s / 2
        ctx.beginPath()
        ctx.moveTo(x, y + h * 0.9)
        ctx.bezierCurveTo(x - h * 1.9, y - h * 0.2, x - h * 0.9, y - h * 1.5, x, y - h * 0.45)
        ctx.bezierCurveTo(x + h * 0.9, y - h * 1.5, x + h * 1.9, y - h * 0.2, x, y + h * 0.9)
        ctx.fillStyle = col
        ctx.fill()
    }

    static func leafOval(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ len: Double, _ wid: Double, _ ang: Double, _ col: String, _ vein: String? = nil) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(ang)
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.quadraticCurveTo(len * 0.5, -wid, len, 0)
            ctx.quadraticCurveTo(len * 0.5, wid, 0, 0)
            ctx.fillStyle = col
            ctx.fill()
            if let vein {
                ctx.strokeStyle = vein
                ctx.lineWidth = max(1, wid * 0.12)
                ctx.beginPath()
                ctx.moveTo(len * 0.08, 0)
                ctx.lineTo(len * 0.85, 0)
                ctx.stroke()
            }
        }
    }

    static func flower(
        _ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ petal: String, _ center: String, _ n: Int = 5, _ rot: Double = 0, _ petalW: Double = 0.62
    ) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            for _ in 0..<n {
                ctx.rotate(TAU / Double(n))
                ctx.beginPath()
                ctx.ellipse(0, -r * 0.55, r * petalW * 0.62, r * 0.55, 0, 0, TAU)
                ctx.fillStyle = petal
                ctx.fill()
            }
            dot(ctx, 0, 0, r * 0.24, center)
        }
    }

    /// 무궁화 (rose of Sharon): five broad petals, a deep red heart with fine rays, a pale stamen
    static func mugunghwa(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ rot: Double = 0, _ petal: String = "#f4b6c8") {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            for _ in 0..<5 {
                ctx.rotate(TAU / 5)
                ctx.beginPath()
                ctx.moveTo(0, 0)
                ctx.bezierCurveTo(-r * 0.75, -r * 0.35, -r * 0.6, -r * 1.05, 0, -r)
                ctx.bezierCurveTo(r * 0.6, -r * 1.05, r * 0.75, -r * 0.35, 0, 0)
                ctx.fillStyle = petal
                ctx.fill()
            }
            let g = ctx.createRadialGradient(0, 0, 0, 0, 0, r * 0.45)
            g.addColorStop(0, "#9e1638")
            g.addColorStop(0.75, "rgba(178,30,70,.85)")
            g.addColorStop(1, "rgba(178,30,70,0)")
            ctx.fillStyle = g
            ctx.beginPath()
            ctx.arc(0, 0, r * 0.45, 0, TAU)
            ctx.fill()
            ctx.strokeStyle = "#fff3c4"
            ctx.lineWidth = r * 0.05
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(r * 0.12, -r * 0.42)
            ctx.stroke()
            dot(ctx, r * 0.13, -r * 0.45, r * 0.06, "#fff3c4")
        }
    }

    /// carnation: a ruffled bloom on a green calyx
    static func carnation(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#d8344f", _ hi: String = "#f27a8c", _ rot: Double = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.strokeStyle = "#4f7a46"
            ctx.lineWidth = s * 0.06
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(0, s * 0.15)
            ctx.quadraticCurveTo(-s * 0.06, s * 0.6, s * 0.02, s * 0.95)
            ctx.stroke()
            leafOval(ctx, 0, s * 0.62, s * 0.34, s * 0.06, -0.7, "#5d8a52")
            leafOval(ctx, 0, s * 0.72, s * 0.3, s * 0.05, Double.pi + 0.6, "#5d8a52")
            ctx.beginPath()
            ctx.moveTo(-s * 0.13, s * 0.02)
            ctx.lineTo(s * 0.13, s * 0.02)
            ctx.lineTo(s * 0.07, s * 0.24)
            ctx.lineTo(-s * 0.07, s * 0.24)
            ctx.closePath()
            ctx.fillStyle = "#5d8a52"
            ctx.fill()
            func ruff(_ cx: Double, _ cy: Double, _ rad: Double, _ c: String) {
                ctx.beginPath()
                for i in 0...28 {
                    let a = Double.pi + Double(i) / 28 * Double.pi
                    let rr_ = rad * (i % 2 != 0 ? 0.86 : 1)
                    ctx.lineTo(cx + cos(a) * rr_, cy + sin(a) * rr_ * 0.8)
                }
                ctx.closePath()
                ctx.fillStyle = c
                ctx.fill()
            }
            ruff(0, s * 0.02, s * 0.34, col)
            ruff(-s * 0.1, -s * 0.06, s * 0.2, hi)
            ruff(s * 0.11, -s * 0.05, s * 0.2, hi)
            ruff(0, -s * 0.12, s * 0.2, col)
        }
    }

    static func moon(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String = "#fff1c9", _ glow: String = "rgba(255,228,160,.35)") {
        let g = ctx.createRadialGradient(x, y, r * 0.8, x, y, r * 2.2)
        g.addColorStop(0, glow)
        g.addColorStop(1, "rgba(255,228,160,0)")
        ctx.fillStyle = g
        ctx.beginPath()
        ctx.arc(x, y, r * 2.2, 0, TAU)
        ctx.fill()
        dot(ctx, x, y, r, col)
        ctx.globalAlpha = 0.12
        dot(ctx, x - r * 0.3, y - r * 0.2, r * 0.22, "#b48a3c")
        dot(ctx, x + r * 0.35, y + r * 0.25, r * 0.15, "#b48a3c")
        ctx.globalAlpha = 1
    }

    static func crescent(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String) {
        P(ctx) {
            ctx.beginPath()
            ctx.arc(x, y, r, 0, TAU)
            ctx.arc(x + r * 0.45, y - r * 0.2, r * 0.85, 0, TAU, true)
            ctx.fillStyle = col
            ctx.fill("evenodd")
        }
    }

    static func songpyeon(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String, _ rot: Double = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.beginPath()
            ctx.moveTo(-s * 0.5, s * 0.15)
            ctx.bezierCurveTo(-s * 0.45, -s * 0.42, s * 0.45, -s * 0.42, s * 0.5, s * 0.15)
            ctx.quadraticCurveTo(0, s * 0.3, -s * 0.5, s * 0.15)
            ctx.closePath()
            ctx.fillStyle = col
            ctx.fill()
            ctx.globalAlpha = 0.35
            ctx.beginPath()
            ctx.ellipse(-s * 0.12, -s * 0.1, s * 0.16, s * 0.06, -0.3, 0, TAU)
            ctx.fillStyle = "#fff"
            ctx.fill()
            ctx.globalAlpha = 1
            ctx.strokeStyle = "rgba(0,0,0,.12)"
            ctx.lineWidth = s * 0.03
            ctx.beginPath()
            ctx.moveTo(-s * 0.42, s * 0.12)
            ctx.quadraticCurveTo(0, s * 0.24, s * 0.42, s * 0.12)
            ctx.stroke()
        }
    }

    static func persimmon(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
        let g = ctx.createRadialGradient(x - r * 0.3, y - r * 0.3, r * 0.1, x, y, r)
        g.addColorStop(0, "#ffb15c")
        g.addColorStop(1, "#e0651e")
        ctx.fillStyle = g
        ctx.beginPath()
        ctx.ellipse(x, y, r, r * 0.86, 0, 0, TAU)
        ctx.fill()
        for i in 0..<4 { leafOval(ctx, x, y - r * 0.78, r * 0.55, r * 0.2, -Double.pi / 2 + (Double(i) - 1.5) * 0.9, "#4e7a3a") }
        ctx.strokeStyle = "#5b3a1f"
        ctx.lineWidth = r * 0.12
        ctx.lineCap = "round"
        ctx.beginPath()
        ctx.moveTo(x, y - r * 0.8)
        ctx.lineTo(x + r * 0.08, y - r * 1.05)
        ctx.stroke()
    }

    /// maple-like leaf (7 points)
    static func maple(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double, _ col: String) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.beginPath()
            let pts: [(Double, Double)] = [
                (0, -1), (0.18, -0.55), (0.55, -0.72), (0.42, -0.3), (0.95, -0.2), (0.5, 0.05), (0.62, 0.45), (0.1, 0.3), (0.05, 0.7), (-0.05, 0.7),
                (-0.1, 0.3), (-0.62, 0.45), (-0.5, 0.05), (-0.95, -0.2), (-0.42, -0.3), (-0.55, -0.72), (-0.18, -0.55),
            ]
            for (i, (a, b)) in pts.enumerated() { if i == 0 { ctx.moveTo(a * s * 0.5, b * s * 0.5) } else { ctx.lineTo(a * s * 0.5, b * s * 0.5) } }
            ctx.closePath()
            ctx.fillStyle = col
            ctx.fill()
            ctx.strokeStyle = "rgba(0,0,0,.16)"
            ctx.lineWidth = s * 0.025
            ctx.beginPath()
            ctx.moveTo(0, s * 0.35)
            ctx.lineTo(0, -s * 0.38)
            ctx.moveTo(0, 0)
            ctx.lineTo(s * 0.32, -s * 0.12)
            ctx.moveTo(0, 0)
            ctx.lineTo(-s * 0.32, -s * 0.12)
            ctx.stroke()
        }
    }

    static func pumpkin(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#ef8a2c", _ face: Bool = false) {
        P(ctx) {
            ctx.translate(x, y)
            let w = s * 0.5
            let h = s * 0.4
            for (dx, sc, c) in [(-0.42, 0.62, "#d9721c"), (0.42, 0.62, "#d9721c"), (0, 0.7, col)] {
                ctx.beginPath()
                ctx.ellipse(dx * w, 0, w * sc, h, 0, 0, TAU)
                ctx.fillStyle = c
                ctx.fill()
            }
            ctx.fillStyle = "#5b7a2e"
            rr(ctx, -s * 0.04, -h - s * 0.14, s * 0.08, s * 0.17, s * 0.03)
            ctx.fill()
            leafOval(ctx, s * 0.02, -h - s * 0.04, s * 0.22, s * 0.07, -0.5, "#6f9a3a")
            if face {
                ctx.fillStyle = "#3a1d0b"
                ctx.beginPath()
                ctx.moveTo(-w * 0.42, -h * 0.25)
                ctx.lineTo(-w * 0.18, -h * 0.25)
                ctx.lineTo(-w * 0.3, -h * 0.55)
                ctx.closePath()
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(w * 0.42, -h * 0.25)
                ctx.lineTo(w * 0.18, -h * 0.25)
                ctx.lineTo(w * 0.3, -h * 0.55)
                ctx.closePath()
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(-w * 0.45, h * 0.15)
                ctx.quadraticCurveTo(0, h * 0.7, w * 0.45, h * 0.15)
                ctx.quadraticCurveTo(0, h * 0.4, -w * 0.45, h * 0.15)
                ctx.fill()
            }
        }
    }

    static func bat(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#2a1838", _ rot: Double = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.fillStyle = col
            for d in [-1.0, 1.0] {
                ctx.beginPath()
                ctx.moveTo(0, -s * 0.06)
                ctx.quadraticCurveTo(d * s * 0.22, -s * 0.34, d * s * 0.5, -s * 0.24)
                ctx.quadraticCurveTo(d * s * 0.42, -s * 0.04, d * s * 0.36, s * 0.08)
                ctx.quadraticCurveTo(d * s * 0.3, -s * 0.02, d * s * 0.22, s * 0.06)
                ctx.quadraticCurveTo(d * s * 0.16, -s * 0.02, d * s * 0.08, s * 0.08)
                ctx.lineTo(0, s * 0.06)
                ctx.closePath()
                ctx.fill()
            }
            ctx.beginPath()
            ctx.ellipse(0, 0, s * 0.09, s * 0.14, 0, 0, TAU)
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(-s * 0.07, -s * 0.08)
            ctx.lineTo(-s * 0.06, -s * 0.2)
            ctx.lineTo(-s * 0.02, -s * 0.11)
            ctx.lineTo(s * 0.02, -s * 0.11)
            ctx.lineTo(s * 0.06, -s * 0.2)
            ctx.lineTo(s * 0.07, -s * 0.08)
            ctx.fill()
            dot(ctx, -s * 0.03, -s * 0.05, s * 0.018, "#ffb35c")
            dot(ctx, s * 0.03, -s * 0.05, s * 0.018, "#ffb35c")
        }
    }

    static func ghost(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            let w = s * 0.36
            let h = s * 0.5
            ctx.beginPath()
            ctx.moveTo(-w, 0)
            ctx.arc(0, -h * 0.25, w, Double.pi, 0)
            ctx.lineTo(w, h * 0.55)
            for i in 0..<4 {
                let x1 = w - (Double(i) + 0.5) * w / 2
                let x2 = w - Double(i + 1) * w / 2
                ctx.quadraticCurveTo(x1, h * (i % 2 != 0 ? 0.75 : 0.38), x2, h * 0.55)
            }
            ctx.closePath()
            ctx.fillStyle = "#fbf6ec"
            ctx.fill()
            ctx.strokeStyle = "rgba(31,28,43,.25)"
            ctx.lineWidth = s * 0.02
            ctx.stroke()
            dot(ctx, -w * 0.35, -h * 0.25, s * 0.045, "#2a1838")
            dot(ctx, w * 0.35, -h * 0.25, s * 0.045, "#2a1838")
            ctx.globalAlpha = 0.5
            dot(ctx, -w * 0.62, -h * 0.05, s * 0.04, "#f49ab0")
            dot(ctx, w * 0.62, -h * 0.05, s * 0.04, "#f49ab0")
            ctx.globalAlpha = 1
        }
    }

    static func shamrock(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#3f9a52", _ rot: Double = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.strokeStyle = col
            ctx.lineWidth = s * 0.07
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.quadraticCurveTo(s * 0.08, s * 0.3, s * 0.02, s * 0.5)
            ctx.stroke()
            for i in 0..<3 {
                P(ctx) {
                    ctx.rotate(-Double.pi / 2 + Double(i - 1) * 2.1 + Double.pi / 2)
                    heart(ctx, 0, -s * 0.2, s * 0.42, col)
                }
            }
        }
    }

    static func coin(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
        dot(ctx, x, y, r, "#d6a92e")
        dot(ctx, x, y, r * 0.78, "#f2cf5b")
        ctx.globalAlpha = 0.5
        sparkle(ctx, x - r * 0.25, y - r * 0.25, r * 0.35, "#fff")
        ctx.globalAlpha = 1
    }

    static func egg(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ base: String, _ a: String, _ b: String, _ rot: Double = 0, _ pat: Int = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.beginPath()
            ctx.moveTo(0, -s * 0.5)
            ctx.bezierCurveTo(s * 0.42, -s * 0.5, s * 0.42, s * 0.42, 0, s * 0.42)
            ctx.bezierCurveTo(-s * 0.42, s * 0.42, -s * 0.42, -s * 0.5, 0, -s * 0.5)
            ctx.fillStyle = base
            ctx.fill()
            ctx.clip()
            if pat == 0 {
                ctx.fillStyle = a
                ctx.fillRect(-s, -s * 0.06, s * 2, s * 0.14)
                ctx.fillStyle = b
                for i in -3...3 { dot(ctx, Double(i) * s * 0.14, -s * 0.24, s * 0.04, b) }
            } else if pat == 1 {
                ctx.strokeStyle = a
                ctx.lineWidth = s * 0.06
                ctx.beginPath()
                for i in -4...4 { ctx.lineTo(Double(i) * s * 0.1, (i % 2 != 0 ? 0.05 : -0.05) * s) }
                ctx.stroke()
                ctx.fillStyle = b
                ctx.fillRect(-s, s * 0.16, s * 2, s * 0.06)
            } else {
                ctx.fillStyle = a
                var yy = -0.35
                while yy < 0.4 {
                    var xx = -0.35
                    while xx < 0.4 {
                        dot(ctx, xx * s, yy * s, s * 0.035, a)
                        xx += 0.18
                    }
                    yy += 0.18
                }
                ctx.fillStyle = b
                ctx.fillRect(-s, s * 0.1, s * 2, s * 0.05)
            }
        }
    }

    static func tulip(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String, _ rot: Double = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.strokeStyle = "#5d8a52"
            ctx.lineWidth = s * 0.06
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(0, s * 0.9)
            ctx.stroke()
            leafOval(ctx, 0, s * 0.85, s * 0.45, s * 0.1, -1.2, "#6c9a5c")
            ctx.beginPath()
            ctx.moveTo(-s * 0.22, -s * 0.28)
            ctx.lineTo(-s * 0.11, -s * 0.12)
            ctx.lineTo(0, -s * 0.3)
            ctx.lineTo(s * 0.11, -s * 0.12)
            ctx.lineTo(s * 0.22, -s * 0.28)
            ctx.quadraticCurveTo(s * 0.26, s * 0.12, 0, s * 0.12)
            ctx.quadraticCurveTo(-s * 0.26, s * 0.12, -s * 0.22, -s * 0.28)
            ctx.fillStyle = col
            ctx.fill()
        }
    }

    /// a sitting bunny seen from behind
    static func bunny(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#fbf6ec") {
        P(ctx) {
            ctx.translate(x, y)
            ctx.fillStyle = col
            ctx.strokeStyle = "rgba(31,28,43,.18)"
            ctx.lineWidth = s * 0.02
            func shape(_ path: () -> Void) {
                path()
                ctx.fill()
                ctx.stroke()
            }
            shape {
                ctx.beginPath()
                ctx.ellipse(-s * 0.09, -s * 0.42, s * 0.06, s * 0.17, -0.15, 0, TAU)
            }
            shape {
                ctx.beginPath()
                ctx.ellipse(s * 0.09, -s * 0.42, s * 0.06, s * 0.17, 0.15, 0, TAU)
            }
            shape {
                ctx.beginPath()
                ctx.ellipse(0, s * 0.1, s * 0.27, s * 0.3, 0, 0, TAU)
            }
            shape {
                ctx.beginPath()
                ctx.arc(0, -s * 0.2, s * 0.17, 0, TAU)
            }
            dot(ctx, 0, s * 0.33, s * 0.07, "#fff")
            ctx.globalAlpha = 0.6
            ctx.beginPath()
            ctx.ellipse(-s * 0.09, -s * 0.42, s * 0.025, s * 0.11, -0.15, 0, TAU)
            ctx.fillStyle = "#f4b3c2"
            ctx.fill()
            ctx.beginPath()
            ctx.ellipse(s * 0.09, -s * 0.42, s * 0.025, s * 0.11, 0.15, 0, TAU)
            ctx.fill()
            ctx.globalAlpha = 1
        }
    }

    static func firework(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String, _ n: Int = 14, _ seed: Int = 1) {
        let R = mulberry32(seed)
        P(ctx) {
            ctx.strokeStyle = col
            ctx.fillStyle = col
            ctx.lineCap = "round"
            ctx.lineWidth = max(1.2, r * 0.05)
            for i in 0..<n {
                let a = Double(i) / Double(n) * TAU + R() * 0.1
                let r1 = r * (0.3 + R() * 0.1)
                let r2 = r * (0.82 + R() * 0.18)
                ctx.beginPath()
                ctx.moveTo(x + cos(a) * r1, y + sin(a) * r1)
                ctx.lineTo(x + cos(a) * r2, y + sin(a) * r2)
                ctx.stroke()
                dot(ctx, x + cos(a) * (r2 + r * 0.1), y + sin(a) * (r2 + r * 0.1), r * 0.04, col)
            }
            dot(ctx, x, y, r * 0.08, col)
        }
    }

    static func tie(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String = "#2f4f8a", _ stripe: String = "#c9a14a", _ rot: Double = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.beginPath()
            ctx.moveTo(-s * 0.1, -s * 0.5)
            ctx.lineTo(s * 0.1, -s * 0.5)
            ctx.lineTo(s * 0.06, -s * 0.36)
            ctx.lineTo(-s * 0.06, -s * 0.36)
            ctx.closePath()
            ctx.fillStyle = col
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(-s * 0.06, -s * 0.34)
            ctx.lineTo(s * 0.06, -s * 0.34)
            ctx.lineTo(s * 0.16, s * 0.32)
            ctx.lineTo(0, s * 0.5)
            ctx.lineTo(-s * 0.16, s * 0.32)
            ctx.closePath()
            ctx.fill()
            ctx.save()
            ctx.clip()
            ctx.strokeStyle = stripe
            ctx.lineWidth = s * 0.04
            for i in -6..<6 {
                let yy = Double(i) * s * 0.12
                ctx.beginPath()
                ctx.moveTo(-s * 0.3, yy)
                ctx.lineTo(s * 0.3, yy - s * 0.2)
                ctx.stroke()
            }
            ctx.restore()
        }
    }

    static func pinwheel(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ cols: [String], _ rot: Double = 0) {
        P(ctx) {
            ctx.strokeStyle = "#8a6a44"
            ctx.lineWidth = s * 0.05
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(x, y)
            ctx.lineTo(x, y + s * 0.9)
            ctx.stroke()
            ctx.translate(x, y)
            ctx.rotate(rot)
            for i in 0..<4 {
                ctx.rotate(Double.pi / 2)
                ctx.beginPath()
                ctx.moveTo(0, 0)
                ctx.lineTo(s * 0.42, -s * 0.42)
                ctx.lineTo(0, -s * 0.48)
                ctx.closePath()
                ctx.fillStyle = cols[i % cols.count]
                ctx.fill()
            }
            dot(ctx, 0, 0, s * 0.05, "#fff")
        }
    }

    static func balloon(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String) {
        P(ctx) {
            ctx.strokeStyle = "rgba(80,70,90,.55)"
            ctx.lineWidth = max(1, s * 0.02)
            ctx.beginPath()
            ctx.moveTo(x, y + s * 0.42)
            ctx.bezierCurveTo(x - s * 0.1, y + s * 0.7, x + s * 0.1, y + s * 0.85, x, y + s * 1.1)
            ctx.stroke()
            ctx.beginPath()
            ctx.ellipse(x, y, s * 0.32, s * 0.4, 0, 0, TAU)
            ctx.fillStyle = col
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(x - s * 0.05, y + s * 0.44)
            ctx.lineTo(x + s * 0.05, y + s * 0.44)
            ctx.lineTo(x, y + s * 0.38)
            ctx.fill()
            ctx.globalAlpha = 0.4
            ctx.beginPath()
            ctx.ellipse(x - s * 0.12, y - s * 0.16, s * 0.06, s * 0.12, 0.4, 0, TAU)
            ctx.fillStyle = "#fff"
            ctx.fill()
            ctx.globalAlpha = 1
        }
    }

    /// a pine sprig: a stem with needle pairs
    static func pine(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ len: Double, _ ang: Double, _ col: String = "#2f5d43") {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(ang)
            ctx.strokeStyle = "#6b4a2a"
            ctx.lineWidth = len * 0.03
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(len, 0)
            ctx.stroke()
            ctx.strokeStyle = col
            ctx.lineWidth = len * 0.022
            var t = 0.08
            while t < 1 {
                let px = len * t
                let n = len * 0.22 * (1 - t * 0.45)
                ctx.beginPath()
                ctx.moveTo(px, 0)
                ctx.lineTo(px + n * 0.6, -n)
                ctx.moveTo(px, 0)
                ctx.lineTo(px + n * 0.6, n)
                ctx.stroke()
                t += 0.07
            }
        }
    }

    static func berries(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String = "#b3263a") {
        dot(ctx, x, y, r, col)
        dot(ctx, x + r * 1.6, y + r * 0.4, r * 0.9, col)
        dot(ctx, x + r * 0.6, y + r * 1.5, r * 0.85, col)
        ctx.globalAlpha = 0.5
        dot(ctx, x - r * 0.3, y - r * 0.3, r * 0.3, "#fff")
        ctx.globalAlpha = 1
    }

    static func ornament(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double, _ col: String, _ band: String = "#f2d27a") {
        P(ctx) {
            ctx.strokeStyle = "#b99560"
            ctx.lineWidth = max(1, r * 0.06)
            ctx.beginPath()
            ctx.moveTo(x, y - r * 1.1)
            ctx.lineTo(x, y - r * 2.4)
            ctx.stroke()
            ctx.fillStyle = "#c9a85c"
            rr(ctx, x - r * 0.25, y - r * 1.22, r * 0.5, r * 0.3, r * 0.06)
            ctx.fill()
            dot(ctx, x, y, r, col)
            ctx.save()
            ctx.beginPath()
            ctx.arc(x, y, r, 0, TAU)
            ctx.clip()
            ctx.fillStyle = band
            ctx.fillRect(x - r, y - r * 0.12, r * 2, r * 0.24)
            ctx.restore()
            ctx.globalAlpha = 0.35
            dot(ctx, x - r * 0.35, y - r * 0.4, r * 0.22, "#fff")
            ctx.globalAlpha = 1
        }
    }

    static func bow(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.fillStyle = col
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.bezierCurveTo(-s * 0.45, -s * 0.35, -s * 0.55, s * 0.25, 0, 0)
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.bezierCurveTo(s * 0.45, -s * 0.35, s * 0.55, s * 0.25, 0, 0)
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(-s * 0.03, 0)
            ctx.lineTo(-s * 0.22, s * 0.45)
            ctx.lineTo(-s * 0.12, s * 0.42)
            ctx.lineTo(0, s * 0.05)
            ctx.lineTo(s * 0.12, s * 0.42)
            ctx.lineTo(s * 0.22, s * 0.45)
            ctx.lineTo(s * 0.03, 0)
            ctx.fill()
            dot(ctx, 0, 0, s * 0.07, col)
        }
    }

    /// 부럼: walnut, peanut, chestnut
    static func nut(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ kind: Int, _ rot: Double = 0) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            if kind == 0 {
                ctx.beginPath()
                ctx.ellipse(0, 0, s * 0.42, s * 0.36, 0, 0, TAU)
                ctx.fillStyle = "#b88a56"
                ctx.fill()
                ctx.strokeStyle = "#7d5730"
                ctx.lineWidth = s * 0.05
                ctx.beginPath()
                ctx.moveTo(0, -s * 0.36)
                ctx.bezierCurveTo(s * 0.1, -s * 0.1, -s * 0.1, s * 0.1, 0, s * 0.36)
                ctx.stroke()
                ctx.beginPath()
                ctx.arc(-s * 0.18, -s * 0.05, s * 0.1, 0.5, 2.5)
                ctx.stroke()
                ctx.beginPath()
                ctx.arc(s * 0.18, s * 0.05, s * 0.1, 3.6, 5.6)
                ctx.stroke()
            } else if kind == 1 {
                ctx.fillStyle = "#d9b27a"
                ctx.beginPath()
                ctx.ellipse(-s * 0.18, 0, s * 0.22, s * 0.2, 0, 0, TAU)
                ctx.ellipse(s * 0.18, 0, s * 0.22, s * 0.2, 0, 0, TAU)
                ctx.fill()
                ctx.fillStyle = "#bf9459"
                for i in -2...2 { dot(ctx, Double(i) * s * 0.12, 0, s * 0.03, "#bf9459") }
            } else {
                ctx.beginPath()
                ctx.moveTo(0, -s * 0.4)
                ctx.quadraticCurveTo(s * 0.45, -s * 0.05, s * 0.32, s * 0.3)
                ctx.quadraticCurveTo(0, s * 0.42, -s * 0.32, s * 0.3)
                ctx.quadraticCurveTo(-s * 0.45, -s * 0.05, 0, -s * 0.4)
                ctx.fillStyle = "#7a3f1d"
                ctx.fill()
                ctx.fillStyle = "#d9b98a"
                ctx.beginPath()
                ctx.ellipse(0, s * 0.27, s * 0.3, s * 0.1, 0, 0, TAU)
                ctx.fill()
                ctx.globalAlpha = 0.35
                dot(ctx, -s * 0.1, -s * 0.12, s * 0.07, "#fff")
                ctx.globalAlpha = 1
            }
        }
    }

    /// 창포 blades
    static func irisLeaves(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ h: Double, _ col: String = "#3f7a4a", _ flip: Double = 1) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.scale(flip, 1)
            ctx.fillStyle = col
            for (dx, a, l) in [(0, -0.12, 1), (h * 0.06, 0.05, 0.85), (-h * 0.05, -0.28, 0.75), (h * 0.12, 0.2, 0.65)] {
                ctx.save()
                ctx.translate(dx, 0)
                ctx.rotate(a)
                ctx.beginPath()
                ctx.moveTo(-h * 0.025, 0)
                ctx.quadraticCurveTo(-h * 0.03, -h * l * 0.6, 0, -h * l)
                ctx.quadraticCurveTo(h * 0.03, -h * l * 0.6, h * 0.025, 0)
                ctx.closePath()
                ctx.fill()
                ctx.restore()
            }
        }
    }

    /// 그네 with a skirt figure kept abstract: ropes + seat + ribbon
    static func swing(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ h: Double, _ col: String = "#c8202f") {
        P(ctx) {
            ctx.strokeStyle = "#7a5a3a"
            ctx.lineWidth = h * 0.02
            ctx.beginPath()
            ctx.moveTo(x - h * 0.15, y - h * 0.5)
            ctx.lineTo(x - h * 0.1, y + h * 0.3)
            ctx.moveTo(x + h * 0.15, y - h * 0.5)
            ctx.lineTo(x + h * 0.1, y + h * 0.3)
            ctx.stroke()
            ctx.fillStyle = "#8a5a2b"
            rr(ctx, x - h * 0.15, y + h * 0.28, h * 0.3, h * 0.05, h * 0.02)
            ctx.fill()
            bow(ctx, x - h * 0.13, y - h * 0.05, h * 0.18, col)
            bow(ctx, x + h * 0.13, y - h * 0.05, h * 0.18, "#2f6fd0")
        }
    }

    /// 수리취떡: a round rice cake with a wheel stamp
    static func wheelCake(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
        dot(ctx, x, y, r, "#5f8a4a")
        P(ctx) {
            ctx.strokeStyle = "rgba(255,255,255,.45)"
            ctx.lineWidth = r * 0.08
            ctx.beginPath()
            ctx.arc(x, y, r * 0.62, 0, TAU)
            ctx.stroke()
            for i in 0..<8 {
                let a = Double(i) / 8 * TAU
                ctx.beginPath()
                ctx.moveTo(x, y)
                ctx.lineTo(x + cos(a) * r * 0.62, y + sin(a) * r * 0.62)
                ctx.stroke()
            }
        }
    }

    static func apple(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.beginPath()
            ctx.moveTo(0, -s * 0.28)
            ctx.bezierCurveTo(s * 0.5, -s * 0.5, s * 0.55, s * 0.3, s * 0.1, s * 0.42)
            ctx.quadraticCurveTo(0, s * 0.38, -s * 0.1, s * 0.42)
            ctx.bezierCurveTo(-s * 0.55, s * 0.3, -s * 0.5, -s * 0.5, 0, -s * 0.28)
            ctx.fillStyle = "#c8303a"
            ctx.fill()
            ctx.strokeStyle = "#5b3a1f"
            ctx.lineWidth = s * 0.05
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(0, -s * 0.28)
            ctx.lineTo(s * 0.04, -s * 0.46)
            ctx.stroke()
            leafOval(ctx, s * 0.04, -s * 0.4, s * 0.26, s * 0.08, -0.4, "#5d8a52")
            ctx.globalAlpha = 0.35
            ctx.beginPath()
            ctx.ellipse(-s * 0.18, -s * 0.08, s * 0.06, s * 0.12, 0.3, 0, TAU)
            ctx.fillStyle = "#fff"
            ctx.fill()
            ctx.globalAlpha = 1
        }
    }

    static func wheat(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ h: Double, _ ang: Double, _ col: String = "#c9a14a") {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(ang)
            ctx.strokeStyle = col
            ctx.lineWidth = h * 0.025
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(0, -h)
            ctx.stroke()
            for i in 0..<6 {
                let yy = -h * (0.45 + Double(i) * 0.09)
                leafOval(ctx, 0, yy, h * 0.15, h * 0.045, -2.3, col)
                leafOval(ctx, 0, yy, h * 0.15, h * 0.045, -0.85, col)
            }
            leafOval(ctx, 0, -h, h * 0.13, h * 0.04, -Double.pi / 2, col)
        }
    }

    static func jamo(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ ch: String, _ col: String, _ rot: Double = 0, _ alpha: Double = 1) {
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            ctx.globalAlpha = alpha
            ctx.font = "\(js(jsRound(s)))px 'Song Myung', 'Nanum Brush Script', serif"
            ctx.textAlign = "center"
            ctx.textBaseline = "middle"
            ctx.fillStyle = col
            ctx.fillText(ch, 0, 0)
        }
    }

    /// a scalloped lace edge
    static func lace(_ ctx: Canvas2D, _ x0: Double, _ x1: Double, _ y: Double, _ r: Double, _ col: String) {
        P(ctx) {
            ctx.fillStyle = col
            ctx.beginPath()
            ctx.moveTo(x0, y)
            var x = x0
            while x < x1 {
                ctx.arc(x + r, y, r, Double.pi, 0, true)
                x += r * 2
            }
            ctx.lineTo(x1, y - r * 0.1)
            ctx.lineTo(x0, y - r * 0.1)
            ctx.closePath()
            ctx.fill()
            ctx.globalCompositeOperation = "destination-out"
            x = x0
            while x < x1 {
                dot(ctx, x + r, y + r * 0.45, r * 0.22, "#000")
                x += r * 2
            }
        }
    }

    static func stripes(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ a: String, _ b: String, _ n: Int) {
        for i in 0..<n {
            ctx.fillStyle = i % 2 != 0 ? b : a
            ctx.fillRect(x, y + Double(i) * h / Double(n), w, h / Double(n) + 0.5)
        }
    }

    /// 구름무늬: a spiral cloud
    static func cloudKR(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ col: String) {
        P(ctx) {
            ctx.strokeStyle = col
            ctx.lineWidth = s * 0.07
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.arc(x, y, s * 0.22, Double.pi * 0.2, Double.pi * 2)
            ctx.arc(x - s * 0.06, y + s * 0.02, s * 0.12, 0, Double.pi * 1.6)
            ctx.stroke()
            ctx.beginPath()
            ctx.arc(x + s * 0.32, y + s * 0.06, s * 0.16, Double.pi, Double.pi * 2.4)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(x - s * 0.45, y + s * 0.22)
            ctx.lineTo(x + s * 0.5, y + s * 0.22)
            ctx.stroke()
        }
    }

    /// A drawn sticker of the app, by its name in `ART`.
    static func sticker(_ name: String, _ ctx: Canvas2D, _ x: Double, _ y: Double, _ s: Double, _ rot: Double = 0) {
        guard let draw = ART[name] else { return }
        P(ctx) {
            ctx.translate(x, y)
            ctx.rotate(rot)
            draw(ctx, s)
        }
    }

    // MARK: layout helpers

    /// Double line around the whole strip.
    static func rule(_ ctx: Canvas2D, _ L: StripLayout, _ col: String, _ inset: Double = 13, _ w: Double = 1.4) {
        let k = L.k
        let i = inset * k
        ctx.strokeStyle = col
        ctx.lineWidth = w * k
        ctx.strokeRect(i, i, L.W - 2 * i, L.H - 2 * i)
        ctx.lineWidth = w * k * 0.6
        ctx.strokeRect(i + 4.5 * k, i + 4.5 * k, L.W - 2 * i - 9 * k, L.H - 2 * i - 9 * k)
    }

    /// Up to n free spots in the margins: not on a photo, not on the footer text, not close to each other.
    static func freeSpots(_ L: StripLayout, _ n: Int, _ seed: Int, _ pad: Double = 6) -> [(Double, Double)] {
        let R = mulberry32(seed)
        let f = L.footer
        let tx = L.W * 0.2
        var out: [(Double, Double)] = []
        var t = 0
        while t < n * 60, out.count < n {
            t += 1
            let x = R() * L.W
            let y = R() * L.H
            if x < 10 || y < 10 || x > L.W - 10 || y > L.H - 10 { continue }
            if L.slots.contains(where: { s in x > s.x - pad && x < s.x + s.w + pad && y > s.y - pad && y < s.y + s.h + pad }) { continue }
            if y > f.y && x > tx && x < L.W - tx { continue }
            if out.contains(where: { p in hypot(p.0 - x, p.1 - y) < 26 * L.k }) { continue }
            out.append((x, y))
        }
        return out
    }

    /// First and last photo.
    static func S0(_ L: StripLayout) -> StripLayout.Slot { L.slots[0] }
    static func SN(_ L: StripLayout) -> StripLayout.Slot { L.slots[L.slots.count - 1] }

    /// Footer spots left and right of the centred text: their x, the common y and the size a motif may have.
    static func feet(_ L: StripLayout) -> (xs: [Double], y: Double, s: Double) {
        let f = L.footer
        let k = L.k
        let wide = L.type == "wide"
        let square = L.type == "square"
        let xs = wide ? [L.W * 0.06, L.W * 0.12, L.W * 0.88, L.W * 0.94] : [L.W * 0.1, L.W * 0.9]
        let most: Double = wide ? 92 : square ? 120 : 74
        return (xs, f.y + f.h * 0.5, min(f.h * (square ? 0.42 : 0.62), most * k))
    }

    /// The background: one colour, a gradient or a pattern.
    static func fill(_ ctx: Canvas2D, _ L: StripLayout, _ fx: OfficialFrame.Fill) {
        let W = L.W
        let H = L.H
        let c2 = fx.c2 ?? fx.c1
        ctx.fillStyle = fx.c1
        ctx.fillRect(0, 0, W, H)
        if fx.mode == "grad" {
            let g = ctx.createLinearGradient(0, 0, 0, H)
            g.addColorStop(0, fx.c1)
            g.addColorStop(1, c2)
            ctx.fillStyle = g
            ctx.fillRect(0, 0, W, H)
            return
        }
        let sp = (fx.size ?? 28) * L.k
        ctx.fillStyle = c2
        switch fx.mode {
        case "dots":
            var y = sp / 2
            var row = 0
            while y < H + sp {
                var x = row % 2 != 0 ? sp : sp / 2
                while x < W + sp {
                    dot(ctx, x, y, sp * 0.2, c2)
                    x += sp
                }
                y += sp * 0.87
                row += 1
            }
        case "stripes":
            P(ctx) {
                let D = hypot(W, H) / 2 + sp
                ctx.translate(W / 2, H / 2)
                ctx.rotate((fx.angle ?? 45) * Double.pi / 180)
                var x = -D
                while x < D {
                    ctx.fillRect(x, -D, sp / 2, 2 * D)
                    x += sp
                }
            }
        case "check":
            P(ctx) {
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
            }
        default: break
        }
    }
}
