#if canImport(CoreGraphics) && canImport(CoreText)
import CoreGraphics
import CoreText
import Foundation

/// A decoded picture (photo, logo, frame overlay) that can be drawn on a canvas.
public final class Picture: CanvasImage, @unchecked Sendable {
    public let cgImage: CGImage
    public init(_ image: CGImage) { cgImage = image }
    public var pixelWidth: Double { Double(cgImage.width) }
    public var pixelHeight: Double { Double(cgImage.height) }
}

/// The canvas the app draws with: the web canvas rules on top of a CoreGraphics bitmap (sRGB, 8 bits).
public final class CGCanvas: Canvas2D {
    private var context: CGContext
    /// The transform of the drawing code (origin top left, y down). The flip to CoreGraphics' y-up space is underneath.
    private var user = CGAffineTransform.identity
    private var savedTransforms: [CGAffineTransform] = []
    /// The current path in canvas pixels: like on the web, points are transformed when they are added.
    private var path = CGMutablePath()

    public override init(width: Int, height: Int) {
        context = Self.makeContext(max(1, width), max(1, height))
        super.init(width: width, height: height)
    }

    /// The finished picture.
    public var cgImage: CGImage? { context.makeImage() }

    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private static func makeContext(_ w: Int, _ h: Int) -> CGContext {
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: CGFloat(h))
        c.scaleBy(x: 1, y: -1)
        c.setAllowsFontSmoothing(false)
        c.setShouldAntialias(true)
        return c
    }

    // MARK: state

    public override func save() { super.save(); context.saveGState(); savedTransforms.append(user) }
    public override func restore() {
        guard let t = savedTransforms.popLast() else { return }
        super.restore(); context.restoreGState(); user = t
    }
    public override func resize(width: Int, height: Int) {
        super.resize(width: width, height: height)
        context = Self.makeContext(self.width, self.height)
        user = .identity; savedTransforms = []; path = CGMutablePath()
    }

    private func concat(_ t: CGAffineTransform) { user = t.concatenating(user); context.concatenate(t) }
    public override func translate(_ x: Double, _ y: Double) { concat(CGAffineTransform(translationX: x, y: y)) }
    public override func rotate(_ angle: Double) { concat(CGAffineTransform(rotationAngle: angle)) }
    public override func scale(_ x: Double, _ y: Double) { if x != 0, y != 0 { concat(CGAffineTransform(scaleX: x, y: y)) } }
    public override func transform(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) { concat(CGAffineTransform(a: a, b: b, c: c, d: d, tx: e, ty: f)) }
    public override func setTransform(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) {
        context.concatenate(user.inverted()); user = .identity
        concat(CGAffineTransform(a: a, b: b, c: c, d: d, tx: e, ty: f))
    }

    // MARK: path

    public override func beginPath() { path = CGMutablePath() }
    public override func closePath() { if !path.isEmpty { path.closeSubpath() } }
    public override func moveTo(_ x: Double, _ y: Double) { path.move(to: CGPoint(x: x, y: y), transform: user) }
    public override func lineTo(_ x: Double, _ y: Double) { if path.isEmpty { moveTo(x, y) } else { path.addLine(to: CGPoint(x: x, y: y), transform: user) } }
    public override func quadraticCurveTo(_ cx: Double, _ cy: Double, _ x: Double, _ y: Double) {
        if path.isEmpty { moveTo(cx, cy) }
        path.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy), transform: user)
    }
    public override func bezierCurveTo(_ c1x: Double, _ c1y: Double, _ c2x: Double, _ c2y: Double, _ x: Double, _ y: Double) {
        if path.isEmpty { moveTo(c1x, c1y) }
        path.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: c1x, y: c1y), control2: CGPoint(x: c2x, y: c2y), transform: user)
    }
    private func sweep(_ start: Double, _ end: Double, _ ccw: Bool) -> Double {
        let full = 2 * Double.pi, d = end - start
        if ccw { return d <= -full ? -full : (d <= 0 ? d : d.truncatingRemainder(dividingBy: full) - full) }
        return d >= full ? full : (d >= 0 ? d : d.truncatingRemainder(dividingBy: full) + full)
    }
    public override func arc(_ x: Double, _ y: Double, _ r: Double, _ start: Double, _ end: Double, _ counterclockwise: Bool = false) {
        guard r >= 0 else { return }
        path.addRelativeArc(center: CGPoint(x: x, y: y), radius: r, startAngle: start, delta: sweep(start, end, counterclockwise), transform: user)
    }
    public override func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rotation: Double, _ start: Double, _ end: Double, _ counterclockwise: Bool = false) {
        guard rx > 0, ry > 0 else { return }
        let t = CGAffineTransform(translationX: x, y: y).rotated(by: rotation).scaledBy(x: rx, y: ry).concatenating(user)
        path.addRelativeArc(center: .zero, radius: 1, startAngle: start, delta: sweep(start, end, counterclockwise), transform: t)
    }
    public override func arcTo(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ r: Double) {
        if path.isEmpty { moveTo(x1, y1) }
        if r <= 0 { lineTo(x1, y1); return }
        path.addArc(tangent1End: CGPoint(x: x1, y: y1), tangent2End: CGPoint(x: x2, y: y2), radius: r, transform: user)
    }
    public override func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        moveTo(x, y); lineTo(x + w, y); lineTo(x + w, y + h); lineTo(x, y + h); closePath(); path.move(to: CGPoint(x: x, y: y), transform: user)
    }
    public override func roundRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) {
        let r = min(max(0, r), w / 2, h / 2)
        path.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil), transform: user)
    }

    public override func fill(_ rule: String = "nonzero") { paint(path, state.fillStyle, evenOdd: rule == "evenodd") }
    public override func stroke() { paint(strokedPath(path), state.strokeStyle, evenOdd: false) }
    public override func clip(_ rule: String = "nonzero") {
        add(path)
        if context.isPathEmpty { context.clip(to: .zero) } else { context.clip(using: rule == "evenodd" ? .evenOdd : .winding) }
    }
    public override func fillRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { paint(rectPath(x, y, w, h), state.fillStyle, evenOdd: false) }
    public override func strokeRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { paint(strokedPath(rectPath(x, y, w, h)), state.strokeStyle, evenOdd: false) }
    public override func clearRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { context.clear(CGRect(x: x, y: y, width: w, height: h)) }

    private func rectPath(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGPath {
        let p = CGMutablePath(); p.addRect(CGRect(x: x, y: y, width: w, height: h), transform: user); return p
    }
    /// Adds a path given in canvas pixels to the context, whatever the current transform is.
    private func add(_ p: CGPath) {
        context.beginPath(); context.concatenate(user.inverted()); context.addPath(p); context.concatenate(user)
    }
    /// The outline of a stroke with the current line settings, in canvas pixels.
    private func strokedPath(_ p: CGPath) -> CGPath {
        var toUser = user.inverted()
        guard let local = p.copy(using: &toUser) else { return p }
        let cap: CGLineCap = state.lineCap == "round" ? .round : state.lineCap == "square" ? .square : .butt
        let join: CGLineJoin = state.lineJoin == "round" ? .round : state.lineJoin == "bevel" ? .bevel : .miter
        var line: CGPath = local
        if !state.lineDash.isEmpty, state.lineDash.contains(where: { $0 > 0 }) {
            let dash = state.lineDash.count % 2 == 0 ? state.lineDash : state.lineDash + state.lineDash
            line = local.copy(dashingWithPhase: state.lineDashOffset, lengths: dash.map { CGFloat($0) })
        }
        var toCanvas = user
        return line.copy(strokingWithWidth: state.lineWidth, lineCap: cap, lineJoin: join, miterLimit: state.miterLimit).copy(using: &toCanvas) ?? p
    }

    // MARK: painting

    private static let unbounded: Set<String> = ["source-in", "source-out", "destination-in", "destination-atop", "copy"]
    private static let blend: [String: CGBlendMode] = [
        "source-over": .normal, "source-in": .sourceIn, "source-out": .sourceOut, "source-atop": .sourceAtop, "destination-over": .destinationOver,
        "destination-in": .destinationIn, "destination-out": .destinationOut, "destination-atop": .destinationAtop, "lighter": .plusLighter, "copy": .copy, "xor": .xor,
        "multiply": .multiply, "screen": .screen, "overlay": .overlay, "darken": .darken, "lighten": .lighten, "color-dodge": .colorDodge, "color-burn": .colorBurn,
        "hard-light": .hardLight, "soft-light": .softLight, "difference": .difference, "exclusion": .exclusion, "hue": .hue, "saturation": .saturation, "color": .color, "luminosity": .luminosity,
    ]
    private var hasShadow: Bool { (state.shadowBlur > 0 || state.shadowOffsetX != 0 || state.shadowOffsetY != 0) && CanvasColor.parse(state.shadowColor).alpha > 0 }

    /// Sets alpha, blending and shadow, runs `draw`, and puts the context back. `grouped` draws into a layer first, so that a shadow or an
    /// unbounded blend mode applies to the whole shape.
    private func painting(grouped: Bool, _ draw: () -> Void) {
        context.saveGState()
        context.setAlpha(state.globalAlpha)
        context.setBlendMode(Self.blend[state.globalCompositeOperation] ?? .normal)
        if hasShadow { context.setShadow(offset: CGSize(width: state.shadowOffsetX, height: -state.shadowOffsetY), blur: state.shadowBlur, color: CanvasColor.parse(state.shadowColor)) }
        let layer = grouped || Self.unbounded.contains(state.globalCompositeOperation)
        if layer { context.beginTransparencyLayer(auxiliaryInfo: nil) }
        draw()
        if layer { context.endTransparencyLayer() }
        context.restoreGState()
    }

    private func paint(_ p: CGPath, _ style: any CanvasPaint, evenOdd: Bool) {
        guard !p.isEmpty else { return }
        let rule: CGPathFillRule = evenOdd ? .evenOdd : .winding
        if let color = style as? String {
            painting(grouped: false) { context.setFillColor(CanvasColor.parse(color)); add(p); context.fillPath(using: rule) }
        } else {
            painting(grouped: hasShadow) { add(p); context.clip(using: rule); fillClip(style) }
        }
    }

    /// Fills the current clip with a gradient or pattern.
    private func fillClip(_ style: any CanvasPaint) {
        if let g = style as? CanvasGradient {
            guard !g.stops.isEmpty else { return }
            let stops = g.stops.enumerated().sorted { ($0.element.offset, $0.offset) < ($1.element.offset, $1.offset) }.map(\.element)
            guard let gradient = CGGradient(colorsSpace: Self.space, colors: stops.map { CanvasColor.parse($0.color) } as CFArray, locations: stops.map { CGFloat($0.offset) }) else { return }
            let options: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            switch g.shape {
            case let .linear(x0, y0, x1, y1):
                guard x0 != x1 || y0 != y1 else { return }
                context.drawLinearGradient(gradient, start: CGPoint(x: x0, y: y0), end: CGPoint(x: x1, y: y1), options: options)
            case let .radial(x0, y0, r0, x1, y1, r1):
                context.drawRadialGradient(gradient, startCenter: CGPoint(x: x0, y: y0), startRadius: r0, endCenter: CGPoint(x: x1, y: y1), endRadius: r1, options: options)
            }
        } else if let pattern = style as? CanvasPattern, let image = Self.cgImage(of: pattern.image) {
            let box = context.boundingBoxOfClipPath, w = CGFloat(image.width), h = CGFloat(image.height)
            var y = (box.minY / h).rounded(.down) * h
            while y < box.maxY {
                var x = (box.minX / w).rounded(.down) * w
                while x < box.maxX { drawUpright(image, CGRect(x: x, y: y, width: w, height: h)); x += w }
                y += h
            }
        }
    }

    // MARK: pictures

    private static func cgImage(of image: any CanvasImage) -> CGImage? { (image as? Picture)?.cgImage ?? (image as? CGCanvas)?.cgImage }
    private func drawUpright(_ image: CGImage, _ r: CGRect) {
        context.saveGState(); context.translateBy(x: r.minX, y: r.maxY); context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(x: 0, y: 0, width: r.width, height: r.height)); context.restoreGState()
    }
    public override func drawImage(_ image: any CanvasImage, _ sx: Double, _ sy: Double, _ sw: Double, _ sh: Double, _ dx: Double, _ dy: Double, _ dw: Double, _ dh: Double) {
        guard sw > 0, sh > 0, dw != 0, dh != 0, let picture = Self.cgImage(of: image) else { return }
        let whole = sx <= 0 && sy <= 0 && sx + sw >= image.pixelWidth && sy + sh >= image.pixelHeight
        let fx = dw / sw, fy = dh / sh
        let target = CGRect(x: dx - sx * fx, y: dy - sy * fy, width: image.pixelWidth * fx, height: image.pixelHeight * fy)
        painting(grouped: hasShadow && !whole) {
            context.interpolationQuality = state.imageSmoothingEnabled ? .high : .none
            if !whole { context.clip(to: CGRect(x: dx, y: dy, width: dw, height: dh)) }
            drawUpright(picture, target)
        }
    }

    // MARK: text

    private func line(_ text: String) -> (CTLine, CanvasFont.Metrics) {
        let font = CanvasFont.parse(state.font)
        var attributes: [CFString: Any] = [kCTFontAttributeName: font.ctFont, kCTForegroundColorFromContextAttributeName: true]
        let spacing = Double(state.letterSpacing.replacingOccurrences(of: "px", with: "")) ?? 0
        if spacing != 0 { attributes[kCTKernAttributeName] = spacing }
        let s = CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary)!
        return (CTLineCreateWithAttributedString(s), font.metrics)
    }
    public override func measureText(_ text: String) -> Double { CTLineGetTypographicBounds(line(text).0, nil, nil, nil) }

    private func drawText(_ text: String, _ x: Double, _ y: Double, _ maxWidth: Double?, stroke: Bool) {
        guard !text.isEmpty else { return }
        let (line, m) = line(text), width = CTLineGetTypographicBounds(line, nil, nil, nil)
        let squeeze = maxWidth.map { $0 > 0 && width > $0 ? $0 / width : 1 } ?? 1
        var ox = 0.0, oy = 0.0
        switch state.textAlign { case "center": ox = -width / 2; case "right", "end": ox = -width; default: break }
        switch state.textBaseline { case "middle": oy = (m.ascent - m.descent) / 2; case "top", "hanging": oy = m.ascent; case "bottom", "ideographic": oy = -m.descent; default: break }
        context.saveGState(); defer { context.restoreGState() }
        let before = user; defer { user = before }
        concat(CGAffineTransform(translationX: x, y: y)); if squeeze != 1 { concat(CGAffineTransform(scaleX: squeeze, y: 1)) }
        let style = stroke ? state.strokeStyle : state.fillStyle
        if !stroke, let color = style as? String {
            painting(grouped: false) {
                context.setFillColor(CanvasColor.parse(color))
                context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
                context.textPosition = CGPoint(x: ox, y: oy)
                CTLineDraw(line, context)
            }
            return
        }
        let outline = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let n = CTRunGetGlyphCount(run), font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: n), points = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs); CTRunGetPositions(run, CFRange(), &points)
            for i in 0..<n {
                guard let g = CTFontCreatePathForGlyph(font, glyphs[i], nil) else { continue }
                outline.addPath(g, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: ox + points[i].x, ty: oy + points[i].y).concatenating(user))
            }
        }
        paint(stroke ? strokedPath(outline) : outline, style, evenOdd: false)
    }
    public override func fillText(_ text: String, _ x: Double, _ y: Double, _ maxWidth: Double? = nil) { drawText(text, x, y, maxWidth, stroke: false) }
    public override func strokeText(_ text: String, _ x: Double, _ y: Double, _ maxWidth: Double? = nil) { drawText(text, x, y, maxWidth, stroke: true) }

    // MARK: pixels

    public override func getImageData(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> PixelData {
        var out = PixelData(width: max(0, w), height: max(0, h))
        guard let base = context.data?.assumingMemoryBound(to: UInt8.self) else { return out }
        let stride = context.bytesPerRow
        for row in max(0, y)..<max(max(0, y), min(height, y + h)) {
            for col in max(0, x)..<max(max(0, x), min(width, x + w)) {
                let s = row * stride + col * 4, d = ((row - y) * w + col - x) * 4, a = Int(base[s + 3])
                if a == 0 { continue }
                for c in 0..<3 { out.data[d + c] = a == 255 ? base[s + c] : UInt8(min(255, (Int(base[s + c]) * 255 + a / 2) / a)) }
                out.data[d + 3] = UInt8(a)
            }
        }
        return out
    }
    public override func putImageData(_ pixels: PixelData, _ x: Int, _ y: Int) {
        context.flush()
        guard let base = context.data?.assumingMemoryBound(to: UInt8.self) else { return }
        let stride = context.bytesPerRow
        for row in 0..<pixels.height where row + y >= 0 && row + y < height {
            for col in 0..<pixels.width where col + x >= 0 && col + x < width {
                let d = (row + y) * stride + (col + x) * 4, s = (row * pixels.width + col) * 4, a = Int(pixels.data[s + 3])
                for c in 0..<3 { base[d + c] = a == 255 ? pixels.data[s + c] : UInt8((Int(pixels.data[s + c]) * a + 127) / 255) }
                base[d + 3] = UInt8(a)
            }
        }
    }
}

