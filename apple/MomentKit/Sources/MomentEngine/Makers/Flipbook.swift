import Foundation

/// 플립북 (js/flipbook.js): the photos, or all small pictures of 움직이는 네컷, as a paper flipbook whose pages curl.
/// It becomes a video (720 pixels, 30 pictures a second) or a GIF.
public enum Flipbook {
    /// Most pages made of moving pictures.
    public static let MAXP = 64
    public static let gifLimit = 5 * 1024 * 1024
    /// Seconds a page stays or turns.
    enum FL { static let coverHold = 0.9, coverFlip = 0.7, riffle = 0.1, stillHold = 0.32, stillFlip = 0.36, endHold = 1.8 }

    /// Pictures on the pages.
    public struct Pages {
        public var isMotion: Bool
        public var list: [any CanvasImage]
        /// All photos of the series, with the filter of the frame.
        public init(shots: [any CanvasImage], _ cfg: FrameConfig) {
            isMotion = false
            list = shots.map { filtered($0, cfg.filter) }
        }
        /// The moving pictures of the chosen photos, evenly thinned out to 64.
        public init(clips: [MotionClip<PixelData>], _ cfg: FrameConfig) {
            isMotion = true
            let p = filterParams(cfg.filter)
            list = Flipbook.thinned(clips.flatMap(\.frames)).map { frame in
                var pixels = frame
                if let p { applyFilter(p, &pixels) }
                let c = Engine.makeCanvas(pixels.width, pixels.height)
                c.putImageData(pixels, 0, 0)
                return c
            }
        }
        init(isMotion: Bool, list: [any CanvasImage]) { self.isMotion = isMotion; self.list = list }
    }
    static func thinned<T>(_ all: [T]) -> [T] {
        let step = all.count > MAXP ? Double(all.count) / Double(MAXP) : 1
        var out: [T] = [], i = 0.0
        while i < Double(all.count) && out.count < MAXP {
            out.append(all[Int(i)])
            i += step
        }
        return out
    }

    // MARK: colours

    struct Palette {
        var top: String, bottom: String
        var accent: RGB, base: RGB
        var cover: String, title: String, msg: String
    }
    static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB { a.indices.map { jsRound(a[$0] + (b[$0] - a[$0]) * t) } }
    static func rgb(_ a: RGB) -> String { "rgb(\(js(a[0])),\(js(a[1])),\(js(a[2])))" }
    /// Colours of the book and the table; `page` are the colours of the screen behind the strip.
    static func palette(_ cfg: FrameConfig, _ page: PageColors?) -> Palette {
        let fx = cfg.bg == "studio" ? cfg.bgFx : nil
        let accent = hexRgb(cfg.titleColor) ?? [242, 193, 78]
        let base = hexRgb(fx?.c1) ?? hexRgb(cfg.bgColor) ?? [42, 77, 122]
        let title = jsTrim(cfg.titleText)
        return Palette(top: page?.top ?? rgb(mix(base, [10, 14, 40], 0.55)), bottom: page?.bottom ?? rgb(mix(base, [6, 8, 24], 0.78)),
                       accent: accent, base: base, cover: rgb(mix(base, [255, 255, 255], 0.06)),
                       title: title.isEmpty ? "Moment Cut" : title, msg: jsTrim(cfg.message))
    }

    // MARK: paper

    static let paperSide = 256
    /// The grain of the paper; `r` goes on with the fibres afterwards.
    static func paperGrain(_ r: Rand) -> PixelData {
        var im = PixelData(width: paperSide, height: paperSide)
        let ground = [246.0, 240, 226]
        func byte(_ v: Double) -> UInt8 { UInt8(clamp(v.rounded(.toNearestOrEven), 0, 255)) }
        for i in stride(from: 0, to: im.data.count, by: 4) {
            let n = (r() - 0.5) * 14
            im.data[i] = byte(ground[0] + n)
            im.data[i + 1] = byte(ground[1] + n)
            im.data[i + 2] = byte(ground[2] + n * 0.8)
            im.data[i + 3] = 255
        }
        return im
    }
    static func paper() -> Canvas2D {
        let S = Double(paperSide)
        let x = Engine.makeCanvas(paperSide, paperSide)
        let r = mulberry32(1229)
        x.fillStyle = "#f6f0e2"
        x.fillRect(0, 0, S, S)
        x.putImageData(paperGrain(r), 0, 0)
        x.globalAlpha = 0.09
        x.strokeStyle = "#8b7a5a"
        x.lineWidth = 0.6
        for _ in 0..<70 {   // fibres
            let px = r() * S, py = r() * S, a = r() * .pi * 2, l = 4 + r() * 14
            x.beginPath()
            x.moveTo(px, py)
            x.quadraticCurveTo(px + cos(a) * l * 0.5 + r() * 3, py + sin(a) * l * 0.5, px + cos(a) * l, py + sin(a) * l)
            x.stroke()
        }
        x.globalAlpha = 0.12
        x.fillStyle = "#6b5a3e"
        for _ in 0..<40 {
            x.beginPath()
            let px = r() * S, py = r() * S
            x.arc(px, py, 0.4 + r() * 0.8, 0, 7)
            x.fill()
        }
        return x
    }
    static func fillPaper(_ x: Canvas2D, _ paper: Canvas2D, _ w: Double, _ h: Double) {
        x.fillStyle = x.createPattern(paper, "repeat")
        x.fillRect(0, 0, w, h)
    }

