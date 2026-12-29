import Foundation
import MomentEngine
import MomentServices
import Observation

/// The strip on the workbench: what 꾸미기 changes and 완성 hands out, with one history over everything.
///
/// Frame, chosen photos and stickers live in `ShootSession`, because the other steps use them too; retouching, other backgrounds and drawings
/// live here. A new shoot (`ShootSession.id`) starts with none of them.
@MainActor @Observable public final class StripWork {
    /// A picture is the same when it is the same object.
    struct Picture: Equatable {
        let image: any CanvasImage
        static func == (a: Picture, b: Picture) -> Bool { a.image === b.image }
    }
    /// Everything that undo brings back.
    struct State: Equatable {
        var frame: FrameConfig
        /// The own photo behind the frame
        var background: Picture?
        var stickers: [Sticker]
        var chosen: [Int]
        /// By the shot's number: the retouching goes with the photo when it moves to another place, and stays when the photo is taken again.
        var edits: [Int: PhotoEdit]
        /// The own picture behind the person ("upload")
        var backdrop: Picture?
        var strokes: [DoodleStroke]
    }
    /// What is drawn on the strip but does not belong to it.
    struct Extras: Equatable {
        var stamp: DateStamp?
        var plate: MessagePlate?
        var missions: [String] = []
        var hasMark = false
        var language = "ko"
        var day = ""
    }
    /// Steps that are kept. The website kept 60, and only of the stickers.
    static let steps = 100

    public let session: ShootSession
    @ObservationIgnored let images: any ImageTools
    @ObservationIgnored let plans: any PlanGate
    @ObservationIgnored let person: any PersonMaskDevice
    public let stamp: StampModel
    @ObservationIgnored var plate: (StripLayout) -> MessagePlate? = { _ in nil }
    @ObservationIgnored var missionLayer: () -> (any StripLayer)? = { nil }
    @ObservationIgnored var framePicture: (String) -> Data? = { _ in nil }
    /// Called a moment after the last change: page colours, 이어서 하기, event album.
    @ObservationIgnored var onRest: () -> Void = {}
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let sleep: EventSleep

    var edits: [Int: PhotoEdit] = [:]
    var backdrop: Picture?
    var strokes: [DoodleStroke] = []

    private var undoList: [State] = []
    private var redoList: [State] = []
    /// The state after the last finished step.
    private var last: State?
    @ObservationIgnored private var shoot: UUID?
    @ObservationIgnored private var open: (key: String, at: Date)?
    @ObservationIgnored private var resting: Task<Void, Never>?

    init(session: ShootSession, images: any ImageTools, plans: any PlanGate, person: any PersonMaskDevice, stamp: StampModel, now: @escaping () -> Date = Date.init, sleep: @escaping EventSleep = eventSleep) {
        self.session = session; self.images = images; self.plans = plans; self.person = person; self.stamp = stamp; self.now = now; self.sleep = sleep
        settle()
    }

    // MARK: history

