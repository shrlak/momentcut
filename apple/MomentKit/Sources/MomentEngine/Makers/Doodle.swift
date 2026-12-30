import Foundation

/// Handwriting on the finished strip (js/doodle.js): the strokes, the pens, undo and redo, and the picture of it.

/// One stroke. The JSON is the same as in the web app.
public struct DoodleStroke: Codable, Equatable, Sendable {
    public enum Tool: String, Codable, CaseIterable, Sendable {
        /// 펜: the width follows the pressure of an Apple Pencil
        case pen
        /// 붓: the width follows speed and pressure
        case brush
        /// 형광펜: see-through
        case highlighter = "hl"
        /// 지우개: erases only the doodle, never the photo
        case eraser
    }
    public var t: Tool
    /// colour
    public var c: String
    /// width in layout units
    public var s: Double
    /// x, y, width factor, x, y, width factor … in units of a strip of the size lw × lh
    public var p: [Double]
    public var lw: Double
    public var lh: Double
    public init(t: Tool, c: String, s: Double, p: [Double] = [], lw: Double, lh: Double) {
        self.t = t; self.c = c; self.s = s; self.p = p; self.lw = lw; self.lh = lh
    }
}

/// Takes the points of one finger, pencil or mouse and makes a stroke from them.
public struct DoodlePen {
    public static let maxPoints = 4000
    public private(set) var stroke: DoodleStroke
    private var last: (x: Double, y: Double, t: Double, w: Double)?

    /// `size` is the chosen width (1…30); `layout` is the strip that is drawn on.
    public init(tool: DoodleStroke.Tool, color: String, size: Double, layout L: StripLayout) {
        stroke = DoodleStroke(t: tool, c: color, s: jsRound(size * (L.k == 0 ? 1 : L.k) * 10) / 10, lw: L.W, lh: L.H)
    }

    /// Adds a point.
    /// - Parameters:
    ///   - fx, fy: place on the strip, 0…1
    ///   - time: milliseconds
    ///   - pressure: 0…1 from a pencil, nil for fingers and mice
    public mutating func add(_ fx: Double, _ fy: Double, time t: Double, pressure: Double? = nil) {
        let x = fx * stroke.lw, y = fy * stroke.lh
        let isPencil = pressure != nil
        let force = pressure.map { $0 > 0 ? $0 : 0.5 } ?? 0.5
        if let last {
            let dx = x - last.x, dy = y - last.y
            if dx * dx + dy * dy < 0.36 { return }
        }
        var w = 1.0
        if stroke.t == .pen {
            w = isPencil ? clamp(0.45 + force * 1.1, 0.35, 1.6) : 1
        } else if stroke.t == .brush {
            var speed = 0.0
            if let last {
                let dt = max(1, t - last.t)
                speed = hypot(x - last.x, y - last.y) / dt / max(1, stroke.s / 4)
            }
            let target = clamp(1.55 - speed * 1.4, 0.3, 1.55) * (isPencil ? clamp(0.35 + force * 1.3, 0.3, 1.6) : 1)
            w = last.map { $0.w * 0.55 + target * 0.45 } ?? 0.55
        }
        if stroke.p.count / 3 >= Self.maxPoints { return }
        stroke.p += [jsRound(x * 10) / 10, jsRound(y * 10) / 10, jsRound(w * 100) / 100]
        last = (x, y, t, w)
    }
    /// A touch that the system took back leaves nothing behind when it was shorter than this.
    public var isTooShortToKeep: Bool { stroke.p.count < 9 }
}

/// All strokes of one strip, with undo and redo.
public struct Doodle: Equatable, Sendable {
    public static let maxStrokes = 600
    public private(set) var strokes: [DoodleStroke] = []
    /// Changes with every change of the drawing.
    public private(set) var version = 0

    private enum Step: Equatable, Sendable { case add(DoodleStroke), clear([DoodleStroke]) }
    private var undoList: [Step] = []
    private var redoList: [Step] = []

    public init() {}
    public var isEmpty: Bool { strokes.isEmpty }
    public var canUndo: Bool { !undoList.isEmpty }
    public var canRedo: Bool { !redoList.isEmpty }

    /// false when there are already too many strokes, or when the stroke has no points.
    @discardableResult public mutating func add(_ stroke: DoodleStroke) -> Bool {
        guard !stroke.p.isEmpty, strokes.count < Self.maxStrokes else { return false }
        strokes.append(stroke)
        undoList.append(.add(stroke))
        redoList = []
        version += 1
        return true
    }
    @discardableResult public mutating func undo() -> Bool {
        guard let step = undoList.popLast() else { return false }
        switch step {
        case let .add(stroke): if let i = strokes.lastIndex(of: stroke) { strokes.remove(at: i) }
        case let .clear(list): strokes = list
        }
        redoList.append(step)
        version += 1
        return true
    }
    @discardableResult public mutating func redo() -> Bool {
        guard let step = redoList.popLast() else { return false }
        switch step {
        case let .add(stroke): strokes.append(stroke)
        case .clear: strokes = []
        }
        undoList.append(step)
        version += 1
        return true
    }
    /// Removes all strokes; undo brings them back.
    @discardableResult public mutating func clear() -> Bool {
        guard !strokes.isEmpty else { return false }
        undoList.append(.clear(strokes))
        strokes = []
        redoList = []
        version += 1
        return true
    }
    /// A new strip: nothing to undo either.
    public mutating func reset() {
        self = Doodle(version: version + 1)
    }
    private init(version: Int) { self.version = version }
}