    // MARK: pages

    static func coverPage(_ PW: Double, _ PH: Double, _ pal: Palette, _ paper: Canvas2D) -> Canvas2D {
        let x = Engine.makeCanvas(Int(PW), Int(PH))
        x.fillStyle = pal.cover
        x.fillRect(0, 0, PW, PH)
        x.globalAlpha = 0.18
        fillPaper(x, paper, PW, PH)
        let k = PW / 600
        x.strokeStyle = rgb(pal.accent)
        x.globalAlpha = 0.75
        x.lineWidth = 3 * k
        x.strokeRect(26 * k, 26 * k, PW - 52 * k, PH - 52 * k)
        x.lineWidth = 1 * k
        x.strokeRect(36 * k, 36 * k, PW - 72 * k, PH - 72 * k)
        x.globalAlpha = 1
        x.textAlign = "center"
        x.textBaseline = "middle"
        x.fillStyle = rgb(pal.accent)
        x.font = "italic 700 \(js(jsRound(22 * k)))px 'Playfair Display', Georgia, serif"
        x.fillText("Moment Cut", PW / 2, PH * 0.24)
        var fs = 58 * k
        func titleFont() { x.font = "\(js(jsRound(fs)))px 'Jua', 'IBM Plex Sans KR', sans-serif" }
        titleFont()
        while x.measureText(pal.title) > PW * 0.8 && fs > 18 {
            fs *= 0.92
            titleFont()
        }
        x.fillStyle = "#ffffff"
        x.fillText(pal.title, PW / 2, PH * 0.5)
        x.font = "\(js(jsRound(18 * k)))px 'IBM Plex Sans KR', sans-serif"
        x.globalAlpha = 0.85
        let d = Engine.calendar.dateComponents([.year, .month, .day], from: Engine.now())
        let date = "\(d.year!). \(d.month!). \(d.day!)."
        x.fillText((pal.msg.isEmpty ? "" : pal.msg + "  ·  ") + date, PW / 2, PH * 0.66)
        x.font = "\(js(jsRound(15 * k)))px 'IBM Plex Sans KR', sans-serif"
        x.globalAlpha = 0.7
        x.fillText(Engine.translate("넘겨 보세요 →"), PW / 2, PH * 0.82)
        x.globalAlpha = 1
        return x
    }

    static func photoPage(_ PW: Double, _ PH: Double, _ img: any CanvasImage, _ n: Int, _ total: Int, _ paper: Canvas2D) -> Canvas2D {
        let x = Engine.makeCanvas(Int(PW), Int(PH))
        fillPaper(x, paper, PW, PH)
        let m = PW * 0.07, bw = PW - m * 1.6 - m * 0.2, bh = PH - m * 2.2
        var w = bw, h = w * 3 / 4
        if h > bh {
            h = bh
            w = h * 4 / 3
        }
        let px = (PW - w) / 2 + m * 0.2, py = m * 0.8
        saved(x) {
            x.shadowColor = "rgba(60,40,10,.25)"
            x.shadowBlur = 6
            x.shadowOffsetY = 2
            x.fillStyle = "#fff"
            x.fillRect(px - 3, py - 3, w + 6, h + 6)
        }
        let iw = img.pixelWidth, ih = img.pixelHeight
        var sw = iw, sh = iw * h / w
        if sh > ih {
            sh = ih
            sw = ih * w / h
        }
        x.drawImage(img, (iw - sw) / 2, (ih - sh) / 2, sw, sh, px, py, w, h)
        x.fillStyle = "rgba(70,55,30,.55)"
        x.textAlign = "right"
        x.textBaseline = "alphabetic"
        x.font = "\(js(jsRound(PW * 0.032)))px 'Jua', 'IBM Plex Sans KR', sans-serif"
        x.fillText("\(n) / \(total)", PW - m * 0.8, PH - m * 0.45)
        return x
    }