/// Reads CSS colours: "#rgb", "#rrggbb", "#rrggbbaa", rgb(), rgba(), hsl() and the few names the drawings use.
public enum CanvasColor {
    nonisolated(unsafe) private static let cache = NSCache<NSString, CGColor>()
    private static let names = ["white": "#ffffff", "black": "#000000", "red": "#ff0000", "transparent": "#00000000", "gold": "#ffd700", "none": "#00000000"]
    public static func parse(_ text: String) -> CGColor {
        if let hit = cache.object(forKey: text as NSString) { return hit }
        let c = components(text), color = CGColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: c.3)
        cache.setObject(color, forKey: text as NSString)
        return color
    }
    static func components(_ raw: String) -> (Double, Double, Double, Double) {
        let s = names[raw] ?? raw.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") {
            var h = String(s.dropFirst()); if h.count <= 4 { h = h.map { "\($0)\($0)" }.joined() }
            guard let v = UInt64(h, radix: 16) else { return (0, 0, 0, 1) }
            func b(_ shift: UInt64) -> Double { Double(v >> shift & 255) / 255 }
            return h.count == 8 ? (b(24), b(16), b(8), b(0)) : (b(16), b(8), b(0), 1)
        }
        guard let open = s.firstIndex(of: "("), let close = s.lastIndex(of: ")") else { return (0, 0, 0, 1) }
        let parts = s[s.index(after: open)..<close].split { ", /".contains($0) }.map(String.init)
        func n(_ i: Int, _ percentOf: Double) -> Double {
            guard i < parts.count else { return percentOf == 1 ? 1 : 0 }
            return parts[i].hasSuffix("%") ? (Double(parts[i].dropLast()) ?? 0) / 100 * percentOf : (Double(parts[i].replacingOccurrences(of: "deg", with: "")) ?? 0)
        }
        let alpha = parts.count > 3 ? min(1, max(0, n(3, 1))) : 1
        if s.hasPrefix("hsl") {
            let h = (n(0, 360).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360), S = n(1, 1), l = n(2, 1), a = S * min(l, 1 - l)
            func f(_ k0: Double) -> Double { let k = (k0 + h / 30).truncatingRemainder(dividingBy: 12); return l - a * max(-1, min(k - 3, 9 - k, 1)) }
            return (f(0), f(8), f(4), alpha)
        }
        func c(_ i: Int) -> Double { min(1, max(0, n(i, 255) / 255)) }
        return (c(0), c(1), c(2), alpha)
    }
}

