import Foundation

/// The strip layouts (4, 6 and 9 photos), where their photos and footers are, and how many photos are taken for each.

public struct LayoutOption: Identifiable, Equatable, Sendable {
    public let id: String
    /// photos in the frame
    public let n: Int
    public let name: String
    public let grid: String
}

public let LAYOUTS: [LayoutOption] = [
    LayoutOption(id: "strip", n: 4, name: "세로", grid: "1×4"),
    LayoutOption(id: "wide", n: 4, name: "가로", grid: "4×1"),
    LayoutOption(id: "square", n: 4, name: "사각형", grid: "2×2"),
    LayoutOption(id: "grid6", n: 6, name: "세로", grid: "2×3"),
    LayoutOption(id: "grid6w", n: 6, name: "가로", grid: "3×2"),
    LayoutOption(id: "grid9", n: 9, name: "사각형", grid: "3×3"),
]
public let PHOTO_COUNTS = [4, 6, 9]
public let SHOTS = 8
/// Photos taken per session. Every count keeps at least 3 spares, and the pick screen fills whole rows.
public let SHOT_PLAN = [4: SHOTS, 6: 10, 9: 12]
public let COUNT_WORD = [4: "네", 6: "여섯", 9: "아홉"]

private struct GridGeometry {
    let W: Double, H: Double, k: Double
    let cols: Int, rows: Int
    let m: Double, g: Double, top: Double, w: Double, h: Double
}

// Group grids: 3:4 portrait, 3:2 landscape, 1:1. Photos stay 4:3 and the footer is close to the one of "square",
// so titles, dates and the bottom decorations keep the size they have there.
private let GRID_GEO: [String: GridGeometry] = [
    "grid6": GridGeometry(W: 1200, H: 1600, k: 1.7, cols: 2, rows: 3, m: 50, g: 24, top: 56, w: 538, h: 403),
    "grid6w": GridGeometry(W: 1800, H: 1200, k: 1.75, cols: 3, rows: 2, m: 60, g: 24, top: 60, w: 544, h: 408),
    "grid9": GridGeometry(W: 1200, H: 1200, k: 1.7, cols: 3, rows: 3, m: 47, g: 22, top: 48, w: 354, h: 265),
]

private func gridSlots(_ n: Int, _ cols: Int, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ g: Double) -> [StripLayout.Slot] {
    (0..<n).map { i in
        StripLayout.Slot(x: x + Double(i % cols) * (w + g), y: y + Double(i / cols) * (h + g), w: w, h: h)
    }
}

private func gridLayout(_ type: String, _ G: GridGeometry) -> StripLayout {
    let n = G.cols * G.rows
    let footerY = G.top + Double(G.rows) * G.h + Double(G.rows - 1) * G.g
    return StripLayout(type: type, k: G.k, ty: [0.38, 0.6, 0.8], W: G.W, H: G.H,
                       slots: gridSlots(n, G.cols, G.m, G.top, G.w, G.h, G.g),
                       footer: .init(y: footerY, h: G.H - footerY), n: n, cols: G.cols, rows: G.rows)
}

/// A layout as designed. An unknown name gives "strip".
public func baseLayout(_ type: String) -> StripLayout {
    if let G = GRID_GEO[type] { return gridLayout(type, G) }
    switch type {
    case "square":
        let m = 50.0, g = 24.0, w = 538.0, h = 403.0, top = 50.0
        let footerY = top + 2 * h + g
        return StripLayout(type: type, k: 1.7, ty: [0.38, 0.6, 0.8], W: 1200, H: 1200, slots: gridSlots(4, 2, m, top, w, h, g),
                           footer: .init(y: footerY, h: 1200 - footerY), n: 4, cols: 2, rows: 2)
    case "wide":
        let m = 40.0, g = 20.0, w = 420.0, h = 315.0, top = 40.0
        return StripLayout(type: type, k: 1.1, ty: [0.42, 0.68, 0.88], W: 2 * m + 4 * w + 3 * g, H: top + h + 150,
                           slots: gridSlots(4, 4, m, top, w, h, g), footer: .init(y: top + h, h: 150), n: 4, cols: 4, rows: 1)
    default:
        let m = 40.0, w = 520.0, h = 390.0, g = 20.0, top = 50.0
        let footerY = top + 4 * h + 3 * g
        return StripLayout(type: "strip", k: 1, ty: [0.42, 0.68, 0.88], W: 600, H: 1800, slots: gridSlots(4, 1, m, top, w, h, g),
                           footer: .init(y: footerY, h: 1800 - footerY), n: 4, cols: 1, rows: 4)
    }
}

