import Foundation

/// 엽서, 초대장, 감사 카드 (js/cards.js): the finished strip on a card with texts and decoration, 300 dots per inch.

/// What the drawing needs to know about a card. The texts are the final ones: the person's own or the ready-made ones.
public struct CardArt: Equatable, Sendable {
    public enum Kind: String, Sendable { case postcard, invite, thanks }
    public var kind: Kind
    /// id of the template
    public var id: String
    public var paper: String
    public var ink: String
    public var accent: String
    /// snow, hearts, stars, confetti, leaves, waves, knots, ribbon or dots
    public var motif: String
    /// title, line, to, from, message, when, where, memo
    public var texts: [String: String]
    /// The website cuts holes along the edge of the postage stamp, and they turn black in a JPEG. The app paints them in the paper colour;
    /// only the comparison with the website sets this to true.
    var cutsHoles = false

    public init(kind: Kind, id: String, paper: String, ink: String, accent: String, motif: String, texts: [String: String]) {
        self.kind = kind; self.id = id; self.paper = paper; self.ink = ink; self.accent = accent; self.motif = motif; self.texts = texts
    }
    func val(_ key: String) -> String { texts[key] ?? "" }
}

public enum Cards {
    public static let DPI = 300
    /// Size of one side in inches.
    public static func inches(_ kind: CardArt.Kind) -> (w: Double, h: Double) { kind == .postcard ? (6, 4) : (5, 7) }

    /// Draws one side (front, back, cover, inside) or one print sheet of a folded card (sheet-out, sheet-in: two sides next to each other).
    /// - Parameters:
    ///   - photo: the finished strip
    ///   - layout: the layout of the strip, for the first photo on the postage stamp
    ///   - scale: 1 for printing, less for a preview
    public static func render(_ page: String, _ t: CardArt, photo img: any CanvasImage, layout: StripLayout?, scale sc: Double = 1) -> Canvas2D {
        let size = inches(t.kind), W = jsRound(size.w * Double(DPI)), H = jsRound(size.h * Double(DPI))
        if page == "sheet-out" || page == "sheet-in" {
            let x = Engine.makeCanvas(Int(jsRound(W * 2 * sc)), Int(jsRound(H * sc)))
            x.scale(sc, sc)
            func panel(_ ox: Double, _ draw: () -> Void) {
                saved(x) {
                    x.translate(ox, 0)
                    x.beginPath()
                    x.rect(0, 0, W, H)
                    x.clip()
                    draw()
                }
            }
            if page == "sheet-out" {
                panel(0) { foldBack(x, W, H, t) }
                panel(W) { foldCover(x, W, H, t, img) }
            } else {
                panel(0) {
                    paperFill(x, W, H, t.paper)
                    motif(x, W, H, t, [Box(x: W * 0.12, y: H * 0.12, w: W * 0.76, h: H * 0.76)])
                }
                panel(W) { foldInside(x, W, H, t) }
            }
            // short marks at the fold
            x.setLineDash([W * 0.01, W * 0.012])
            x.strokeStyle = "rgba(0,0,0,.18)"
            x.lineWidth = W * 0.0015
            x.beginPath()
            x.moveTo(W, 0)
            x.lineTo(W, H * 0.03)
            x.moveTo(W, H * 0.97)
            x.lineTo(W, H)
            x.stroke()
            return x
        }
        let x = Engine.makeCanvas(Int(jsRound(W * sc)), Int(jsRound(H * sc)))
        x.scale(sc, sc)
        switch page {
        case "back": postBack(x, W, H, t, img, layout)
        case "cover": foldCover(x, W, H, t, img)
        case "inside": foldInside(x, W, H, t)
        default: postFront(x, W, H, t, img)
        }
        return x
    }

    // MARK: text

    static let FONT_UI = "'IBM Plex Sans KR', 'Apple SD Gothic Neo', 'Malgun Gothic', sans-serif"
    static let FONT_HAND = "'Jua', 'IBM Plex Sans KR', 'Apple SD Gothic Neo', sans-serif"
    static let FONT_DISP = "'Song Myung', 'IBM Plex Sans KR', serif"
    static let FONT_BRAND = "'Playfair Display', Georgia, serif"

