import Foundation

/// The white plate with a QR code in a bottom corner of the strip that plays a voice or video message (js/message.js).
public struct MessageQRPlate: StripLayer {
    let qr: QRCode
    let label: String
    let left: Bool
    let side: Double

    /// - Parameters:
    ///   - text: the address in the code
    ///   - label: the line under the code, already in the right language
    ///   - left: bottom left instead of bottom right
    ///   - side: wanted side of the code in layout units: 150 normal, 200 large
    public init?(_ text: String, label: String, left: Bool = false, side: Double = 150) {
        guard let qr = QRCode(text) else { return nil }
        self.qr = qr; self.label = label; self.left = left; self.side = side
    }

    /// Place of the plate in layout units; `S` is the side of the code with its quiet zone, `labelH` the height of the line under it.
    public static func plateRect(_ L: StripLayout, left: Bool, side: Double) -> (x: Double, y: Double, w: Double, h: Double, S: Double, labelH: Double) {
        let short = min(L.W, L.H)
        let S = jsRound(min(side, short * 0.4)), labelH = jsRound(S * 0.17)
        let inset = max(10, jsRound(short * 0.012))
        let h = S + labelH
        return (left ? inset : L.W - S - inset, L.H - h - inset, S, h, S, labelH)
    }

    public func draw(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, scale: Double, stage: LayerStage) {
        if stage == .compose { draw(ctx, L) }
    }

    func draw(_ ctx: Canvas2D, _ L: StripLayout) {
        let n = qr.count, quiet = 2.0
        let P = Self.plateRect(L, left: left, side: side)
        let cell = P.S / (Double(n) + quiet * 2), eps = cell * 0.04
        saved(ctx) {
            ctx.shadowColor = "rgba(0,0,0,.22)"
            ctx.shadowBlur = P.S * 0.05
            ctx.shadowOffsetY = P.S * 0.012
            ctx.fillStyle = "#ffffff"
            rr(ctx, P.x, P.y, P.w, P.h, cell * 1.6)
            ctx.fill()
        }
        ctx.fillStyle = "#111111"
        let ox = P.x + quiet * cell, oy = P.y + quiet * cell
        for r in 0..<n {
            var c = 0
            while c < n {
                if !qr.isDark(r, c) {
                    c += 1
                    continue
                }
                let c0 = c
                while c < n && qr.isDark(r, c) { c += 1 }
                ctx.fillRect(ox + Double(c0) * cell, oy + Double(r) * cell, Double(c - c0) * cell + eps, cell + eps)
            }
        }
        let family = "px 'Jua', 'Apple SD Gothic Neo', 'Malgun Gothic', sans-serif"
        var fs = jsRound(P.labelH * 0.5)
        ctx.font = js(fs) + family
        let tw = ctx.measureText(label)
        if tw > P.w * 0.9 {
            fs = (fs * (P.w * 0.9) / tw).rounded(.down)
            ctx.font = js(fs) + family
        }
        ctx.fillStyle = "#4a2b55"
        ctx.textAlign = "center"
        ctx.textBaseline = "middle"
        ctx.fillText(label, P.x + P.w / 2, P.y + P.S + P.labelH * 0.32)
    }
}