    static func finalPage(_ PW: Double, _ PH: Double, _ fin: any CanvasImage, _ paper: Canvas2D) -> Canvas2D {
        let x = Engine.makeCanvas(Int(PW), Int(PH))
        fillPaper(x, paper, PW, PH)
        let m = PW * 0.06, s = min((PW - 2 * m) / fin.pixelWidth, (PH - 2 * m) / fin.pixelHeight)
        let w = fin.pixelWidth * s, h = fin.pixelHeight * s
        saved(x) {
            x.shadowColor = "rgba(40,25,5,.32)"
            x.shadowBlur = 10
            x.shadowOffsetY = 3
            x.drawImage(fin, (PW - w) / 2, (PH - h) / 2, w, h)
        }
        return x
    }

    // MARK: files

    /// The GIF. Takes a few seconds, so call it away from the main thread. `progress` answers false to stop. nil with fewer than two pages.
    public static func makeGif(_ pages: Pages, _ cfg: FrameConfig, final: (any CanvasImage)?, page: PageColors? = nil, limit: Int = gifLimit,
                               progress: (Double, Int) -> Bool = { _, _ in true }) -> Data? {
        guard pages.list.count >= 2 else { return nil }
        return makeGif(limit: limit, progress: progress) { size in
            let scene = FlipbookScene(size, pages, cfg, final: final, page: page, strips: 12)!
            let x = Engine.makeCanvas(size, size)
            return (scene.duration, { t in
                scene.draw(x, t)
                return allPixels(x)
            })
        }
    }
    static func makeGif(limit: Int, progress: (Double, Int) -> Bool, zoom: Double = 1, scene: (Int) -> (duration: Double, pixels: (Double) -> [UInt8])) -> Data? {
        var size = 360, fps = 12.0, tolerance = 10.0
        return fittingGif(limit: limit, checkAfter: 10, progress: progress) { _ in
            defer {
                size = Int(jsRound(Double(size) * 0.8))
                fps = max(8, fps - 2)
                tolerance += 6
            }
            let side = Int(jsRound(Double(size) * zoom)), now = scene(side), rate = fps
            let n = Int((now.duration * rate).rounded(.up))
            func frame(_ j: Int) -> [UInt8] { now.pixels(min(now.duration - 0.001, Double(j) / rate)) }
            return GifTry(width: side, height: side, count: n, delay: jsRound(1000 / rate), tolerance: tolerance,
                          samples: { [frame(0), frame(Int(Double(n) * 0.4)), frame(n - 1)] }, frame: frame)
        }
    }
    public static let videoSide = 720, videoFPS = 30
}

/// The book on its table at any moment.
public final class FlipbookScene {
    public let side: Int
    /// Length in seconds.
    public let duration: Double
    public var count: Int { tex.count }
    private let tex: [Canvas2D]
    private let pal: Flipbook.Palette
    private let events: [(t: Double, d: Double, page: Int, flip: Bool)]
    private let W: Double, H: Double, PW: Double, PH: Double, ox: Double, oy: Double
    private let NS: Int

    /// `final` is the finished strip for the last page. nil with fewer than two pages.
    public init?(_ side: Int, _ pages: Flipbook.Pages, _ cfg: FrameConfig, final: (any CanvasImage)?, page: PageColors? = nil, strips: Int = 18) {
        guard pages.list.count >= 2 else { return nil }
        self.side = side
        NS = strips
        pal = Flipbook.palette(cfg, page)
        W = Double(side)
        H = W
        PW = jsRound(W * 0.8)
        PH = jsRound(PW * 0.82)
        ox = jsRound((W - PW) / 2 + W * 0.015)
        oy = jsRound((H - PH) / 2 + H * 0.02)
        let paper = Flipbook.paper(), total = pages.list.count
        var tex = [Flipbook.coverPage(PW, PH, pal, paper)]
        for (i, img) in pages.list.enumerated() { tex.append(Flipbook.photoPage(PW, PH, img, i + 1, total, paper)) }
        if let final { tex.append(Flipbook.finalPage(PW, PH, final, paper)) }
        self.tex = tex
        (events, duration) = Self.timeline(tex.count, isMotion: pages.isMotion)
    }

