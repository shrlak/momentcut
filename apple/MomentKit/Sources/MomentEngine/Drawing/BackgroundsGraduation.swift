import Foundation

/// Backgrounds of the graduation edition.
let BGS_GRAD: [Background] = [
    background("g_navy", "grad", "네이비 골드", "#f2c14e", "#dfe6f7", bgNavy),
    background("g_chalk", "grad", "칠판", "#ffffff", "#e4efe6", bgChalk),
    background("g_paper", "grad", "졸업장", "#1d2f5e", "#5a4a2e", bgPaper),
    background("g_confetti", "grad", "골드 컨페티", "#1d2f5e", "#4a5a7a", bgGoldConfetti),
    background("g_notebook", "grad", "공책", "#1d2f5e", "#3b4a66", bgNotebook),
    background("g_maroon", "grad", "자주 스카프", "#f2c14e", "#f3e0d0", bgMaroon),
    background("g_sky", "grad", "하늘로 학사모", "#1d2f5e", "#3b5b86", bgCapSky),
    background("g_kraft", "grad", "꽃 포장지", "#7b1e2b", "#5a4632", bgKraft),
    background("g_plaid", "grad", "교복 체크", "#ffffff", "#dfe6f7", bgPlaid),
    background("g_bloom", "grad", "봄 캠퍼스", "#b3264a", "#5a4a6a", bgBloom),
]

private func bgNavy(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#0e1838", "#1d2f5e")
    times(L.W * L.H / 1800) { _ in
        ctx.globalAlpha = 0.15 + R() * 0.6
        ctx.fillStyle = R() < 0.6 ? "#f2c14e" : "#ffffff"
        paintDot(ctx, R() * L.W, R() * L.H, R() * 1.5 + 0.3)
    }
    ctx.globalAlpha = 1
    times(L.W * L.H / 45000) { _ in
        star(ctx, R() * L.W, R() * L.H, 3 + R() * 5, "#ffe08a", 5, 0.45)
    }
}

private func bgChalk(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#24443a")
    ctx.fillStyle = "rgba(255,255,255,.05)"
    times(L.W * L.H / 400) { _ in
        ctx.fillRect(R() * L.W, R() * L.H, R() * 3, R() * 2)
    }
    ctx.fillStyle = "rgba(255,255,255,.17)"
    ctx.font = "22px 'Gaegu', sans-serif"
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    let doodle = ["A+", "1+1=2", "abc", "100", "2+3=5", "ㄱㄴㄷ", "xyz", "✓"]
    times(L.W * L.H / 26000) { i in
        ctx.save()
        ctx.translate(R() * L.W, R() * L.H)
        ctx.rotate((R() - 0.5) * 0.4)
        ctx.fillText(doodle[i % doodle.count], 0, 0)
        ctx.restore()
    }
    ctx.globalAlpha = 0.16
    times(L.W * L.H / 60000) { _ in
        star(ctx, R() * L.W, R() * L.H, 8 + R() * 6, "#ffffff", 5, 0.45)
    }
    ctx.globalAlpha = 1
    ctx.fillStyle = "#6b4a2e"
    ctx.fillRect(0, L.H - 8, L.W, 8)
}

private func bgPaper(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fbf5e6")
    ctx.fillStyle = "rgba(150,115,70,.06)"
    times(L.W * L.H / 2000) { _ in
        paintDot(ctx, R() * L.W, R() * L.H, R() * 1.6)
    }
    ctx.strokeStyle = "#c9922a"
    ctx.lineWidth = 5
    ctx.strokeRect(12, 12, L.W - 24, L.H - 24)
    ctx.lineWidth = 1.5
    ctx.strokeRect(22, 22, L.W - 44, L.H - 44)
    ctx.fillStyle = "#c9922a"
    paintDot(ctx, 22, 22, 7)
    paintDot(ctx, L.W - 22, 22, 7)
    paintDot(ctx, 22, L.H - 22, 7)
    paintDot(ctx, L.W - 22, L.H - 22, 7)
}

