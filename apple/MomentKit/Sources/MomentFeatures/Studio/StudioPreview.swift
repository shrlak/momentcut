import Foundation
import MomentEngine
import MomentServices

// The frame large on the screen: its shape, photos and size, and moving things on it with the finger, the pointer or the keys.
// Places on the frame are parts of its width and height, 0…1.

extension StudioModel {
    // MARK: shape and photos

    public var shape: FrameShape { .of(cfg.layout) }
    /// The shape is saved with the frame; the next shoot keeps its own.
    public func show(_ shape: FrameShape) {
        change("shape") { $0.layout = shape.id }
        middle = (0.5, 0.5)
    }
    public func show(count: Int) { show(shape.with(count: count)) }

    static let samples = sampleImages()
    /// There is a finished choice of photos, as many as this shape has places.
    public var hasOwnPhotos: Bool { own.images().count == shape.count }
    public var photos: Photos { get { hasOwnPhotos ? chosenPhotos : .sample } set { chosenPhotos = newValue } }
    var previewPhotos: [any CanvasImage] {
        guard photos == .own else { return Self.samples }
        if let ready = ownFiltered, ready.filter == cfg.filter { return ready.images }
        let new = own.images().map { filtered($0, cfg.filter) }
        ownFiltered = (cfg.filter, new)
        return new
    }

    /// The frame with photos in it, sharp for the size it is shown in. Without the mark of what is chosen: that is `selectionBox`.
    public var picture: any CanvasImage {
        let scale = drawScale, photos = photos, shows = plan.isOpen(.studio)
        if let drawn, drawn.scale == scale, drawn.photos == photos, drawn.showsPictures == shows, drawn.cfg == cfg { return drawn.picture }
        let canvas = Engine.makeCanvas(1, 1)
        compose(canvas, cfg, previewPhotos, scale: scale, layers: [StudioLayer(showsPictures: shows)])
        drawn = (cfg, scale, photos, shows, canvas)
        return canvas
    }
    /// A frame picture was read from the disk after the preview was drawn.
    public func forgetPicture() { drawn = nil }
    /// For VoiceOver: "프레임 미리보기 (세로). 글자 2개, 스티커 1개"
    public var pictureLabel: String { L("프레임 미리보기 ({0}). 글자 {1}개, 스티커 {2}개", shape.fullName, texts.count, stickers.count) }

    // MARK: size

    static let zooms = 0.5...4.0
    /// The view says how much room there is, in points without its margins, and how many pixels a point has.
    public func hasRoom(width: Double, height: Double, pixelsPerPoint: Double) {
        guard width > 0, height > 0, (width, height, pixelsPerPoint) != (room.width, room.height, self.pixelsPerPoint) else { return }
        room = (width, height)
        self.pixelsPerPoint = pixelsPerPoint
        look(at: middle)
    }
    /// Points per layout unit at 맞춤
    private var fit: Double {
        let L = getLayout(cfg.layout, cfg)
        return room.width > 0 ? min(room.width / L.W, room.height / L.H) : 0.4
    }
    private var drawScale: Double { min(3, max(0.15, fit * zoom * pixelsPerPoint)) }
    /// Size of the frame on the screen, in points.
    public var size: (width: Double, height: Double) {
        let L = getLayout(cfg.layout, cfg)
        return (L.W * fit * zoom, L.H * fit * zoom)
    }
    /// How far the middle of the frame lies from the middle of the view, in points.
    public var offset: (x: Double, y: Double) { ((0.5 - middle.x) * size.width, (0.5 - middle.y) * size.height) }

