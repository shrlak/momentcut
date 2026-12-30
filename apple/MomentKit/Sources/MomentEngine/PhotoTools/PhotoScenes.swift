import Foundation

/// 배경 바꾸기: the drawn places a cut-out person can stand in (snowy street, hanok yard, party room …).
/// Every scene fills the whole canvas; the random numbers have a fixed seed, so a scene always looks the same.
public struct PhotoScene: Identifiable {
    public let id: String
    /// The edition the scene belongs to; nil fits every edition.
    public let ed: String?
    public let name: String
    let draw: (Canvas2D, Double, Double, Rand) -> Void
}

/// One choice in the list of backgrounds: "none", "blur", a scene or "upload" (the user's own picture).
public struct PhotoBackground: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let ed: String?
}

/// The choices for an edition: first its own scenes, then the ones that always fit, then the others.
public func photoBackgrounds(_ ed: String) -> [PhotoBackground] {
    let mine = SCENES.filter { $0.ed == ed }
    let any = SCENES.filter { $0.ed == nil }
    let other = SCENES.filter { $0.ed != nil && $0.ed != ed }
    var list = [PhotoBackground(id: "none", name: "원래대로", ed: nil), PhotoBackground(id: "blur", name: "배경 흐리게", ed: nil)]
    list += (mine + any + other).map { PhotoBackground(id: $0.id, name: $0.name, ed: $0.ed) }
    list.append(PhotoBackground(id: "upload", name: "내 사진", ed: nil))
    return list
}

/// The scene in the given size. It is drawn at half size and scaled up: a soft, out-of-focus look that keeps the person in front sharp.
/// Keeping the result is up to the caller.
public func sceneCanvas(_ id: String, _ W: Int, _ H: Int) -> Canvas2D? {
    guard let scene = SCENES.first(where: { $0.id == id }) else { return nil }
    let sw = max(64, Int(jsRound(Double(W) / 2)))
    let sh = max(48, Int(jsRound(Double(H) / 2)))
    let small = Engine.makeCanvas(sw, sh)
    scene.draw(small, Double(sw), Double(sh), mulberry32(id.utf16.count * 7919 + 13))
    let c = Engine.makeCanvas(W, H)
    c.imageSmoothingQuality = "high"
    c.drawImage(small, 0, 0, Double(W), Double(H))
    return c
}

public let SCENES: [PhotoScene] = [
    PhotoScene(id: "xmas_street", ed: "xmas", name: "눈 내리는 거리", draw: Scenes.xmasStreet),
    PhotoScene(id: "xmas_room", ed: "xmas", name: "트리 거실", draw: Scenes.xmasRoom),
    PhotoScene(id: "hanok", ed: "ny", name: "한옥 마당", draw: Scenes.hanok),
    PhotoScene(id: "ny_moon", ed: "ny", name: "보름달 밤", draw: Scenes.moonNight),
    PhotoScene(id: "sakura", ed: "val", name: "벚꽃길", draw: Scenes.sakura),
    PhotoScene(id: "val_hearts", ed: "val", name: "하트 조명", draw: Scenes.hearts),
    PhotoScene(id: "grad_hall", ed: "grad", name: "졸업식 강당", draw: Scenes.gradHall),
    PhotoScene(id: "bday_party", ed: "bday", name: "생일 파티룸", draw: Scenes.party),
    PhotoScene(id: "stars", ed: nil, name: "별밤", draw: Scenes.stars),
    PhotoScene(id: "sunset", ed: nil, name: "바닷가 노을", draw: Scenes.sunset),
    PhotoScene(id: "studio_cream", ed: nil, name: "스튜디오 크림", draw: Scenes.studioCream),
    PhotoScene(id: "studio_navy", ed: nil, name: "스튜디오 블루", draw: Scenes.studioNavy),
]

private enum Scenes {
    typealias Stops = [(Double, String)]
    static let clear = "rgba(0,0,0,0)"

    // MARK: brushes

    static func lin(_ x: Canvas2D, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ stops: Stops) -> CanvasGradient {
        let g = x.createLinearGradient(x0, y0, x1, y1)
        for (o, c) in stops { g.addColorStop(o, c) }
        return g
    }

    static func rad(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ r0: Double, _ r1: Double, _ stops: Stops) -> CanvasGradient {
        let g = x.createRadialGradient(cx, cy, r0, cx, cy, r1)
        for (o, c) in stops { g.addColorStop(o, c) }
        return g
    }

    static func fillAll(_ x: Canvas2D, _ W: Double, _ H: Double, _ style: any CanvasPaint) {
        x.fillStyle = style
        x.fillRect(0, 0, W, H)
    }

