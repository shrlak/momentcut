import Foundation

/// Whole pictures the frame studio makes: the frame as a file, the drawing template, sample photos, and the checks for a frame
/// picture the person adds.

/// Files are drawn at twice the layout units.
public let EXPORT_SCALE = 2.0

/// The frame in its real size for a PNG file. Without `photos` the photo windows are see-through.
public func frameCanvas(_ cfg: FrameConfig, photos: [any CanvasImage]? = nil, scale: Double = EXPORT_SCALE) -> Canvas2D {
    var c = cfg
    c.preset = ""
    if !isLayout(c.layout) { c.layout = "strip" }
    let canvas = Engine.makeCanvas(1, 1)
    let empty = photos == nil ? getLayout(c.layout, c).slots.map { _ in Engine.makeCanvas(4, 3) as any CanvasImage } : []
    compose(canvas, c, photos ?? empty, scale: scale, layers: [StudioLayer(cutsSlots: photos == nil)])
    return canvas
}

/// The guide to draw a frame picture on: see-through photo windows with numbers, and the place of the footer.
public func makeTemplate(_ layout: String, _ cfg: FrameConfig) -> Canvas2D {
    var c = cfg
    c.layout = layout
    let L = getLayout(layout, c), k = L.k, S = EXPORT_SCALE
    let x = Engine.makeCanvas(Int(jsRound(L.W * S)), Int(jsRound(L.H * S)))
    func font(_ size: Double) { x.font = "\(js(jsRound(size * k)))px 'Jua', 'Apple SD Gothic Neo', sans-serif" }
    func line(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) {
        x.beginPath()
        x.moveTo(x0, y0)
        x.lineTo(x1, y1)
        x.stroke()
    }

    x.setTransform(S, 0, 0, S, 0, 0)
    x.fillStyle = "#f4efe9"
    x.fillRect(0, 0, L.W, L.H)
    x.strokeStyle = "rgba(0,0,0,.06)"
    x.lineWidth = 1
    for gx in stride(from: 50, to: L.W, by: 50) { line(gx, 0, gx, L.H) }
    for gy in stride(from: 50, to: L.H, by: 50) { line(0, gy, L.W, gy) }
    x.textAlign = "center"
    x.textBaseline = "middle"
    for (i, s) in L.slots.enumerated() {
        x.clearRect(s.x, s.y, s.w, s.h)
        x.save()
        x.setLineDash([12 * k, 8 * k])
        x.strokeStyle = "#e8456b"
        x.lineWidth = 3 * k
        x.strokeRect(s.x + 1.5 * k, s.y + 1.5 * k, s.w - 3 * k, s.h - 3 * k)
        x.restore()
        x.fillStyle = "rgba(200,40,80,.85)"
        font(28)
        x.fillText(_t("사진 \(i + 1)"), s.x + s.w / 2, s.y + s.h / 2 - 16 * k)
        font(14)
        x.fillText(_t("이 칸은 투명하게 비워 주세요"), s.x + s.w / 2, s.y + s.h / 2 + 18 * k)
    }
    let f = L.footer, ins = 8 * k
    x.save()
    x.setLineDash([10 * k, 7 * k])
    x.strokeStyle = "rgba(60,110,200,.7)"
    x.lineWidth = 2 * k
    x.strokeRect(ins, f.y + ins, L.W - 2 * ins, f.h - 2 * ins)
    x.restore()
    x.fillStyle = "rgba(40,80,160,.8)"
    font(16)
    x.fillText(_t("제목·문구 자리 · 자유롭게 꾸며요"), L.W / 2, f.y + f.h * 0.42)
    font(11)
    let note = "Moment Cut \(layoutName(layout)) 프레임 · \(x.width)×\(x.height)px · PNG로 저장해 올려 주세요"
    x.fillText(_t(note), L.W / 2, f.y + f.h * 0.72)
    return x
}

/// "momentcut-template-strip-1200x3600.png"
public func templateName(_ layout: String, _ canvas: Canvas2D) -> String {
    "momentcut-template-\(layout)-\(canvas.width)x\(canvas.height).png"
}

