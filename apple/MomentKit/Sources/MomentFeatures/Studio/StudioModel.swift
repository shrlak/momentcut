import Foundation
import MomentEngine
import MomentServices
import Observation

/// 프레임 스튜디오: one frame large on the screen, with five tools and the list of its layers.
///
/// Everything happens on a copy. Each change is one step back, and it is kept on the device right away, so nothing is lost when the app ends.
/// What the tools do is in StudioTools.swift, the preview in StudioPreview.swift, the layers in StudioLayers.swift.
@MainActor @Observable public final class StudioModel: WorkModel {
    public enum Tool: String, CaseIterable, Identifiable, Sendable {
        case background, slots, text, sticker, picture
        public var id: Self { self }
        public var name: String {
            switch self { case .background: L("배경"); case .slots: L("사진 칸"); case .text: L("글자"); case .sticker: L("스티커"); case .picture: L("그림") }
        }
        /// The pages of a tool. One page: no switch is shown.
        public var parts: [Part] {
            switch self {
            case .background: [.colour, .theme]
            case .slots: [.slots]
            case .text: [.title, .more]
            case .sticker: [.stickers, .top, .corner, .bottom]
            case .picture: [.picture, .logo]
            }
        }
    }
    public enum Part: String, Sendable {
        case colour, theme, slots, title, more, stickers, top, corner, bottom, picture, logo
        public var name: String {
            switch self {
            case .colour: L("배경·색")
            case .theme: L("테마")
            case .slots: L("사진 칸")
            case .title: L("제목·문구")
            case .more: L("글자 더 넣기")
            case .stickers: L("스티커")
            case .top: L("위 장식")
            case .corner: L("모서리")
            case .bottom: L("아래 장식")
            case .picture: L("프레임 그림")
            case .logo: L("로고")
            }
        }
    }

    public enum Status: Equatable, Sendable {
        /// Not saved yet; `price` when saving will cost something.
        case new(price: String?)
        case unsaved, saved
    }

    /// Asked before unsaved work is left. Three answers, so it is not a `Question`.
    public struct LeaveQuestion: Equatable, Sendable {
        public enum Answer: Sendable { case save, leave, stay }
        public let title: String, message: String, save: String, leave: String, stay: String
    }

    // MARK: the frame

    /// The frame as it is now.
    public internal(set) var cfg: FrameConfig
    /// The saved frame that is being changed, nil for a new one.
    public private(set) var id: String?
    /// What the person typed; empty: `suggestedName` counts.
    public private(set) var name: String
    /// Placeholder of the name field: "새 프레임 3".
    public private(set) var suggestedName: String
    /// As it was when it was opened or saved last.
    private var base: FrameConfig
    private var baseName: String
    var history = FrameHistory()
    public private(set) var isSaving = false
    /// A picture is being read and shrunk.
    public internal(set) var isWorking = false
    public private(set) var leaving: LeaveQuestion?

    // MARK: what is open

    public internal(set) var tool: Tool
    var partOf: [Tool: Part] = [:]
    /// Key of the chosen layer: "t_…" a text, "p_…" a sticker, or a part of the frame: bg, photos, overlay, deco, title, msg, date, brand, logo.
    public internal(set) var selection: String?
    /// The new text wants the cursor, with its text selected. The view sets it back.
    public var wantsKeyboard = false
    public var showsLayers = false

    // MARK: the preview

    public enum Photos: Sendable { case sample, own }
    var chosenPhotos = Photos.sample
    /// 1 fills the room.
    public internal(set) var zoom = 1.0
    var room = (width: 0.0, height: 0.0)
    var pixelsPerPoint = 2.0
    /// The place of the frame in the middle of the view, 0…1.
    var middle = (x: 0.5, y: 0.5)
    @ObservationIgnored var held: (key: String, dx: Double, dy: Double, moved: Bool)?
    @ObservationIgnored var pinchStart: Double?
    @ObservationIgnored var drawn: (cfg: FrameConfig, scale: Double, photos: Photos, showsPictures: Bool, picture: any CanvasImage)?
    @ObservationIgnored var ownFiltered: (filter: String, images: [any CanvasImage])?
    /// Stickers of the photos and the frame stickers made of them
    var pinnedStickers: [UUID: String] = [:]
    @ObservationIgnored var tiles: [String: any CanvasImage] = [:]

    // MARK: connections

