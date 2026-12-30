import Foundation
import MomentEngine
import MomentServices

/// The pen chosen last, kept for the next strip (js/doodle.js, the same key and form).
struct DoodleOptions: Codable, Equatable {
    static let key = "momentcut:doodle:v1"
    var tool = DoodleStroke.Tool.pen
    var color = "#e0344a"
    var size = 6.0
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let v = try? c.decode(DoodleStroke.Tool.self, forKey: .tool) { tool = v }
        if let v = try? c.decode(String.self, forKey: .color), v.wholeMatch(of: #/\#[0-9a-fA-F]{6}/#) != nil { color = v }
        if let v = try? c.decode(Double.self, forKey: .size), v.isFinite { size = min(30, max(1, v)) }
    }
}

extension EditModel {
    // MARK: pens

    public static let doodleTools = DoodleStroke.Tool.allCases
    public static func name(_ tool: DoodleStroke.Tool) -> String {
        switch tool {
        case .pen: L("펜")
        case .brush: L("붓")
        case .highlighter: L("형광펜")
        case .eraser: L("지우개")
        }
    }
    public var doodleTool: DoodleStroke.Tool { get { doodle.tool } set { doodle.tool = newValue } }
    public static let doodleColors: [(hex: String, name: String)] = [
        ("#ffffff", "흰색"), ("#1b1b22", "검정"), ("#e0344a", "빨강"), ("#ff8fb1", "분홍"), ("#ffb347", "주황"), ("#f2c14e", "금색"),
        ("#ffe14d", "노랑"), ("#3fb27f", "초록"), ("#6cc4ff", "하늘"), ("#3d5afe", "파랑"), ("#9b6cff", "보라"),
    ]
    /// One of `doodleColors` or an own one. Choosing a colour puts the eraser away.
    public var doodleColor: String { get { doodle.color } set { doodle.color = newValue.lowercased(); if doodle.tool == .eraser { doodle.tool = .pen } } }
    public static let doodleWidths = 1.0...30
    /// 가늘게, 보통, 굵게
    public static let doodleSteps = [3.0, 6, 11]
    public var doodleWidth: Double { get { doodle.size } set { doodle.size = min(30, max(1, newValue)) } }

    // MARK: drawing

    public var hasDoodle: Bool { !work.strokes.isEmpty }
    /// For the tool's button: "낙서" or "낙서 (그린 것 있음)"
    public var doodleLabel: String { hasDoodle ? L("낙서 (그린 것 있음)") : L("낙서") }

    /// A finger or the pencil touches the picture at x, y (0…1 of it). `time` in seconds, `pressure` 0…1 from the pencil only.
    public func startStroke(finger id: Int, x: Double, y: Double, time: Double, pressure: Double? = nil, isPencil: Bool = false) {
        guard tool == .doodle else { return }
        if isPencil { pencilAt = now() } else if now().timeIntervalSince(pencilAt) < 1.5 { return }   // the palm next to the pencil
        // A second finger means zooming or scrolling, not drawing.
        guard live == nil else { if finger != id { cancelStroke() }; return }
        guard work.strokes.count < Doodle.maxStrokes else { return talk.say(L("낙서가 너무 많아요. 몇 개를 지운 뒤 그려 주세요")) }
        finger = id
        live = DoodlePen(tool: doodle.tool, color: doodle.color, size: doodle.size, layout: layout)
        live?.add(x, y, time: time, pressure: pressure)
    }
    public func moveStroke(finger id: Int, x: Double, y: Double, time: Double, pressure: Double? = nil, isPencil: Bool = false) {
        guard finger == id, live != nil else { return }
        if isPencil { pencilAt = now() }
        live?.add(x, y, time: time, pressure: pressure)
    }
    /// `cancelled`: the system took the touch away. Then a stroke that has hardly begun was none.
    public func endStroke(finger id: Int, cancelled: Bool = false) {
        guard finger == id, let pen = live else { return }
        live = nil; finger = nil
        guard !(cancelled && pen.isTooShortToKeep), !pen.stroke.p.isEmpty else { return }
        work.change { work.strokes.append(pen.stroke) }
    }
    func cancelStroke() { live = nil; finger = nil }
    /// 모두 지우기. Undo brings it back.
    public func clearDoodle() { cancelStroke(); if hasDoodle { work.change { work.strokes = [] } } }
    /// 그리기 끝: back to the tool before.
    public func finishDrawing() { cancelStroke(); if tool == .doodle { tool = beforeDoodle } }

    /// The drawing alone with the stroke under the finger, transparent, for over the picture while 낙서 is open.
    public func doodle(width: Int, height: Int) -> any CanvasImage {
        let L = layout, strokes = work.strokes
        // The eraser and the highlighter work on what is under them, so the live stroke is drawn with the others.
        if let live { return DoodleLayer(strokes + [live.stroke]).picture(width, height, L) }
        if let d = drawnStrokes, d.size == (width, height), d.strokes == strokes { return d.picture }
        let picture = DoodleLayer(strokes).picture(width, height, L)
        drawnStrokes = (size: (width, height), strokes: strokes, picture: picture)
        return picture
    }
}
