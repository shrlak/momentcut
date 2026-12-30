import Foundation
@testable import MomentEngine

/// Helper cases of 공식 프레임: every motif, and every whole frame (background + decorations) in four layouts.
/// The same calls are in apple/tools/engine-parity/helpers-official.mjs.
func registerOfficialHelpers() {
    helpers["official-star"] = { ctx in
        OfficialArt.star(ctx, 100, 100, 60, "#f00")
        OfficialArt.star(ctx, 300, 120, 80, "#0a0", 7, 0.6)
        OfficialArt.star(ctx, 480, 300, 70, "rgba(0,0,255,.5)", 4, 0.3, 0.7)
    }
    helpers["official-sparkle"] = { ctx in
        OfficialArt.sparkle(ctx, 150, 150, 90, "#fa0")
        OfficialArt.sparkle(ctx, 400, 380, 33.3, "rgba(20,20,20,.6)")
    }
    helpers["official-dot"] = { ctx in
        OfficialArt.dot(ctx, 150, 150, 90, "#fa0")
        OfficialArt.dot(ctx, 400, 380, 3.3, "#123")
    }
    helpers["official-heart"] = { ctx in
        OfficialArt.heart(ctx, 150, 150, 120, "#c43a5c")
        OfficialArt.heart(ctx, 420, 400, 31.7, "rgba(196,58,92,.5)")
    }
    helpers["official-leafOval"] = { ctx in
        OfficialArt.leafOval(ctx, 100, 100, 200, 40, 0.4, "#4e7a3a")
        OfficialArt.leafOval(ctx, 300, 400, 120, 8, -2.1, "#4e7a3a", "rgba(255,255,255,.7)")
        OfficialArt.leafOval(ctx, 60, 500, 300, 60, 0, "#5d8a52", "#fff")
    }
    helpers["official-flower"] = { ctx in
        OfficialArt.flower(ctx, 150, 150, 100, "#f7b6c6", "#fff6d0")
        OfficialArt.flower(ctx, 420, 380, 90, "#ffe08a", "#a00", 8, 0.3, 0.4)
    }
    helpers["official-mugunghwa"] = { ctx in
        OfficialArt.mugunghwa(ctx, 150, 150, 110)
        OfficialArt.mugunghwa(ctx, 430, 400, 70, 0.8, "#fff")
    }
    helpers["official-carnation"] = { ctx in
        OfficialArt.carnation(ctx, 150, 150, 180)
        OfficialArt.carnation(ctx, 430, 350, 120, "#e05a78", "#f7a3b3", 0.45)
    }
    helpers["official-moon"] = { ctx in
        OfficialArt.moon(ctx, 200, 200, 80)
        OfficialArt.moon(ctx, 450, 450, 40, "#fff6dc", "rgba(200,120,40,.6)")
    }
    helpers["official-crescent"] = { ctx in
        OfficialArt.crescent(ctx, 200, 200, 120, "#a80")
        OfficialArt.crescent(ctx, 460, 460, 44, "#333")
    }
    helpers["official-songpyeon"] = { ctx in
        OfficialArt.songpyeon(ctx, 180, 150, 240, "#f3a8b9")
        OfficialArt.songpyeon(ctx, 430, 430, 90, "#9cc98a", -0.4)
    }
    helpers["official-persimmon"] = { ctx in
        OfficialArt.persimmon(ctx, 200, 220, 130)
        OfficialArt.persimmon(ctx, 470, 480, 32)
    }
    helpers["official-maple"] = { ctx in
        OfficialArt.maple(ctx, 200, 200, 300, 0, "#c8452a")
        OfficialArt.maple(ctx, 470, 470, 90, 2.4, "#d6a92eb0")
    }
    helpers["official-pumpkin"] = { ctx in
        OfficialArt.pumpkin(ctx, 200, 200, 260)
        OfficialArt.pumpkin(ctx, 430, 440, 180, "#e0782a", true)
        OfficialArt.pumpkin(ctx, 120, 480, 90, "#f6a043", false)
    }
    helpers["official-bat"] = { ctx in
        OfficialArt.bat(ctx, 200, 200, 300)
        OfficialArt.bat(ctx, 450, 440, 120, "#0d0714", -0.3)
    }
    helpers["official-ghost"] = { ctx in
        OfficialArt.ghost(ctx, 180, 220, 300)
        OfficialArt.ghost(ctx, 450, 440, 120, 0.4)
    }
    helpers["official-shamrock"] = { ctx in
        OfficialArt.shamrock(ctx, 180, 220, 300)
        OfficialArt.shamrock(ctx, 450, 440, 120, "rgba(47,138,74,.55)", 2)
    }
    helpers["official-coin"] = { ctx in
        OfficialArt.coin(ctx, 180, 220, 120)
        OfficialArt.coin(ctx, 450, 440, 33)
    }
    helpers["official-egg"] = { ctx in
        OfficialArt.egg(ctx, 150, 150, 220, "#cfe6ff", "#8fb6e8", "#fff")
        OfficialArt.egg(ctx, 430, 160, 200, "#ffd6e0", "#f29ab0", "#888", 0.3, 1)
        OfficialArt.egg(ctx, 300, 440, 230, "#e6dcff", "#a58ad8", "#fff", -0.2, 2)
    }
    helpers["official-tulip"] = { ctx in
        OfficialArt.tulip(ctx, 180, 150, 240, "#f29ab0")
        OfficialArt.tulip(ctx, 430, 380, 120, "#ffd166", 0.5)
    }
    helpers["official-bunny"] = { ctx in
        OfficialArt.bunny(ctx, 200, 250, 360)
        OfficialArt.bunny(ctx, 470, 480, 120, "#cba")
    }
    helpers["official-firework"] = { ctx in
        OfficialArt.firework(ctx, 200, 200, 150, "#a80")
        OfficialArt.firework(ctx, 450, 440, 20, "#1f3c7a", 12, 11)
        OfficialArt.firework(ctx, 450, 140, 90, "#b22234", 9, 1234567)
    }
    helpers["official-tie"] = { ctx in
        OfficialArt.tie(ctx, 200, 200, 320)
        OfficialArt.tie(ctx, 450, 440, 150, "#a8323f", "#e8c877", -0.25)
    }
    helpers["official-pinwheel"] = { ctx in
        OfficialArt.pinwheel(ctx, 200, 150, 300, ["#ff6b8b", "#ffd166", "#5cc8a8", "#6f9bff"])
        OfficialArt.pinwheel(ctx, 450, 350, 160, ["#ff6b8b", "#ffd166"], 0.8)
    }
    helpers["official-balloon"] = { ctx in
        OfficialArt.balloon(ctx, 200, 150, 300, "#ff8fab")
        OfficialArt.balloon(ctx, 450, 350, 40, "#ffd166")
    }
    helpers["official-pine"] = { ctx in
        OfficialArt.pine(ctx, 40, 100, 400, 0.35)
        OfficialArt.pine(ctx, 400, 560, 300, -1.7, "#4a8a60")
    }
    helpers["official-berries"] = { ctx in
        OfficialArt.berries(ctx, 200, 200, 80)
        OfficialArt.berries(ctx, 450, 450, 12, "#2f5d43")
    }
    helpers["official-ornament"] = { ctx in
        OfficialArt.ornament(ctx, 200, 300, 110, "#2f5d43")
        OfficialArt.ornament(ctx, 450, 450, 13, "#c8202f", "#fff")
    }
    helpers["official-bow"] = { ctx in
        OfficialArt.bow(ctx, 200, 200, 340, "#c8202f")
        OfficialArt.bow(ctx, 450, 450, 70, "#b99560")
    }
    helpers["official-nut"] = { ctx in
        OfficialArt.nut(ctx, 150, 150, 250, 0)
        OfficialArt.nut(ctx, 430, 150, 250, 1, 0.4)
        OfficialArt.nut(ctx, 300, 430, 250, 2, -0.3)
    }
    helpers["official-irisLeaves"] = { ctx in
        OfficialArt.irisLeaves(ctx, 150, 400, 360)
        OfficialArt.irisLeaves(ctx, 420, 560, 200, "#2f6a43", -1)
    }
    helpers["official-swing"] = { ctx in
        OfficialArt.swing(ctx, 200, 250, 440)
        OfficialArt.swing(ctx, 470, 450, 130, "#2f6fd0")
    }
    helpers["official-wheelCake"] = { ctx in
        OfficialArt.wheelCake(ctx, 200, 250, 150)
        OfficialArt.wheelCake(ctx, 470, 470, 22)
    }
    helpers["official-apple"] = { ctx in
        OfficialArt.apple(ctx, 200, 250, 340)
        OfficialArt.apple(ctx, 470, 470, 60)
    }
    helpers["official-wheat"] = { ctx in
        OfficialArt.wheat(ctx, 200, 550, 500, 0.2)
        OfficialArt.wheat(ctx, 470, 570, 200, -0.35, "#9a4a2a")
    }
    helpers["official-jamo"] = { ctx in
        OfficialArt.jamo(ctx, 200, 200, 180.6, "ㅎ", "#1f1c2b")
        OfficialArt.jamo(ctx, 430, 430, 64.5, "한글", "#a3242f", -0.4, 0.6)
    }
    helpers["official-lace"] = { ctx in
        ctx.fillStyle = "#e8a0b0"
        ctx.fillRect(0, 0, 600, 600)
        OfficialArt.lace(ctx, 0, 600, 80, 31, "#fff")
        OfficialArt.lace(ctx, 30, 511, 300, 12.5, "rgba(200,60,90,.9)")
    }
    helpers["official-stripes"] = { ctx in
        OfficialArt.stripes(ctx, 0, 0, 600, 100, "#b22234", "#ffffff", 7)
        OfficialArt.stripes(ctx, 50, 200, 300, 333, "#1f3c7a", "#eee", 2)
    }
    helpers["official-cloudKR"] = { ctx in
        OfficialArt.cloudKR(ctx, 200, 250, 340, "#b08a3c")
        OfficialArt.cloudKR(ctx, 470, 470, 60, "rgba(176,138,60,.85)")
    }
    for bg in officialBackgrounds() {
        for type in ["strip", "wide", "square", "grid6"] {
            helpers["official-frame-\(bg.id.dropFirst(4))-\(type)"] = { ctx in
                let L = officialTestLayout(type)
                let s = 600 / max(L.W, L.H)
                var cfg = FrameConfig()
                cfg.bg = bg.id
                ctx.scale(s, s)
                bg.draw(ctx, L, { 0 }, cfg, nil)
                officialOver(ctx, L, cfg)
            }
        }
    }
}

/// Photos and footer of a layout, the same numbers as in helpers-official.mjs.
private func officialTestLayout(_ type: String) -> StripLayout {
    func make(
        _ k: Double, _ W: Double, _ H: Double, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ g: Double, _ cols: Int, _ rows: Int
    ) -> StripLayout {
        let slots = (0..<cols * rows).map { i in
            StripLayout.Slot(x: x + Double(i % cols) * (w + g), y: y + Double(i / cols) * (h + g), w: w, h: h)
        }
        let fy = y + Double(rows) * h + Double(rows - 1) * g
        return StripLayout(
            type: type, k: k, ty: [0.42, 0.68, 0.88], W: W, H: H, slots: slots, footer: .init(y: fy, h: H - fy), n: cols * rows, cols: cols, rows: rows)
    }
    switch type {
    case "wide": return make(1.1, 1820, 505, 40, 40, 420, 315, 20, 4, 1)
    case "square": return make(1.7, 1200, 1200, 50, 50, 538, 403, 24, 2, 2)
    case "grid6": return make(1.7, 1200, 1600, 50, 56, 538, 403, 24, 2, 3)
    default: return make(1, 600, 1800, 40, 50, 520, 390, 20, 1, 4)
    }
}