    static func dot(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ r: Double, _ c: String) {
        x.beginPath()
        x.arc(cx, cy, r, 0, .pi * 2)
        x.fillStyle = c
        x.fill()
    }

    /// A closed shape through the points, filled in the current colour.
    static func poly(_ x: Canvas2D, _ points: [(Double, Double)]) {
        x.beginPath()
        x.moveTo(points[0].0, points[0].1)
        for p in points.dropFirst() { x.lineTo(p.0, p.1) }
        x.fill()
    }

    static func line(_ x: Canvas2D, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) {
        x.beginPath()
        x.moveTo(x0, y0)
        x.lineTo(x1, y1)
        x.stroke()
    }

    static func bokeh(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand, _ n: Int, _ colors: [String],
                      _ rmin: Double, _ rmax: Double, _ a: Double, _ yTop: Double, _ yBot: Double) {
        x.save()
        x.globalCompositeOperation = "lighter"
        for _ in 0..<n {
            let r = (rmin + R() * (rmax - rmin)) * W
            let cx = R() * W
            let cy = H * (yTop + R() * (yBot - yTop))
            let c = colors[Int(R() * Double(colors.count))]
            x.globalAlpha = a * (0.5 + R() * 0.5)
            x.fillStyle = rad(x, cx, cy, 0, r, [(0, c), (0.65, c), (1, clear)])
            x.beginPath()
            x.arc(cx, cy, r, 0, .pi * 2)
            x.fill()
        }
        x.restore()
    }

    static func snow(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand, _ n: Int, _ a: Double) {
        x.save()
        for _ in 0..<n {
            let r = W * (0.002 + R() * 0.005)
            x.globalAlpha = a * (0.4 + R() * 0.6)
            dot(x, R() * W, R() * H, r, "#fff")
        }
        x.restore()
    }

    static func heart(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ s: Double) {
        x.beginPath()
        x.moveTo(cx, cy + s * 0.35)
        x.bezierCurveTo(cx - s * 1.1, cy - s * 0.35, cx - s * 0.45, cy - s * 1.05, cx, cy - s * 0.45)
        x.bezierCurveTo(cx + s * 0.45, cy - s * 1.05, cx + s * 1.1, cy - s * 0.35, cx, cy + s * 0.35)
        x.closePath()
    }

    static func stringLights(_ x: Canvas2D, _ W: Double, _ y0: Double, _ sag: Double, _ n: Int, _ colors: [String]) {
        x.save()
        x.strokeStyle = "rgba(20,20,30,.8)"
        x.lineWidth = W * 0.002
        x.beginPath()
        for i in 0...40 {
            let t = Double(i) / 40
            x.lineTo(t * W, y0 + sin(t * .pi) * sag)
        }
        x.stroke()
        x.globalCompositeOperation = "lighter"
        for i in 0..<n {
            let t = (Double(i) + 0.5) / Double(n)
            let px = t * W
            let py = y0 + sin(t * .pi) * sag + W * 0.008
            let c = colors[i % colors.count]
            x.fillStyle = rad(x, px, py, 0, W * 0.03, [(0, c), (0.25, c), (1, clear)])
            x.globalAlpha = 0.8
            x.beginPath()
            x.arc(px, py, W * 0.03, 0, .pi * 2)
            x.fill()
            x.globalAlpha = 1
            dot(x, px, py, W * 0.005, "#fffbe8")
        }
        x.restore()
    }

    static func balloon(_ x: Canvas2D, _ cx: Double, _ cy: Double, _ r: Double, _ c: String) {
        x.save()
        x.strokeStyle = "rgba(255,255,255,.55)"
        x.lineWidth = r * 0.05
        x.beginPath()
        x.moveTo(cx, cy + r * 1.15)
        x.bezierCurveTo(cx + r * 0.3, cy + r * 1.8, cx - r * 0.3, cy + r * 2.3, cx, cy + r * 3.2)
        x.stroke()
        x.fillStyle = rad(x, cx - r * 0.35, cy - r * 0.4, r * 0.1, r * 1.3, [(0, "rgba(255,255,255,.85)"), (0.18, c), (1, c)])
        x.beginPath()
        x.ellipse(cx, cy, r * 0.88, r * 1.08, 0, 0, .pi * 2)
        x.fill()
        poly(x, [(cx - r * 0.12, cy + r * 1.2), (cx + r * 0.12, cy + r * 1.2), (cx, cy + r * 1.05)])
        x.restore()
    }