/// Nine drawn stand-ins for photos, enough for every layout. They are drawn on each call, so keep the result.
public func sampleImages() -> [any CanvasImage] {
    let looks: [(from: String, to: String, people: Int)] = [
        ("#f3c6cf", "#e9a2b4", 1), ("#c7dcf2", "#9ab9e3", 2), ("#cfe8d4", "#9fcfae", 3), ("#f6e2b6", "#eec37e", 2), ("#e2d4f3", "#c3aee6", 3),
        ("#f6d3c2", "#eeb196", 2), ("#cde9ec", "#9fd0d6", 3), ("#f1e7c9", "#e0cf98", 1), ("#d9e6c6", "#b8d39a", 3),
    ]
    return looks.enumerated().map { i, look in
        let x = Engine.makeCanvas(400, 300)
        let g = x.createLinearGradient(0, 0, 400, 300)
        g.addColorStop(0, look.from)
        g.addColorStop(1, look.to)
        x.fillStyle = g
        x.fillRect(0, 0, 400, 300)
        let R = mulberry32(7 + i * 13)
        for _ in 0..<9 {
            x.globalAlpha = 0.12 + R() * 0.16
            x.fillStyle = "#ffffff"
            x.beginPath()
            let cx = R() * 400
            let cy = R() * 170
            x.arc(cx, cy, 10 + R() * 26, 0, 7)
            x.fill()
        }
        x.globalAlpha = 1
        let places: [Double] = [[200], [150, 255], [110, 200, 292]][look.people - 1]
        for (k, cx) in places.enumerated() {
            let turn = Double(k) - Double(look.people - 1) / 2
            drawPerson(x, cx, 132 + Double(k % 2) * 10, [1.05, 0.92, 0.8][look.people - 1], turn * 0.08)
        }
        return x
    }
}

private func drawPerson(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ size: Double, _ tilt: Double) {
    x.save()
    x.translate(cx, cy)
    x.rotate(tilt)
    x.scale(size, size)
    x.fillStyle = "rgba(255,255,255,.72)"
    x.beginPath()
    x.ellipse(0, 150, 86, 84, 0, 0, 7)
    x.fill()
    x.beginPath()
    x.arc(0, 0, 44, 0, 7)
    x.fill()
    x.fillStyle = "rgba(0,0,0,.07)"
    x.beginPath()
    x.arc(-14, -4, 4, 0, 7)
    x.arc(14, -4, 4, 0, 7)
    x.fill()
    x.strokeStyle = "rgba(0,0,0,.08)"
    x.lineWidth = 3
    x.lineCap = "round"
    x.beginPath()
    x.arc(0, 8, 12, 0.2, .pi - 0.2)
    x.stroke()
    x.restore()
}

// MARK: a frame picture or logo the person adds

/// The size a frame picture is stored in: the shape of the frame, never wider than the file or than the picture itself.
/// When the encoded picture is longer than 9 million characters, ask again with the next `attempt` (0…3).
public func overlaySize(imageWidth: Double, _ L: StripLayout, attempt: Int = 0) -> (width: Int, height: Int) {
    var w = min(jsRound(L.W * EXPORT_SCALE), max(1, imageWidth))
    for _ in 0..<attempt { w = jsRound(w * 0.75) }
    return (Int(w), Int(max(1, jsRound(w * L.H / L.W))))
}

/// The size a logo is stored in; `most` is 512 first, then 384 and 256 while the data URL has 900 000 characters or more.
public func logoSize(width: Double, height: Double, most: Double = 512) -> (width: Int, height: Int) {
    let s = min(1, most / max(width, height))
    return (Int(max(1, jsRound(width * s))), Int(max(1, jsRound(height * s))))
}

/// The picture has another shape than the frame and would look stretched.
public func isStretched(_ image: any CanvasImage, _ L: StripLayout) -> Bool {
    abs(image.pixelWidth / image.pixelHeight / (L.W / L.H) - 1) > 0.04
}

/// Share of the photo windows that is see-through, 0…1. Below 0.3 the picture belongs under the photos.
public func slotClearShare(_ image: any CanvasImage, _ L: StripLayout) -> Double {
    let w = 60, h = Int(max(1, jsRound(60 * L.H / L.W)))
    let x = Engine.makeCanvas(w, h)
    x.drawImage(image, 0, 0, Double(w), Double(h))
    let d = x.getImageData(0, 0, w, h).data
    let sx = Double(w) / L.W, sy = Double(h) / L.H
    var all = 0, clear = 0
    for s in L.slots {
        let rows = Int(floor(s.y * sy))..<min(h, Int(ceil((s.y + s.h) * sy)))
        let columns = Int(floor(s.x * sx))..<min(w, Int(ceil((s.x + s.w) * sx)))
        for y in rows {
            for column in columns {
                all += 1
                if d[(y * w + column) * 4 + 3] < 128 { clear += 1 }
            }
        }
    }
    return all > 0 ? Double(clear) / Double(all) : 1
}

/// The layout with this many photos whose shape is closest to a picture (`aspect` = width / height).
public func closestLayout(aspect: Double, photos n: Int) -> String {
    func distance(_ id: String) -> Double {
        let L = baseLayout(id)
        return abs(log(L.W / L.H / aspect))
    }
    return layoutsFor(n).map(\.id).min { distance($0) < distance($1) } ?? "strip"
}
