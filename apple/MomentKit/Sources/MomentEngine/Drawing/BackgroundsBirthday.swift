import Foundation

/// Backgrounds of the birthday edition.
let BGS_BDAY: [Background] = [
    background("b_pink", "bday", "파티 핑크", "#d81b60", "#7a3a5a", bgPartyPink),
    background("b_confetti", "bday", "컨페티", "#7a4fd0", "#4a4a6a", bgConfetti),
    background("b_night", "bday", "파티 나이트", "#ffd166", "#e6dcff", bgPartyNight),
    background("b_stripe", "bday", "파스텔 줄무늬", "#d81b60", "#5a4a7a", bgStripe),
    background("b_dots", "bday", "레몬 도트", "#d81b60", "#6a4a1a", bgLemonDots),
    background("b_frosting", "bday", "생크림", "#d81b60", "#7a4a5a", bgFrosting),
    background("b_sprinkle", "bday", "초코 스프링클", "#fff1c4", "#f1d8c0", bgSprinkle),
    background("b_mint", "bday", "민트 깅엄", "#2a7a6a", "#3a5a5a", bgMint),
    background("b_galaxy", "bday", "우주 파티", "#ffe7a3", "#dcd6ff", bgGalaxy),
    background("b_rainbow", "bday", "무지개", "#7a4fd0", "#5a4a6a", bgRainbow),
]

private func bgPartyPink(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#ffe4ee")
    let cols = ["#ff6b8b", "#ffd166", "#7ad3ff", "#b892ff", "#ffffff"]
    confettiIn(ctx, 0, 0, L.W, L.H, Int(jsRound(L.W * L.H / 4000)), R, 1.2, cols)
}

private func bgConfetti(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#ffffff")
    confettiIn(ctx, 0, 0, L.W, L.H, Int(jsRound(L.W * L.H / 2200)), R, 1.3, PARTY)
}

private func bgPartyNight(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#1a1040", "#3a1a6a")
    ctx.fillStyle = "#fff"
    times(L.W * L.H / 4000) { _ in
        ctx.globalAlpha = 0.3 + R() * 0.6
        ctx.fillRect(R() * L.W, R() * L.H, 1.6, 1.6)
    }
    ctx.globalAlpha = 0.35
    times(max(3, L.W * L.H / 70000)) { i in
        balloon(ctx, R() * L.W, R() * L.H, 16 + R() * 14, PARTY[i % 4])
    }
    ctx.globalAlpha = 1
    times(L.W * L.H / 50000) { _ in
        sparkle(ctx, R() * L.W, R() * L.H, 4 + R() * 5)
    }
}

private func bgStripe(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    let cols = ["#ffe4ee", "#fff6d6", "#e2f4ff", "#efe6ff", "#e3fbef"]
    let w = 34.0
    steps(0, L.W, w) { x, i in
        ctx.fillStyle = cols[i % cols.count]
        ctx.fillRect(x, 0, w + 1, L.H)
    }
}

private func bgLemonDots(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fff3b8")
    ctx.fillStyle = "rgba(255,255,255,.95)"
    steps(0, L.H + 30, 34) { y, r in
        steps(Double(r % 2) * 17, L.W + 30, 34) { x, _ in paintDot(ctx, x, y, 6) }
    }
}

private func bgFrosting(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fff8ef")
    let h = min(L.H * 0.05, 60)
    // cream that runs down from the top edge, drop by drop from right to left
    ctx.fillStyle = "#f7a8bd"
    ctx.beginPath()
    ctx.moveTo(0, 0)
    ctx.lineTo(L.W, 0)
    ctx.lineTo(L.W, h)
    var x = L.W
    while x > 0 {
        let w = 30 + R() * 40
        let d = h + 20 + R() * 50
        ctx.quadraticCurveTo(x - w * 0.1, d + 10, x - w * 0.5, d)
        ctx.quadraticCurveTo(x - w * 0.9, d + 10, x - w, h)
        x -= w
    }
    ctx.lineTo(0, 0)
    ctx.closePath()
    ctx.fill()
    ctx.fillStyle = "rgba(255,255,255,.4)"
    ctx.fillRect(0, 4, L.W, h * 0.25)
    times(L.W * L.H / 3000) { i in
        ctx.save()
        ctx.translate(R() * L.W, h + R() * (L.H - h))
        ctx.rotate(R() * 7)
        ctx.globalAlpha = 0.55
        ctx.fillStyle = PARTY[i % 5]
        ctx.fillRect(-4, -1.3, 8, 2.6)
        ctx.restore()
    }
}

private func bgSprinkle(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#4a2a1a")
    let cols = ["#ffd166", "#ff6b8b", "#7ad3ff", "#ffffff", "#7dffb0"]
    times(L.W * L.H / 1400) { i in
        ctx.save()
        ctx.translate(R() * L.W, R() * L.H)
        ctx.rotate(R() * 7)
        ctx.fillStyle = cols[i % 5]
        rr(ctx, -5, -1.6, 10, 3.2, 1.6)
        ctx.fill()
        ctx.restore()
    }
}

private func bgMint(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#f0fffa")
    ctx.fillStyle = "rgba(80,200,170,.25)"
    paintColumns(ctx, L, 0, 56, 28)
    paintRows(ctx, L, 0, 56, 28)
}

private func bgGalaxy(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDiagonal(ctx, L, ["#120a3a", "#2a1460", "#0e2a5a"])
    ctx.fillStyle = "#fff"
    times(L.W * L.H / 2500) { _ in
        ctx.globalAlpha = 0.3 + R() * 0.7
        ctx.fillRect(R() * L.W, R() * L.H, 1.5, 1.5)
    }
    ctx.globalAlpha = 1
    // planets with a ring
    let planets = ["#ff8fab", "#7ad3ff", "#ffd166"]
    times(max(2, L.W * L.H / 150000)) { i in
        let x = R() * L.W
        let y = R() * L.H
        let r = 10 + R() * 16
        ctx.fillStyle = planets[i % 3]
        paintDot(ctx, x, y, r)
        ctx.strokeStyle = "rgba(255,255,255,.6)"
        ctx.lineWidth = 2
        ctx.beginPath()
        ctx.ellipse(x, y, r * 1.7, r * 0.45, -0.35, 0, 7)
        ctx.stroke()
    }
    times(L.W * L.H / 45000) { _ in
        sparkle(ctx, R() * L.W, R() * L.H, 3 + R() * 5)
    }
}

private func bgRainbow(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fffaf3")
    let cols = ["#ffc2d1", "#ffd6a8", "#fff1a8", "#c8f0dc", "#c8e4ff", "#e0c8ff"]
    let w = max(L.W, L.H) / 16
    ctx.save()
    ctx.globalAlpha = 0.7
    steps(-L.H, L.W + L.H, w) { x, i in
        ctx.fillStyle = cols[i % cols.count]
        paintSlant(ctx, L, x, x + w, -L.H * 0.4)
    }
    ctx.restore()
}
