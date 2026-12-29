import Foundation

// The page behind a screen takes its colours from the chosen frame or from the finished strip. The colours become a light, calm paper
// gradient with three soft glows; the text colours of the app stay readable on it.

/// Red, green and blue, 0…255, not rounded.
typealias RGB = [Double]

let AMB_TEXT: RGB = [31, 28, 43], AMB_MUTED: RGB = [87, 80, 93], AMB_FAINT: RGB = [103, 95, 105]
/// Ink of an edition, for frames without a colour.
let EDINK: [String: RGB] = ["xmas": [19, 27, 69], "ny": [29, 26, 70], "val": [42, 18, 51], "grad": [20, 32, 74], "bday": [34, 22, 80], "basic": [31, 28, 43]]

func clamp(_ v: Double, _ a: Double, _ b: Double) -> Double { min(b, max(a, v)) }

/// "#rrggbb" or "#rgb"; nil for anything else.
func hexRgb(_ h: String?) -> RGB? {
    var s = (h ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard s.first == "#" else { return nil }
    s.removeFirst()
    if s.utf8.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
    guard s.utf8.count == 6, s.utf8.allSatisfy({ ($0 >= 48 && $0 <= 57) || ($0 | 32 >= 97 && $0 | 32 <= 102) }), let n = Int(s, radix: 16) else { return nil }
    return [Double(n >> 16 & 255), Double(n >> 8 & 255), Double(n & 255)]
}
func rgbHex(_ c: RGB) -> String {
    "#" + c.map { v in
        let s = String(Int(clamp(jsRound(v), 0, 255)), radix: 16)
        return s.count < 2 ? "0" + s : s
    }.joined()
}
/// Hue 0…360, saturation and lightness 0…1.
func rgbHsl(_ c: RGB) -> (h: Double, s: Double, l: Double) {
    let r = c[0] / 255, g = c[1] / 255, b = c[2] / 255
    let mx = max(r, g, b), mn = min(r, g, b)
    let l = (mx + mn) / 2, d = mx - mn
    var h = 0.0, s = 0.0
    if d > 1e-6 {
        s = d / (1 - abs(2 * l - 1))
        if mx == r { h = jsMod((g - b) / d, 6) } else if mx == g { h = (b - r) / d + 2 } else { h = (r - g) / d + 4 }
        h *= 60
        if h < 0 { h += 360 }
    }
    return (h, clamp(s, 0, 1), l)
}
func hslRgb(_ hue: Double, _ s: Double, _ l: Double) -> RGB {
    let c = (1 - abs(2 * l - 1)) * s
    let x = c * (1 - abs(jsMod(hue / 60, 2) - 1))
    let m = l - c / 2
    let h = jsMod(jsMod(hue, 360) + 360, 360)
    let p: RGB = h < 60 ? [c, x, 0] : h < 120 ? [x, c, 0] : h < 180 ? [0, c, x] : h < 240 ? [0, x, c] : h < 300 ? [x, 0, c] : [c, 0, x]
    return p.map { ($0 + m) * 255 }
}
/// Brightness as WCAG defines it.
func relLum(_ c: RGB) -> Double {
    func f(_ x: Double) -> Double {
        let v = x / 255
        return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
}
func contrast(_ a: RGB, _ b: RGB) -> Double {
    let x = relLum(a), y = relLum(b)
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}
/// `top` painted over `base` with opacity `a`.
func over(_ base: RGB, _ top: RGB, _ a: Double) -> RGB { base.indices.map { base[$0] * (1 - a) + top[$0] * a } }
func chroma(_ c: RGB) -> Double { (c.max()! - c.min()!) / 255 }
func hueDist(_ a: Double, _ b: Double) -> Double {
    let d = jsMod(abs(a - b), 360)
    return d > 180 ? 360 - d : d
}

/// Main colour, most colourful accent and an accent of another hue.
struct AmbiencePalette: Equatable {
    var dom: RGB
    var acc: RGB
    var acc2: RGB
}

/// Dominant = the heaviest candidate; accent = the most colourful one that carries some weight; accent 2 = another hue.
func pickPalette(_ all: [(c: RGB, w: Double)]) -> AmbiencePalette? {
    func sorted(_ list: [(c: RGB, w: Double)], _ key: ((c: RGB, w: Double)) -> Double) -> [(c: RGB, w: Double)] {
        let keyed = list.enumerated().map { (offset: $0.offset, item: $0.element, key: key($0.element)) }
        return keyed.sorted { $0.key != $1.key ? $0.key > $1.key : $0.offset < $1.offset }.map(\.item)
    }
    let cands = sorted(all.filter { $0.w > 0 }) { $0.w }
    guard let dom = cands.first?.c else { return nil }
    let byScore = sorted(cands.filter { $0.w >= 0.004 }) { x in
        let vivid = chroma(x.c) * min(1, x.w * 4).squareRoot()
        return vivid * (0.35 + 0.65 * (1 - abs(2 * rgbHsl(x.c).l - 1)))
    }
    var acc = dom
    if let best = byScore.first?.c, chroma(best) >= 0.12 { acc = best }
    let ha = rgbHsl(acc).h
    func other(_ c: RGB) -> Bool { chroma(c) >= 0.12 && hueDist(rgbHsl(c).h, ha) >= 30 }
    // the accent itself never passes: its hue is 0 degrees away
    let acc2 = byScore.first { other($0.c) }?.c ?? (other(dom) ? dom : hslRgb(ha + 40, max(0.35, rgbHsl(acc).s), 0.5))
    return AmbiencePalette(dom: dom, acc: acc, acc2: acc2)
}

/// Colours of a frame. `picture` is the photo background of `bg == "image"`.
func paletteForCfg(_ cfg: FrameConfig, _ picture: (any CanvasImage)? = nil) -> AmbiencePalette? {
    var c: [(c: RGB, w: Double)] = []
    func add(_ hex: String, _ w: Double) { if let x = hexRgb(hex) { c.append((x, w)) } }
    if cfg.bg == "studio", let f = cfg.bgFx {
        add(f.c1, 1)
        if f.mode != "solid" { add(f.c2, 0.6) }
    } else if cfg.bg == "custom" {
        add(cfg.bgColor, 1)
    } else {
        if cfg.bg == "image", let picture, let p = sampleImage(picture) { return p }
        for (i, hex) in (BG_SOURCE_COLORS[cfg.bg] ?? []).enumerated() { add(hex, i == 0 ? 1 : i == 1 ? 0.7 : 0.25) }
    }
    add(cfg.titleColor, 0.08)
    add(cfg.borderColor, 0.04)
    return pickPalette(c)
}

/// Palette of straight RGBA pixels: colours are counted in 512 groups.
func paletteFromPixels(_ d: [UInt8]) -> AmbiencePalette? {
    var sums = [Int](repeating: 0, count: 512 * 4)
    var order: [Int] = []
    var n = 0
    d.withUnsafeBufferPointer { d in
        var i = 0
        while i + 3 < d.count {
            defer { i += 4 }
            if d[i + 3] < 128 { continue }
            let k = Int(d[i] >> 5) << 6 | Int(d[i + 1] >> 5) << 3 | Int(d[i + 2] >> 5)
            if sums[k * 4 + 3] == 0 { order.append(k) }
            for j in 0..<3 { sums[k * 4 + j] += Int(d[i + j]) }
            sums[k * 4 + 3] += 1
            n += 1
        }
    }
    guard n > 0 else { return nil }
    return pickPalette(order.map { k in
        let count = Double(sums[k * 4 + 3])
        return ((0..<3).map { Double(sums[k * 4 + $0]) / count }, count / Double(n))
    })
}

/// Palette of a picture, looked at in at most 48 × 48 pixels.
func sampleImage(_ src: any CanvasImage) -> AmbiencePalette? {
    let w0 = src.pixelWidth, h0 = src.pixelHeight
    guard w0 > 0, h0 > 0 else { return nil }
    let sc = min(1, 48 / max(w0, h0))
    let w = max(1, jsRound(w0 * sc)), h = max(1, jsRound(h0 * sc))
    let cv = Engine.makeCanvas(Int(w), Int(h))
    cv.drawImage(src, 0, 0, w, h)
    return paletteFromPixels(cv.getImageData(0, 0, Int(w), Int(h)).data)
}

/// Mood for frames without a preset: light frames are bright or cozy, dark ones party or calm.
func moodFromColors(_ cfg: FrameConfig, _ picture: (any CanvasImage)? = nil) -> String {
    guard let p = paletteForCfg(cfg, picture) else { return "cozy" }
    let s = chroma(p.acc)
    if relLum(p.dom) > 0.45 { return s > 0.35 ? "bright" : "cozy" }
    return s > 0.45 ? "party" : "calm"
}

/// Page colours: a gradient from `top` to `bottom`, three glows and the tint of the falling particles.
public struct PageColors: Equatable, Sendable {
    /// Lowest contrast of faint, muted and normal text on this page.
    public struct Check: Equatable, Sendable { public var faint: Double; public var muted: Double; public var text: Double }
    /// "#rrggbb"
    public var top: String
    public var bottom: String
    /// "rgba(r,g,b,a)"
    public var glowA: String
    public var glowB: String
    public var glowC: String
    /// red, green, blue, 0…255
    public var tint: [Double]
    public var check: Check
}

/// Paper and glows before they are rounded.
struct PagePaint {
    var top: RGB, bottom: RGB, ga: RGB, gb: RGB, gc: RGB
    var aa: Double, ab: Double, ac: Double
}
func ambCheck(_ P: PagePaint) -> PageColors.Check {
    let worst = over(over(P.top, P.ga, P.aa), P.gb, P.ab)
    let bot = over(P.bottom, P.gc, P.ac)
    let hover = over(worst, AMB_TEXT, 0.045)
    return .init(faint: min(contrast(AMB_FAINT, worst), contrast(AMB_FAINT, bot)), muted: contrast(AMB_MUTED, hover), text: contrast(AMB_TEXT, hover))
}
func ambOk(_ r: PageColors.Check) -> Bool { r.faint >= 4.5 && r.muted >= 4.5 && r.text >= 7 }

/// Page colours for a palette. The hue comes from the dominant colour, or from the accent when the frame is white, cream or black.
func pagePalette(_ p: AmbiencePalette?, _ ed: String) -> PageColors? {
    guard let p else { return nil }
    let D = rgbHsl(p.dom), A = rgbHsl(p.acc), A2 = rgbHsl(p.acc2)
    let src: (h: Double, s: Double, l: Double)
    if D.s >= 0.14, chroma(p.dom) >= 0.06 { src = D } else if A.s >= 0.14, chroma(p.acc) >= 0.06 { src = A } else { src = rgbHsl(EDINK[edOk(ed)]!) }
    let s = clamp(src.s, 0.2, 0.6) * 0.6
    var lt = 0.955, lb = 0.915, aa = 0.16, ab = 0.14, ac = 0.18
    let ga = hslRgb(A.h, clamp(A.s, 0.3, 0.6), 0.72), gb = hslRgb(A2.h, clamp(A2.s, 0.3, 0.55), 0.74), gc = hslRgb(A.h, clamp(A.s, 0.3, 0.6), 0.8)
    func paint() -> PagePaint { PagePaint(top: hslRgb(src.h, s * 0.9, lt), bottom: hslRgb(src.h, s, lb), ga: ga, gb: gb, gc: gc, aa: aa, ab: ab, ac: ac) }
    var P = paint()
    for i in 0..<60 {
        if i > 0 { P = paint() }
        if ambOk(ambCheck(P)) { break }
        // the glows fade first, then the paper gets lighter
        if aa > 0.06 || ab > 0.05 {
            aa = max(0.06, aa * 0.88)
            ab = max(0.05, ab * 0.88)
        } else {
            lt = min(0.985, lt + 0.004)
            lb = min(0.97, lb + 0.006)
            ac *= 0.9
        }
    }
    let tint = hslRgb(A.h, clamp(A.s, 0.3, 0.8), 0.62)
    func css(_ c: RGB, _ a: Double) -> String {
        let rgb = c.map { js(clamp(jsRound($0), 0, 255)) }.joined(separator: ",")
        return "rgba(\(rgb),\(String(format: "%.3f", a)))"
    }
    return PageColors(top: rgbHex(P.top), bottom: rgbHex(P.bottom), glowA: css(ga, P.aa), glowB: css(gb, P.ab), glowC: css(gc, P.ac),
                      tint: tint.map(jsRound), check: ambCheck(P))
}

/// The page colours of a frame, for screens where the frame is chosen or used.
public func pageColors(for cfg: FrameConfig, picture: (any CanvasImage)? = nil) -> PageColors? { pagePalette(paletteForCfg(cfg, picture), cfg.edition) }
/// The page colours of the finished strip, for the editor. Without a readable picture the frame decides.
public func pageColors(of strip: any CanvasImage, cfg: FrameConfig, edition: String) -> PageColors? {
    guard let p = sampleImage(strip) else { return pageColors(for: cfg) }
    return pagePalette(p, edition)
}

/// Colours of the page and of the falling particles. A page change is animated by the view (0.6 seconds); the particle tint moves
/// a little with every frame of the particle animation, so that snow stays snow.
public struct Ambience {
    /// nil: the normal colours of the edition.
    public private(set) var page: PageColors?
    public var reduceMotion = false
    private var cur: RGB = [150, 160, 180]
    private var k = 0.0
    public init() {}

    /// New page colours; nil goes back to those of the edition.
    public mutating func apply(_ colors: PageColors?) {
        page = colors
        guard reduceMotion else { return }
        if let colors { cur = colors.tint; k = 0.3 } else { k = 0 }
    }
    /// One step of the tint, once per animation frame.
    public mutating func step() {
        let goal = page?.tint ?? [150, 160, 180], strength = page == nil ? 0 : 0.3, f = reduceMotion ? 1 : 0.09
        for i in 0..<3 { cur[i] += (goal[i] - cur[i]) * f }
        k += (strength - k) * f
    }
    /// A particle colour with the tint mixed in: "#rrggbb", or "rgba(…)" with an opacity.
    public func mix(_ hex: String, _ alpha: Double? = nil) -> String {
        let c = hexRgb(hex) ?? [150, 160, 180]
        let m = c.indices.map { jsRound(c[$0] * (1 - k) + cur[$0] * k) }
        guard let alpha else { return rgbHex(m) }
        return "rgba(\(m.map(js).joined(separator: ",")),\(js(alpha)))"
    }
}