    @ObservationIgnored let frames: FramesModel
    @ObservationIgnored let images: any ImageTools
    @ObservationIgnored let plan: any PlanGate
    @ObservationIgnored let talk: any Announcer
    @ObservationIgnored let sharing: any SharingDevice
    @ObservationIgnored let outbox: Outbox
    @ObservationIgnored let art: StickerArt
    @ObservationIgnored let own: StudioPhotos
    @ObservationIgnored private let places: FramePlaceInfo
    @ObservationIgnored private let values: any KeyValueStore
    @ObservationIgnored private let exits: StudioExits
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let pause: Duration
    @ObservationIgnored private var toImport: (picture: Data, notice: String?)?
    @ObservationIgnored private var draftTask: Task<Void, Never>?
    /// Pictures this edit may need again after a step back.
    @ObservationIgnored private var pictures: Set<String> = []
    @ObservationIgnored private var lastChange: String?
    @ObservationIgnored private var isHolding = false
    @ObservationIgnored private var answered: CheckedContinuation<LeaveQuestion.Answer, Never>?

    public typealias FramePlaceInfo = @MainActor () -> (left: Int?, price: String)
    private struct Kept: Codable { var group: String }
    private static let key = "momentcut:frametab:v1"

    /// - Parameters:
    ///   - places: free places for new frames (nil: saving is free) and the price of one
    ///   - pause: how long after a change the draft is written
    public init(_ request: FramesModel.StudioRequest, frames: FramesModel, images: any ImageTools, values: any KeyValueStore, plan: any PlanGate, talk: any Announcer,
                sharing: any SharingDevice, outbox: Outbox, art: StickerArt, places: @escaping FramePlaceInfo, photos own: StudioPhotos,
                exits: StudioExits, now: @escaping () -> Date = Date.init, pause: Duration = .milliseconds(350)) {
        self.frames = frames; self.images = images; self.values = values; self.plan = plan; self.talk = talk; self.sharing = sharing; self.outbox = outbox
        self.art = art; self.places = places; self.own = own; self.exits = exits; self.now = now; self.pause = pause
        tool = values.value(Kept.self, Self.key).flatMap { Tool(rawValue: $0.group) } ?? .background
        cfg = FrameConfig(); base = FrameConfig(); name = ""; baseName = ""; suggestedName = ""
        begin(request)
    }

    /// Makes the studio for the app: `Makers.studio = StudioModel.maker(art: editDevices.stickers)`.
    public static func maker(art: StickerArt) -> (AppModel, FramesModel.StudioRequest) -> any WorkModel {
        { app, request in
            let exits = StudioExits(
                close: { [unowned app] in Task { await app.closeCover() } },
                shoot: { [unowned app] frame in Task { if await app.frames.use(frame) { await app.closeCover(); app.select(.shoot) } } },
                upload: { [unowned app] frame in Task {
                    await app.closeCover()
                    app.frames.show(.market)
                    await app.market.startUpload()
                    app.market.upload?.pick(frame)
                } })
            return StudioModel(request, frames: app.frames, images: app.devices.images, values: app.devices.store, plan: app.account.plans, talk: app.announcements,
                               sharing: app.devices.sharing, outbox: app.outbox, art: art,
                               places: { [unowned app] in (app.frames.placesLeft, app.account.plans.framePrice ?? "") },
                               photos: StudioPhotos(images: { [unowned app] in
                                   guard let session = (app.shooting as? ShootModel)?.session, session.isComplete else { return [] }
                                   return session.photos.map(\.image)
                               }, stickers: { [unowned app] in (app.shooting as? ShootModel)?.session.stickers ?? [] }, use: { [unowned app] frame, keepsBackground, pinned in
                                   var frame = frame
                                   if keepsBackground, app.shooting.frame.bg == "image" { frame.cfg.bg = "image" }
                                   guard await app.frames.use(frame) else { return false }
                                   (app.shooting as? ShootModel)?.session.stickers.removeAll { pinned.contains($0.id) }
                                   return true
                               }), exits: exits)
        }
    }