    var state: State {
        State(frame: session.frame, background: session.background.map(Picture.init), stickers: session.stickers, chosen: session.chosen, edits: edits.filter { $0.value != PhotoEdit() }, backdrop: backdrop, strokes: strokes)
    }
    /// A new shoot has nothing to undo, no retouching and no drawing.
    func settle() {
        guard shoot != session.id else { return }
        shoot = session.id
        // 이어서 하기 brings the decoration of the last time.
        let kept = session.decoration
        edits = kept?.edits ?? [:]; strokes = kept?.strokes ?? []; backdrop = session.restoredBackdrop.map(Picture.init); keptBackdrop = backdrop
        undoList = []; redoList = []; open = nil
        masks = [:]; editors = [:]; ready = [:]; drawn = nil
        last = session.isComplete ? state : nil
    }
    /// Does one step. With a `key`, changes with the same key become one step: a drag until `endStep()`, and with `pause` also typing or
    /// turning a wheel, until the person rests for that many seconds.
    func change(_ key: String? = nil, pause: Double = .infinity, _ body: () -> Void) {
        settle()
        if open == nil || open!.key != key || now().timeIntervalSince(open!.at) > pause { endStep() }
        body()
        if let key { open = (key, now()) } else { endStep() }
        rest()
    }
    /// The finger left the slider, the sticker or the text field. Also takes in what changed outside of 꾸미기, for example the photos chosen anew.
    func endStep() {
        open = nil
        // While photos are missing the strip is on its way to 고르기; the step ends when it comes back.
        guard session.isComplete else { return }
        let state = state
        guard let before = last else { last = state; return }
        guard state != before else { return }
        undoList.append(before)
        if undoList.count > Self.steps { undoList.removeFirst() }
        redoList = []
        last = state
    }
    var canUndo: Bool { !undoList.isEmpty || last != nil && session.isComplete && last != state }
    var canRedo: Bool { !redoList.isEmpty && last == state }
    func undo() -> Bool {
        settle(); endStep()
        guard let back = undoList.popLast(), let last else { return false }
        redoList.append(last)
        restore(back)
        return true
    }
    func redo() -> Bool {
        settle(); endStep()
        guard let next = redoList.popLast(), let last else { return false }
        undoList.append(last)
        restore(next)
        return true
    }
    private func restore(_ s: State) {
        if s.frame.edition != session.edition { session.use(s.frame) }
        if session.background.map(Picture.init) != s.background { session.setBackground(s.background?.image) }
        // Also remembers the shape for the next shoot.
        if s.frame.layout != session.frame.layout { session.use(layout: s.frame.layout) }
        session.frame = s.frame; session.stickers = s.stickers; session.choose(s.chosen)
        edits = s.edits; backdrop = s.backdrop; strokes = s.strokes
        last = state
        rest()
    }
    /// Something changed.
    func rest() {
        resting?.cancel()
        resting = Task { [weak self, sleep] in
            await sleep(0.35)
            if !Task.isCancelled { self?.onRest() }
        }
    }

    /// Retouching and drawings as they are written down; nil when there are none.
    var decoration: RecoveryStore.Decoration? {
        let edits = edits.filter { $0.value != PhotoEdit() }
        return edits.isEmpty && strokes.isEmpty ? nil : .init(edits: edits, strokes: strokes)
    }
    /// The backdrop on disk
    @ObservationIgnored var keptBackdrop: Picture?
    /// After 이어서 하기: photos with another background or smooth skin need to know where the people are.
    func findMissingPeople() {
        let shots = edits.filter { ($0.value.background != "none" || $0.value.skin > 0) && session.shots.indices.contains($0.key) }.map { session.shots[$0.key] }.filter { masks[$0.id] == nil }
        guard !shots.isEmpty else { return }
        Task { for shot in shots { _ = try? await findPerson(shot) }; rest() }
    }

    // MARK: people

    /// Grows with every photo that was searched, so that the strip is drawn again.
    private var searched = 0

    /// The people in each photo, looked for once.
    @ObservationIgnored private(set) var masks: [UUID: PixelData] = [:]
    @ObservationIgnored private var editors: [UUID: PhotoEditor] = [:]
    /// The person in a shot; nil when there is nobody. Throws when the device cannot look.
    func findPerson(_ shot: Shot) async throws -> PersonMask? {
        if masks[shot.id] == nil {
            masks[shot.id] = try await person.mask(of: shot.image, isFrame: false)
            editors[shot.id]?.mask = nil
            ready[shot.id] = nil; drawn = nil; made = nil; searched += 1
        }
        let mask = PersonMask(masks[shot.id]!)
        return mask.found ? mask : nil
    }

    // MARK: photos

