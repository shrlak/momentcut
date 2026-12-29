import Foundation

/// 옷 색 맞춤: reads the colours of the clothes from the chosen photos and suggests three frame colour schemes.
///
/// The lower middle of each photo is read, without skin; with a person mask only the person counts. The pixels are grouped into
/// the main colours (k-means in Lab), and the schemes are made from them, with texts that can be read on their background.
public enum Outfit {
    public struct Color: Equatable, Sendable {
        public var hex: String
        /// Share of the clothes, 0…1.
        public var share: Double
        /// Hue 0…360, saturation and lightness 0…1.
        public var h: Double
        public var s: Double
        public var l: Double

        /// The colour in one word.
        public var name: String {
            if l >= 0, l < 0.12 { return "검정" }
            if l >= 0.88, l < 1.01 { return "흰색" }
            if s < 0.15 { return l < 0.5 ? "짙은 회색" : "밝은 회색" }
            let base = switch h {
            case ..<15, 340...: "빨강"
            case ..<40: "주황"
            case ..<65: "노랑"
            case ..<160: "초록"
            case ..<200: "청록"
            case ..<250: "파랑"
            case ..<290: "보라"
            default: "분홍"
            }
            if base == "주황", l < 0.45 { return "갈색" }
            return (l < 0.35 ? "진한 " : l > 0.72 ? "연한 " : "") + base
        }
    }

    public struct Result: Equatable, Sendable {
        /// At most three, the largest first.
        public var colors: [Color]
        /// Only black, white and grey clothes.
        public var neutral: Bool
        public var main: Color
        public var accent: Color?
        public var masked: Bool
    }

    public struct Scheme: Identifiable, Equatable, Sendable {
        public var id: String
        public var name: String
        public var why: String
        public var fx: FrameConfig.BackgroundFx
        public var title: String
        public var text: String

        /// The frame in these colours.
        public func applied(to base: FrameConfig) -> FrameConfig {
            var c = base
            c.bg = "studio"
            c.bgFx = fx
            c.bgFx!.on = true
            c.preset = ""
            c.titleColor = title
            c.textColor = text
            return c
        }
    }

    // MARK: colour maths

    typealias RGB = (r: Double, g: Double, b: Double)
    typealias Lab = (Double, Double, Double)

    static func toHex(_ r: Double, _ g: Double, _ b: Double) -> String {
        "#" + [r, g, b].map { v in
            let n = Int(jsRound(clamp(v, 0, 255)))
            return (n < 16 ? "0" : "") + String(n, radix: 16)
        }.joined()
    }

    static func hexRgb(_ h: String) -> RGB {
        let n = Int(h.hasPrefix("#") ? String(h.dropFirst()) : h, radix: 16) ?? 0
        return (Double(n >> 16 & 255), Double(n >> 8 & 255), Double(n & 255))
    }

