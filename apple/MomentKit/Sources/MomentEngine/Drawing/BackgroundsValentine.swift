import Foundation

/// Backgrounds of the Valentine edition.
let BGS_VAL: [Background] = [
    background("v_blush", "val", "러블리 핑크", "#c2185b", "#8a3a55", bgBlush),
    background("v_wine", "val", "와인 벨벳", "#ffd6e0", "#f3c6d2", bgWine),
    background("v_choco", "val", "초콜릿", "#ffe3c2", "#f1d2b4", bgChoco),
    background("v_letter", "val", "러브레터", "#c2185b", "#6b3a4a", bgLetter),
    background("v_gingham", "val", "핑크 깅엄", "#c2185b", "#7a2a45", bgGingham),
    background("v_night", "val", "하트 밤하늘", "#ffd6e0", "#e6d6f5", bgHeartNight),
    background("v_petals", "val", "장미 꽃잎", "#b3123f", "#6b3a4a", bgPetals),
    background("v_lace", "val", "레이스", "#b3123f", "#7a2a45", bgLace),
    background("v_candy", "val", "캔디 하트", "#c2185b", "#6b4a7a", bgCandyHearts),
    background("v_cherry", "val", "체리 레드", "#ffffff", "#ffe0e6", bgCherry),
]

private func bgBlush(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#ffe3ec", "#fff5f8")
    let cols = ["#ff8fab", "#ffc2d1", "#ffffff"]
    ctx.save()
    ctx.globalAlpha = 0.4
    times(L.W * L.H / 9000) { i in
        ctx.save()
        ctx.translate(R() * L.W, R() * L.H)
        ctx.rotate((R() - 0.5) * 0.8)
        heartPath(ctx, 0, 0, 8 + R() * 12)
        ctx.fillStyle = cols[i % 3]
        ctx.fill()
        ctx.restore()
    }
    ctx.restore()
}

private func bgWine(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    let g = ctx.createRadialGradient(L.W / 2, L.H * 0.35, 0, L.W / 2, L.H * 0.5, max(L.W, L.H) * 0.8)
    g.addColorStop(0, "#8a1538")
    g.addColorStop(1, "#3d0718")
    paintAll(ctx, L, g)
    ctx.fillStyle = "#f2c14e"
    times(L.W * L.H / 2600) { _ in
        ctx.globalAlpha = 0.15 + R() * 0.5
        paintDot(ctx, R() * L.W, R() * L.H, R() * 1.4 + 0.3)
    }
    ctx.globalAlpha = 0.35
    times(L.W * L.H / 30000) { _ in
        heartPath(ctx, R() * L.W, R() * L.H, 6 + R() * 8)
        ctx.fill()
    }
    ctx.globalAlpha = 1
}

private func bgChoco(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#4a2616")
    let s = 60.0
    steps(0, L.H, s) { y, _ in
        steps(0, L.W, s) { x, _ in
            ctx.fillStyle = "#5a3020"
            ctx.fillRect(x + 4, y + 4, s - 8, s - 8)
            ctx.fillStyle = "rgba(255,220,190,.10)"
            ctx.fillRect(x + 4, y + 4, s - 8, 5)
            ctx.fillRect(x + 4, y + 4, 5, s - 8)
            ctx.fillStyle = "rgba(0,0,0,.22)"
            ctx.fillRect(x + 4, y + s - 9, s - 8, 5)
            ctx.fillRect(x + s - 9, y + 4, 5, s - 8)
        }
    }
}

private func bgLetter(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fffaf3")
    ctx.strokeStyle = "rgba(120,150,200,.28)"
    ctx.lineWidth = 1.5
    steps(40, L.H, 34) { y, _ in paintLine(ctx, 0, y, L.W, y) }
    ctx.strokeStyle = "rgba(226,58,94,.45)"
    ctx.lineWidth = 2
    paintLine(ctx, L.W * 0.07, 0, L.W * 0.07, L.H)
    ctx.save()
    ctx.globalAlpha = 0.25
    times(L.W * L.H / 40000) { _ in
        heart(ctx, R() * L.W, R() * L.H, 10 + R() * 10, "#e23a5e", false)
    }
    ctx.restore()
}

private func bgGingham(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fff4f7")
    ctx.fillStyle = "rgba(240,98,146,.25)"
    paintColumns(ctx, L, 0, 56, 28)
    paintRows(ctx, L, 0, 56, 28)
}

private func bgHeartNight(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#1a0f3a", "#4a1a4f")
    ctx.fillStyle = "#fff"
    times(L.W * L.H / 3500) { _ in
        ctx.globalAlpha = 0.3 + R() * 0.6
        ctx.fillRect(R() * L.W, R() * L.H, 1.6, 1.6)
    }
    ctx.globalAlpha = 0.55
    times(L.W * L.H / 22000) { _ in
        ctx.fillStyle = R() < 0.5 ? "#ff8fab" : "#ffd6e0"
        heartPath(ctx, R() * L.W, R() * L.H, 5 + R() * 9)
        ctx.fill()
    }
    ctx.globalAlpha = 1
}

private func bgPetals(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fdf3ef")
    let cols = ["#d81f45", "#e23a5e", "#f7a8bd"]
    times(L.W * L.H / 7000) { i in
        ctx.save()
        ctx.translate(R() * L.W, R() * L.H)
        ctx.rotate(R() * 7)
        ctx.globalAlpha = 0.35 + R() * 0.3
        ctx.fillStyle = cols[i % 3]
        let s = 6 + R() * 8
        ctx.beginPath()
        ctx.moveTo(0, -s)
        ctx.bezierCurveTo(s, -s * 0.6, s * 0.8, s * 0.7, 0, s)
        ctx.bezierCurveTo(-s * 0.8, s * 0.7, -s, -s * 0.6, 0, -s)
        ctx.fill()
        ctx.restore()
    }
}

private func bgLace(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#f9d3dc")
    ctx.strokeStyle = "rgba(255,255,255,.75)"
    ctx.fillStyle = "rgba(255,255,255,.55)"
    ctx.lineWidth = 1.4
    let g = 80.0
    steps(0, L.H + g, g * 0.86) { y, r in
        steps(Double(r % 2) * g / 2, L.W + g, g) { x, _ in
            ctx.beginPath()
            ctx.arc(x, y, g * 0.3, 0, 7)
            ctx.stroke()
            for i in 0..<12 {
                let a = Double(i) / 12 * Double.pi * 2
                paintDot(ctx, x + cos(a) * g * 0.36, y + sin(a) * g * 0.36, g * 0.06)
            }
            paintDot(ctx, x, y, g * 0.08)
        }
    }
}

private func bgCandyHearts(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#f3ecff")
    let words = ["LOVE", "XOXO", "KISS", "HUG", "SWEET", "ME+U"]
    let cols = ["#ffc2d1", "#c8f0dc", "#fff1a8", "#e0c8ff", "#ffd6a8"]
    ctx.save()
    ctx.globalAlpha = 0.6
    times(L.W * L.H / 16000) { i in
        ctx.save()
        ctx.translate(R() * L.W, R() * L.H)
        ctx.rotate((R() - 0.5) * 0.9)
        candyHeart(ctx, 0, 0, 22 + R() * 10, cols[i % 5], words[i % 6])
        ctx.restore()
    }
    ctx.restore()
}

private func bgCherry(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#c8102e")
    ctx.fillStyle = "rgba(255,255,255,.85)"
    steps(10, L.H + 30, 40) { y, r in
        steps(Double(r % 2) * 20 + 10, L.W + 30, 40) { x, _ in
            heartPath(ctx, x, y, 9)
            ctx.fill()
        }
    }
}