private func bgGoldConfetti(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#ffffff")
    let cols = ["#e8b03a", "#f2d27a", "#1f4e8c", "#c9cfd8", "#e8b03a"]
    confettiIn(ctx, 0, 0, L.W, L.H, Int(jsRound(L.W * L.H / 2600)), R, 1.3, cols)
}

private func bgNotebook(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fdfdf8")
    ctx.strokeStyle = "rgba(80,130,200,.3)"
    ctx.lineWidth = 1.5
    steps(30, L.H, 28) { y, _ in paintLine(ctx, 0, y, L.W, y) }
    ctx.strokeStyle = "rgba(220,70,70,.4)"
    paintLine(ctx, L.W * 0.08, 0, L.W * 0.08, L.H)
    ctx.fillStyle = "rgba(60,80,120,.14)"
    steps(40, L.H, 120) { y, _ in paintDot(ctx, L.W * 0.035, y, 5) }
    ctx.save()
    ctx.globalAlpha = 0.22
    times(L.W * L.H / 50000) { _ in
        star(ctx, R() * L.W, R() * L.H, 6 + R() * 6, "#1f4e8c", 5, 0.45)
    }
    ctx.restore()
}

private func bgMaroon(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#6e1a28")
    let w = 46.0
    steps(-L.H, L.W + L.H, w * 3) { x, _ in
        ctx.fillStyle = "rgba(232,176,58,.35)"
        paintSlant(ctx, L, x, x + w * 0.5, L.H)
        ctx.fillStyle = "rgba(255,255,255,.12)"
        paintSlant(ctx, L, x + w * 0.8, x + w * 0.95, L.H)
    }
}

private func bgCapSky(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#a9d4ff", "#f2f8ff")
    ctx.fillStyle = "rgba(255,255,255,.85)"
    paintClouds(ctx, L, R)
    ctx.save()
    ctx.globalAlpha = 0.55
    times(max(3, L.W * L.H / 120000)) { _ in
        gradCap(ctx, R() * L.W, R() * L.H, 26 + R() * 16, "#1d2440", "#e8b03a", (R() - 0.5) * 0.9)
    }
    ctx.restore()
}

private func bgKraft(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#e2c9a6")
    ctx.fillStyle = "rgba(120,80,40,.10)"
    times(L.W * L.H / 1500) { _ in
        ctx.fillRect(R() * L.W, R() * L.H, R() * 4 + 1, 1)
    }
    let cols = ["#ffffff", "#f7a8bd", "#fff1a8"]
    ctx.save()
    ctx.globalAlpha = 0.5
    steps(30, L.H, 70) { y, r in
        steps(Double(r % 2) * 40 + 20, L.W, 80) { x, _ in
            plumFlower(ctx, x, y, 7, cols[(r + Int(jsRound(x / 80))) % 3])
        }
    }
    ctx.restore()
}

private func bgPlaid(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#1d2f5e")
    ctx.fillStyle = "rgba(30,90,60,.55)"
    paintColumns(ctx, L, 0, 100, 40)
    paintRows(ctx, L, 0, 100, 40)
    ctx.fillStyle = "rgba(0,0,0,.2)"
    paintColumns(ctx, L, 60, 100, 12)
    paintRows(ctx, L, 60, 100, 12)
    ctx.fillStyle = "rgba(232,176,58,.5)"
    paintColumns(ctx, L, 20, 100, 2)
    paintRows(ctx, L, 20, 100, 2)
}

private func bgBloom(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#fde8ef", "#eef6ff")
    times(L.W * L.H / 6000) { _ in
        ctx.save()
        ctx.translate(R() * L.W, R() * L.H)
        ctx.rotate(R() * 7)
        ctx.globalAlpha = 0.4 + R() * 0.4
        ctx.fillStyle = R() < 0.7 ? "#ffc2d1" : "#ffffff"
        let s = 4 + R() * 5
        ctx.beginPath()
        ctx.ellipse(0, 0, s, s * 0.62, 0, 0, 7)
        ctx.fill()
        ctx.restore()
    }
}
