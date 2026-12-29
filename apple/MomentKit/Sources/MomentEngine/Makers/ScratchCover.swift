import Foundation

/// The cover over a gift that is scratched away with a finger (js/gift.js `mountScratch`), and the confetti when it opens.
public final class ScratchCover {
    public enum Look: String, CaseIterable, Sendable { case gold, snow, hanji, rose }

    /// Lies over the photo; scratched places are transparent.
    public let canvas: Canvas2D
    /// Part of the cover that is gone, 0…1.
    public var progress: Double { Double(cleared) / Double(cells.count) }
    public var isOpen: Bool { progress >= threshold }
    private let threshold: Double
    private let cw: Double, ch: Double, dpr: Double
    private let cols = 16, rows: Int
    private var cells: [Bool]
    private var cleared = 0

    /// - Parameters:
    ///   - width, height: size on the screen in points
    ///   - photo: size of the photo, for the grid that measures the progress
    ///   - scale: pixels per point, at most 2
    ///   - title: the line on the cover, already in the right language
    public init(width: Double, height: Double, photo: (w: Double, h: Double), scale: Double, cover: Look, title: String, threshold: Double = 0.55) {
        cw = jsRound(width)
        ch = jsRound(height)
        dpr = min(2, scale)
        self.threshold = threshold
        rows = max(4, Int(jsRound(Double(cols) * photo.h / photo.w)))
        cells = [Bool](repeating: false, count: cols * rows)
        canvas = Engine.makeCanvas(max(1, Int(jsRound(cw * dpr))), max(1, Int(jsRound(ch * dpr))))
        Self.paint(canvas, cover, title, dpr)
    }

    static func paint(_ c: Canvas2D, _ cover: Look, _ title: String, _ dpr: Double) {
        let w = Double(c.width), h = Double(c.height), R = lcg(7)
        c.save()
        defer { c.restore() }
        let g = cover == .snow ? c.createLinearGradient(0, 0, 0, h) : c.createLinearGradient(0, 0, w, h)
        let stops: [(Double, String)] = switch cover {
        case .snow: [(0, "#cfe0f3"), (1, "#f7fbff")]
        case .hanji: [(0, "#efe2c4"), (1, "#e4d2ab")]
        case .rose: [(0, "#f4b6c4"), (1, "#fbe4ea")]
        case .gold: [(0, "#a77a22"), (0.45, "#f3d27a"), (0.55, "#fbe7a6"), (1, "#b8892b")]
        }
        for (offset, color) in stops { g.addColorStop(offset, color) }
        c.fillStyle = g
        c.fillRect(0, 0, w, h)
        let k = w / 400
        for _ in 0..<70 {
            let x = R() * w, y = R() * h, s = (2 + R() * 6) * k
            c.globalAlpha = 0.25 + R() * 0.35
            c.beginPath()
            switch cover {
            case .snow:
                c.fillStyle = "#ffffff"
                c.arc(x, y, s, 0, 7)
                c.fill()
            case .hanji:
                c.strokeStyle = "rgba(140,110,60,.5)"
                c.lineWidth = k
                c.moveTo(x, y)
                c.quadraticCurveTo(x + s * 3, y + s, x + s * 6, y - s)
                c.stroke()
            case .rose:
                c.fillStyle = "#e37791"
                c.ellipse(x, y, s * 1.6, s, R() * 3, 0, 7)
                c.fill()
            case .gold:
                c.strokeStyle = "rgba(255,255,255,.7)"
                c.lineWidth = k * 1.2
                c.moveTo(x - s * 2, y + s * 2)
                c.lineTo(x + s * 2, y - s * 2)
                c.stroke()
            }
        }
        c.globalAlpha = 1
        c.fillStyle = switch cover {
        case .gold: "#5a3d07"
        case .hanji: "#6b4a1e"
        case .rose: "#7a2a3f"
        case .snow: "#24406a"
        }
        c.textAlign = "center"
        c.textBaseline = "middle"
        let fs = max(14, min(w / 11, 34 * dpr))
        c.font = "600 \(js(fs))px 'IBM Plex Sans KR','Apple SD Gothic Neo','Malgun Gothic',sans-serif"
        c.fillText(title, w / 2, h / 2 - fs * 0.7)
        c.font = "\(js(fs * 1.6))px serif"
        c.fillText("✨", w / 2, h / 2 + fs * 1.1)
        c.font = "italic \(js(fs * 0.7))px 'Playfair Display',Georgia,serif"
        c.globalAlpha = 0.7
        c.fillText("Moment Cut", w / 2, h - fs * 1.2)
    }