    static func timeline(_ count: Int, isMotion: Bool) -> ([(t: Double, d: Double, page: Int, flip: Bool)], Double) {
        typealias FL = Flipbook.FL
        var ev = [(t: 0.0, d: FL.coverHold, page: 0, flip: false)]
        var T = FL.coverHold
        for i in 0..<(count - 1) {
            let turn = i == 0 ? FL.coverFlip : isMotion ? FL.riffle : FL.stillFlip
            ev.append((T, turn, i, true))
            T += turn
            let hold = i == count - 2 ? FL.endHold : isMotion ? 0 : FL.stillHold
            if hold > 0 {
                ev.append((T, hold, i + 1, false))
                T += hold
            }
        }
        return (ev, T)
    }

    private func at(_ time: Double) -> (page: Int, p: Double) {
        let t = jsMod(jsMod(time, duration) + duration, duration)
        let e = events.first { t < $0.t + $0.d } ?? events[events.count - 1]
        return e.flip ? (e.page, max(0, min(1, (t - e.t) / e.d))) : (e.page, 0)
    }

    /// The page that lies open at this moment: 0 is the cover, `count - 1` the finished strip.
    public func page(at time: Double) -> Int { let s = at(time); return min(count - 1, s.p > 0.5 ? s.page + 1 : s.page) }

    /// Page edges under the current page (right, bottom) or under the turned pages (left).
    private func stack(_ x: Canvas2D, _ n: Int, right: Bool) {
        let lines = min(10, Int((Double(n) / 4).rounded(.up)))
        for i in stride(from: lines, through: 1, by: -1) {
            let d = Double(i) * 1.6 * (W / 720)
            x.fillStyle = i % 2 != 0 ? "#e9e1cf" : "#d9cfb8"
            if right { x.fillRect(ox + d, oy + d, PW, PH) } else { x.fillRect(ox - d * 0.6, oy + d, 6, PH) }
        }
    }

    private typealias Point = (x: Double, y: Double)

    /// Draws the triangle s0 s1 s2 of a picture onto the triangle d0 d1 d2.
    private func tri(_ x: Canvas2D, _ img: Canvas2D, _ s: (Point, Point, Point), _ d: (Point, Point, Point)) {
        let (s0, s1, s2) = s, (d0, d1, d2) = d
        x.save()
        defer { x.restore() }
        x.beginPath()
        x.moveTo(d0.x, d0.y)
        x.lineTo(d1.x, d1.y)
        x.lineTo(d2.x, d2.y)
        x.closePath()
        x.clip()
        let y12 = s1.y - s2.y, y20 = s2.y - s0.y, y01 = s0.y - s1.y
        let x21 = s2.x - s1.x, x02 = s0.x - s2.x, x10 = s1.x - s0.x
        let c0 = s1.x * s2.y - s2.x * s1.y, c1 = s2.x * s0.y - s0.x * s2.y, c2 = s0.x * s1.y - s1.x * s0.y
        let den = s0.x * y12 + s1.x * y20 + s2.x * y01
        if abs(den) < 1e-6 { return }
        let a = (d0.x * y12 + d1.x * y20 + d2.x * y01) / den
        let b = (d0.y * y12 + d1.y * y20 + d2.y * y01) / den
        let c = (d0.x * x21 + d1.x * x02 + d2.x * x10) / den
        let e = (d0.y * x21 + d1.y * x02 + d2.y * x10) / den
        let f = (d0.x * c0 + d1.x * c1 + d2.x * c2) / den
        let g = (d0.y * c0 + d1.y * c1 + d2.y * c2) / den
        x.transform(a, b, c, e, f, g)
        x.drawImage(img, 0, 0)
    }