    private func begin(_ request: FramesModel.StudioRequest) {
        draftTask?.cancel()
        history = FrameHistory(); lastChange = nil; isHolding = false; selection = nil; held = nil; toImport = nil; pinnedStickers = [:]
        zoom = 1; middle = (0.5, 0.5); chosenPhotos = .sample
        switch request {
        case .edit(let frame): open(frame.id, frame.cfg, frame.name, base: frame.cfg, baseName: frame.name)
        case .new(let new, let suggested): open(nil, new, "", base: new, baseName: suggested)
        case .picture(let new, let suggested, let picture, let notice):
            open(nil, new, "", base: new, baseName: suggested)
            toImport = (picture, notice)
        case .resume(let draft):
            var kept = draft.cfg.sanitized()
            kept.layout = FrameShape.of(draft.cfg.layout).id
            // The saved frame may be gone by now; then the draft becomes a new one.
            let isSaved = draft.id.map { frames.store.frame($0) != nil } ?? false
            open(isSaved ? draft.id : nil, kept, draft.name, base: draft.base ?? kept, baseName: draft.baseName)
            pictures.formUnion(draft.pictures)
        }
    }
    private func open(_ id: String?, _ cfg: FrameConfig, _ name: String, base: FrameConfig, baseName: String) {
        self.id = id; self.cfg = cfg; self.name = name; self.base = base; self.baseName = baseName
        suggestedName = baseName.isEmpty ? L("내 프레임") : baseName
        pictures = Set(cfg.pictureIDs)
    }
    /// The view calls this when it appears: puts in the picture the new frame was opened with.
    public func start() async {
        guard let (picture, notice) = toImport else { return }
        toImport = nil
        show(.picture)
        await addPicture(picture)
        if let notice { talk.say(notice) }
    }

    // MARK: changing

    /// The one way a frame changes. Changes of the same `kind` in quick succession, or while a control is held, are one step back;
    /// without a kind every change is a step of its own.
    func change(_ kind: String? = nil, _ edit: (inout FrameConfig) -> Void) {
        var new = cfg
        edit(&new)
        // Which theme it came from is not a change anybody sees.
        var old = cfg
        old.preset = new.preset
        guard new != old else { cfg = new; return }
        let goesOn = kind != nil && kind == lastChange
        if !(goesOn && isHolding) { history.willChange(cfg, force: !goesOn, at: now()) }
        lastChange = kind
        cfg = new
        touched()
    }
    /// A slider was taken hold of (true) or let go: however long that takes, it is one step back. For `Slider(onEditingChanged:)`.
    public func holds(_ on: Bool) { isHolding = on; lastChange = nil }

    private func touched() {
        if let selection, !layerList(cfg).contains(where: { $0.key == selection }) { self.selection = nil }
        draftTask?.cancel()
        // A new picture is written down at once: the store deletes pictures nobody names.
        if !pictures.isSuperset(of: cfg.pictureIDs) { return keepDraft() }
        draftTask = Task { [weak self, pause] in
            try? await Task.sleep(for: pause)
            if !Task.isCancelled { self?.keepDraft() }
        }
    }
    private func keepDraft() {
        draftTask?.cancel()
        pictures.formUnion(cfg.pictureIDs)
        frames.store.saveDraft(FrameDraft(id: id, name: name, cfg: cfg, base: base, baseName: baseName, pictures: pictures.sorted()))
    }
    private func dropDraft() {
        draftTask?.cancel()
        frames.store.saveDraft(nil)
    }

    public var canUndo: Bool { history.canUndo && leaving == nil }
    public var canRedo: Bool { history.canRedo && leaving == nil }
    public func undo() {
        guard let old = history.undo(cfg) else { return talk.say(L("되돌릴 것이 없어요")) }
        restore(old)
    }
    public func redo() {
        guard let new = history.redo(cfg) else { return talk.say(L("다시 할 것이 없어요")) }
        restore(new)
    }
    private func restore(_ new: FrameConfig) { cfg = new; lastChange = nil; held = nil; touched() }

    // MARK: name and state

    /// At most 30 characters. Not part of the steps back.
    public func rename(_ new: String) {
        let new = new.limited(30)
        guard new != name else { return }
        name = new
        touched()
    }
    private var finalName: String { name.trimmed.isEmpty ? suggestedName : name.trimmed }

    /// Something would be lost by leaving. A new frame counts once anything was done to it.
    public var isChanged: Bool { !cfg.isSameDesign(as: base) || name.trimmed != (id == nil ? "" : baseName.trimmed) }
    public var status: Status {
        if id != nil { return isChanged ? .unsaved : .saved }
        let (left, price) = places()
        return .new(price: left == 0 ? price : nil)
    }
    public var statusText: String {
        switch status {
        case .new(let price?): L("새 프레임 · 저장할 때 {0}", price)
        case .new: L("새 프레임")
        case .unsaved: L("저장 안 됨")
        case .saved: L("저장됨")
        }
    }

