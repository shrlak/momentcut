import Foundation

/// Backgrounds of the New Year (Seollal) edition.
let BGS_NY: [Background] = [
    background("hanji", "ny", "한지", "#b3121f", "#5a4632", bgHanji),
    background("saekdong", "ny", "색동", "#c8202f", "#2f5d9e", bgSaekdong),
    background("hanbokred", "ny", "홍색 한복", "#ffd77a", "#ffe9c2", bgHanbokred),
    background("dancheong", "ny", "단청", "#ffd77a", "#e8f3ef", bgDancheong),
    background("moonnight", "ny", "설날 밤", "#ffe7a3", "#d6def5", bgMoonnight),
    background("plum", "ny", "매화", "#b3264a", "#6b3a4a", bgPlum),
    background("geumbak", "ny", "금박", "#f2c14e", "#e9dcb4", bgGeumbak),
    background("kitesky", "ny", "연날리기 하늘", "#1f4e8c", "#3b5b86", bgKitesky),
    background("jogakbo", "ny", "조각보", "#ffffff", "#ffffff", bgJogakbo),
    background("munsal", "ny", "한옥 문살", "#8a1a1a", "#5a4632", bgMunsal),
    background("minhwa", "ny", "까치 민화", "#b3121f", "#4a3a28", bgMinhwa),
]

/// Small flat clouds, also used by the graduation sky.
func paintClouds(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    times(L.W * L.H / 60000) { _ in
        let x = R() * L.W
        let y = R() * L.H
        ctx.beginPath()
        ctx.ellipse(x, y, 40, 12, 0, 0, 7)
        ctx.ellipse(x + 24, y - 8, 26, 12, 0, 0, 7)
        ctx.fill()
    }
}

private func bgHanji(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#f6efe2")
    ctx.strokeStyle = "rgba(150,115,70,.12)"
    ctx.lineWidth = 1
    times(L.W * L.H / 900) { _ in
        let x = R() * L.W
        let y = R() * L.H
        let a = R() * 7
        let l = 6 + R() * 18
        let dx = cos(a) * l
        let dy = sin(a) * l
        ctx.beginPath()
        ctx.moveTo(x, y)
        ctx.quadraticCurveTo(x + dx * 0.5 + R() * 4, y + dy * 0.5, x + dx, y + dy)
        ctx.stroke()
    }
    ctx.fillStyle = "rgba(120,90,50,.08)"
    times(L.W * L.H / 2500) { _ in
        paintDot(ctx, R() * L.W, R() * L.H, R() * 1.6)
    }
}

private func bgSaekdong(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fffaf2")
    ctx.save()
    ctx.globalAlpha = 0.28
    let w = 14.0
    steps(-L.H, L.W + L.H, w) { x, i in
        ctx.fillStyle = SAEKDONG[i % SAEKDONG.count]
        paintSlant(ctx, L, x, x + w, L.H)
    }
    ctx.restore()
}

private func bgHanbokred(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#b3121f", "#7d0c16")
    ctx.fillStyle = "rgba(242,193,78,.16)"
    ctx.font = "22px 'Song Myung', serif"
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    steps(24, L.H, 64) { y, r in
        steps(Double(r % 2) * 36 + 18, L.W, 72) { x, _ in ctx.fillText("복", x, y) }
    }
}

private func bgDancheong(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#1d5c58")
    ctx.save()
    ctx.globalAlpha = 0.32
    let petals = ["#c8202f", "#f2c14e", "#ffffff", "#2f6fd0"]
    steps(30, L.H, 60) { y, r in
        steps(Double(r % 2) * 30 + 15, L.W, 60) { x, _ in
            plumFlower(ctx, x, y, 9, petals[Int(Double(r) + x / 60) % 4])
        }
    }
    ctx.restore()
    let tiles = ["#c8202f", "#f2c14e", "#2f6fd0", "#ffffff", "#3aa655"]
    for y in [0, L.H - 6] {
        steps(0, L.W, 16) { x, i in
            ctx.fillStyle = tiles[i % 5]
            ctx.fillRect(x, y, 16, 6)
        }
    }
}

private func bgMoonnight(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#0f1a33", "#2a2a5c")
    ctx.fillStyle = "#fff"
    times(L.W * L.H / 5000) { _ in
        ctx.globalAlpha = 0.3 + R() * 0.6
        ctx.fillRect(R() * L.W, R() * L.H, 1.6, 1.6)
    }
    ctx.globalAlpha = 1
    let short = min(L.W, L.H)
    let r = short * 0.16
    ctx.save()
    ctx.shadowColor = "rgba(255,240,190,.8)"
    ctx.shadowBlur = r * 0.6
    ctx.fillStyle = "#fff4cf"
    paintDot(ctx, L.W * 0.84, L.H * 0.1, r)
    ctx.restore()
    ctx.globalAlpha = 0.85
    plumBranch(ctx, -10, L.H * 0.08, L.W * 0.45, L.H * 0.03, short / 600, R)
    ctx.globalAlpha = 1
}

