import Foundation
@testable import MomentEngine

/// The same calls as apple/tools/engine-parity/helpers-helpers2.mjs: Valentine, graduation and birthday helpers and the sticker tables.
func registerHelpers2Helpers() {
    helpers["heartPath"] = { ctx in
        heartPath(ctx, 150, 150, 200); ctx.fillStyle = "#e23a5e"; ctx.fill()
        heartPath(ctx, 420, 300, 77.7); ctx.strokeStyle = "#123456"; ctx.lineWidth = 3; ctx.stroke()
    }
    helpers["heart"] = { ctx in
        heart(ctx, 150, 150, 200)
        heart(ctx, 420, 150, 130, "#8a2433")
        heart(ctx, 420, 400, 33.3, "#ff8fab", false)
        heart(ctx, 150, 420, 150, "#ffd6e0", true)
    }
    helpers["rose"] = { ctx in
        rose(ctx, 150, 150, 200)
        rose(ctx, 420, 150, 130, "#f7a8bd")
        rose(ctx, 420, 400, 170, "#ffb347", false)
        rose(ctx, 150, 420, 18, "#c2185b", true)
    }
    helpers["chocoBox"] = { ctx in
        chocoBox(ctx, 200, 200, 300)
        chocoBox(ctx, 450, 450, 120)
        chocoBox(ctx, 60, 500, 30)
    }
    helpers["loveLetter"] = { ctx in
        loveLetter(ctx, 200, 200, 300)
        loveLetter(ctx, 450, 450, 130, "#ffe4b0")
        loveLetter(ctx, 60, 500, 30)
    }
    helpers["cupidArrow"] = { ctx in
        cupidArrow(ctx, 200, 200, 300)
        cupidArrow(ctx, 400, 450, 160, 0.8)
        cupidArrow(ctx, 80, 480, 24, 2)
    }
    helpers["loveLock"] = { ctx in
        loveLock(ctx, 200, 200, 300)
        loveLock(ctx, 450, 450, 130)
        loveLock(ctx, 60, 500, 30)
    }
    helpers["teddy"] = { ctx in
        teddy(ctx, 200, 220, 330)
        teddy(ctx, 470, 450, 150)
        teddy(ctx, 60, 500, 30)
    }
    helpers["macaron"] = { ctx in
        macaron(ctx, 180, 180, 140)
        macaron(ctx, 430, 430, 80, "#c8f0dc")
        macaron(ctx, 70, 480, 14, "#e0c8ff")
    }
    helpers["candyHeart"] = { ctx in
        candyHeart(ctx, 170, 170, 280, "#ffc2d1", "LOVE")
        candyHeart(ctx, 430, 160, 180, "#c8f0dc", "XOXO")
        candyHeart(ctx, 200, 440, 150, "#ffd6e0", "a much longer text")
        candyHeart(ctx, 460, 440, 50, "#ffffff", "사랑해")
    }
    helpers["kiss"] = { ctx in
        kiss(ctx, 200, 170, 300)
        kiss(ctx, 420, 420, 170, "#8a2433")
        kiss(ctx, 80, 480, 30)
    }
    helpers["wingHeart"] = { ctx in
        wingHeart(ctx, 220, 200, 340)
        wingHeart(ctx, 430, 450, 150)
        wingHeart(ctx, 60, 500, 30)
    }
    helpers["gradCap"] = { ctx in
        gradCap(ctx, 200, 180, 280)
        gradCap(ctx, 420, 420, 180, "#7b1e2b", "#ffffff", 0.35)
        gradCap(ctx, 90, 460, 30, "#1f4e8c")
    }
    helpers["diploma"] = { ctx in
        diploma(ctx, 200, 200, 300)
        diploma(ctx, 420, 430, 170, 0.5)
        diploma(ctx, 120, 470, 140, 0, "#1f4e8c")
        diploma(ctx, 520, 100, 26, 1.2)
    }
    helpers["bouquet"] = { ctx in
        bouquet(ctx, 200, 220, 330)
        bouquet(ctx, 460, 430, 170)
        bouquet(ctx, 60, 500, 30)
    }
    helpers["medal"] = { ctx in
        medal(ctx, 170, 240, 280)
        medal(ctx, 430, 220, 160, "#c9cfd8")
        medal(ctx, 430, 470, 140, "#b87333", ["#3aa655", "#ffffff"])
        medal(ctx, 60, 520, 26)
    }
    helpers["gown"] = { ctx in
        gown(ctx, 200, 220, 330)
        gown(ctx, 460, 430, 170, "#7b1e2b", "#ffffff")
        gown(ctx, 60, 500, 30)
    }
    helpers["handBell"] = { ctx in
        handBell(ctx, 200, 260, 300)
        handBell(ctx, 450, 430, 150, 0.4)
        handBell(ctx, 60, 500, 30)
    }
    helpers["books"] = { ctx in
        books(ctx, 200, 300, 320)
        books(ctx, 460, 470, 140)
        books(ctx, 60, 520, 30)
    }
    helpers["laurelArc"] = { ctx in
        laurelArc(ctx, 60, 200, 300)
        laurelArc(ctx, 560, 400, 250, "#3a8a50", -1)
        laurelArc(ctx, 40, 500, 30)
    }
    helpers["wreath"] = { ctx in
        wreath(ctx, 200, 200, 150)
        wreath(ctx, 460, 460, 90, "#3a8a50")
        wreath(ctx, 60, 520, 18)
    }
    helpers["laurelBranch"] = { ctx in
        laurelBranch(ctx, 40, 120, 400, 1)
        laurelBranch(ctx, 560, 300, 330, -1, "#3a8a50")
        laurelBranch(ctx, 60, 500, 30, 1, "#b8862a")
    }
    helpers["trophy"] = { ctx in
        trophy(ctx, 200, 200, 340)
        trophy(ctx, 460, 430, 170, "#c9cfd8")
        trophy(ctx, 60, 500, 30)
    }
    helpers["owl"] = { ctx in
        owl(ctx, 200, 230, 320)
        owl(ctx, 460, 430, 150)
        owl(ctx, 60, 500, 30)
    }
    helpers["rosette"] = { ctx in
        rosette(ctx, 170, 170, 260)
        rosette(ctx, 430, 170, 200, "#8a2433", "1")
        rosette(ctx, 170, 440, 150, "#3aa655", "A+")
        rosette(ctx, 460, 460, 40)
    }
    helpers["pencil"] = { ctx in
        pencil(ctx, 220, 220, 360)
        pencil(ctx, 420, 430, 190, 0.7)
        pencil(ctx, 90, 480, 40)
    }
    helpers["ribbonBanner"] = { ctx in
        ribbonBanner(ctx, 300, 90, 400, 60, "#8a2433", "CLASS OF 2027")
        ribbonBanner(ctx, 300, 230, 300, 40, "#1f4e8c", "Congratulations to every graduate", "#ffe7a3")
        ribbonBanner(ctx, 300, 360, 200, 30, "#3aa655", "")
        ribbonBanner(ctx, 300, 470, 120, 14, "#c8202f", "x", "#000000")
    }
    helpers["flame"] = { ctx in
        flame(ctx, 150, 200, 60)
        flame(ctx, 400, 200, 14.3)
        flame(ctx, 450, 430, 3)
    }
    helpers["candle"] = { ctx in
        candle(ctx, 150, 300, 200, "#7ad3ff")
        candle(ctx, 350, 300, 77, "#ff6b8b")
        candle(ctx, 480, 480, 12, "#ffd166")
    }
    helpers["cake"] = { ctx in
        cake(ctx, 170, 280, 280)
        cake(ctx, 440, 280, 220, "7")
        cake(ctx, 170, 540, 200, "만 24세")
        cake(ctx, 430, 540, 190, "12345")
        cake(ctx, 560, 560, 30, "30")
    }
    helpers["partyHat"] = { ctx in
        partyHat(ctx, 170, 190, 280)
        partyHat(ctx, 420, 400, 200, "#ff6b8b", 0.4)
        partyHat(ctx, 90, 480, 30, "#b892ff")
    }
    helpers["cupcake"] = { ctx in
        cupcake(ctx, 180, 190, 300)
        cupcake(ctx, 430, 430, 170, "#c8f0dc")
        cupcake(ctx, 70, 500, 26)
    }
    helpers["popper"] = { ctx in
        popper(ctx, 180, 330, 300)
        popper(ctx, 420, 430, 170, 0.5)
        popper(ctx, 70, 520, 30, 0)
    }
    helpers["icecream"] = { ctx in
        icecream(ctx, 180, 200, 300)
        icecream(ctx, 430, 400, 170)
        icecream(ctx, 70, 500, 28)
    }
    helpers["sparkler"] = { ctx in
        sparkler(ctx, 190, 220, 340)
        sparkler(ctx, 430, 410, 190, -0.7)
        sparkler(ctx, 70, 500, 30, 0)
    }
    helpers["crown"] = { ctx in
        crown(ctx, 190, 170, 300)
        crown(ctx, 430, 400, 180, "#e8b03a")
        crown(ctx, 70, 500, 26)
    }
    helpers["letterFlags"] = { ctx in
        letterFlags(ctx, strip(600, 600), 120, 1, "HAPPY BIRTHDAY")
        letterFlags(ctx, strip(600, 600), 50, 0.6, "우리 집 Party")
        letterFlags(ctx, strip(320, 900), 300, 1.4, "A")
    }
    for key in ART_KEYS {
        helpers["art-" + key] = { ctx in
            for (x, y, s) in [(190.0, 190.0, 340.0), (460.0, 440.0, 160.0), (70.0, 520.0, 40.0)] {
                ctx.save()
                ctx.translate(x, y)
                ART[key]!(ctx, s)
                ctx.restore()
            }
        }
    }
    helpers["art-tables"] = { ctx in
        ctx.font = "9px sans-serif"
        for (i, k) in ART_KEYS.enumerated() { ctx.fillText([k, ART_NAMES[k]!, ART_ED[k]!].joined(separator: " "), 10, 10 + Double(i) * 9) }
    }
}

private func strip(_ W: Double, _ H: Double) -> StripLayout {
    StripLayout(type: "strip", k: 1, ty: [], W: W, H: H, slots: [], footer: .init(y: 0, h: 0), n: 0, cols: 1, rows: 0)
}