    @ObservationIgnored private var ready: [UUID: (edit: PhotoEdit, backdrop: Picture?, filter: String, image: any CanvasImage)] = [:]
    /// A shot with its background, its retouching and the strip's filter.
    func photo(_ index: Int, filter: String? = nil) -> any CanvasImage {
        let shot = session.shots[index], edit = edits[index] ?? PhotoEdit(), filter = filter ?? session.frame.filter
        guard edit != PhotoEdit() || filterParams(filter) != nil else { return shot.image }
        if let r = ready[shot.id], r.edit == edit, r.backdrop == backdrop, r.filter == filter { return r.image }
        let editor = editors[shot.id] ?? PhotoEditor(shot.image)
        editors[shot.id] = editor
        if editor.mask == nil, let mask = masks[shot.id] { editor.mask = PersonMask(mask) }
        if editor.upload !== backdrop?.image { editor.upload = backdrop?.image }
        let image = filtered(editor.picture(edit) ?? shot.image, filter)
        ready[shot.id] = (edit, backdrop, filter, image)
        // Photos that were replaced, and those that are not in the strip: each one costs a few megabytes.
        let used = Set(session.photos.map(\.id) + [shot.id])
        ready = ready.filter { used.contains($0.key) }; editors = editors.filter { used.contains($0.key) }
        return image
    }
    var photos: [any CanvasImage] { session.chosen.map { photo($0) } }

    // MARK: drawing

    /// When the photos were taken: the stamp keeps this day, also when the strip is finished after midnight or resumed later.
    var day: Date { session.photos.first?.takenAt ?? now() }
    var extras: Extras {
        let frame = session.frame, L = getLayout(frame.layout, frame), stamp = stamp.stamp(day: day)
        return Extras(stamp: stamp, plate: plate(L), missions: missionLayer() == nil ? [] : session.chosen.map { (session.missions[$0] ?? "") + (session.doneMissions.contains($0) ? "+" : "") },
                      hasMark: hasMark, language: Localizer.shared.language.rawValue, day: stampDate())
    }
    /// The small "Moment Cut" in a corner of photos made without a plan.
    public var hasMark: Bool { AppConfig.freeWatermark && !plans.isOpen(.nomark) }
    /// Everything that lies on the strip besides the frame, the lowest first.
    func layers(_ extras: Extras, doodle: Bool = true) -> [any StripLayer] {
        var list: [any StripLayer] = [StudioLayer()]
        if let missions = missionLayer() { list.append(missions) }
        var corner = ""
        if let p = extras.plate, let plate = MessageQRPlate(p.url.absoluteString, label: p.label, left: p.isLeft, side: p.qrSide) { list.append(plate); corner = p.isLeft ? "bl" : "br" }
        if let stamp = extras.stamp { list.append(StampLayer(stamp, messageCorner: corner)) }
        if doodle, !strokes.isEmpty { list.append(DoodleLayer(strokes)) }
        if extras.hasMark { list.append(MarkLayer(stamp: extras.stamp?.place, messageCorner: corner)) }
        return list
    }
    @ObservationIgnored private var drawn: (state: State, extras: Extras, scale: Double, doodle: Bool, image: Canvas2D)?
    /// The strip as it is now, `scale` times the layout's size. The same canvas comes back until something changes.
    func strip(scale: Double, doodle: Bool = true) -> Canvas2D {
        _ = searched
        let state = state, extras = extras
        if let drawn, drawn.scale == scale, drawn.doodle == doodle, drawn.state == state, drawn.extras == extras { return drawn.image }
        let canvas = Engine.makeCanvas(1, 1)
        compose(canvas, state.frame, photos, scale: scale, stickers: state.stickers, bgImage: session.background, layers: layers(extras, doodle: doodle))
        drawn = (state, extras, scale, doodle, canvas)
        return canvas
    }

    /// The same strip in another frame or size, only once: suggestions, and the small picture behind the app's colours.
    func render(_ frame: FrameConfig? = nil, scale: Double) -> Canvas2D {
        let canvas = Engine.makeCanvas(1, 1)
        compose(canvas, frame ?? session.frame, photos, scale: scale, stickers: session.stickers, bgImage: session.background, layers: layers(extras))
        return canvas
    }

    // MARK: finished