    /// Scratches from one point to another, in points of the card. The same point twice makes a dot.
    public func scratch(from a: (x: Double, y: Double), to b: (x: Double, y: Double)) {
        let c = canvas
        saved(c) {
            c.globalCompositeOperation = "destination-out"
            c.lineCap = "round"
            c.lineJoin = "round"
            c.lineWidth = cw * 0.15 * dpr
            c.beginPath()
            c.moveTo(a.x * dpr, a.y * dpr)
            c.lineTo(b.x * dpr + 0.01, b.y * dpr)
            c.stroke()
        }
        let steps = max(1, (hypot(b.x - a.x, b.y - a.y) / (cw * 0.03)).rounded(.up))
        for i in 0...Int(steps) {
            mark(a.x + (b.x - a.x) * Double(i) / steps, a.y + (b.y - a.y) * Double(i) / steps)
        }
    }
    /// Notes which cells of the coarse grid are gone.
    private func mark(_ px: Double, _ py: Double) {
        let r = cw * 0.075
        func cell(_ v: Double, _ length: Double, _ n: Int) -> Int { Int((v / length * Double(n)).rounded(.down)) }
        let x0 = max(0, cell(px - r, cw, cols)), x1 = min(cols - 1, cell(px + r, cw, cols))
        let y0 = max(0, cell(py - r, ch, rows)), y1 = min(rows - 1, cell(py + r, ch, rows))
        if x0 > x1 || y0 > y1 { return }
        for y in y0...y1 {
            for x in x0...x1 {
                let dx = (Double(x) + 0.5) * cw / Double(cols) - px, dy = (Double(y) + 0.5) * ch / Double(rows) - py
                if dx * dx + dy * dy <= r * r && !cells[y * cols + x] {
                    cells[y * cols + x] = true
                    cleared += 1
                }
            }
        }
    }
}

/// Paper rain over the whole screen for 1.8 seconds.
public struct ConfettiBurst {
    public static let duration = 1.8
    private struct Piece { var x, y, vx, vy, s, r, vr: Double; var c: String }
    private var pieces: [Piece] = []

    /// Starts at the point (ox, oy).
    public init(_ ox: Double, _ oy: Double) {
        let R = lcg(99), cols = ["#f2c14e", "#ff8fa3", "#9ad0ff", "#b6f0c2", "#ffffff"]
        for i in 0..<90 {
            let vx = (R() - 0.5) * 12, vy = -4 - R() * 9, s = 4 + R() * 5, r = R() * 6
            pieces.append(Piece(x: ox, y: oy, vx: vx, vy: vy, s: s, r: r, vr: (R() - 0.5) * 0.4, c: cols[i % cols.count]))
        }
    }
    /// Moves the pieces one step (60 a second) and draws them. `t` is the time since the start in seconds.
    public mutating func step(_ c: Canvas2D, _ t: Double) {
        c.clearRect(0, 0, Double(c.width), Double(c.height))
        for i in pieces.indices {
            pieces[i].vy += 0.35
            pieces[i].x += pieces[i].vx
            pieces[i].y += pieces[i].vy
            pieces[i].r += pieces[i].vr
            let p = pieces[i]
            saved(c) {
                c.translate(p.x, p.y)
                c.rotate(p.r)
                c.globalAlpha = max(0, 1 - t / Self.duration)
                c.fillStyle = p.c
                c.fillRect(-p.s / 2, -p.s / 4, p.s, p.s / 2)
            }
        }
    }
}