    // MARK: saving

    /// Saves and leaves. When nothing was saved (not bought, no room) the studio stays open with everything in it.
    public func save() async { if await store() != nil { exits.close() } }
    /// Leaves the saved frame as it was and makes a second one.
    public func saveAsNew() async { if await store(asNew: true) != nil { exits.close() } }
    public var canSaveAsNew: Bool { id != nil }

    /// "이 프레임으로 찍기": saves what is unsaved first.
    public func shoot() async { if let frame = await savedFrame() { exits.shoot(frame) } }
    /// "마켓에 올리기": saves what is unsaved first. The upload itself asks for everything else, nothing is public before that.
    public func upload() async { if let frame = await savedFrame() { exits.upload(frame) } }
    private func savedFrame() async -> SavedFrame? {
        if let id, !isChanged, let frame = frames.store.frame(id) { return frame }
        return await store()
    }

    /// The studio was opened over photos that are being decorated: its frame can go on them without being saved, which costs nothing.
    public var canUseOnPhotos: Bool { id == nil && !own.images().isEmpty }
    /// "사진에 적용"
    public func useOnPhotos() async {
        guard canUseOnPhotos, !isSaving else { return }
        var clean = cfg.sanitized()
        clean.layout = cfg.layout
        let sameBackground = cfg.bg == base.bg && cfg.bgColor == base.bgColor, pinned = Set(pinnedStickers.filter { pin in stickers.contains { $0.id == pin.value } }.keys)
        guard await own.use(SavedFrame(name: finalName, cfg: clean), sameBackground, pinned) else { return }
        dropDraft()
        base = cfg; name = ""; pinnedStickers = [:]
        exits.close()
    }

    /// Afterwards the studio stands on the saved frame, with no steps back.
    private func store(asNew: Bool = false) async -> SavedFrame? {
        guard !isSaving else { return nil }
        isSaving = true
        defer { isSaving = false }
        // The purchase sheet may take a while, and the app may end behind it.
        if isChanged { keepDraft() }
        let saved = asNew ? await frames.saveAsNew(cfg, name: finalName, original: baseName) : await frames.save(cfg, name: finalName, over: id)
        guard let saved else { return nil }
        dropDraft()
        open(saved.id, saved.cfg, saved.name, base: saved.cfg, baseName: saved.name)
        history = FrameHistory(); lastChange = nil
        return saved
    }

    // MARK: sending out

    /// Saves the frame as a PNG that can be opened and changed again: empty photo windows, or with the photos of the preview.
    /// A new frame is saved first when that costs a place.
    public func exportPNG(preview: Bool = false) async {
        if id == nil, places().left == 0 {
            let question = Question(L("먼저 프레임을 저장해 주세요"), message: L("새 프레임은 내 프레임에 저장한 뒤 PNG로 받을 수 있어요."), action: L("저장하기"), destructive: false)
            guard await talk.ask(question), await store() != nil else { return }
        }
        guard preview, photos == .own else { return await frames.exportPNG(cfg, name: finalName, id: id, preview: preview) }
        await exportOwnPreview()
    }
    /// The same file as `FramesModel` makes, with the person's photos instead of the samples.
    private func exportOwnPreview() async {
        var clean = cfg.sanitized()
        clean.layout = cfg.layout
        let file = frames.file(id: id, name: finalName, clean).file
        guard let json = try? file.json(), json.utf8.count <= FrameFile.maxBytes else { return talk.say(L("그림이 너무 커요. 프레임 그림이나 로고를 더 작은 이미지로 바꿔 주세요.")) }
        guard let png = images.png(frameCanvas(file.cfg, photos: previewPhotos)).flatMap({ FramePNG.embed(json, in: $0) }) else { return talk.say(L("PNG를 만들지 못했어요")) }
        do {
            if try await sharing.keep([outbox.only(png, name: FramePNG.fileName(finalName, preview: true), type: "image/png")]) { talk.say(L("미리보기 PNG를 저장했어요")) }
        } catch { talk.say(L("저장하지 못했어요.")) }
    }

    // MARK: leaving