/// The layout with the frame studio's own photo gap (`slotGap`) and margin (`slotMargin`), if the frame sets them.
public func getLayout(_ type: String, _ cfg: FrameConfig? = nil) -> StripLayout {
    var L = baseLayout(type)
    guard let cfg else { return L }
    let gap = cfg.slotGap.flatMap { $0.isFinite ? $0 : nil }
    let margin = cfg.slotMargin.flatMap { $0.isFinite && $0 != 0 ? $0 : nil }
    if gap == nil && margin == nil { return L }

    let S = L.slots, k = L.k, first = S[0], last = S[S.count - 1]
    let cols = Double(L.cols), rows = Double(L.rows)
    let x0 = first.x, y0 = first.y
    let x1 = last.x + last.w, y1 = last.y + last.h
    let g0 = L.cols > 1 ? S[1].x - x0 - first.w : S[1].y - y0 - first.h
    var d = 0.0
    if let margin {
        let most = min(x1 - x0, y1 - y0) / 5
        d = max(-min(x0, y0), min(margin * k, most))
    }
    let g = gap.map { max(0, min($0 * k, 100 * k)) } ?? g0
    let ax = x0 + d, ay = y0 + d
    let aw = x1 - x0 - 2 * d
    let ah = y1 - ay - max(d, 0)
    var w = (aw - (cols - 1) * g) / cols
    var h = (ah - (rows - 1) * g) / rows
    if w / h > 1.45 { w = h * 1.45 }
    if w / h < 1.25 { h = w / 1.25 }
    let ox = ax + (aw - (cols * w + (cols - 1) * g)) / 2
    let oy = ay + (ah - (rows * h + (rows - 1) * g)) / 2
    L.slots = gridSlots(S.count, L.cols, ox, oy, w, h, g)
    return L
}

public func layInfo(_ id: String) -> LayoutOption { LAYOUTS.first { $0.id == id } ?? LAYOUTS[0] }
public func isLayout(_ id: String) -> Bool { LAYOUTS.contains { $0.id == id } }
public func photoCount(_ layout: String) -> Int { layInfo(layout).n }
public func shotCount(_ layout: String) -> Int { SHOT_PLAN[photoCount(layout)] ?? SHOTS }
public func layoutsFor(_ n: Int) -> [LayoutOption] { LAYOUTS.filter { $0.n == n } }
public func layoutName(_ id: String) -> String {
    let l = layInfo(id)
    return l.n == 4 ? l.name : "\(l.n)컷 \(l.name)"
}

/// The same shape in another photo count. 6 photos have no 사각형 (gives 세로), 9 photos are 사각형 only.
/// `remembered` is the layout last used with that count, if there was one.
public func layoutForCount(_ n: Int, _ from: String, _ remembered: String? = nil) -> String {
    let list = layoutsFor(n)
    guard let first = list.first else { return "strip" }
    if let remembered, layInfo(remembered).n == n { return remembered }
    let name = layInfo(from).name
    if let same = list.first(where: { $0.name == name }) { return same.id }
    if name == "사각형", let tall = list.first(where: { $0.name == "세로" }) { return tall.id }
    return first.id
}