    // MARK: Christmas

    static func xmasStreet(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, 0, H, [(0, "#0b1438"), (0.55, "#2a2257"), (1, "#4a2f5c")]))
        // houses
        var bx = -W * 0.05
        while bx < W * 1.05 {
            let bw = W * (0.12 + R() * 0.12)
            let bh = H * (0.35 + R() * 0.35)
            let top = H * 0.78 - bh
            x.fillStyle = ["#1b2147", "#241d45", "#1f2a4f", "#2b2048"][Int(R() * 4)]
            x.fillRect(bx, top, bw, bh + H)
            x.fillStyle = "rgba(255,255,255,.07)"   // snow on the roof
            x.fillRect(bx, top, bw, H * 0.012)
            let cols = max(2, jsRound(bw / (W * 0.035)))
            let rows = max(2, jsRound(bh / (H * 0.07)))
            for r in 0..<Int(rows) - 1 {
                for c in 0..<Int(cols) {
                    if R() < 0.45 { continue }
                    let wx = bx + bw * (Double(c) + 0.25) / cols
                    let wy = top + bh * (Double(r) + 0.3) / rows
                    x.fillStyle = R() < 0.8 ? "rgba(255,205,120,.85)" : "rgba(255,150,120,.75)"
                    x.fillRect(wx, wy, bw / cols * 0.5, bh / rows * 0.45)
                }
            }
            bx += bw + W * 0.01
        }
        // street and snow
        x.fillStyle = lin(x, 0, H * 0.76, 0, H, [(0, "#cfd8ef"), (1, "#f3f6ff")])
        x.fillRect(0, H * 0.76, W, H * 0.24)
        x.fillStyle = "rgba(80,90,140,.25)"
        poly(x, [(W * 0.38, H * 0.76), (W * 0.62, H * 0.76), (W * 0.95, H), (W * 0.05, H)])
        // lamps
        for t in [0.12, 0.88] {
            let lx = W * t
            x.fillStyle = "#121633"
            x.fillRect(lx - W * 0.006, H * 0.32, W * 0.012, H * 0.46)
            x.save()
            x.globalCompositeOperation = "lighter"
            x.fillStyle = rad(x, lx, H * 0.31, 0, W * 0.14, [(0, "rgba(255,214,140,.9)"), (0.2, "rgba(255,190,110,.45)"), (1, clear)])
            x.beginPath()
            x.arc(lx, H * 0.31, W * 0.14, 0, .pi * 2)
            x.fill()
            x.restore()
        }
        stringLights(x, W, H * 0.08, H * 0.12, 16, ["#ff5a5a", "#ffd36b", "#6be08a", "#6bb8ff"])
        stringLights(x, W, H * 0.2, H * 0.08, 13, ["#ffd36b", "#ff8a5a", "#fff2c4"])
        bokeh(x, W, H, R, 22, ["rgba(255,200,120,1)", "rgba(255,120,120,1)", "rgba(140,200,255,1)"], 0.015, 0.05, 0.35, 0.25, 0.75)
        snow(x, W, H, R, 260, 0.9)
    }

    static func xmasRoom(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, 0, H, [(0, "#5c1d24"), (0.7, "#7a2a2c"), (1, "#3b1a16")]))
        for i in 0..<18 {
            x.fillStyle = i % 2 == 1 ? "rgba(255,255,255,.03)" : "rgba(0,0,0,.05)"
            x.fillRect(Double(i) * W / 18, 0, W / 36, H * 0.72)
        }
        x.fillStyle = "#4a2a1c"
        x.fillRect(0, H * 0.72, W, H * 0.28)
        x.fillStyle = "rgba(255,255,255,.06)"
        for i in 0..<9 { x.fillRect(0, H * (0.74 + Double(i) * 0.03), W, H * 0.003) }
        // fireplace on the right
        let fx = W * 0.66
        let fw = W * 0.3
        let fy = H * 0.42
        x.fillStyle = "#d9cfc2"
        x.fillRect(fx, fy, fw, H * 0.32)
        x.fillStyle = "#efe8dd"
        x.fillRect(fx - W * 0.02, fy - H * 0.035, fw + W * 0.04, H * 0.04)
        x.fillStyle = "#1a0f0c"
        x.fillRect(fx + fw * 0.18, fy + H * 0.08, fw * 0.64, H * 0.24)
        x.save()
        x.globalCompositeOperation = "lighter"
        x.fillStyle = rad(x, fx + fw / 2, fy + H * 0.29, 0, fw * 0.5, [(0, "rgba(255,200,90,1)"), (0.3, "rgba(255,120,40,.7)"), (1, clear)])
        x.fillRect(fx, fy, fw, H * 0.32)
        x.restore()
        // tree on the left
        let tx = W * 0.2
        let tb = H * 0.74
        x.fillStyle = "#3b2412"
        x.fillRect(tx - W * 0.02, tb - H * 0.06, W * 0.04, H * 0.06)
        for (i, green) in ["#14532d", "#166534", "#15803d", "#16a34a"].enumerated() {
            let w = W * (0.3 - Double(i) * 0.06)
            let y = tb - H * 0.05 - Double(i) * H * 0.14
            x.fillStyle = green
            poly(x, [(tx - w / 2, y), (tx + w / 2, y), (tx, y - H * 0.24)])
        }
        x.fillStyle = "#ffd34d"
        x.beginPath()
        for i in 0..<10 {
            let a = -Double.pi / 2 + Double(i) * .pi / 5
            let r = i % 2 == 1 ? W * 0.012 : W * 0.03
            x.lineTo(tx + cos(a) * r, tb - H * 0.66 + sin(a) * r)
        }
        x.fill()
        for i in 0..<26 {
            let t = R()
            let y = tb - H * 0.08 - t * H * 0.52
            let w = W * 0.13 * (1 - t * 0.85)
            dot(x, tx + (R() - 0.5) * w * 1.8, y, W * 0.008, ["#ff5a5a", "#ffd34d", "#7cc8ff", "#fff"][i % 4])
        }
        bokeh(x, W, H, R, 26, ["rgba(255,210,130,1)", "rgba(255,170,90,1)"], 0.01, 0.035, 0.45, 0.02, 0.6)
    }

    // MARK: Lunar New Year

    static func hanok(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, 0, H, [(0, "#a9cdea"), (0.55, "#e8eef0"), (1, "#efe4d0")]))
        for (c, y, a) in [("#9fb3a8", 0.42, 0.05), ("#869d92", 0.47, 0.04)] {   // hills
            x.fillStyle = c
            x.beginPath()
            x.moveTo(0, H)
            for i in 0...20 {
                let wave = sin(Double(i) * 0.9 + y * 30) * a
                x.lineTo(Double(i) * W / 20, H * (y + wave))
            }
            x.lineTo(W, H)
            x.fill()
        }
        let top = H * 0.3
        let base = H * 0.68
        x.fillStyle = "#efe6d6"
        x.fillRect(W * 0.04, top + H * 0.1, W * 0.92, base - top - H * 0.1)
        for i in 0..<6 {   // pillars and paper doors
            let px = W * (0.06 + Double(i) * 0.176)
            x.fillStyle = "#7a4a2a"
            x.fillRect(px, top + H * 0.1, W * 0.018, base - top - H * 0.1)
            if i < 5 { paperDoor(x, px + W * 0.03, top + H * 0.15, W * 0.135, base - (top + H * 0.15) - H * 0.04, W) }
        }
        x.fillStyle = "#5e3a22"   // beam
        x.fillRect(W * 0.03, top + H * 0.085, W * 0.94, H * 0.022)
        // tiled roof with upturned eaves
        x.fillStyle = "#3c4149"
        x.beginPath()
        x.moveTo(-W * 0.04, top + H * 0.02)
        x.quadraticCurveTo(W * 0.06, top + H * 0.11, W * 0.2, top + H * 0.09)
        x.lineTo(W * 0.8, top + H * 0.09)
        x.quadraticCurveTo(W * 0.94, top + H * 0.11, W * 1.04, top + H * 0.02)
        x.lineTo(W * 0.86, top - H * 0.12)
        x.lineTo(W * 0.14, top - H * 0.12)
        x.closePath()
        x.fill()
        x.strokeStyle = "rgba(255,255,255,.12)"
        x.lineWidth = W * 0.003
        for i in 1..<26 {
            let t = Double(i) / 26
            line(x, W * (0.14 + t * 0.72), top - H * 0.12, W * (-0.02 + t * 1.04), top + H * 0.08)
        }
        x.fillStyle = "#2b2f36"
        x.fillRect(W * 0.12, top - H * 0.14, W * 0.76, H * 0.03)
        // stone base and yard
        x.fillStyle = "#b9b1a3"
        x.fillRect(W * 0.02, base, W * 0.96, H * 0.05)
        x.fillStyle = lin(x, 0, base + H * 0.05, 0, H, [(0, "#d8c6a4"), (1, "#e9dcc2")])
        x.fillRect(0, base + H * 0.05, W, H)
        for t in [0.25, 0.5, 0.75] {   // 청사초롱
            let lx = W * t
            let ly = top + H * 0.2
            x.strokeStyle = "#5e3a22"
            line(x, lx, top + H * 0.11, lx, ly - H * 0.04)
            x.fillStyle = "#c8243a"
            x.fillRect(lx - W * 0.02, ly - H * 0.04, W * 0.04, H * 0.045)
            x.fillStyle = "#2f4aa0"
            x.fillRect(lx - W * 0.02, ly + H * 0.005, W * 0.04, H * 0.03)
            x.save()
            x.globalCompositeOperation = "lighter"
            x.fillStyle = rad(x, lx, ly, 0, W * 0.06, [(0, "rgba(255,220,150,.45)"), (1, clear)])
            x.fillRect(lx - W * 0.06, ly - W * 0.06, W * 0.12, W * 0.12)
            x.restore()
        }
    }

    private static func paperDoor(_ x: Canvas2D, _ dx: Double, _ dy: Double, _ dw: Double, _ dh: Double, _ W: Double) {
        x.fillStyle = "#f7f0df"
        x.fillRect(dx, dy, dw, dh)
        x.strokeStyle = "rgba(122,74,42,.75)"
        x.lineWidth = W * 0.002
        for g in 1..<4 {
            let gx = dx + dw * Double(g) / 4
            line(x, gx, dy, gx, dy + dh)
        }
        for g in 1..<6 {
            let gy = dy + dh * Double(g) / 6
            line(x, dx, gy, dx + dw, gy)
        }
        x.strokeRect(dx, dy, dw, dh)
    }

    static func moonNight(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, 0, H, [(0, "#0b1636"), (0.7, "#1f2f63"), (1, "#2c3a6e")]))
        for _ in 0..<140 { dot(x, R() * W, R() * H * 0.6, W * (0.0008 + R() * 0.0016), "rgba(255,255,255,\(js(0.4 + R() * 0.6)))") }
        x.save()
        x.globalCompositeOperation = "lighter"
        x.fillStyle = rad(x, W * 0.72, H * 0.24, W * 0.05, W * 0.3, [(0, "rgba(255,236,180,.5)"), (1, clear)])
        x.fillRect(0, 0, W, H)
        x.restore()
        dot(x, W * 0.72, H * 0.24, W * 0.085, "#fff1c7")
        dot(x, W * 0.69, H * 0.21, W * 0.016, "rgba(220,200,150,.35)")
        dot(x, W * 0.75, H * 0.27, W * 0.02, "rgba(220,200,150,.3)")
        for (y, c, back, front) in [(0.62, "#121b3d", 0.0, 0.28), (0.7, "#0c1430", 0.4, 0.32)] {   // two rows of roofs
            x.fillStyle = c
            x.beginPath()
            x.moveTo(0, H)
            for i in 0..<4 {
                let s = W * front
                let ox = Double(i) * s - s * back
                let yy = H * y
                x.lineTo(ox, yy + H * 0.03)
                x.quadraticCurveTo(ox + s * 0.12, yy - H * 0.01, ox + s * 0.25, yy - H * 0.04)
                x.lineTo(ox + s * 0.75, yy - H * 0.04)
                x.quadraticCurveTo(ox + s * 0.88, yy - H * 0.01, ox + s, yy + H * 0.03)
            }
            x.lineTo(W, H)
            x.fill()
        }
        for i in 0..<7 {   // lanterns
            let lx = W * (0.08 + Double(i) * 0.14)
            let ly = H * (0.78 + Double(i % 2) * 0.04)
            x.save()
            x.globalCompositeOperation = "lighter"
            x.fillStyle = rad(x, lx, ly, 0, W * 0.07, [(0, "rgba(255,120,80,.7)"), (1, clear)])
            x.fillRect(lx - W * 0.07, ly - W * 0.07, W * 0.14, W * 0.14)
            x.restore()
            x.fillStyle = "#d2283c"
            x.beginPath()
            x.ellipse(lx, ly, W * 0.018, W * 0.024, 0, 0, .pi * 2)
            x.fill()
        }
    }

    // MARK: Valentine

    static func sakura(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, 0, H, [(0, "#cfe6f7"), (0.6, "#fbe9ee"), (1, "#f3dfe1")]))
        x.fillStyle = "#d9c3b6"
        poly(x, [(W * 0.44, H * 0.55), (W * 0.56, H * 0.55), (W * 0.9, H), (W * 0.1, H)])
        x.fillStyle = "#b8d4a8"
        poly(x, [(0, H * 0.55), (W * 0.44, H * 0.55), (W * 0.1, H), (0, H)])
        poly(x, [(W, H * 0.55), (W * 0.56, H * 0.55), (W * 0.9, H), (W, H)])
        for i in 0..<5 {
            let t = Double(i) / 4
            let s = W * (0.06 + t * 0.12)
            let y = H * (0.56 + t * 0.4)
            cherryTree(x, W * (0.4 - t * 0.38), y, s, R)
            cherryTree(x, W * (0.6 + t * 0.38), y, s, R)
        }
        for _ in 0..<90 {   // falling petals
            x.save()
            x.translate(R() * W, R() * H)
            x.rotate(R() * 3)
            x.fillStyle = "rgba(247,160,185,\(js(0.5 + R() * 0.5)))"
            x.beginPath()
            x.ellipse(0, 0, W * 0.006, W * 0.0035, 0, 0, .pi * 2)
            x.fill()
            x.restore()
        }
    }

    private static func cherryTree(_ x: Canvas2D, _ tx: Double, _ ty: Double, _ s: Double, _ R: Rand) {
        x.strokeStyle = "#5b3b33"
        x.lineWidth = s * 0.08
        x.lineCap = "round"
        line(x, tx, ty, tx, ty - s * 0.9)
        x.lineWidth = s * 0.035
        for (dx, dy) in [(-0.5, -1.2), (0.45, -1.25), (-0.1, -1.4)] { line(x, tx, ty - s * 0.7, tx + dx * s, ty + dy * s) }
        for _ in 0..<26 {
            let a = R() * .pi * 2
            let r = s * (0.2 + R() * 0.55)
            let cx = tx + cos(a) * r * 1.2
            let cy = ty - s * 1.25 + sin(a) * r * 0.7
            dot(x, cx, cy, s * (0.12 + R() * 0.14), ["#f7b6c8", "#f9c9d6", "#f29db6", "#fde1e8"][Int(R() * 4)])
        }
    }

    static func hearts(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, W, H, [(0, "#3a0f2e"), (0.6, "#5a1640"), (1, "#2a0b26")]))
        x.save()
        x.globalCompositeOperation = "lighter"
        for _ in 0..<34 {
            let s = W * (0.02 + R() * 0.05)
            let cx = R() * W
            let cy = R() * H
            let c = ["rgb(255,120,170)", "rgb(255,170,200)", "rgb(255,90,130)", "rgb(255,210,160)"][Int(R() * 4)]
            x.globalAlpha = 0.25 + R() * 0.45
            heart(x, cx, cy, s)
            x.fillStyle = c
            x.shadowColor = c
            x.shadowBlur = s
            x.fill()
        }
        x.restore()
        stringLights(x, W, H * 0.06, H * 0.1, 14, ["#ff8fb1", "#ffd1dc", "#ff5c8a"])
    }

    // MARK: graduation and birthday

    static func gradHall(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, "#1a1230")
        for i in 0..<24 {   // curtain folds
            let cx = Double(i) * W / 24
            x.fillStyle = lin(x, cx, 0, cx + W / 24, 0, [(0, "#5c1020"), (0.5, "#a3243a"), (1, "#5c1020")])
            x.fillRect(cx, 0, W / 24 + 1, H * 0.74)
        }
        x.fillStyle = lin(x, 0, 0, 0, H * 0.12, [(0, "#3a0a16"), (1, "#7a1a2c")])
        x.beginPath()
        x.moveTo(0, 0)
        x.lineTo(W, 0)
        x.lineTo(W, H * 0.08)
        for i in stride(from: 10.0, through: 0, by: -1) { x.quadraticCurveTo(W * (i + 0.5) / 10, H * 0.15, W * i / 10, H * 0.08) }
        x.fill()
        // banner
        x.fillStyle = "#f5edd6"
        x.fillRect(W * 0.24, H * 0.17, W * 0.52, H * 0.1)
        x.strokeStyle = "#c9a24a"
        x.lineWidth = W * 0.004
        x.strokeRect(W * 0.25, H * 0.18, W * 0.5, H * 0.08)
        x.fillStyle = "#7a1a2c"
        x.font = "700 \(js(jsRound(H * 0.055)))px 'Song Myung', 'Apple SD Gothic Neo', serif"
        x.textAlign = "center"
        x.textBaseline = "middle"
        x.fillText(Engine.translate("축 졸 업"), W / 2, H * 0.223)
        // stage
        x.fillStyle = lin(x, 0, H * 0.74, 0, H, [(0, "#8a5a32"), (1, "#5b3a20")])
        x.fillRect(0, H * 0.74, W, H * 0.26)
        x.fillStyle = "rgba(255,255,255,.08)"
        for i in 0..<12 { x.fillRect(Double(i) * W / 12, H * 0.74, W * 0.002, H * 0.26) }
        x.save()
        x.globalCompositeOperation = "lighter"
        for t in [0.25, 0.5, 0.75] {   // light cones
            x.fillStyle = lin(x, 0, 0, 0, H, [(0, "rgba(255,240,200,.35)"), (1, "rgba(255,240,200,0)")])
            poly(x, [(W * t - W * 0.02, 0), (W * t + W * 0.02, 0), (W * t + W * 0.14, H), (W * t - W * 0.14, H)])
        }
        x.restore()
        for i in 0..<60 {
            x.save()
            x.translate(R() * W, R() * H * 0.9)
            x.rotate(R() * 3)
            x.fillStyle = ["#f2c14e", "#ffffff", "#6aa6ff"][i % 3]
            x.globalAlpha = 0.85
            x.fillRect(0, 0, W * 0.012, W * 0.005)
            x.restore()
        }
    }

    static func party(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, 0, H, [(0, "#c9b6ef"), (0.75, "#e9d9f6"), (1, "#d6c1e8")]))
        for i in 0..<20 {
            x.fillStyle = i % 2 == 1 ? "rgba(255,255,255,.18)" : "rgba(255,255,255,0)"
            x.fillRect(Double(i) * W / 20, 0, W / 20, H * 0.8)
        }
        x.fillStyle = "#b98ad6"
        x.fillRect(0, H * 0.8, W, H * 0.2)
        for (k, (y0, sag)) in [(0.05, 0.08), (0.2, 0.06)].enumerated() { bunting(x, W, H, y0, sag, k) }
        balloon(x, W * 0.08, H * 0.45, W * 0.055, "#ff6b8b")
        balloon(x, W * 0.16, H * 0.38, W * 0.05, "#ffd166")
        balloon(x, W * 0.05, H * 0.3, W * 0.045, "#4ecdc4")
        balloon(x, W * 0.92, H * 0.42, W * 0.055, "#7a6cff")
        balloon(x, W * 0.84, H * 0.35, W * 0.05, "#ff9f43")
        balloon(x, W * 0.95, H * 0.28, W * 0.045, "#ff6b8b")
        for i in 0..<120 {
            x.save()
            x.translate(R() * W, R() * H)
            x.rotate(R() * 3)
            x.globalAlpha = 0.8
            x.fillStyle = ["#ff6b8b", "#ffd166", "#4ecdc4", "#7a6cff", "#fff"][i % 5]
            x.fillRect(0, 0, W * 0.009, W * 0.004)
            x.restore()
        }
    }

    private static func bunting(_ x: Canvas2D, _ W: Double, _ H: Double, _ y0: Double, _ sag: Double, _ k: Int) {
        x.strokeStyle = "rgba(80,40,90,.6)"
        x.lineWidth = W * 0.002
        x.beginPath()
        for i in 0...30 {
            let t = Double(i) / 30
            x.lineTo(t * W, H * (y0 + sin(t * .pi) * sag))
        }
        x.stroke()
        for i in 0..<11 {
            let t = (Double(i) + 0.5) / 11
            let px = t * W
            let py = H * (y0 + sin(t * .pi) * sag)
            let s = W * 0.03
            x.fillStyle = ["#ff6b8b", "#ffd166", "#4ecdc4", "#7a6cff", "#ff9f43"][(i + k * 2) % 5]
            poly(x, [(px - s, py), (px + s, py), (px, py + s * 1.6)])
        }
    }

    // MARK: every edition

    static func stars(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, 0, H, [(0, "#050a22"), (0.6, "#16204d"), (1, "#2c2a5a")]))
        x.save()   // milky way
        x.translate(W * 0.5, H * 0.45)
        x.rotate(-0.5)
        x.globalCompositeOperation = "lighter"
        for _ in 0..<700 {
            let px = (R() - 0.5) * W * 1.6
            let py = (R() + R() + R() - 1.5) * H * 0.12
            dot(x, px, py, W * (0.0006 + R() * 0.0012), "rgba(220,215,255,\(js(0.15 + R() * 0.5)))")
        }
        x.fillStyle = rad(x, 0, 0, 0, W * 0.7, [(0, "rgba(160,140,220,.22)"), (1, clear)])
        x.scale(1, 0.25)
        x.beginPath()
        x.arc(0, 0, W * 0.7, 0, .pi * 2)
        x.fill()
        x.restore()
        for _ in 0..<220 { dot(x, R() * W, R() * H * 0.85, W * (0.0006 + R() * 0.002), "rgba(255,255,255,\(js(0.3 + R() * 0.7)))") }
        for _ in 0..<7 {
            let sx = R() * W
            let sy = R() * H * 0.6
            let s = W * 0.012
            x.strokeStyle = "rgba(255,255,255,.8)"
            x.lineWidth = W * 0.0015
            x.beginPath()
            x.moveTo(sx - s, sy)
            x.lineTo(sx + s, sy)
            x.moveTo(sx, sy - s)
            x.lineTo(sx, sy + s)
            x.stroke()
        }
        x.fillStyle = "#0a0d24"
        x.beginPath()
        x.moveTo(0, H)
        for i in 0...16 {
            let hill = sin(Double(i) * 1.3) * 0.03
            x.lineTo(Double(i) * W / 16, H * (0.86 + hill + R() * 0.01))
        }
        x.lineTo(W, H)
        x.fill()
    }

    static func sunset(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, lin(x, 0, 0, 0, H * 0.6, [(0, "#3b2a6b"), (0.45, "#c3507a"), (0.8, "#f59a5c"), (1, "#ffd08a")]))
        x.save()
        x.globalCompositeOperation = "lighter"
        x.fillStyle = rad(x, W * 0.5, H * 0.58, 0, W * 0.45, [(0, "rgba(255,220,150,.7)"), (1, clear)])
        x.fillRect(0, 0, W, H)
        x.restore()
        dot(x, W * 0.5, H * 0.58, W * 0.075, "#ffe3a3")
        // sea with the light on the water
        x.fillStyle = lin(x, 0, H * 0.6, 0, H * 0.82, [(0, "#7a3f6e"), (1, "#2f2c5c")])
        x.fillRect(0, H * 0.6, W, H * 0.22)
        for i in 0..<26 {
            let n = Double(i)
            let y = H * (0.61 + n * 0.008)
            let w = W * (0.18 - n * 0.005) * (0.7 + R() * 0.6)
            x.fillStyle = "rgba(255,210,150,\(js(0.5 - n * 0.016)))"
            x.fillRect(W * 0.5 - w / 2 + (R() - 0.5) * W * 0.03, y, w, H * 0.003)
        }
        // beach
        x.fillStyle = lin(x, 0, H * 0.8, 0, H, [(0, "#d9a27a"), (1, "#f1c9a1")])
        x.beginPath()
        x.moveTo(0, H * 0.84)
        x.quadraticCurveTo(W * 0.5, H * 0.79, W, H * 0.85)
        x.lineTo(W, H)
        x.lineTo(0, H)
        x.fill()
        x.strokeStyle = "rgba(255,255,255,.45)"
        x.lineWidth = W * 0.002
        x.beginPath()
        x.moveTo(0, H * 0.835)
        x.quadraticCurveTo(W * 0.5, H * 0.785, W, H * 0.845)
        x.stroke()
        // gulls
        x.strokeStyle = "rgba(40,20,50,.7)"
        x.lineWidth = W * 0.003
        for _ in 0..<4 {
            let bx = W * (0.18 + R() * 0.6)
            let by = H * (0.2 + R() * 0.2)
            let s = W * 0.015
            x.beginPath()
            x.moveTo(bx - s, by)
            x.quadraticCurveTo(bx - s / 2, by - s / 2, bx, by)
            x.quadraticCurveTo(bx + s / 2, by - s / 2, bx + s, by)
            x.stroke()
        }
    }

    static func studioCream(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, rad(x, W * 0.5, H * 0.42, W * 0.05, W * 0.8, [(0, "#f6efe4"), (0.7, "#e2d6c4"), (1, "#bfae96")]))
        x.fillStyle = lin(x, 0, H * 0.78, 0, H, [(0, clear), (1, "rgba(90,70,50,.25)")])
        x.fillRect(0, H * 0.78, W, H * 0.22)
    }

    static func studioNavy(_ x: Canvas2D, _ W: Double, _ H: Double, _ R: Rand) {
        fillAll(x, W, H, rad(x, W * 0.5, H * 0.42, W * 0.05, W * 0.8, [(0, "#3a4c86"), (0.7, "#1d2754"), (1, "#0c1230")]))
        x.fillStyle = lin(x, 0, H * 0.78, 0, H, [(0, clear), (1, "rgba(0,0,0,.35)")])
        x.fillRect(0, H * 0.78, W, H * 0.22)
    }
}
