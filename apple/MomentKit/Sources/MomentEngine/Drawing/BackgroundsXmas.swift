import Foundation

/// Backgrounds of the Christmas edition.
let BGS_XMAS: [Background] = [
    background("snownight", "xmas", "눈 오는 밤", "#ffffff", "#cfe0ff", bgSnownight),
    background("treegreen", "xmas", "트리 그린", "#ffd166", "#e6f3e9", bgTreegreen),
    background("candy", "xmas", "캔디 스트라이프", "#d62839", "#7a1d27", bgCandy),
    background("cream", "xmas", "크림 도트", "#b3263a", "#2f5d3a", bgCream),
    background("ginger", "xmas", "진저쿠키", "#ffffff", "#ffe9d2", bgGinger),
    background("knit", "xmas", "레드 니트", "#ffffff", "#ffe0e3", bgKnit),
    background("tartan", "xmas", "타탄 체크", "#fff4d6", "#f3e6c4", bgTartan),
    background("gold", "xmas", "골드 글리터", "#f6d77c", "#e9dcb4", bgGold),
    background("aurora", "xmas", "오로라", "#e9fff6", "#bfeee0", bgAurora),
    background("starry", "xmas", "별 밤", "#ffe7a3", "#cdd8f5", bgStarry),
    background("polka", "xmas", "레드 폴카", "#ffffff", "#ffe3e6", bgPolka),
    background("whitesnow", "xmas", "하얀 눈", "#b3263a", "#3b5b86", bgWhitesnow),
    background("pine", "xmas", "솔잎 숲", "#fff7e0", "#dcefdc", bgPine),
    background("pastel", "xmas", "파스텔 겨울", "#d0587a", "#6b7fa8", bgPastel),
]

private func bgSnownight(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#0e1d3c", "#25467d")
    ctx.fillStyle = "#fff"
    times(L.W * L.H / 2500) { _ in
        ctx.globalAlpha = 0.3 + R() * 0.6
        paintDot(ctx, R() * L.W, R() * L.H, R() * 2.4 + 0.6)
    }
    ctx.globalAlpha = 1
}

private func bgTreegreen(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#1c4a31")
    ctx.globalAlpha = 0.12
    times(L.W * L.H / 9000) { _ in
        tree(ctx, R() * L.W, R() * L.H, 22 + R() * 16, "#9be3b2", "#9be3b2", false)
    }
    ctx.globalAlpha = 1
}

private func bgCandy(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#fff")
    ctx.fillStyle = "#e23a4b"
    let w = 26.0
    steps(-L.H, L.W + L.H, w * 2) { x, _ in
        paintSlant(ctx, L, x, x + w, L.H)
    }
}

private func bgCream(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#f6eedf")
    ctx.fillStyle = "rgba(179,38,58,.09)"
    steps(0, L.H, 22) { y, _ in
        steps(jsMod(y / 22, 2) * 11, L.W, 22) { x, _ in paintDot(ctx, x, y, 2.2) }
    }
}

private func bgGinger(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#a8693f")
    ctx.fillStyle = "rgba(255,255,255,.07)"
    times(L.W * L.H / 3000) { _ in
        paintDot(ctx, R() * L.W, R() * L.H, R() * 3 + 1)
    }
    // icing: a zigzag line around the edge
    ctx.strokeStyle = "#fff"
    ctx.lineWidth = 4
    ctx.lineJoin = "round"
    let m = 14.0
    let st = 16.0
    func zig(_ v: Double) -> Double { Int(v / st) % 2 != 0 ? 8 : 0 }
    ctx.beginPath()
    var x = m
    while x <= L.W - m {
        ctx.lineTo(x, m + zig(x))
        x += st
    }
    var y = m
    while y <= L.H - m {
        ctx.lineTo(L.W - m - zig(y), y)
        y += st
    }
    x = L.W - m
    while x >= m {
        ctx.lineTo(x, L.H - m - zig(x))
        x -= st
    }
    y = L.H - m
    while y >= m {
        ctx.lineTo(m + zig(y), y)
        y -= st
    }
    ctx.closePath()
    ctx.stroke()
}

private func bgKnit(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#bf2530")
    ctx.strokeStyle = "rgba(0,0,0,.09)"
    ctx.lineWidth = 2
    steps(0, L.H, 12) { y, _ in
        ctx.beginPath()
        var x = 0.0
        while x <= L.W {
            ctx.lineTo(x, y)
            ctx.lineTo(x + 6, y + 8)
            x += 12
        }
        ctx.stroke()
    }
}

