import Foundation

/// Writes every drawing call down instead of drawing it. `apple/tools/engine-parity` plays the list on a real web canvas and
/// compares the picture with the one the web app draws, so the Swift drawing code is checked pixel by pixel without a Mac.
public final class RecordingCanvas: Canvas2D {
    public final class Tape {
        public var lines: [String] = []
        public var nextID = 0
        /// Text widths measured by a browser: "font|text" → width. Missing pairs are collected in `unmeasured`.
        public var widths: [String: Double] = [:]
        public var unmeasured: Set<String> = []
        public init() {}
    }
    public let tape: Tape
    public let id: Int

    public init(width: Int, height: Int, tape: Tape) {
        self.tape = tape
        id = tape.nextID
        tape.nextID += 1
        super.init(width: width, height: height)
        tape.lines.append("[\(id),\"canvas\",\(self.width),\(self.height)]")
    }

    private func num(_ v: Double) -> String { v.isFinite ? (v == v.rounded() && abs(v) < 1e15 ? String(Int64(v)) : "\(v)") : "null" }
    private func str(_ s: String) -> String {
        var out = "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            default: if u.value < 32 { out += String(format: "\\u%04x", u.value) } else { out.unicodeScalars.append(u) }
            }
        }
        return out + "\""
    }
    private func op(_ name: String, _ args: [String]) { tape.lines.append("[\(id),\"\(name)\"" + args.map { "," + $0 }.joined() + "]") }
    private func call(_ name: String, _ args: Double...) { op(name, args.map(num)) }
    private func image(_ i: any CanvasImage) -> String {
        if let c = i as? RecordingCanvas { return "[\"canvas\",\(c.id)]" }
        if let s = i as? StubImage { return "[\"image\",\(str(s.name))]" }
        return "null"
    }
    private func paint(_ p: any CanvasPaint) -> String {
        if let s = p as? String { return str(s) }
        if let g = p as? CanvasGradient {
            let stops = g.stops.map { "[\(num($0.offset)),\(str($0.color))]" }.joined(separator: ",")
            switch g.shape {
            case let .linear(a, b, c, d): return "{\"linear\":[\([a, b, c, d].map(num).joined(separator: ","))],\"stops\":[\(stops)]}"
            case let .radial(a, b, c, d, e, f): return "{\"radial\":[\([a, b, c, d, e, f].map(num).joined(separator: ","))],\"stops\":[\(stops)]}"
            }
        }
        if let p = p as? CanvasPattern { return "{\"pattern\":\(image(p.image)),\"repeat\":\(str(p.repetition))}" }
        return "null"
    }

    public override func didSet(_ key: Key) {
        let v: String
        switch key {
        case .fillStyle: v = paint(state.fillStyle)
        case .strokeStyle: v = paint(state.strokeStyle)
        case .lineWidth: v = num(state.lineWidth)
        case .lineCap: v = str(state.lineCap)
        case .lineJoin: v = str(state.lineJoin)
        case .miterLimit: v = num(state.miterLimit)
        case .lineDash: v = "[" + state.lineDash.map(num).joined(separator: ",") + "]"
        case .lineDashOffset: v = num(state.lineDashOffset)
        case .globalAlpha: v = num(state.globalAlpha)
        case .globalCompositeOperation: v = str(state.globalCompositeOperation)
        case .shadowColor: v = str(state.shadowColor)
        case .shadowBlur: v = num(state.shadowBlur)
        case .shadowOffsetX: v = num(state.shadowOffsetX)
        case .shadowOffsetY: v = num(state.shadowOffsetY)
        case .font: v = str(state.font)
        case .textAlign: v = str(state.textAlign)
        case .textBaseline: v = str(state.textBaseline)
        case .letterSpacing: v = str(state.letterSpacing)
        case .imageSmoothingEnabled: v = state.imageSmoothingEnabled ? "true" : "false"
        case .imageSmoothingQuality: v = str(state.imageSmoothingQuality)
        }
        op("set", [str(key.rawValue), v])
    }

    public override func save() { super.save(); call("save") }
    public override func restore() { super.restore(); call("restore") }
    public override func resize(width: Int, height: Int) { super.resize(width: width, height: height); call("resize", Double(self.width), Double(self.height)) }
    public override func translate(_ x: Double, _ y: Double) { call("translate", x, y) }
    public override func rotate(_ angle: Double) { call("rotate", angle) }
    public override func scale(_ x: Double, _ y: Double) { call("scale", x, y) }
    public override func transform(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) { call("transform", a, b, c, d, e, f) }
    public override func setTransform(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) { call("setTransform", a, b, c, d, e, f) }
    public override func beginPath() { call("beginPath") }
    public override func closePath() { call("closePath") }
    public override func moveTo(_ x: Double, _ y: Double) { call("moveTo", x, y) }
    public override func lineTo(_ x: Double, _ y: Double) { call("lineTo", x, y) }
    public override func quadraticCurveTo(_ cx: Double, _ cy: Double, _ x: Double, _ y: Double) { call("quadraticCurveTo", cx, cy, x, y) }
    public override func bezierCurveTo(_ c1x: Double, _ c1y: Double, _ c2x: Double, _ c2y: Double, _ x: Double, _ y: Double) { call("bezierCurveTo", c1x, c1y, c2x, c2y, x, y) }
    public override func arc(_ x: Double, _ y: Double, _ r: Double, _ start: Double, _ end: Double, _ counterclockwise: Bool = false) { op("arc", [x, y, r, start, end].map(num) + [counterclockwise ? "true" : "false"]) }
    public override func arcTo(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ r: Double) { call("arcTo", x1, y1, x2, y2, r) }
    public override func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rotation: Double, _ start: Double, _ end: Double, _ counterclockwise: Bool = false) {
        op("ellipse", [x, y, rx, ry, rotation, start, end].map(num) + [counterclockwise ? "true" : "false"])
    }
    public override func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { call("rect", x, y, w, h) }
    public override func roundRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) { call("roundRect", x, y, w, h, r) }
    public override func fill(_ rule: String = "nonzero") { op("fill", [str(rule)]) }
    public override func stroke() { call("stroke") }
    public override func clip(_ rule: String = "nonzero") { op("clip", [str(rule)]) }
    public override func fillRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { call("fillRect", x, y, w, h) }
    public override func strokeRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { call("strokeRect", x, y, w, h) }
    public override func clearRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { call("clearRect", x, y, w, h) }
    public override func fillText(_ text: String, _ x: Double, _ y: Double, _ maxWidth: Double? = nil) { op("fillText", [str(text), num(x), num(y)] + (maxWidth.map { [num($0)] } ?? [])) }
    public override func strokeText(_ text: String, _ x: Double, _ y: Double, _ maxWidth: Double? = nil) { op("strokeText", [str(text), num(x), num(y)] + (maxWidth.map { [num($0)] } ?? [])) }
    public override func measureText(_ text: String) -> Double {
        let key = state.font + "|" + text
        if let w = tape.widths[key] { return w }
        tape.unmeasured.insert(key)
        return (Double(state.font.split(separator: "p").first.map(String.init) ?? "") ?? 16) * 0.55 * Double(text.count)
    }
    public override func drawImage(_ image: any CanvasImage, _ sx: Double, _ sy: Double, _ sw: Double, _ sh: Double, _ dx: Double, _ dy: Double, _ dw: Double, _ dh: Double) {
        op("drawImage", [self.image(image)] + [sx, sy, sw, sh, dx, dy, dw, dh].map(num))
    }
}

/// Stands in for a photo while recording: the player draws the picture with the same name.
public final class StubImage: CanvasImage {
    public let name: String
    public let pixelWidth: Double
    public let pixelHeight: Double
    public init(_ name: String, _ width: Double, _ height: Double) { self.name = name; pixelWidth = width; pixelHeight = height }
}