/// Reads a CSS font ("italic 700 24px 'Playfair Display', serif") and finds the bundled or system font for it.
struct CanvasFont {
    struct Metrics { var ascent: Double; var descent: Double }
    let ctFont: CTFont
    let metrics: Metrics
    nonisolated(unsafe) private static var cache: [String: CanvasFont] = [:]
    private static let lock = NSLock()

    static func parse(_ css: String) -> CanvasFont {
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[css] { return hit }
        var size = 10.0, weight = 400.0, italic = false, families: [String] = []
        if let px = css.range(of: "px") {
            for word in css[..<px.lowerBound].split(separator: " ") {
                if word == "italic" { italic = true } else if word == "bold" { weight = 700 } else if word == css[..<px.lowerBound].split(separator: " ").last { size = Double(word) ?? 10 } else if let w = Double(word) { weight = w }
            }
            families = css[px.upperBound...].split(separator: ",").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " '\"")) }
        }
        let installed = families.compactMap { font($0, size, weight, italic) }
        let first = installed.first ?? CTFontCreateUIFontForLanguage(.system, size, nil)!
        var rest = installed.dropFirst().map { CTFontCopyFontDescriptor($0) }
        rest.append(CTFontDescriptorCreateWithNameAndSize("AppleSDGothicNeo-Regular" as CFString, size))
        let cascade = CTFontDescriptorCreateWithAttributes([kCTFontCascadeListAttribute: rest] as CFDictionary)
        let f = CTFontCreateCopyWithAttributes(first, size, nil, cascade)
        let made = CanvasFont(ctFont: f, metrics: Metrics(ascent: CTFontGetAscent(f), descent: CTFontGetDescent(f)))
        if cache.count > 400 { cache.removeAll() }
        cache[css] = made
        return made
    }
    /// The font of a family with the nearest weight, or nil when the family is not there.
    private static func font(_ family: String, _ size: Double, _ weight: Double, _ italic: Bool) -> CTFont? {
        if family == "sans-serif" { return CTFontCreateUIFontForLanguage(.system, size, nil) }
        if family == "serif" { return CTFontCreateWithName("TimesNewRomanPSMT" as CFString, size, nil) }
        if family == "cursive" || family == "monospace" { return nil }
        let wanted = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: family] as CFDictionary)
        guard let all = CTFontDescriptorCreateMatchingFontDescriptors(wanted, NSSet(object: kCTFontFamilyNameAttribute)) as? [CTFontDescriptor], !all.isEmpty else { return nil }
        // CoreText weights run from -1 to 1: 400 is 0, 700 is 0.4.
        let target = weight <= 400 ? (weight - 400) / 400 * 0.6 : (weight - 400) / 300 * 0.4
        func score(_ d: CTFontDescriptor) -> Double {
            let t = CTFontDescriptorCopyAttribute(d, kCTFontTraitsAttribute) as? [CFString: Any] ?? [:]
            let w = t[kCTFontWeightTrait] as? Double ?? 0, slant = t[kCTFontSlantTrait] as? Double ?? 0
            return abs(w - target) + ((slant > 0.01) == italic ? 0 : 5)
        }
        guard let best = all.min(by: { score($0) < score($1) }) else { return nil }
        return CTFontCreateWithFontDescriptor(best, size, nil)
    }
}
#endif