private func bgPlum(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fdf2f4")
    ctx.save()
    ctx.globalAlpha = 0.45
    times(L.W * L.H / 9000) { _ in
        plumFlower(ctx, R() * L.W, R() * L.H, 4 + R() * 6, R() < 0.7 ? "#ffb3c6" : "#ffffff")
    }
    ctx.restore()
}

private func bgGeumbak(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#1a1410")
    steps(34, L.H, 70) { y, r in
        steps(Double(r % 2) * 45 + 22, L.W, 90) { x, _ in
            cloudMotif(ctx, x, y, 30, "rgba(242,193,78,.35)")
        }
    }
}

private func bgKitesky(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#bfe0ff", "#f4fbff")
    ctx.fillStyle = "rgba(255,255,255,.8)"
    paintClouds(ctx, L, R)
    times(max(3, L.W * L.H / 160000)) { i in
        kite(ctx, R() * L.W, R() * L.H, 22 + R() * 14, OBANG[i % 3], (R() - 0.5) * 0.5)
    }
}

private func bgJogakbo(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    jogakbo(ctx, 0, 0, L.W, L.H, R, 1)
    paintAll(ctx, L, "rgba(30,20,10,.28)")
}

private func bgMunsal(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#f4ead6")
    ctx.strokeStyle = "rgba(122,74,36,.55)"
    ctx.lineWidth = 3
    let g = 46.0
    steps(0, L.W, g) { x, _ in paintLine(ctx, x, 0, x, L.H) }
    steps(0, L.H, g) { y, _ in paintLine(ctx, 0, y, L.W, y) }
    ctx.lineWidth = 1.6
    steps(0, L.W, g) { x, _ in
        steps(0, L.H, g) { y, _ in
            ctx.beginPath()
            ctx.moveTo(x + g / 2, y)
            ctx.lineTo(x + g, y + g / 2)
            ctx.lineTo(x + g / 2, y + g)
            ctx.lineTo(x, y + g / 2)
            ctx.closePath()
            ctx.stroke()
        }
    }
}

private func bgMinhwa(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#efe2c4")
    let short = min(L.W, L.H)
    ctx.fillStyle = "rgba(120,90,50,.07)"
    times(L.W * L.H / 2500) { _ in
        paintDot(ctx, R() * L.W, R() * L.H, R() * 1.6)
    }
    ctx.fillStyle = "rgba(200,32,47,.25)"
    paintDot(ctx, L.W * 0.86, L.H * 0.07, short * 0.07)
    let k = short / 600
    pineBough(ctx, 0, L.H * 0.02, 1, k, R)
    pineBough(ctx, L.W, L.H * 0.03, -1, k, R)
    pineBough(ctx, 0, L.H * 0.97, 1, k, R)
    pineBough(ctx, L.W, L.H * 0.96, -1, k, R)
}

/// A pine branch that grows in from the edge; dir 1 = to the right, -1 = to the left.
private func pineBough(_ ctx: Canvas2D, _ x: Double, _ y: Double, _ dir: Double, _ k: Double, _ R: @escaping Rand) {
    ctx.save()
    ctx.globalAlpha = 0.45
    ctx.strokeStyle = "#4a2e22"
    ctx.lineCap = "round"
    ctx.lineWidth = 6 * k
    ctx.beginPath()
    ctx.moveTo(x, y)
    ctx.quadraticCurveTo(x + dir * 70 * k, y + 30 * k, x + dir * 150 * k, y + 18 * k)
    ctx.stroke()
    let clusters: [(t: Double, dy: Double)] = [(0.35, 8), (0.7, 22), (1, 18)]
    for c in clusters {
        let cx = x + dir * 150 * k * c.t
        let cy = y + c.dy * k
        ctx.fillStyle = "#2f5d3a"
        for _ in 0..<7 {
            let ex = cx + (R() - 0.5) * 44 * k
            let ey = cy + (R() - 0.5) * 14 * k
            ctx.beginPath()
            ctx.ellipse(ex, ey, 20 * k, 6 * k, (R() - 0.5) * 0.6, 0, 7)
            ctx.fill()
        }
    }
    ctx.restore()
}