/// Draws one stroke on a canvas that shows a strip of the size LW × LH at `k` pixels per unit.
/// A stroke that was made on another layout is scaled to fit.
public func drawStroke(_ x: Canvas2D, _ st: DoodleStroke, _ k: Double, _ LW: Double, _ LH: Double) {
    let P = st.p, n = P.count / 3
    if n == 0 { return }
    let sc = min(LW / st.lw, LH / st.lh)
    let ox = (LW - st.lw * sc) / 2, oy = (LH - st.lh * sc) / 2
    x.save()
    defer { x.restore() }
    x.setTransform(k * sc, 0, 0, k * sc, k * ox, k * oy)
    x.lineCap = "round"
    x.lineJoin = "round"
    let isEraser = st.t == .eraser, isHighlighter = st.t == .highlighter
    if isEraser { x.globalCompositeOperation = "destination-out" }
    x.fillStyle = isEraser ? "#000" : st.c
    x.strokeStyle = isEraser ? "#000" : st.c
    if isHighlighter { x.globalAlpha = 0.4 }
    let base = st.s * (isHighlighter ? 2.8 : isEraser ? 2.4 : 1)
    if n == 1 {
        x.beginPath()
        x.arc(P[0], P[1], max(0.5, base * P[2] / 2), 0, .pi * 2)
        x.fill()
        return
    }
    func mx(_ i: Int) -> Double { (P[i * 3] + P[(i + 1) * 3]) / 2 }
    func my(_ i: Int) -> Double { (P[i * 3 + 1] + P[(i + 1) * 3 + 1]) / 2 }
    let isUniform = isHighlighter || isEraser || (1..<n).allSatisfy { abs(P[$0 * 3 + 2] - P[2]) <= 0.02 }
    if isUniform {
        x.lineWidth = base * P[2]
        x.beginPath()
        x.moveTo(P[0], P[1])
        if n == 2 {
            x.lineTo(P[3], P[4])
        } else {
            x.lineTo(mx(0), my(0))
            for i in 1..<(n - 1) { x.quadraticCurveTo(P[i * 3], P[i * 3 + 1], mx(i), my(i)) }
            x.lineTo(P[(n - 1) * 3], P[(n - 1) * 3 + 1])
        }
        x.stroke()
        return
    }
    for i in 0..<n {
        x.lineWidth = max(0.4, base * P[i * 3 + 2])
        x.beginPath()
        if i == 0 {
            x.moveTo(P[0], P[1])
            x.lineTo(mx(0), my(0))
        } else if i == n - 1 {
            x.moveTo(mx(n - 2), my(n - 2))
            x.lineTo(P[i * 3], P[i * 3 + 1])
        } else {
            x.moveTo(mx(i - 1), my(i - 1))
            x.quadraticCurveTo(P[i * 3], P[i * 3 + 1], mx(i), my(i))
        }
        x.stroke()
    }
}

/// Draws strokes for `compose(layers:)`, over the stickers. It keeps the last two pictures, so that a redraw of the strip is cheap.
/// Erasing works because the doodle has its own canvas.
public final class DoodleLayer: StripLayer {
    private let strokes: [DoodleStroke]
    private var pictures: [(key: String, canvas: Canvas2D)] = []
    public init(_ strokes: [DoodleStroke]) { self.strokes = strokes }

    /// The strokes alone on a transparent canvas of the given size.
    public func picture(_ W: Int, _ H: Int, _ L: StripLayout) -> Canvas2D {
        let key = "\(W)x\(H):\(L.W)x\(L.H)"
        if let done = pictures.first(where: { $0.key == key }) { return done.canvas }
        if pictures.count >= 2 { pictures.removeFirst() }
        let c = Engine.makeCanvas(max(1, W), max(1, H))
        for s in strokes { drawStroke(c, s, Double(W) / L.W, L.W, L.H) }
        pictures.append((key, c))
        return c
    }
    public func draw(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, scale: Double, stage: LayerStage) {
        guard stage == .top, !strokes.isEmpty else { return }
        ctx.drawImage(picture(Int(jsRound(L.W * scale)), Int(jsRound(L.H * scale)), L), 0, 0, L.W, L.H)
    }
}