private func bgTartan(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#1f5a3a")
    ctx.fillStyle = "rgba(180,25,40,.6)"
    paintColumns(ctx, L, 0, 90, 34)
    paintRows(ctx, L, 0, 90, 34)
    ctx.fillStyle = "rgba(0,0,0,.18)"
    paintColumns(ctx, L, 50, 90, 14)
    paintRows(ctx, L, 50, 90, 14)
    ctx.fillStyle = "rgba(242,193,78,.55)"
    paintColumns(ctx, L, 17, 90, 2)
    paintRows(ctx, L, 17, 90, 2)
}

private func bgGold(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDiagonal(ctx, L, ["#1a1410", "#2b2116"])
    times(L.W * L.H / 700) { _ in
        ctx.globalAlpha = 0.2 + R() * 0.8
        ctx.fillStyle = R() < 0.5 ? "#f2c14e" : "#fff1b8"
        paintDot(ctx, R() * L.W, R() * L.H, R() * 1.8 + 0.3)
    }
    ctx.globalAlpha = 1
    times(L.W * L.H / 40000) { _ in
        star(ctx, R() * L.W, R() * L.H, 3 + R() * 5, "#ffe08a", 4, 0.3)
    }
}

private func bgAurora(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#0b1026", "#241a4d")
    ctx.fillStyle = "#fff"
    times(L.W * L.H / 3500) { _ in
        ctx.globalAlpha = 0.3 + R() * 0.7
        ctx.fillRect(R() * L.W, R() * L.H, 1.6, 1.6)
    }
    ctx.globalAlpha = 1
    for j in 0..<3 {
        let phase = Double(j)
        let y0 = L.H * (0.15 + phase * 0.3)
        func wave(_ x: Double) -> Double { y0 + sin(x / L.W * 6 + phase) * 60 }
        let glow = ctx.createLinearGradient(0, y0 - 120, 0, y0 + 120)
        glow.addColorStop(0, "rgba(80,255,180,0)")
        glow.addColorStop(0.5, j % 2 != 0 ? "rgba(120,120,255,.28)" : "rgba(80,255,180,.3)")
        glow.addColorStop(1, "rgba(80,255,180,0)")
        ctx.fillStyle = glow
        ctx.beginPath()
        ctx.moveTo(0, y0)
        var x = 0.0
        while x <= L.W {
            ctx.lineTo(x, wave(x) - 60)
            x += 20
        }
        x = L.W
        while x >= 0 {
            ctx.lineTo(x, wave(x) + 80)
            x -= 20
        }
        ctx.closePath()
        ctx.fill()
    }
}

private func bgStarry(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#0a1630")
    times(L.W * L.H / 6000) { _ in
        ctx.globalAlpha = 0.4 + R() * 0.6
        star(ctx, R() * L.W, R() * L.H, 2 + R() * 5, R() < 0.3 ? "#ffe08a" : "#ffffff", 5, 0.45)
    }
    ctx.globalAlpha = 1
}

private func bgPolka(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintAll(ctx, L, "#c8202f")
    ctx.fillStyle = "rgba(255,255,255,.85)"
    steps(0, L.H + 30, 36) { y, _ in
        steps(jsMod(y / 36, 2) * 18, L.W + 30, 36) { x, _ in paintDot(ctx, x, y, 4.5) }
    }
}

private func bgWhitesnow(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#eaf4ff", "#ffffff")
    times(L.W * L.H / 14000) { _ in
        snowflake(ctx, R() * L.W, R() * L.H, 5 + R() * 9, "rgba(110,160,220,.35)")
    }
}

private func bgPine(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDown(ctx, L, "#0f3020", "#1c4d33")
    ctx.strokeStyle = "rgba(140,210,160,.16)"
    ctx.lineWidth = 2
    times(L.W * L.H / 5000) { _ in
        let x = R() * L.W
        let y = R() * L.H
        let a = R() * Double.pi
        let l = 10 + R() * 12
        paintLine(ctx, x, y, x + cos(a) * l, y + sin(a) * l)
    }
    ctx.fillStyle = "rgba(255,255,255,.5)"
    times(L.W * L.H / 9000) { _ in
        paintDot(ctx, R() * L.W, R() * L.H, R() * 2 + 0.8)
    }
}

private func bgPastel(_ ctx: Canvas2D, _ L: StripLayout, _ R: @escaping Rand) {
    paintDiagonal(ctx, L, ["#ffe3ec", "#e7ecff", "#dff6f0"])
    let cols = ["#ffb3c7", "#b3c4ff", "#a8e6d4"]
    times(L.W * L.H / 16000) { i in
        ctx.globalAlpha = 0.5
        star(ctx, R() * L.W, R() * L.H, 3 + R() * 4, cols[i % 3], 4, 0.4)
    }
    ctx.globalAlpha = 1
}