    static func rgbHsl(_ r255: Double, _ g255: Double, _ b255: Double) -> (h: Double, s: Double, l: Double) {
        let r = r255 / 255, g = g255 / 255, b = b255 / 255
        let mx = max(r, g, b), mn = min(r, g, b)
        let l = (mx + mn) / 2
        if mx == mn { return (0, 0, l) }
        let d = mx - mn
        let s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn)
        let h = mx == r ? (g - b) / d + (g < b ? 6 : 0) : mx == g ? (b - r) / d + 2 : (r - g) / d + 4
        return (h * 60, s, l)
    }

    static func hsl(_ hue: Double, _ sat: Double, _ light: Double) -> String {
        let h = jsMod(jsMod(hue, 360) + 360, 360)
        let s = clamp(sat, 0, 1), l = clamp(light, 0, 1)
        let c = (1 - abs(2 * l - 1)) * s
        let x = c * (1 - abs(jsMod(h / 60, 2) - 1))
        let m = l - c / 2
        let p: RGB = h < 60 ? (c, x, 0) : h < 120 ? (x, c, 0) : h < 180 ? (0, c, x) : h < 240 ? (0, x, c) : h < 300 ? (x, 0, c) : (c, 0, x)
        return toHex((p.r + m) * 255, (p.g + m) * 255, (p.b + m) * 255)
    }

    static func lin(_ v: Double) -> Double {
        let c = v / 255
        return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    static func relLum(_ hex: String) -> Double {
        let c = hexRgb(hex)
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }

    static func contrast(_ a: String, _ b: String) -> Double {
        let x = relLum(a), y = relLum(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    static func mixHex(_ a: String, _ b: String, _ t: Double) -> String {
        let A = hexRgb(a), B = hexRgb(b)
        return toHex(A.r + (B.r - A.r) * t, A.g + (B.g - A.g) * t, A.b + (B.b - A.b) * t)
    }

    /// Makes a text colour lighter or darker, keeping its hue, until it has the contrast `min` on `bg`.
    static func ensure(_ fg: String, _ bg: String, _ min: Double) -> String {
        if contrast(fg, bg) >= min { return fg }
        let towards = relLum(bg) > 0.4 ? "#000000" : "#ffffff"
        var t = 0.1
        while t <= 1.001 {
            let c = mixHex(fg, towards, t)
            if contrast(c, bg) >= min { return c }
            t += 0.1
        }
        return towards
    }

    static func rgbLab(_ r: Double, _ g: Double, _ b: Double) -> Lab {
        let R = lin(r), G = lin(g), B = lin(b)
        func f(_ t: Double) -> Double { t > 0.008856 ? cbrt(t) : 7.787 * t + 16.0 / 116 }
        let x = f((R * 0.4124 + G * 0.3576 + B * 0.1805) / 0.95047)
        let y = f(R * 0.2126 + G * 0.7152 + B * 0.0722)
        let z = f((R * 0.0193 + G * 0.1192 + B * 0.9505) / 1.08883)
        return (116 * y - 16, 500 * (x - y), 200 * (y - z))
    }

    static func isSkin(_ r: Double, _ g: Double, _ b: Double) -> Bool {
        let cb = 128 - 0.168736 * r - 0.331264 * g + 0.5 * b
        let cr = 128 + 0.5 * r - 0.418688 * g - 0.081312 * b
        return cb >= 80 && cb <= 125 && cr >= 136 && cr <= 170 && r > 70 && r > b
    }

    // MARK: reading the clothes

    static let SW = 72, SH = 54
    /// The part of the photo where the clothes usually are.
    static let REG = (x0: 0.2, x1: 0.8, y0: 0.56, y1: 0.98)

    struct Sample {
        var r: Double
        var g: Double
        var b: Double
        var weight: Double
    }

    /// Clothes pixels of one photo. `mask` is a grey picture, white = person, in any size.
    static func samplePixels(_ photo: any CanvasImage, _ mask: PixelData?) -> [Sample] {
        let x = Engine.makeCanvas(SW, SH)
        let w = photo.pixelWidth, h = photo.pixelHeight
        x.drawImage(photo, w * REG.x0, h * REG.y0, w * (REG.x1 - REG.x0), h * (REG.y1 - REG.y0), 0, 0, Double(SW), Double(SH))
        let d = x.getImageData(0, 0, SW, SH).data
        var out: [Sample] = []
        for j in 0..<SH {
            for i in 0..<SW {
                let p = (j * SW + i) * 4
                let r = Double(d[p]), g = Double(d[p + 1]), b = Double(d[p + 2])
                var weight = 1.0
                if let mask {
                    let mx = Int((REG.x0 + (Double(i) + 0.5) / Double(SW) * (REG.x1 - REG.x0)) * Double(mask.width))
                    let my = Int((REG.y0 + (Double(j) + 0.5) / Double(SH) * (REG.y1 - REG.y0)) * Double(mask.height))
                    weight = Double(mask.data[(my * mask.width + mx) * 4]) / 255
                    if weight < 0.5 { continue }
                }
                if isSkin(r, g, b) { continue }
                // the middle counts a bit more, the person is usually there
                weight *= 1 - 0.5 * abs(Double(i) / Double(SW) - 0.5)
                out.append(Sample(r: r, g: g, b: b, weight: weight))
            }
        }
        return out
    }

    struct Cluster {
        var hex: String
        var share: Double
        var lab: Lab
    }

    static func kmeans(_ px: [Sample], _ k: Int) -> [Cluster] {
        if px.isEmpty { return [] }
        let lab = px.map { rgbLab($0.r, $0.g, $0.b) }
        func d2(_ a: Lab, _ b: Lab) -> Double {
            let x = a.0 - b.0, y = a.1 - b.1, z = a.2 - b.2
            return x * x + y * y + z * z
        }
        // start with colours that are far apart
        var cent = [lab[lab.count / 2]]
        while cent.count < k {
            var best = -1.0, bi = 0
            for i in stride(from: 0, to: lab.count, by: 3) {
                let m = cent.reduce(Double.infinity) { min($0, d2(lab[i], $1)) }
                if m > best { best = m; bi = i }
            }
            if best <= 0 { break }
            cent.append(lab[bi])
        }
        struct Sum { var l = 0.0, a = 0.0, b = 0.0, w = 0.0, red = 0.0, green = 0.0, blue = 0.0 }
        var sums: [Sum] = []
        for _ in 0..<10 {
            sums = cent.map { _ in Sum() }
            for (i, v) in lab.enumerated() {
                var bi = 0, bd = Double.infinity
                for c in cent.indices {
                    let d = d2(v, cent[c])
                    if d < bd { bd = d; bi = c }
                }
                let p = px[i], w = p.weight
                sums[bi].l += v.0 * w
                sums[bi].a += v.1 * w
                sums[bi].b += v.2 * w
                sums[bi].w += w
                sums[bi].red += p.r * w
                sums[bi].green += p.g * w
                sums[bi].blue += p.b * w
            }
            for (c, s) in sums.enumerated() where s.w > 0 { cent[c] = (s.l / s.w, s.a / s.w, s.b / s.w) }
        }
        let total = sums.reduce(0) { $0 + $1.w }
        var out: [Cluster] = []
        for (c, s) in zip(cent, sums) where s.w > 0 {
            out.append(Cluster(hex: toHex(s.red / s.w, s.green / s.w, s.blue / s.w), share: s.w / total, lab: c))
        }
        return out.sorted { $0.share > $1.share }
    }

    /// Joins nearly equal colours and drops specks.
    static func tidy(_ list: [Cluster]) -> [Cluster] {
        var out: [Cluster] = []
        for c in list {
            let twin = out.firstIndex { o in
                let x = o.lab.0 - c.lab.0, y = o.lab.1 - c.lab.1, z = o.lab.2 - c.lab.2
                return (x * x + y * y + z * z).squareRoot() < 14
            }
            if let twin { out[twin].share += c.share } else { out.append(c) }
        }
        return Array(out.filter { $0.share >= 0.07 }.sorted { $0.share > $1.share }.prefix(3))
    }

    /// The colours of the clothes in the chosen photos; nil when none were found. `masks` has the person of each photo, if known.
    public static func analyse(_ photos: [any CanvasImage], masks: [PixelData?] = []) -> Result? {
        var px: [Sample] = []
        for (i, photo) in photos.enumerated() { px += samplePixels(photo, i < masks.count ? masks[i] : nil) }
        if px.count > 6000 {
            let step = Double(px.count) / 6000
            var some: [Sample] = []
            var i = 0.0
            while i < Double(px.count) {
                some.append(px[Int(i)])
                i += step
            }
            px = some
        }
        let colors = tidy(kmeans(px, 5)).map { c -> Color in
            let rgb = hexRgb(c.hex)
            let v = rgbHsl(rgb.r, rgb.g, rgb.b)
            return Color(hex: c.hex, share: c.share, h: v.h, s: v.s, l: v.l)
        }
        let chroma = colors.filter { $0.s > 0.18 && $0.l > 0.1 && $0.l < 0.92 }
        guard let main = chroma.first ?? colors.first else { return nil }
        return Result(colors: colors, neutral: chroma.isEmpty, main: main, accent: chroma.count > 1 ? chroma[1] : nil,
                      masked: masks.prefix(photos.count).contains { $0 != nil })
    }

    // MARK: schemes

    private static func fx(_ mode: String, _ c1: String, _ c2: String, _ angle: Double, _ size: Double) -> FrameConfig.BackgroundFx {
        var f = FrameConfig.BackgroundFx()
        f.mode = mode
        f.c1 = c1
        f.c2 = c2
        f.angle = angle
        f.size = size
        return f
    }

    /// Three suggestions for the clothes, the texts checked for contrast.
    public static func schemes(_ res: Result) -> [Scheme] {
        (res.neutral ? neutralSchemes(res) : colourSchemes(res)).map { scheme in
            var s = scheme
            for bg in [s.fx.c1, s.fx.mode == "grad" ? s.fx.c2 : s.fx.c1] {
                s.title = ensure(s.title, bg, 3.2)
                s.text = ensure(s.text, bg, 4.5)
            }
            return s
        }
    }

    private static func neutralSchemes(_ res: Result) -> [Scheme] {
        let mono = res.main.l < 0.45
            ? Scheme(id: "mono", name: "모노 블랙", why: "어두운 옷이 또렷해 보여요", fx: fx("grad", "#f4f4f2", "#d9d9d6", 180, 28), title: "#1c1d21", text: "#3a3c43")
            : Scheme(id: "mono", name: "모노 화이트", why: "밝은 옷이 깨끗해 보여요", fx: fx("grad", "#2b2d33", "#15161a", 180, 28), title: "#ffffff", text: "#e6e6e6")
        let beige = Scheme(id: "beige", name: "따뜻한 베이지", why: "무채색 옷과 잘 어울리는 부드러운 톤이에요",
                           fx: fx("dots", "#efe4d1", "#e2d3b9", 0, 26), title: "#6b4a2b", text: "#5a4632")
        let navy = Scheme(id: "navy", name: "클래식 네이비", why: "흑백 옷에 단정한 대비를 줘요",
                          fx: fx("grad", "#22345f", "#101a36", 180, 28), title: "#f2c14e", text: "#e5eaf7")
        return [mono, beige, navy]
    }

    private static func colourSchemes(_ res: Result) -> [Scheme] {
        let h = res.main.h, s = res.main.s
        let near = fx("grad", hsl(h, min(0.7, s * 0.7 + 0.1), 0.88), hsl(h + 28, min(0.6, s * 0.6 + 0.1), 0.78), 180, 28)
        let across = fx("dots", hsl(h + 180, 0.35, 0.9), hsl(h + 180, 0.45, 0.8), 0, 24)
        let deep = fx("grad", hsl(h, min(0.55, s), 0.24), hsl(h + 18, min(0.5, s), 0.12), 180, 28)
        return [
            Scheme(id: "analog", name: "톤온톤", why: "옷과 같은 계열 색이라 자연스러워요", fx: near, title: hsl(h, 0.6, 0.3), text: hsl(h + 10, 0.35, 0.28)),
            Scheme(id: "comp", name: "보색 포인트", why: "반대 색 배경이라 옷 색이 더 살아나요", fx: across,
                   title: hsl(h, max(0.55, s), 0.38), text: hsl(h + 180, 0.4, 0.24)),
            Scheme(id: "deep", name: "깊은 톤", why: "옷 색을 진하게 깔아 차분하고 고급스러워요", fx: deep,
                   title: res.accent.map { hsl($0.h, 0.7, 0.82) } ?? hsl(h + 40, 0.75, 0.82), text: "#f1eee8"),
        ]
    }
}