    private func zoom(to new: Double) {
        guard new.isFinite else { return }
        let z = min(Self.zooms.upperBound, max(Self.zooms.lowerBound, (new * 100).rounded() / 100))
        zoom = abs(z - 1) < 0.04 ? 1 : z
        look(at: middle)
    }
    private func look(at place: (x: Double, y: Double)) {
        func held(_ v: Double, _ room: Double, _ size: Double) -> Double {
            guard size > room, size > 0 else { return 0.5 }
            let half = room / size / 2
            return min(1 - half, max(half, v))
        }
        middle = (held(place.x, room.width, size.width), held(place.y, room.height, size.height))
    }
    public func zoomIn() { zoom(to: zoom * 1.25) }
    public func zoomOut() { zoom(to: zoom / 1.25) }
    public func zoomToFit() { zoom(to: 1) }
    /// One pixel of the saved PNG on one pixel of the screen
    public func zoomToReal() { zoom(to: EXPORT_SCALE / pixelsPerPoint / fit) }
    public var canZoomIn: Bool { zoom < Self.zooms.upperBound }
    public var canZoomOut: Bool { zoom > Self.zooms.lowerBound }
    /// Two fingers on the glass or the trackpad: `magnification` since they touched. What one finger moved before stays where it is.
    public func pinch(_ magnification: Double) {
        held = nil
        let start = pinchStart ?? zoom
        pinchStart = start
        zoom(to: start * magnification)
    }
    public func pinchEnded() { pinchStart = nil }
    /// The wheel of a mouse with ⌘ or Control
    public func wheel(_ deltaY: Double) { zoom(to: zoom * exp(-min(100, max(-100, deltaY)) * 0.004)) }
    /// Moves the enlarged frame in the view, by points.
    public func pan(x: Double, y: Double) {
        guard zoom > 1.01, size.width > 0 else { return }
        look(at: (middle.x - x / size.width, middle.y - y / size.height))
    }
    private var percent: Int { Int((fit * zoom * pixelsPerPoint / EXPORT_SCALE * 100).rounded()) }
    /// Share of the saved PNG's pixels: "맞춤 42%", "80%"
    public var zoomText: String { zoom == 1 ? L("맞춤 {0}%", percent) : "\(percent)%" }
    public var zoomLabel: String { L("확대 {0}%, 누르면 화면에 맞춰요", percent) }

    // MARK: choosing and moving

    /// A finger or the pointer went down. True: it holds a text or sticker, and `drag` moves it. False: the drag moves the view, see `pan`.
    @discardableResult public func press(x: Double, y: Double) -> Bool {
        guard leaving == nil, let key = hitLayer(x, y, cfg), let place = place(of: key) else {
            select(nil)
            return false
        }
        select(key)
        held = (key, x - place.x, y - place.y, false)
        return true
    }
    public func drag(x: Double, y: Double) {
        guard let held else { return }
        // The first movement is the step back, however long the drag takes.
        if !held.moved { holds(true) }
        self.held?.moved = true
        move(held.key, to: (x - held.dx, y - held.dy), kind: "drag")
    }
    public func release() {
        if held?.moved == true { holds(false) }
        held = nil
    }
    /// Arrow keys: 1 % of the frame, 5 % with Shift. Locked layers stay.
    func nudge(_ direction: KeyCommand.Direction, far: Bool) {
        guard let selection, let place = place(of: selection), !isLocked(cfg, selection) else { return }
        let d = far ? 0.05 : 0.01
        let (dx, dy) = switch direction { case .left: (-d, 0.0); case .right: (d, 0.0); case .up: (0.0, -d); case .down: (0.0, d) }
        move(selection, to: (place.x + dx, place.y + dy), kind: "nudge " + selection)
    }
    private func place(of key: String) -> (x: Double, y: Double)? {
        if let t = texts.first(where: { "t_" + $0.id == key }) { return (t.x, t.y) }
        return stickers.first { "p_" + $0.id == key }.map { ($0.x, $0.y) }
    }
    private func move(_ key: String, to place: (x: Double, y: Double), kind: String) {
        let x = min(1, max(0, place.x)), y = min(1, max(0, place.y))
        change(kind) {
            if let i = $0.texts?.firstIndex(where: { "t_" + $0.id == key }) { $0.texts![i].x = x; $0.texts![i].y = y }
            if let i = $0.frameStickers?.firstIndex(where: { "p_" + $0.id == key }) { $0.frameStickers![i].x = x; $0.frameStickers![i].y = y }
        }
    }

    /// The mark around the chosen text or sticker, for the view to draw over the picture: middle and size in parts of the frame, turned by `degrees`.
    public struct SelectionBox: Equatable, Sendable { public let x, y, width, height, degrees: Double }
    public var selectionBox: SelectionBox? {
        let L = getLayout(cfg.layout, cfg)
        if let t = selectedText {
            let font = TITLE_FONTS.first { $0.id == t.font } ?? TITLE_FONTS.first { $0.id == "jua" }!
            let pixels = t.size * L.k * font.m, canvas = Engine.makeCanvas(1, 1)
            canvas.font = font.f.replacingOccurrences(of: "{s}", with: "\(pixels)")
            return SelectionBox(x: t.x, y: t.y, width: (canvas.measureText(t.t) + 12 * L.k) / L.W, height: pixels * 1.24 / L.H, degrees: t.r)
        }
        if let p = selectedSticker {
            let side = p.s * L.k / p.k * 1.24
            return SelectionBox(x: p.x, y: p.y, width: side / L.W, height: side / L.H, degrees: p.r * 180 / .pi)
        }
        return nil
    }
}
