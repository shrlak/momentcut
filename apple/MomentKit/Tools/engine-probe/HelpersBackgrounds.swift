import Foundation
@testable import MomentEngine

/// Every background as a square, a whole strip, the lower end of the strip and a wide picture. The browser side is helpers-backgrounds.mjs.
func registerBackgroundsHelpers() {
    let views: [(name: String, W: Double, H: Double, scale: Double, y: Double)] = [
        ("square", 600, 600, 1, 0), ("strip", 600, 1800, 1.0 / 3, 0), ("end", 600, 1800, 1, -1200), ("wide", 1333, 777, 0.45, 0),
    ]
    var cfg = FrameConfig()
    cfg.bgColor = "#2a4d7a"
    let photo = StubImage("photo0", 1280, 960)
    for b in BGS {
        for v in views {
            let L = StripLayout(type: "strip", k: 1, ty: [], W: v.W, H: v.H, slots: [], footer: .init(y: 0, h: 0), n: 0, cols: 1, rows: 1)
            func draw(_ ctx: Canvas2D, _ picture: (any CanvasImage)?) {
                ctx.translate(0, v.y)
                ctx.scale(v.scale, v.scale)
                b.draw(ctx, L, mulberry32(b.id.count * 991 + Int(v.W)), cfg, picture)
            }
            helpers["bg-\(b.id)-\(v.name)"] = { ctx in draw(ctx, b.id == "image" ? photo : nil) }
            if b.id == "image", v.name == "square" {
                helpers["bg-image-empty"] = { ctx in draw(ctx, nil) }
            }
        }
    }
}