    struct Box { var x: Double, y: Double, w: Double, h: Double }

    private static func isSpace(_ u: Unicode.Scalar) -> Bool { jsTrim(String(u)).isEmpty }
    private static func trimEnd(_ s: String) -> String {
        var scalars = s.unicodeScalars
        while let last = scalars.last, isSpace(last) { scalars.removeLast() }
        return String(scalars)
    }
    /// Words with the spaces behind them.
    private static func words(_ para: String) -> [String] {
        var out: [String] = [], word = String.UnicodeScalarView(), endsWithSpace = false
        for u in para.unicodeScalars {
            let space = isSpace(u)
            if !space && endsWithSpace {
                out.append(String(word))
                word = .init()
            }
            word.append(u)
            endsWithSpace = space
        }
        out.append(String(word))
        return out
    }
    /// Breaks a text into lines of at most `maxW`; a word longer than a line (often Korean without spaces) is broken between characters.
    static func wrap(_ x: Canvas2D, _ text: String, _ maxW: Double) -> [String] {
        var out: [String] = []
        for part in text.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = ""
            for word in words(String(part)) {
                if x.measureText(line + word) <= maxW {
                    line += word
                    continue
                }
                if !jsTrim(line).isEmpty {
                    out.append(trimEnd(line))
                    line = ""
                }
                for u in word.unicodeScalars {
                    if x.measureText(line + String(u)) > maxW && !line.isEmpty {
                        out.append(line)
                        line = ""
                    }
                    line.unicodeScalars.append(u)
                }
            }
            out.append(trimEnd(line))
        }
        return out
    }
    /// Writes a text into a box, smaller and smaller until it fits. Returns the size used and the height.
    @discardableResult
    static func textBox(_ x: Canvas2D, _ text: String, _ b: Box, size: Double, min smallest: Double, font: String, color: String,
                        align: String = "center", lh: Double = 1.45, valign: String = "top") -> (size: Double, height: Double) {
        var s = size, lines: [String]
        while true {
            x.font = "\(js(jsRound(s)))px \(font)"
            lines = wrap(x, text, b.w)
            if Double(lines.count) * s * lh <= b.h || s <= smallest { break }
            s *= 0.92
        }
        let maxLines = max(1, Int((b.h / (s * lh)).rounded(.down)))
        if lines.count > maxLines {
            lines = Array(lines[..<maxLines])
            var last = lines[maxLines - 1].unicodeScalars
            if !last.isEmpty { last.removeLast() }
            lines[maxLines - 1] = String(last) + "…"
        }
        x.fillStyle = color
        x.textAlign = align
        x.textBaseline = "top"
        let tot = Double(lines.count) * s * lh
        var y = valign == "middle" ? b.y + (b.h - tot) / 2 : valign == "bottom" ? b.y + b.h - tot : b.y
        let ax = align == "center" ? b.x + b.w / 2 : align == "right" ? b.x + b.w : b.x
        for line in lines {
            x.fillText(line, ax, y + s * (lh - 1) / 2)
            y += s * lh
        }
        return (s, tot)
    }

    // MARK: decoration

    static func paperFill(_ x: Canvas2D, _ W: Double, _ H: Double, _ col: String) {
        x.fillStyle = col
        x.fillRect(0, 0, W, H)
        let r = mulberry32(77)
        x.fillStyle = "rgba(90,70,40,.05)"
        var i = 0.0
        while i < W * H / 9000 {
            x.beginPath()
            let px = r() * W, py = r() * H
            x.arc(px, py, 0.6 + r() * 1.6, 0, 7)
            x.fill()
            i += 1
        }
    }
    static func heart(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ s: Double) {
        x.beginPath()
        x.moveTo(cx, cy + s * 0.35)
        x.bezierCurveTo(cx - s * 0.6, cy - s * 0.05, cx - s * 0.28, cy - s * 0.5, cx, cy - s * 0.18)
        x.bezierCurveTo(cx + s * 0.28, cy - s * 0.5, cx + s * 0.6, cy - s * 0.05, cx, cy + s * 0.35)
        x.fill()
    }
    static func starP(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ r: Double) {
        x.beginPath()
        for i in 0..<10 {
            let a = -Double.pi / 2 + Double(i) * .pi / 5, q = i % 2 != 0 ? r * 0.45 : r
            x.lineTo(cx + cos(a) * q, cy + sin(a) * q)
        }
        x.closePath()
        x.fill()
    }
    static func flake(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ r: Double) {
        saved(x) {
            x.translate(cx, cy)
            x.lineCap = "round"
            for _ in 0..<6 {
                x.rotate(.pi / 3)
                x.beginPath()
                x.moveTo(0, 0)
                x.lineTo(0, -r)
                x.moveTo(0, -r * 0.55)
                x.lineTo(r * 0.25, -r * 0.8)
                x.moveTo(0, -r * 0.55)
                x.lineTo(-r * 0.25, -r * 0.8)
                x.stroke()
            }
        }
    }
    static func leaf(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ s: Double, _ a: Double) {
        saved(x) {
            x.translate(cx, cy)
            x.rotate(a)
            x.beginPath()
            x.moveTo(0, 0)
            x.quadraticCurveTo(s * 0.5, -s * 0.35, s, 0)
            x.quadraticCurveTo(s * 0.5, s * 0.35, 0, 0)
            x.fill()
        }
    }
    /// Decoration along the edges. The boxes in `safe` (photo, texts) stay clear.
    static func motif(_ x: Canvas2D, _ W: Double, _ H: Double, _ t: CardArt, _ safe: [Box]) {
        let r = mulberry32(t.id.utf16.count * 131 + Int(W)), u = min(W, H)
        func isFree(_ px: Double, _ py: Double) -> Bool {
            let pad = u * 0.02
            return !safe.contains { px > $0.x - pad && px < $0.x + $0.w + pad && py > $0.y - pad && py < $0.y + $0.h + pad }
        }
        func nearEdge(_ length: Double) -> Double { r() < 0.5 ? r() * length * 0.09 : length - r() * length * 0.09 }
        func edgePts(_ n: Int) -> [(Double, Double)] {
            var pts: [(Double, Double)] = [], tries = 0
            while pts.count < n && tries < n * 30 {
                tries += 1
                let e = r() < 0.5
                let px = e ? r() * W : nearEdge(W)
                let py = e ? nearEdge(H) : r() * H
                if isFree(px, py) { pts.append((px, py)) }
            }
            return pts
        }
        x.save()
        defer { x.restore() }
        switch t.motif {
        case "snow":
            x.strokeStyle = rgba(t.accent, 0.55)
            x.lineWidth = u * 0.004
            for (a, b) in edgePts(26) { flake(x, a, b, u * (0.012 + r() * 0.02)) }
        case "hearts":
            x.fillStyle = rgba(t.accent, 0.5)
            for (a, b) in edgePts(24) { heart(x, a, b, u * (0.02 + r() * 0.025)) }
        case "stars":
            x.fillStyle = rgba(t.accent, 0.7)
            for (a, b) in edgePts(22) { starP(x, a, b, u * (0.008 + r() * 0.016)) }
        case "confetti":
            let cols = [t.accent, t.ink, "#f2c14e", "#5aa7d6"]
            for (i, (a, b)) in edgePts(40).enumerated() {
                x.fillStyle = rgba(cols[i % 4], 0.7)
                saved(x) {
                    x.translate(a, b)
                    x.rotate(r() * 3)
                    x.fillRect(-u * 0.007, -u * 0.003, u * 0.014, u * 0.006)
                }
            }
        case "leaves":
            x.fillStyle = rgba(t.accent, 0.45)
            for (a, b) in edgePts(22) {
                let s = u * (0.03 + r() * 0.02)
                leaf(x, a, b, s, r() * 6.3)
            }
        case "waves":
            x.strokeStyle = rgba(t.accent, 0.45)
            x.lineWidth = u * 0.005
            for k in 0..<3 {
                let y = H - u * (0.025 + Double(k) * 0.018)
                x.beginPath()
                var px = 0.0
                while px <= W {
                    x.lineTo(px, y + sin(px / (u * 0.04) + Double(k)) * u * 0.006)
                    px += u * 0.01
                }
                x.stroke()
            }
        case "knots":
            x.strokeStyle = rgba(t.ink, 0.35)
            x.lineWidth = u * 0.004
            let m = u * 0.035
            x.strokeRect(m, m, W - 2 * m, H - 2 * m)
            x.strokeRect(m * 1.35, m * 1.35, W - 2.7 * m, H - 2.7 * m)
            x.fillStyle = rgba(t.ink, 0.55)
            for (a, b) in [(m, m), (W - m, m), (m, H - m), (W - m, H - m)] {
                saved(x) {
                    x.translate(a, b)
                    x.rotate(.pi / 4)
                    x.fillRect(-m * 0.35, -m * 0.35, m * 0.7, m * 0.7)
                }
            }
        case "ribbon":
            x.fillStyle = rgba(t.accent, 0.8)
            x.fillRect(0, H * 0.06, W, u * 0.012)
            x.fillRect(0, H * 0.94 - u * 0.012, W, u * 0.012)
        default:
            x.fillStyle = rgba(t.accent, 0.35)
            for (a, b) in edgePts(36) {
                x.beginPath()
                x.arc(a, b, u * (0.004 + r() * 0.008), 0, 7)
                x.fill()
            }
        }
    }
    /// The photo as big as fits into the box, with a soft shadow. Returns where it is.
    static func placePhoto(_ x: Canvas2D, _ img: any CanvasImage, _ box: Box, top: Bool = false) -> Box {
        let s = min(box.w / img.pixelWidth, box.h / img.pixelHeight), w = img.pixelWidth * s, h = img.pixelHeight * s
        let px = box.x + (box.w - w) / 2, py = box.y + (top ? 0 : (box.h - h) / 2)
        saved(x) {
            x.shadowColor = "rgba(40,25,5,.28)"
            x.shadowBlur = min(w, h) * 0.04
            x.shadowOffsetY = min(w, h) * 0.012
            x.drawImage(img, px, py, w, h)
        }
        return Box(x: px, y: py, w: w, h: h)
    }
    static func brandMark(_ x: Canvas2D, _ cx: Double, _ y: Double, _ size: Double, _ col: String) {
        saved(x) {
            x.fillStyle = col
            x.textAlign = "center"
            x.textBaseline = "alphabetic"
            x.globalAlpha = 0.55
            x.font = "italic 700 \(js(jsRound(size)))px \(FONT_BRAND)"
            x.fillText("Moment Cut", cx, y)
        }
    }

    // MARK: sides

    static func postFront(_ x: Canvas2D, _ W: Double, _ H: Double, _ t: CardArt, _ img: any CanvasImage) {
        paperFill(x, W, H, t.paper)
        let m = W * 0.05, a = img.pixelWidth / img.pixelHeight
        var pb: Box, tb: Box
        if a < 1.4 {   // strip or square: photo on the left, words on the right
            let ph = H - 2 * m
            pb = placePhoto(x, img, Box(x: m, y: m, w: min(ph * a, W * 0.56), h: ph))
            tb = Box(x: pb.x + pb.w + m, y: m * 1.4, w: W - (pb.x + pb.w + m) - m, h: H - 2.8 * m)
        } else {       // wide: photo on top, words below
            pb = placePhoto(x, img, Box(x: m, y: m, w: W - 2 * m, h: H * 0.62), top: true)
            tb = Box(x: m, y: pb.y + pb.h + m * 0.6, w: W - 2 * m, h: H - (pb.y + pb.h + m * 0.6) - m)
        }
        motif(x, W, H, t, [pb, tb])
        let line = t.val("line")
        var upper = tb
        upper.h = tb.h * 0.6
        let r1 = textBox(x, t.val("title"), upper, size: H * 0.1, min: H * 0.04, font: FONT_DISP, color: t.ink, lh: 1.25, valign: line.isEmpty ? "middle" : "bottom")
        if !line.isEmpty {
            let lower = Box(x: tb.x, y: tb.y + tb.h * 0.6 + H * 0.02, w: tb.w, h: tb.h * 0.4 - H * 0.02)
            textBox(x, line, lower, size: min(H * 0.045, r1.size * 0.55), min: H * 0.025, font: FONT_HAND, color: rgba(t.ink, 0.8))
        }
        brandMark(x, tb.x + tb.w / 2, H - m * 0.6, H * 0.028, t.ink)
    }

    /// A small postage stamp made of the first photo, with perforated edges.
    static func miniStamp(_ x: Canvas2D, _ img: any CanvasImage, _ bx: Double, _ by: Double, _ bw: Double, _ bh: Double, _ t: CardArt, _ L: StripLayout?) {
        x.save()
        defer { x.restore() }
        x.fillStyle = "#ffffff"
        x.shadowColor = "rgba(0,0,0,.18)"
        x.shadowBlur = bw * 0.04
        x.fillRect(bx, by, bw, bh)
        x.shadowBlur = 0
        let hole = bw * 0.035
        if t.cutsHoles {
            x.globalCompositeOperation = "destination-out"
        } else {
            x.shadowColor = "rgba(0,0,0,0)"
            x.fillStyle = t.paper
        }
        var px = bx
        while px <= bx + bw + 0.1 {
            x.beginPath()
            x.arc(px, by, hole, 0, 7)
            x.arc(px, by + bh, hole, 0, 7)
            x.fill()
            px += hole * 2.6
        }
        var py = by
        while py <= by + bh + 0.1 {
            x.beginPath()
            x.arc(bx, py, hole, 0, 7)
            x.arc(bx + bw, py, hole, 0, 7)
            x.fill()
            py += hole * 2.6
        }
        x.globalCompositeOperation = "source-over"
        let ix = bx + bw * 0.1, iy = by + bh * 0.1, iw = bw * 0.8, ih = bh * 0.68
        var sx = 0.0, sy = 0.0, sw = img.pixelWidth, sh = img.pixelHeight
        if let L, let slot = L.slots.first {
            let sc = img.pixelWidth / L.W
            sx = slot.x * sc
            sy = slot.y * sc
            sw = slot.w * sc
            sh = slot.h * sc
        }
        let k = max(iw / sw, ih / sh), cw = iw / k, ch = ih / k
        x.drawImage(img, sx + (sw - cw) / 2, sy + (sh - ch) / 2, cw, ch, ix, iy, iw, ih)
        x.fillStyle = t.ink
        x.textAlign = "center"
        x.textBaseline = "middle"
        x.font = "700 \(js(jsRound(bh * 0.1)))px \(FONT_UI)"
        x.fillText("MOMENT CUT", bx + bw / 2, by + bh * 0.89)
    }

    static func postBack(_ x: Canvas2D, _ W: Double, _ H: Double, _ t: CardArt, _ img: any CanvasImage, _ L: StripLayout?) {
        paperFill(x, W, H, t.paper)
        let m = W * 0.05, mid = W * 0.56
        x.fillStyle = t.ink
        x.textAlign = "left"
        x.textBaseline = "alphabetic"
        x.font = "italic 700 \(js(jsRound(H * 0.065)))px \(FONT_BRAND)"
        x.fillText("Post Card", m, m + H * 0.05)
        x.strokeStyle = rgba(t.ink, 0.35)
        x.lineWidth = W * 0.0018
        x.beginPath()
        x.moveTo(mid, m * 1.6)
        x.lineTo(mid, H - m * 1.2)
        x.stroke()
        // message on the left
        textBox(x, t.val("message"), Box(x: m, y: m + H * 0.11, w: mid - 2 * m, h: H * 0.6), size: H * 0.05, min: H * 0.026,
                font: FONT_HAND, color: t.ink, align: "left", lh: 1.6)
        let from = t.val("from")
        if !from.isEmpty {
            x.font = "\(js(jsRound(H * 0.042)))px \(FONT_HAND)"
            x.fillStyle = t.ink
            x.textAlign = "right"
            x.textBaseline = "alphabetic"
            x.fillText("From. " + from, mid - m, H - m * 1.4)
        }
        // stamp and address on the right
        let sw = W * 0.14, sh = sw * 1.2
        miniStamp(x, img, W - m - sw, m, sw, sh, t, L)
        let ly0 = H * 0.5, gap = H * 0.11
        for i in 0..<4 {
            x.beginPath()
            x.moveTo(mid + m, ly0 + Double(i) * gap)
            x.lineTo(W - m, ly0 + Double(i) * gap)
            x.stroke()
        }
        x.font = "\(js(jsRound(H * 0.045)))px \(FONT_HAND)"
        x.fillStyle = t.ink
        x.textAlign = "left"
        x.textBaseline = "alphabetic"
        x.fillText("To. " + t.val("to"), mid + m, ly0 - H * 0.02)
        motif(x, W, H, t, [Box(x: m * 0.5, y: m * 0.5, w: W - m, h: H - m)])
        brandMark(x, W - m - sw / 2, H - m * 0.6, H * 0.026, t.ink)
    }

    static func foldCover(_ x: Canvas2D, _ W: Double, _ H: Double, _ t: CardArt, _ img: any CanvasImage) {
        paperFill(x, W, H, t.paper)
        let m = W * 0.08
        let pb = placePhoto(x, img, Box(x: m, y: m, w: W - 2 * m, h: H * 0.6))
        let top = pb.y + pb.h + H * 0.035
        let tb = Box(x: m, y: top, w: W - 2 * m, h: H - top - m * 1.2)
        motif(x, W, H, t, [pb, tb])
        let to = t.val("to")
        let sub = t.kind == .thanks ? (to.isEmpty ? "" : "To. " + to) : t.val("line")
        textBox(x, t.val("title"), Box(x: tb.x, y: tb.y, w: tb.w, h: tb.h * (sub.isEmpty ? 1 : 0.6)), size: W * 0.09, min: W * 0.04,
                font: FONT_DISP, color: t.ink, lh: 1.25, valign: "middle")
        if !sub.isEmpty {
            textBox(x, sub, Box(x: tb.x, y: tb.y + tb.h * 0.62, w: tb.w, h: tb.h * 0.38), size: W * 0.045, min: W * 0.026, font: FONT_HAND, color: rgba(t.ink, 0.82))
        }
    }

    static func foldInside(_ x: Canvas2D, _ W: Double, _ H: Double, _ t: CardArt) {
        paperFill(x, W, H, t.paper)
        let m = W * 0.1
        motif(x, W, H, t, [Box(x: m * 0.6, y: m * 0.6, w: W - m * 1.2, h: H - m * 1.2)])
        var y = m * 1.2
        x.textAlign = "center"
        x.textBaseline = "top"
        if t.kind == .thanks {
            let to = t.val("to")
            if !to.isEmpty {
                x.font = "\(js(jsRound(W * 0.05)))px \(FONT_HAND)"
                x.fillStyle = t.ink
                x.textAlign = "left"
                x.fillText("To. " + to, m, y)
                y += W * 0.1
            }
            textBox(x, t.val("message"), Box(x: m, y: y, w: W - 2 * m, h: H * 0.62), size: W * 0.06, min: W * 0.03,
                    font: FONT_HAND, color: t.ink, align: "left", lh: 1.7, valign: "middle")
        } else {
            x.font = "\(js(jsRound(W * 0.07)))px \(FONT_DISP)"
            x.fillStyle = t.ink
            let title = t.val("title")
            x.fillText(title.isEmpty ? Engine.translate("초대합니다") : title, W / 2, y)
            y += W * 0.13
            let r = textBox(x, t.val("message"), Box(x: m, y: y, w: W - 2 * m, h: H * 0.24), size: W * 0.056, min: W * 0.028,
                            font: FONT_HAND, color: t.ink, lh: 1.6, valign: "middle")
            y += max(r.height, H * 0.12) + H * 0.05
            x.strokeStyle = rgba(t.accent, 0.8)
            x.lineWidth = W * 0.004
            x.beginPath()
            x.moveTo(W * 0.4, y)
            x.lineTo(W * 0.6, y)
            x.stroke()
            y += H * 0.04
            for (key, label) in [("when", "언제"), ("where", "어디서"), ("memo", "메모")] where !t.val(key).isEmpty {
                x.textAlign = "center"
                x.textBaseline = "top"
                x.font = "700 \(js(jsRound(W * 0.036)))px \(FONT_UI)"
                x.fillStyle = t.accent
                x.fillText(Engine.translate(label), W / 2, y)
                y += W * 0.06
                let used = textBox(x, t.val(key), Box(x: m, y: y, w: W - 2 * m, h: H * 0.11), size: W * 0.056, min: W * 0.028, font: FONT_UI, color: t.ink, lh: 1.4)
                y += used.height + H * 0.05
            }
        }
        let from = t.val("from")
        if !from.isEmpty {
            x.font = "\(js(jsRound(W * 0.05)))px \(FONT_HAND)"
            x.fillStyle = t.ink
            x.textAlign = "right"
            x.textBaseline = "alphabetic"
            x.fillText("From. " + from, W - m, H - m)
        }
    }

    static func foldBack(_ x: Canvas2D, _ W: Double, _ H: Double, _ t: CardArt) {
        paperFill(x, W, H, t.paper)
        brandMark(x, W / 2, H * 0.9, W * 0.05, t.ink)
        saved(x) {
            x.fillStyle = rgba(t.ink, 0.45)
            x.textAlign = "center"
            x.font = "\(js(jsRound(W * 0.025)))px \(FONT_UI)"
            x.fillText(Engine.translate("우리만의 네컷"), W / 2, H * 0.93)
        }
    }

    // MARK: PDF

    /// A PDF with one JPEG per page. The page size follows from the pixels at 300 dots per inch.
    public static func buildPDF(_ images: [(jpeg: Data, w: Int, h: Int)]) -> Data {
        var out = Data(), offsets: [Int] = []
        func push(_ s: String) { out.append(contentsOf: s.utf8) }
        func object(_ body: () -> Void) {
            offsets.append(out.count)
            push("\(offsets.count) 0 obj\n")
            body()
            push("\nendobj\n")
        }
        push("%PDF-1.4\n%MCUT\n")
        let kids = images.indices.map { "\(3 + $0 * 3) 0 R" }.joined(separator: " ")
        object { push("<< /Type /Catalog /Pages 2 0 R >>") }
        object { push("<< /Type /Pages /Kids [\(kids)] /Count \(images.count) >>") }
        for (i, im) in images.enumerated() {
            let p = 3 + i * 3
            let pw = toFixed(Double(im.w) / Double(DPI) * 72, 2), ph = toFixed(Double(im.h) / Double(DPI) * 72, 2)
            object {
                push("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(pw) \(ph)] /Resources << /XObject << /Im\(i) \(p + 2) 0 R >> >> /Contents \(p + 1) 0 R >>")
            }
            let contents = "q \(pw) 0 0 \(ph) 0 0 cm /Im\(i) Do Q"
            object { push("<< /Length \(contents.utf8.count) >>\nstream\n\(contents)\nendstream") }
            object {
                push("<< /Type /XObject /Subtype /Image /Width \(im.w) /Height \(im.h) /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length \(im.jpeg.count) >>\nstream\n")
                out.append(im.jpeg)
                push("\nendstream")
            }
        }
        let xref = out.count
        push("xref\n0 \(offsets.count + 1)\n0000000000 65535 f \n")
        for o in offsets { push(String(format: "%010d", o) + " 00000 n \n") }
        push("trailer\n<< /Size \(offsets.count + 1) /Root 1 0 R >>\nstartxref\n\(xref)\n%%EOF\n")
        return out
    }
}