    public func mayClose() async -> Bool {
        await settle(LeaveQuestion(title: L("프레임을 저장할까요?"), message: L("저장하지 않아도 다음에 이어서 고칠 수 있어요."), save: L("프레임 저장"),
                                   leave: L("저장하지 않고 나가기"), stay: L("계속 고치기"))) != .stay
    }
    /// The unsaved work of a studio that goes away stays as the draft of 내 프레임.
    public func closed() {
        answer(.stay)
        if isChanged { keepDraft() } else { dropDraft() }
    }
    /// Asks when something is unsaved. `.save` only after it really was saved.
    private func settle(_ question: LeaveQuestion) async -> LeaveQuestion.Answer {
        guard leaving == nil, !isSaving else { return .stay }
        guard isChanged else { return .leave }
        leaving = question
        let answer = await withCheckedContinuation { answered = $0 }
        if answer == .save { return await store() == nil ? .stay : .save }
        return answer
    }
    public func answer(_ answer: LeaveQuestion.Answer) {
        leaving = nil
        answered?.resume(returning: answer)
        answered = nil
    }

    // MARK: another frame

    /// 내 프레임 beside the preview, "3/20".
    public var saved: [SavedFrame] { frames.store.frames }
    public var savedText: String { "\(saved.count)/\(FrameStore.limit)" }

    /// There is only one draft, so opening something else gives the unsaved work up.
    private func makeRoom() async -> Bool {
        let title = id == nil ? L("만든 프레임을 저장할까요?") : L("바꾼 내용을 저장할까요?")
        switch await settle(LeaveQuestion(title: title, message: L("저장하지 않으면 지금 고친 내용이 사라져요."), save: L("저장"), leave: L("저장 안 함"), stay: L("계속 고치기"))) {
        case .stay: return false
        case .save, .leave: dropDraft(); return true
        }
    }
    public func open(_ frame: SavedFrame) async {
        guard frame.id != id, await makeRoom() else { return }
        guard var copy = frames.store.frame(frame.id) else { return talk.say(L("프레임을 찾을 수 없어요")) }
        copy.cfg.layout = cfg.layout
        begin(.edit(copy))
    }
    /// "템플릿": a new frame from a theme of the current edition, or an empty one.
    public func startNew(from theme: Preset? = nil) async {
        guard await makeRoom() else { return }
        let new = newFrame(theme.map { .preset($0.id) } ?? .blank, edition: cfg.edition, layout: cfg.layout)
        begin(.new(new, name: "\(theme.map { L($0.name) } ?? L("새 프레임")) \(saved.count + 1)"))
    }
    /// A frame file or a picture from the files dialog or a drop.
    public func importFile(name: String, data: Data) async {
        // An unreadable file only gets its message; the frame on screen has nothing to do with it.
        let isJSON = name.lowercased().hasSuffix(".json"), readable = images.decode(data) != nil || isJSON && FrameFile(json: String(decoding: data, as: UTF8.self)) != nil
        guard readable, data.count <= FramePNG.maxBytes else { return await frames.importFile(name: name, data: data) }
        guard await makeRoom() else { return }
        let before = frames.studio
        frames.studioClosed()
        await frames.importFile(name: name, data: data)
        if let request = frames.studio {
            // The app shows a new studio for a new request; it does not see one that is equal to the last.
            if request == before { begin(request); await start() }
        } else {
            // Nothing was opened after all, and the changes were given up: back to the frame as it was.
            let name = id == nil ? "" : baseName
            history = FrameHistory(); selection = nil
            open(id, base, name, base: base, baseName: baseName)
        }
    }

    // MARK: keyboard

    public var hasSelection: Bool { selection != nil && leaving == nil }
    public func perform(_ command: KeyCommand) {
        guard leaving == nil else { return }
        switch command {
        case .undo: undo()
        case .redo: redo()
        case .move(let direction, let far): nudge(direction, far: far)
        case .delete: if let selection { delete(selection) }
        case .cancel: select(nil)
        case .zoomIn: zoomIn()
        case .zoomOut: zoomOut()
        case .zoomToFit: zoomToFit()
        case .layerUp: if let selection { moveUp(selection) }
        case .layerDown: if let selection { moveDown(selection) }
        // The studio stays open: ⌘S is pressed in the middle of the work.
        case .save: if isChanged || id == nil { Task { _ = await store() } }
        default: break
        }
    }

    // MARK: tools

    /// Opens a tool; the last one used opens next time.
    public func show(_ tool: Tool) {
        self.tool = tool
        showsLayers = false
        values.store(Kept(group: tool.rawValue), Self.key)
    }
    public var part: Part { get { partOf[tool] ?? tool.parts[0] } set { if tool.parts.contains(newValue) { partOf[tool] = newValue } } }
}