    /// Changes with everything that changes the finished picture, and is the same again after undo.
    var signature: String {
        struct Seen: Encodable {
            var frame: FrameConfig, stickers: [Sticker], edits: [Int: PhotoEdit], strokes: [DoodleStroke]
            var shots: [UUID], extras: String, background: String, backdrop: String
        }
        let state = state, encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let used = state.edits.filter { state.chosen.contains($0.key) }
        func name(_ p: Picture?) -> String { p.map { "\(ObjectIdentifier($0.image).hashValue)" } ?? "" }
        let seen = Seen(frame: state.frame, stickers: state.stickers, edits: used, strokes: state.strokes, shots: session.photos.map(\.id), extras: "\(extras)", background: name(state.background), backdrop: name(state.backdrop))
        var hash = Hasher()
        // As a text: of `Data` only the first 80 bytes go into the hash.
        hash.combine(String(decoding: (try? encoder.encode(seen)) ?? Data(), as: UTF8.self))
        return "\(session.id.uuidString):\(hash.finalize())"
    }
    @ObservationIgnored private var made: FinishedPhoto?
    /// The finished strip in full size, twice the layout units; nil while photos are missing.
    func finished() -> FinishedPhoto? {
        settle()
        guard session.isComplete else { return nil }
        let signature = signature
        if let made, made.signature == signature { return made }
        endStep()
        let frame = session.frame
        var pictures: [String: Data] = [:]
        for id in frame.overlay?.pictures.values ?? [:].values { pictures[id] = framePicture(id) }
        if frame.bg == "image" { pictures[AppModel.backgroundPicture] = session.backgroundData }
        let photo = FinishedPhoto(image: strip(scale: 2), frame: frame, layout: frame.layout, edition: session.edition, pictures: pictures, signature: signature)
        made = photo
        return photo
    }
}

extension MessagePlate { var isLeft: Bool { x < 100 } }

/// "Moment Cut" in a free bottom corner: photos and films made without a plan (`drawMark`, js/billing.js).
struct MarkLayer: StripLayer {
    var stamp: DateStamp.Place?
    /// The corner of the message's QR code: "br", "bl" or ""
    var messageCorner = ""

    /// Bottom right, else bottom left, else the middle.
    var corner: String {
        var taken: Set<String> = messageCorner.isEmpty ? [] : [messageCorner]
        switch stamp {
        case .bottomRight: taken.insert("br")
        case .bottomLeft: taken.insert("bl")
        case .auto: taken.insert(taken.contains("br") ? "bl" : "br")
        case .photo, nil: break
        }
        return !taken.contains("br") ? "br" : !taken.contains("bl") ? "bl" : "bc"
    }
    func draw(_ ctx: Canvas2D, _ L: StripLayout, _ cfg: FrameConfig, scale: Double, stage: LayerStage) {
        guard stage == .top else { return }
        let size = max(9, L.W * 0.025), pad = max(6, L.W * 0.022), text = "Moment Cut", corner = corner
        ctx.font = "italic 700 \(size)px 'Playfair Display', Georgia, serif"
        ctx.textAlign = corner == "br" ? "right" : corner == "bl" ? "left" : "center"
        ctx.textBaseline = "alphabetic"
        let measured = ctx.measureText(text), width = measured > 0 ? measured : size * 5
        let x = corner == "br" ? L.W - pad : corner == "bl" ? pad : L.W / 2, y = L.H - pad * 0.8
        let left = corner == "br" ? x - width : corner == "bl" ? x : x - width / 2
        // Light or dark ink, by the picture under it.
        let under = ctx.getImageData(max(0, Int(left * scale)), max(0, Int((y - size) * scale)), max(1, Int(width * scale)), max(1, Int(size * scale))).data
        var sum = 0.0, n = 0.0
        for k in stride(from: 0, to: under.count - 3, by: 16) { sum += 0.2126 * Double(under[k]) + 0.7152 * Double(under[k + 1]) + 0.0722 * Double(under[k + 2]); n += 1 }
        let isBright = n > 0 && sum / n > 150
        ctx.globalAlpha = 0.72
        ctx.fillStyle = isBright ? "rgba(40,28,52,1)" : "rgba(255,255,255,1)"
        ctx.shadowColor = isBright ? "rgba(255,255,255,.55)" : "rgba(0,0,0,.45)"
        ctx.shadowBlur = size * 0.35
        ctx.fillText(text, x, y)
    }
}
