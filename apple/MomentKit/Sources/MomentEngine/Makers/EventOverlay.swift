import Foundation

/// The picture over an event frame (js/eventkit.js `overlayCanvas`): lines, twigs, light, confetti or flags around the photos, by kind of event.
/// The rest of the frame (colours, texts, slots) is `EventFrame.config` in MomentServices.
public struct EventOverlay: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable { case wedding, church, company, birthday, club, other }
    public var type: Kind
    /// Name of the event; the pattern depends on it.
    public var name: String
    public var bg: String
    public var accent: String
    /// Weddings only.
    public var monogram: String
    public init(type: Kind, name: String, bg: String, accent: String, monogram: String = "") {
        self.type = type; self.name = name; self.bg = bg; self.accent = accent; self.monogram = monogram
    }

    /// A transparent picture for one layout; `cfg` is the frame it belongs to. Frame pictures are stored at scale 2.
    public func picture(_ layout: String, _ cfg: FrameConfig, scale: Double = 2) -> Canvas2D {
        var own = cfg
        own.layout = layout
        let L = getLayout(layout, own)
        let x = Engine.makeCanvas(Int(jsRound(L.W * scale)), Int(jsRound(L.H * scale)))
        x.setTransform(scale, 0, 0, scale, 0, 0)
        drawDeco(x, L, cfg)
        return x
    }

    // MARK: parts

    private static func seedOf(_ s: String) -> UInt32 {
        var x: UInt32 = 2166136261
        for u in s.unicodeScalars { x = (x ^ UInt32(String(u).utf16.first!)) &* 16777619 }
        return x == 0 ? 1 : x
    }
    /// The colour `t` of the way from a to b.
    static func mix(_ a: String, _ b: String, _ t: Double) -> String {
        let A = hexRgb(a) ?? [0, 0, 0], B = hexRgb(b) ?? [0, 0, 0]
        return rgbHex(A.indices.map { A[$0] + (B[$0] - A[$0]) * t })
    }
    static func sprig(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ ang: Double, _ len: Double, _ col: String) {
        x.save()
        defer { x.restore() }
        x.translate(cx, cy)
        x.rotate(ang)
        x.strokeStyle = col
        x.fillStyle = col
        x.lineWidth = max(1, len * 0.05)
        x.beginPath()
        x.moveTo(0, 0)
        x.quadraticCurveTo(len * 0.5, -len * 0.12, len, 0)
        x.stroke()
        for i in 1...3 {
            let t = Double(i) / 4, px = len * t
            let bend = 1 - abs(0.5 - t) * 2
            let py = -len * 0.12 * bend * 0.9, s = len * 0.17 * (1.1 - t * 0.3)
            for sgn in [-1.0, 1] {
                saved(x) {
                    x.translate(px, py)
                    x.rotate(sgn * 0.75 - 0.15)
                    x.beginPath()
                    x.ellipse(s * 0.55, 0, s * 0.6, s * 0.24, 0, 0, .pi * 2)
                    x.fill()
                }
            }
        }
        x.beginPath()
        x.ellipse(len * 1.05, 0, len * 0.09, len * 0.045, 0, 0, .pi * 2)
        x.fill()
    }
    static func star(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ r: Double, _ pts: Int, _ inner: Double, _ col: String) {
        saved(x) {
            x.fillStyle = col
            x.beginPath()
            for i in 0..<(pts * 2) {
                let a = -Double.pi / 2 + Double(i) * .pi / Double(pts), q = i % 2 != 0 ? r * inner : r
                x.lineTo(cx + cos(a) * q, cy + sin(a) * q)
            }
            x.closePath()
            x.fill()
        }
    }
    static func diamond(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ s: Double, _ col: String) {
        saved(x) {
            x.fillStyle = col
            x.beginPath()
            x.moveTo(cx, cy - s)
            x.lineTo(cx + s, cy)
            x.lineTo(cx, cy + s)
            x.lineTo(cx - s, cy)
            x.closePath()
            x.fill()
        }
    }
    static func cornerTicks(_ x: Canvas2D, _ W: Double, _ H: Double, _ ins: Double, _ len: Double, _ lw: Double, _ col: String) {
        saved(x) {
            x.strokeStyle = col
            x.lineWidth = lw
            x.lineCap = "square"
            for (px, py, dx, dy) in [(ins, ins, 1.0, 1.0), (W - ins, ins, -1, 1), (ins, H - ins, 1, -1), (W - ins, H - ins, -1, -1)] {
                x.beginPath()
                x.moveTo(px + dx * len, py)
                x.lineTo(px, py)
                x.lineTo(px, py + dy * len)
                x.stroke()
            }
        }
    }
    private static func line(_ x: Canvas2D, _ x0: Double, _ x1: Double, _ y: Double) {
        x.moveTo(x0, y)
        x.lineTo(x1, y)
    }
    private static func inFooterText(_ L: StripLayout, _ px: Double, _ py: Double) -> Bool { py >= L.footer.y && abs(px - L.W / 2) < L.W * 0.34 }
    /// Height of the title line.
    private static func titleY(_ L: StripLayout) -> Double {
        let share = L.ty.first ?? 0.42
        return L.footer.y + L.footer.h * (share == 0 ? 0.42 : share)
    }

    // MARK: kinds

    func drawDeco(_ x: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig) {
        let k = L.k == 0 ? 1 : L.k
        x.lineCap = "round"
        x.lineJoin = "round"
        let R = lcg(Self.seedOf(type.rawValue + name + js(L.W)))
        switch type {
        case .wedding: wedding(x, L, k)
        case .church: church(x, L, k)
        case .company: company(x, L, k)
        case .birthday: birthday(x, L, k, R)
        case .club: club(x, L, k)
        case .other: other(x, L, k, R)
        }
        // keep the photo windows clear, with the border around them
        let pad = (cfg.slotBorder?.w ?? 0) * k + 1.5 * k
        for s in L.slots { x.clearRect(s.x - pad, s.y - pad, s.w + 2 * pad, s.h + 2 * pad) }
    }

    private var isDark: Bool { lum(bg) < 0.5 }

    private func wedding(_ x: Canvas2D, _ L: StripLayout, _ k: Double) {
        let W = L.W, H = L.H, A = accent, top = L.slots[0].y, mx = L.slots[0].x
        x.strokeStyle = A
        x.lineWidth = 1.6 * k
        x.strokeRect(10 * k, 10 * k, W - 20 * k, H - 20 * k)
        x.globalAlpha = 0.6
        x.lineWidth = 0.8 * k
        x.strokeRect(15 * k, 15 * k, W - 30 * k, H - 30 * k)
        x.globalAlpha = 1
        let len = min(mx, top) * 0.95, twig = rgba(A, 0.85), e = 15 * k
        Self.sprig(x, e, e, .pi / 4, len, twig)
        Self.sprig(x, W - e, e, .pi * 3 / 4, len, twig)
        Self.sprig(x, e, H - e, -.pi / 4, len, twig)
        Self.sprig(x, W - e, H - e, -.pi * 3 / 4, len, twig)
        let fy = Self.titleY(L)
        Self.diamond(x, W * 0.1, fy, 3.2 * k, A)
        Self.diamond(x, W * 0.9, fy, 3.2 * k, A)
        x.strokeStyle = rgba(A, 0.6)
        x.lineWidth = 0.8 * k
        x.beginPath()
        Self.line(x, W * 0.1 + 7 * k, W * 0.15, fy)
        Self.line(x, W * 0.9 - 7 * k, W * 0.85, fy)
        x.stroke()
        guard !monogram.isEmpty && top >= 28 * k else { return }
        let r = min(top * 0.4, 18 * k), cy = top / 2 + 1 * k
        x.fillStyle = bg
        x.beginPath()
        x.arc(W / 2, cy, r + 3 * k, 0, .pi * 2)
        x.fill()
        x.strokeStyle = A
        x.lineWidth = 1.2 * k
        x.beginPath()
        x.arc(W / 2, cy, r, 0, .pi * 2)
        x.stroke()
        var fs = r * 0.95
        func setFont() { x.font = "italic 700 \(js(fs))px 'Playfair Display', Georgia, serif" }
        setFont()
        while fs > 6 && x.measureText(monogram) > r * 1.7 {
            fs *= 0.9
            setFont()
        }
        x.fillStyle = A
        x.textAlign = "center"
        x.textBaseline = "middle"
        x.fillText(monogram, W / 2, cy + fs * 0.04)
    }

    private func church(_ x: Canvas2D, _ L: StripLayout, _ k: Double) {
        let W = L.W, H = L.H, A = accent, top = L.slots[0].y, f = L.footer
        saved(x) {   // light from above, never over the footer texts
            x.beginPath()
            x.rect(0, 0, W, f.y)
            x.clip()
            let g = x.createRadialGradient(W / 2, -H * 0.02, 0, W / 2, -H * 0.02, min(max(W, H) * 0.75, f.y * 1.1))
            g.addColorStop(0, isDark ? "rgba(255,244,214,.30)" : "rgba(255,252,240,.85)")
            g.addColorStop(1, "rgba(255,252,240,0)")
            x.fillStyle = g
            x.fillRect(0, 0, W, H)
            x.fillStyle = rgba(isDark ? "#fff4d6" : A, isDark ? 0.07 : 0.05)
            let far = hypot(W, H)
            for i in 0..<9 {
                let a0 = .pi * (0.18 + Double(i) * 0.075), a1 = a0 + .pi * 0.03
                x.beginPath()
                x.moveTo(W / 2, 0)
                x.lineTo(W / 2 + cos(a0) * far, sin(a0) * far)
                x.lineTo(W / 2 + cos(a1) * far, sin(a1) * far)
                x.closePath()
                x.fill()
            }
        }
        x.strokeStyle = rgba(A, 0.45)
        x.lineWidth = 1 * k
        x.strokeRect(12 * k, 12 * k, W - 24 * k, H - 24 * k)
        if top >= 28 * k {
            let ch = top * 0.56, cw = max(2 * k, ch * 0.13), cy = top / 2
            x.fillStyle = A
            x.fillRect(W / 2 - cw / 2, cy - ch / 2, cw, ch)
            x.fillRect(W / 2 - ch * 0.34, cy - ch * 0.2, ch * 0.68, cw)
        }
        let fy = Self.titleY(L), len = min(W * 0.07, 30 * k)
        Self.sprig(x, W * 0.06, fy, 0, len, rgba(A, 0.6))
        Self.sprig(x, W * 0.94, fy, .pi, len, rgba(A, 0.6))
    }

    private func company(_ x: Canvas2D, _ L: StripLayout, _ k: Double) {
        let W = L.W, H = L.H, A = accent
        x.fillStyle = A
        x.fillRect(0, 0, W, 5 * k)
        x.fillRect(0, H - 5 * k, W, 5 * k)
        Self.cornerTicks(x, W, H, 12 * k, 22 * k, 2 * k, A)
        let fy = Self.titleY(L)
        x.strokeStyle = rgba(A, 0.5)
        x.lineWidth = 1 * k
        x.beginPath()
        Self.line(x, W * 0.06, W * 0.17, fy)
        Self.line(x, W * 0.83, W * 0.94, fy)
        x.stroke()
    }

    private func birthday(_ x: Canvas2D, _ L: StripLayout, _ k: Double, _ R: Rand) {
        let W = L.W, H = L.H, A = accent, f = L.footer
        let cols = [A, Self.mix(A, "#ffffff", 0.45), "#ffd166", "#7bdff2", "#9be08f", "#c3a6ff"]
        func inSlot(_ px: Double, _ py: Double) -> Bool {
            L.slots.contains { px > $0.x - 4 * k && px < $0.x + $0.w + 4 * k && py > $0.y - 4 * k && py < $0.y + $0.h + 4 * k }
        }
        let n = Int(jsRound((W + H) / (12 * k))) + 24
        var i = 0, tries = 0
        while i < n && tries < n * 12 {
            tries += 1
            let px = R() * W, py = R() * H
            if Self.inFooterText(L, px, py) || inSlot(px, py) { continue }
            i += 1
            x.fillStyle = cols[Int(R() * Double(cols.count))]
            saved(x) {
                x.translate(px, py)
                x.rotate(R() * .pi)
                if R() < 0.5 {
                    x.beginPath()
                    x.arc(0, 0, (2 + R() * 2.6) * k, 0, .pi * 2)
                    x.fill()
                } else {
                    x.fillRect(-1.6 * k, -3.6 * k, 3.2 * k, 7.2 * k)
                }
            }
        }
        // two balloons
        let br = min(f.h * 0.2, W * 0.05), by = f.y + f.h * 0.38
        for (bx, c) in [(W * 0.085, A), (W * 0.915, Self.mix(A, "#ffd166", 0.5))] {
            x.strokeStyle = rgba(isDark ? "#ffffff" : "#333333", 0.5)
            x.lineWidth = 0.9 * k
            x.beginPath()
            x.moveTo(bx, by + br)
            x.quadraticCurveTo(bx - br * 0.4, by + br * 1.8, bx, by + br * 2.4)
            x.stroke()
            x.fillStyle = c
            x.beginPath()
            x.ellipse(bx, by, br * 0.82, br, 0, 0, .pi * 2)
            x.fill()
            x.fillStyle = "rgba(255,255,255,.45)"
            x.beginPath()
            x.ellipse(bx - br * 0.3, by - br * 0.35, br * 0.18, br * 0.3, -0.5, 0, .pi * 2)
            x.fill()
        }
    }

    private func club(_ x: Canvas2D, _ L: StripLayout, _ k: Double) {
        let W = L.W, H = L.H, A = accent, f = L.footer, top = L.slots[0].y, mx = L.slots[0].x
        x.strokeStyle = rgba(A, 0.5)
        x.lineWidth = 1 * k
        x.strokeRect(10 * k, 10 * k, W - 20 * k, H - 20 * k)
        // a string of flags
        let y0 = min(top * 0.22, 12 * k), sag = top * 0.12, th = top * 0.5, step = 26 * k
        x.strokeStyle = rgba(isDark ? "#ffffff" : "#333333", 0.45)
        x.lineWidth = 0.8 * k
        x.beginPath()
        x.moveTo(mx * 0.5, y0)
        x.quadraticCurveTo(W / 2, y0 + sag * 2, W - mx * 0.5, y0)
        x.stroke()
        let cols = [A, Self.mix(A, "#ffffff", 0.5), Self.mix(A, "#f2c14e", 0.5)]
        var i = 0, px = mx * 0.5 + step / 2
        while px < W - mx * 0.5 - step / 2 {
            let t = (px - mx * 0.5) / (W - mx), py = y0 + sag * 4 * t * (1 - t)
            x.fillStyle = cols[i % cols.count]
            x.beginPath()
            x.moveTo(px - step * 0.4, py)
            x.lineTo(px + step * 0.4, py)
            x.lineTo(px, py + th)
            x.closePath()
            x.fill()
            px += step
            i += 1
        }
        let fy = Self.titleY(L), sr = min(f.h * 0.15, 12 * k)
        Self.star(x, W * 0.09, fy, sr, 5, 0.45, A)
        Self.star(x, W * 0.91, fy, sr, 5, 0.45, A)
    }

    private func other(_ x: Canvas2D, _ L: StripLayout, _ k: Double, _ R: Rand) {
        let W = L.W, H = L.H, A = accent, f = L.footer
        x.strokeStyle = rgba(A, 0.5)
        x.lineWidth = 1 * k
        x.strokeRect(12 * k, 12 * k, W - 24 * k, H - 24 * k)
        let e = 20 * k, fy = f.y + f.h * 0.42
        let places = [(e, e, 9.0), (W - e, e, 7), (e, H - e, 7), (W - e, H - e, 9), (W * 0.09, fy, 8), (W * 0.91, fy, 6)]
        for (px, py, r) in places { Self.star(x, px, py, r * k, 4, 0.28, A) }
        for _ in 0..<18 {
            let px = R() * W, py = R() * H
            if Self.inFooterText(L, px, py) { continue }
            Self.star(x, px, py, (2 + R() * 2.5) * k, 4, 0.3, rgba(A, 0.55))
        }
    }
}