    /// The curling page: every column turns by its own angle, the lower corner leads.
    private func curl(_ x: Canvas2D, _ img: Canvas2D, _ p: Double) {
        let th = p * .pi, wave = sin(p * .pi)
        typealias Edge = (x: Double, y: Double, cos: Double, sin: Double)
        func pt(_ u: Double, _ v: Double) -> Edge {
            let a = min(.pi, th * (0.55 + 0.9 * u) * (1 + 0.22 * v * wave))
            let c = cos(a), s = sin(a)
            let lift = 1 + 0.07 * s * u   // nearer the eye, so a little bigger
            return (ox + u * PW * c, oy + PH / 2 + (v - 0.5) * PH * lift - s * u * PW * 0.035, c, s)
        }
        let pts: [(Edge, Edge)] = (0...NS).map { i in
            let u = Double(i) / Double(NS)
            return (pt(u, 0), pt(u, 1))
        }
        // soft shadow on the page below, along the moving edge
        let ex = max(pts[NS].0.x, pts[NS].1.x)
        if p > 0 && p < 1 {
            let sw = PW * 0.18 * wave
            let g = x.createLinearGradient(ex, 0, ex + sw, 0)
            g.addColorStop(0, "rgba(0,0,0,\(toFixed(0.28 * wave, 3)))")
            g.addColorStop(1, "rgba(0,0,0,0)")
            saved(x) {
                x.beginPath()
                x.rect(ox, oy, PW, PH)
                x.clip()
                x.fillStyle = g
                x.fillRect(ex, oy, sw + 1, PH)
            }
        }
        for i in 0..<NS {
            let (a0, a1) = pts[i], (b0, b1) = pts[i + 1]
            let c = (a0.cos + b0.cos) / 2
            if c <= 0.015 { continue }   // edge-on or turned past the spine: hidden in the pile
            let ov = 1.2
            let u0 = Double(i) / Double(NS) * PW, u1 = Double(i + 1) / Double(NS) * PW
            let A0 = (x: a0.x, y: a0.y), A1 = (x: a1.x, y: a1.y), B0 = (x: b0.x + ov, y: b0.y), B1 = (x: b1.x + ov, y: b1.y)
            tri(x, img, ((u0, 0), (u1 + ov, 0), (u0, PH)), (A0, B0, A1))
            tri(x, img, ((u1 + ov, 0), (u1 + ov, PH), (u0, PH)), (B0, B1, A1))
            let s = (a0.sin + b0.sin) / 2
            let dark = max(0, 0.42 * s - 0.05 * (1 - c))
            if dark <= 0.01 { continue }
            x.beginPath()
            x.moveTo(A0.x, A0.y)
            x.lineTo(B0.x, B0.y)
            x.lineTo(B1.x, B1.y)
            x.lineTo(A1.x, A1.y)
            x.closePath()
            x.fillStyle = "rgba(30,20,5,\(toFixed(dark, 3)))"
            x.fill()
            let light = max(0, sin(th * 2) * 0.12 * (1 - Double(i) / Double(NS)))
            if light > 0.01 {
                x.fillStyle = "rgba(255,255,255,\(toFixed(light, 3)))"
                x.fill()
            }
        }
    }

    /// Draws the moment `t` in seconds on a canvas of `side` × `side` pixels.
    public func draw(_ x: Canvas2D, _ t: Double) {
        let s = at(t)
        x.setTransform(1, 0, 0, 1, 0, 0)
        let g = x.createRadialGradient(W * 0.5, H * 0.42, W * 0.1, W * 0.5, H * 0.5, W * 0.75)
        g.addColorStop(0, pal.top)
        g.addColorStop(1, pal.bottom)
        x.fillStyle = g
        x.fillRect(0, 0, W, H)
        saved(x) {
            x.shadowColor = "rgba(0,0,0,.45)"
            x.shadowBlur = W * 0.04
            x.shadowOffsetY = W * 0.012
            x.fillStyle = "#e9e1cf"
            x.fillRect(ox, oy, PW, PH)
        }
        stack(x, tex.count - s.page - 1, right: true)
        stack(x, s.page, right: false)
        let under = s.p > 0 ? tex[min(tex.count - 1, s.page + 1)] : tex[s.page]
        x.drawImage(under, ox, oy)
        if s.p > 0 { curl(x, tex[s.page], s.p) }
        // binding: a cloth strip and three rings
        let bw = max(8, W * 0.022)
        x.fillStyle = Flipbook.rgb(Flipbook.mix(pal.base, [20, 16, 12], 0.5))
        x.fillRect(ox - bw * 0.7, oy - 2, bw, PH + 4)
        x.fillStyle = "rgba(255,255,255,.12)"
        x.fillRect(ox - bw * 0.7, oy - 2, bw * 0.3, PH + 4)
        for i in 0..<3 {
            let ry = oy + PH * (0.2 + Double(i) * 0.3)
            x.beginPath()
            x.ellipse(ox - bw * 0.2, ry, bw * 0.55, bw * 0.95, 0, 0, .pi * 2)
            x.strokeStyle = "#c9ced8"
            x.lineWidth = max(2, W * 0.005)
            x.stroke()
        }
    }
}
