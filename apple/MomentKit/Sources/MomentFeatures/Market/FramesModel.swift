import Foundation
import MomentEngine
import MomentServices
import Observation

/// The six shapes of a print. Sizes are layout units.
public struct FrameShape: Identifiable, Equatable, Sendable {
    public let id: String
    /// Photos in it: 4, 6 or 9
    public let count: Int
    let korean: String
    let width: Double, height: Double
    /// "세로", "가로" or "사각형"
    public var name: String { L(korean) }
    /// "세로", "6컷 세로" …
    public var fullName: String { count == 4 ? name : L("{0}컷 {1}", count, name) }

    public static let all = [
        FrameShape(id: "strip", count: 4, korean: "세로", width: 600, height: 1800), FrameShape(id: "wide", count: 4, korean: "가로", width: 1820, height: 505),
        FrameShape(id: "square", count: 4, korean: "사각형", width: 1200, height: 1200), FrameShape(id: "grid6", count: 6, korean: "세로", width: 1200, height: 1600),
        FrameShape(id: "grid6w", count: 6, korean: "가로", width: 1800, height: 1200), FrameShape(id: "grid9", count: 9, korean: "사각형", width: 1200, height: 1200),
    ]
    public static let counts = [4, 6, 9]
    public static func of(_ id: String) -> FrameShape { all.first { $0.id == id } ?? all[0] }
    /// The same shape with another number of photos. 6컷 has no 사각형 and becomes 세로, 9컷 is always 사각형.
    func with(count: Int) -> FrameShape {
        let list = Self.all.filter { $0.count == count }
        return list.first { $0.korean == korean } ?? list.first ?? self
    }
}

/// The editions a frame can belong to.
public enum FrameEdition: String, CaseIterable, Sendable {
    case basic, bday, xmas, ny, val, grad
    public var name: String {
        switch self { case .basic: L("일반"); case .bday: L("생일"); case .xmas: L("크리스마스"); case .ny: L("설날"); case .val: L("발렌타인"); case .grad: L("졸업") }
    }
    static func name(_ id: String) -> String { FrameEdition(rawValue: id)?.name ?? "" }
}

/// 프레임 › 내 프레임: the grid of saved frames and everything that is done with a saved frame. The frame picker and the editor use the same model
/// for "내 프레임", so there is one of it in the app.
@MainActor @Observable public final class FramesModel {
    public enum Section: Sendable { case mine, market }

    public struct Card: Identifiable {
        public let frame: SavedFrame
        public var id: String { frame.id }
        /// "생일 · 그림 · 로고 · 글자 2 · 스티커 3"
        public let tags: String
        public let hasLogo: Bool
        public let hasPicture: Bool
        public let isInUse: Bool
        /// "촬영에 쓰는 중", or the day it was saved: "12월 20일"
        public var note: String { isInUse ? L("촬영에 쓰는 중") : monthDay(Date(timeIntervalSince1970: frame.at / 1000)) }
    }

    /// Asks for the frame studio. Whoever shows it opens the studio full screen and calls `studioClosed()` when it goes away.
    public enum StudioRequest: Equatable, Sendable {
        /// A copy of a saved frame in the shape of the grid; the saved one changes only through `save(_:name:over:)`.
        case edit(SavedFrame)
        /// A new frame that is not saved yet, with the name to suggest.
        case new(FrameConfig, name: String)
        /// The unfinished edit from last time.
        case resume(FrameDraft)
        /// A new blank frame in the shape closest to a picture, which is to become the frame picture. `notice` says why it is only a picture.
        case picture(FrameConfig, name: String, picture: Data, notice: String?)
    }

    public private(set) var section: Section
    public private(set) var studio: StudioRequest?
    /// The card to scroll to and light up: just saved, copied or brought in.
    public private(set) var highlighted: String?
    /// Shape of the previews in the grid, and the one in which a frame opens for editing. It is not remembered.
    public var shape: FrameShape { get { chosenShape ?? .of(live.config().layout) } set { chosenShape = newValue } }
    private var chosenShape: FrameShape?

    @ObservationIgnored let store: FrameStore
    @ObservationIgnored let drawing: FrameDrawing
    @ObservationIgnored let images: any ImageTools
    @ObservationIgnored private let live: LiveFrame
    @ObservationIgnored private let places: FramePlaces
    @ObservationIgnored private let memory: MarketMemory
    @ObservationIgnored private let values: any KeyValueStore
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let outbox: Outbox
    @ObservationIgnored private let plan: any PlanGate
    @ObservationIgnored private let talk: any Announcer
    @ObservationIgnored private var previews: [String: any CanvasImage] = [:]
    private struct View: Codable { var open: Bool }
    private static let viewKey = "momentcut:market:v1"

    public init(store: FrameStore, memory: MarketMemory, values: any KeyValueStore, drawing: FrameDrawing, images: any ImageTools, live: LiveFrame,
                places: FramePlaces, sharing: any SharingDevice, system: any SystemDevice, outbox: Outbox, plan: any PlanGate, talk: any Announcer) {
        self.store = store; self.memory = memory; self.values = values; self.drawing = drawing; self.images = images; self.live = live
        self.places = places; self.sharing = sharing; self.system = system; self.outbox = outbox; self.plan = plan; self.talk = talk
        section = values.value(View.self, Self.viewKey)?.open == true ? .market : .mine
    }

    // MARK: the grid

    /// Changes between 내 프레임 and 마켓. The choice is remembered.
    public func show(_ section: Section) {
        self.section = section
        values.store(View(open: section == .market), Self.viewKey)
    }

    public var cards: [Card] {
        let current = live.config()
        return store.frames.map { frame in
            let c = frame.cfg
            let tags = [FrameEdition.name(c.edition), c.overlay == nil ? "" : L("그림"), c.logo == nil ? "" : L("로고"),
                        c.texts.map { L("글자 {0}", $0.count) } ?? "", c.frameStickers.map { L("스티커 {0}", $0.count) } ?? ""]
            return Card(frame: frame, tags: tags.filter { !$0.isEmpty }.joined(separator: " · "), hasLogo: c.logo != nil, hasPicture: c.overlay != nil,
                        isInUse: c.isSameDesign(as: current))
        }
    }
    /// "3/20개"
    public var countText: String { L("{0}/{1}개", store.frames.count, FrameStore.limit) }
    /// How many new frames can still be saved, or what one costs. nil when saving is free.
    public var placeText: String? {
        guard let left = placesLeft else { return nil }
        return left > 0 ? L("저장할 수 있는 새 프레임 {0}개", left) : L("기본 프레임은 무료, 직접 만든 프레임은 하나에 {0}", places.price())
    }
    /// Bought places that are free; nil means saving costs nothing.
    public var placesLeft: Int? { places.bought().map { max(0, $0 - store.paidFrames.count) } }

    /// Changes the number of photos and keeps the shape where it exists.
    public func show(count: Int) { shape = shape.with(count: count) }

    /// The frame with sample photos, in the shape of the grid. Drawn once and kept until the frame or the shape changes.
    public func preview(of frame: SavedFrame, scale: Double = 0.2) -> (any CanvasImage)? {
        let key = "\(frame.id)|\(frame.at)|\(shape.id)|\(scale)"
        if let done = previews[key] { return done }
        if previews.count > 60 { previews = [:] }
        var cfg = frame.cfg
        cfg.layout = shape.id
        previews[key] = drawing.preview(cfg, scale)
        return previews[key]
    }
    /// The app has other frame pictures now (one was loaded), so the previews are drawn again.
    public func forgetPreviews() { previews = [:] }
    public func highlightShown() { highlighted = nil }

    // MARK: to the studio

    public func edit(_ frame: SavedFrame) async {
        guard var copy = store.frame(frame.id) else { return talk.say(L("프레임을 찾을 수 없어요")) }
        if store.draft?.id == copy.id { return resumeDraft() }
        guard await discardDraft() else { return }
        copy.cfg.layout = shape.id
        studio = .edit(copy)
    }
    /// A new frame that starts from the frame of the next shoot.
    public func newFromCurrent() async {
        guard await discardDraft() else { return }
        let cfg = current().cfg, title = cfg.titleText.trimmed.limited(20)
        studio = .new(cfg, name: "\(title.isEmpty ? L("새 프레임") : title) \(store.frames.count + 1)")
    }
    /// A new frame that starts from a theme.
    public func new(from preset: Preset) async {
        guard await discardDraft() else { return }
        var cfg = drawing.start(preset.edition ?? live.config().edition)
        cfg.preset = preset.id; cfg.bg = preset.bg; cfg.top = preset.top; cfg.corner = preset.corner; cfg.bottom = preset.bottom
        cfg.border = preset.border; cfg.borderColor = preset.borderColor; cfg.titleFont = preset.titleFont
        cfg = drawing.sanitize(cfg)
        cfg.layout = live.config().layout
        studio = .new(cfg, name: "\(L(preset.name)) \(store.frames.count + 1)")
    }
    /// A new frame without any decoration.
    public func newBlank() async {
        guard await discardDraft() else { return }
        studio = .new(blank(), name: blankName)
    }
    private var blankName: String { L("새 프레임 {0}", store.frames.count + 1) }
    private func blank() -> FrameConfig {
        var cfg = drawing.start(live.config().edition)
        cfg.bg = "studio"
        cfg.bgFx = FrameConfig.BackgroundFx()
        cfg.top = []; cfg.corner = "none"; cfg.bottom = "none"; cfg.border = "white"; cfg.borderColor = "#ffffff"
        cfg.titleText = ""; cfg.message = ""; cfg.dateOn = false; cfg.brandOn = false; cfg.titleColor = "#3b2a1a"; cfg.textColor = "#5a4a3a"
        cfg = drawing.sanitize(cfg)
        cfg.layout = live.config().layout
        return cfg
    }
    public func studioClosed() { studio = nil }

    /// The unfinished edit from last time, while the studio is closed.
    public var draftText: String? {
        guard studio == nil, let draft = store.draft else { return nil }
        return L("저장하지 않은 프레임이 있어요: {0}", draft.name.isEmpty ? L("새 프레임") : draft.name)
    }
    public func resumeDraft() { if let draft = store.draft { studio = .resume(draft) } }
    /// Throws the unfinished edit away after a question. False when the person wants to keep it.
    @discardableResult public func discardDraft() async -> Bool {
        guard let draft = store.draft else { return true }
        let name = draft.name.isEmpty ? L("새 프레임") : draft.name
        guard await talk.ask(Question(L("저장하지 않은 프레임을 버릴까요?"), message: L("\"{0}\"에서 고친 내용이 사라져요.", name), action: L("버리기"))) else { return false }
        store.saveDraft(nil)
        return true
    }

    // MARK: saving

    /// Saves a frame of the studio or the editor. `over` is the id of the saved frame to change; nil makes a new one, which takes a bought place
    /// (the purchase sheet opens when none is left). Returns nil when nothing was saved, and has said why.
    public func save(_ cfg: FrameConfig, name: String, over id: String? = nil, notice: String? = nil) async -> SavedFrame? {
        var clean = drawing.sanitize(cfg)
        clean.layout = cfg.layout
        var frame = SavedFrame(name: name, cfg: clean), ending = ""
        if let id, let old = store.frame(id) {
            let current = live.config()
            frame = SavedFrame(id: id, name: name, cfg: clean)
            guard stored({ try store.update(frame) }) else { return nil }
            if old.cfg.isSameDesign(as: current) {
                if clean.edition == current.edition {
                    _ = await use(frame, quietly: true)
                    ending = L(" · 다음 촬영에 바로 쓰여요")
                } else { ending = L(" · 에디션이 바뀌어서 다음 촬영 프레임은 그대로예요") }
            }
        } else {
            guard await havePlace(), await makeRoom(), stored({ try store.add(frame) }) else { return nil }
            claim(frame)
        }
        highlighted = frame.id
        talk.say(notice ?? L("\"{0}\" 프레임을 저장했어요{1}", frame.name, ending))
        return frame
    }
    /// A copy of a frame that is being changed; the saved one stays as it was.
    public func saveAsNew(_ cfg: FrameConfig, name: String, original: String) async -> SavedFrame? {
        await save(cfg, name: name.trimmed == original.trimmed ? L("{0} 사본", name.trimmed.limited(26)) : name)
    }
    /// Editor › 내 프레임으로 저장. An empty name becomes the title of the frame, or "내 프레임 N".
    public func saveCurrent(name: String) async -> SavedFrame? {
        let (cfg, lostPhoto) = current()
        return await save(cfg, name: suggested(name, cfg), notice: lostPhoto ? L("배경 사진은 저장되지 않아서 단색 배경으로 저장했어요.") : nil)
    }
    /// Which name the current frame gets when the person writes none.
    private func suggested(_ name: String, _ cfg: FrameConfig) -> String {
        [name, cfg.titleText].map(\.trimmed).first { !$0.isEmpty } ?? L("내 프레임 {0}", store.frames.count + 1)
    }
    /// The live frame ready to be kept: a background photo is never stored, the music goes with it.
    private func current() -> (cfg: FrameConfig, lostPhoto: Bool) {
        var cfg = live.config()
        let photo = cfg.bg == "image", layout = cfg.layout
        if cfg.mood.isEmpty { cfg.mood = drawing.mood(cfg) }
        if photo { cfg.bg = "custom" }
        cfg = drawing.sanitize(cfg)
        cfg.layout = layout
        return (cfg, photo)
    }

    private func havePlace() async -> Bool {
        if placesLeft != 0 { return true }
        await places.buy()
        if placesLeft != 0 { return true }
        talk.say(L("프레임을 구매하면 저장할 수 있어요. 만든 내용은 그대로 있어요."))
        return false
    }
    private func claim(_ frame: SavedFrame) { if places.bought() != nil { store.claimPlace(frame.id) } }
    /// With 20 frames the oldest one has to go; the person decides.
    private func makeRoom() async -> Bool {
        guard store.isFull, let oldest = store.frames.last else { return true }
        return await talk.ask(Question(L("가장 오래된 \"{0}\" 프레임을 지우고 저장할까요?", oldest.name), message: L("내 프레임은 {0}개까지 저장돼요.", FrameStore.limit), action: L("지우고 저장")))
    }
    private func stored(_ work: () throws -> Void) -> Bool {
        do { try work(); return true } catch {
            talk.say(error as? FrameStoreError == .noSpace ? L("저장 공간이 부족해요. 안 쓰는 프레임을 지운 뒤 다시 해 주세요.") : L("저장하지 못했어요."))
            return false
        }
    }

    // MARK: one frame

    /// Returns false when the name is empty and nothing changed.
    @discardableResult public func rename(_ frame: SavedFrame, to name: String) -> Bool {
        let name = name.trimmed.limited(30)
        guard !name.isEmpty else { talk.say(L("이름을 적어 주세요")); return false }
        guard var changed = store.frame(frame.id) else { return false }
        changed.name = name
        guard stored({ try store.update(changed) }) else { return false }
        talk.say(L("이름을 바꿨어요"))
        return true
    }
    public func duplicate(_ frame: SavedFrame) async {
        guard !store.isFull else { return talk.say(L("내 프레임은 {0}개까지 저장돼요. 안 쓰는 프레임을 지운 뒤 다시 해 주세요.", FrameStore.limit)) }
        guard await havePlace() else { return }
        _ = stored {
            let copy = try store.duplicate(frame.id)
            claim(copy)
            highlighted = copy.id
            talk.say(L("복제했어요"))
        }
    }
    public func delete(_ frame: SavedFrame) async {
        guard await talk.ask(Question(L("\"{0}\" 프레임을 지울까요?", frame.name), message: L("지운 프레임은 되돌릴 수 없어요."), action: L("프레임 지우기"))),
              stored({ try store.delete([frame.id]) }) else { return }
        talk.say(L("지웠어요"))
    }
    /// Names of the frames that cost something: `SettingsModel.clearFrames` tells them before it deletes everything.
    public var paidNames: [String] {
        let paid = Set(store.paidFrames.map(\.id)).union(memory.got.values.filter { ($0.price ?? 0) > 0 }.map(\.frame))
        return store.frames.filter { paid.contains($0.id) }.map(\.name)
    }

    // MARK: using a frame

    /// Puts a saved frame on the photos: for the next shoot, or in the editor. The shape stays the one chosen now. False when the person cancelled.
    @discardableResult public func use(_ frame: SavedFrame) async -> Bool { await use(frame, quietly: false) }
    private func use(_ frame: SavedFrame, quietly: Bool) async -> Bool {
        var cfg = frame.cfg, notes = L("\"{0}\" 프레임을 적용했어요", frame.name)
        let now = live.config()
        if cfg.logo != nil || cfg.overlay != nil, !(await plan.require(.studio)) {
            cfg.logo = nil; cfg.overlay = nil
            notes = L("로고와 프레임 그림 없이 적용했어요")
        }
        if cfg.edition != now.edition, live.hasStickers() {
            guard await talk.ask(Question(L("이 프레임을 적용할까요?"), message: L("다른 에디션이라 붙인 스티커가 사라져요."), action: L("적용"))) else { return false }
        }
        cfg.layout = now.layout; cfg.preset = ""
        live.use(cfg)
        if let pictures = cfg.overlay?.pictures, pictures[now.layout] == nil {
            let shapes = FrameShape.all.filter { pictures[$0.id] != nil }.map(\.fullName).joined(separator: "·")
            notes += " " + L("(프레임 그림은 {0} 모양에만 있어요)", shapes)
        }
        if !quietly { talk.say(notes) }
        return true
    }

    // MARK: sending a frame out

    /// Saves the real-size frame as a PNG that can be opened and changed again. `preview` has sample photos in it.
    public func exportPNG(_ frame: SavedFrame, preview: Bool = false) async { await export(id: frame.id, name: frame.name, frame.cfg, preview: preview) }
    /// Studio: the frame as it is on screen. A new frame is saved first when saving costs a place.
    public func exportPNG(_ cfg: FrameConfig, name: String, id: String?, preview: Bool = false) async {
        if id == nil, placesLeft == 0 {
            let question = Question(L("먼저 프레임을 저장해 주세요"), message: L("새 프레임은 내 프레임에 저장한 뒤 PNG로 받을 수 있어요."), action: L("저장하기"), destructive: false)
            guard await talk.ask(question), let saved = await save(cfg, name: name) else { return }
            return await exportPNG(saved, preview: preview)
        }
        var clean = drawing.sanitize(cfg)
        clean.layout = cfg.layout
        await export(id: id, name: name, clean, preview: preview)
    }
    /// Editor: the frame on the photos.
    public func exportCurrentPNG(name: String) async {
        let (cfg, lostPhoto) = current()
        if lostPhoto { talk.say(L("배경 사진은 파일에 들어가지 않아요")) }
        await exportPNG(cfg, name: suggested(name, cfg), id: nil)
    }
    private func export(id: String?, name: String, _ cfg: FrameConfig, preview: Bool) async {
        let (file, lost) = file(id: id, name: name, cfg)
        guard let json = try? file.json() else { return talk.say(L("저장하지 못했어요.")) }
        guard json.utf8.count <= FrameFile.maxBytes else { return talk.say(L("그림이 너무 커요. 프레임 그림이나 로고를 더 작은 이미지로 바꿔 주세요.")) }
        guard let picture = drawing.full(file.cfg, preview), let png = images.png(picture).flatMap({ FramePNG.embed(json, in: $0) }) else { return talk.say(L("PNG를 만들지 못했어요")) }
        // The save dialog, not the share sheet: a PNG that Photos or a messenger encodes again loses the frame inside.
        do {
            guard try await sharing.keep([outbox.only(png, name: FramePNG.fileName(name, preview: preview), type: "image/png")]) else { return }
        } catch { return talk.say(L("저장하지 못했어요.")) }
        talk.say(lost ? L("찾을 수 없는 프레임 그림은 빼고 저장했어요") : preview ? L("미리보기 PNG를 저장했어요")
            : L("PNG로 저장했어요 ({0}×{1}) · 이 파일을 다시 불러오면 고칠 수 있어요", Int(picture.pixelWidth), Int(picture.pixelHeight)))
    }
    /// A frame with its pictures. Pictures that are gone are left out (`lost`).
    func file(id: String?, name: String, _ cfg: FrameConfig) -> (file: FrameFile, lost: Bool) {
        var cfg = cfg, images: [String: String] = [:]
        let ids = cfg.pictureIDs
        for id in Set(ids) { images[id] = store.picture(id)?.text }
        cfg.keepPictures { images[$1] != nil }
        return (FrameFile(id: id, name: name, cfg: cfg, images: images), images.count < Set(ids).count)
    }

    /// The frame as a text code, for the clipboard or the share sheet.
    public func code(of frame: SavedFrame) -> String? { ShareCode.make(name: frame.name, cfg: drawing.sanitize(frame.cfg)) }
    @discardableResult public func copyCode(of frame: SavedFrame) -> String? {
        guard let code = code(of: frame) else { talk.say(L("코드를 만들지 못했어요")); return nil }
        guard system.copy(code) else { talk.say(L("복사하지 못했어요")); return code }
        talk.say(frame.cfg.logo == nil && frame.cfg.overlay == nil ? L("공유 코드를 복사했어요") : L("공유 코드를 복사했어요 · 그림과 로고는 빠져요"))
        return code
    }
    /// Editor: the code of the frame on the photos.
    @discardableResult public func copyCurrentCode(name: String) -> String? {
        let cfg = current().cfg
        return copyCode(of: SavedFrame(name: [name, cfg.titleText].map(\.trimmed).first { !$0.isEmpty } ?? L("공유 프레임"), cfg: cfg))
    }

    // MARK: bringing a frame in

    /// Opens a file from the files dialog, a drop, or the system ("open with"). A frame goes into 내 프레임 and opens in the studio; an ordinary
    /// picture becomes the frame picture of a new frame. In the editor `open` is false: the frame only goes into the list.
    public func importFile(name: String, data: Data, open: Bool = true) async {
        guard data.count <= FramePNG.maxBytes else { return talk.say(L("40MB보다 큰 파일은 불러올 수 없어요")) }
        switch FramePNG.read(data) {
        case .frame(let text):
            guard let file = FrameFile(json: text) else { return await newFrame(with: data, notice: L("프레임 정보를 읽지 못해서 그림으로만 불러와요")) }
            await bringIn(file, open: open)
        case .plain: await newFrame(with: data, notice: nil)
        case .damaged: await newFrame(with: data, notice: L("프레임 정보가 손상돼서 그림으로만 불러와요"))
        case .notPNG where data.starts(with: [137, 80, 78, 71]): talk.say(L("PNG 파일이 손상돼서 열 수 없어요"))
        case .notPNG where name.lowercased().hasSuffix(".json"):
            guard data.count <= FrameFile.maxBytes else { return talk.say(L("24MB보다 큰 파일은 불러올 수 없어요")) }
            guard let file = FrameFile(json: String(decoding: data, as: UTF8.self)) else { return talk.say(L("Moment Cut 프레임 파일이 아니에요")) }
            await bringIn(file, open: open)
        case .notPNG:
            guard images.decode(data) != nil else { return talk.say(L("Moment Cut 프레임 PNG가 아니에요")) }
            await newFrame(with: data, notice: nil)
        }
    }
    /// The file could not be opened at all.
    public func importFailed() { talk.say(L("파일을 읽지 못했어요")) }

    private func bringIn(_ file: FrameFile, open: Bool) async {
        // The same frame is here already: open it instead of adding a copy.
        if let id = file.id, let have = store.frame(id), have.name == file.name.trimmed.limited(30), have.cfg.isSameDesign(as: drawing.sanitize(file.cfg)) {
            talk.say(L("\"{0}\" 프레임은 이미 내 프레임에 있어요", have.name))
            highlighted = have.id
            if open { await edit(have) }
            return
        }
        guard let (frame, lost) = await add(file) else { return }
        talk.say(lost ?? L("\"{0}\" 프레임을 불러왔어요", frame.name))
        if open { await edit(frame) }
    }
    private func newFrame(with picture: Data, notice: String?) async {
        guard let image = images.decode(picture), image.pixelWidth > 0, image.pixelHeight > 0 else { return talk.say(L("파일을 읽지 못했어요")) }
        guard await discardDraft() else { return }
        var cfg = blank()
        let ratio = image.pixelWidth / image.pixelHeight, count = FrameShape.of(cfg.layout).count
        func distance(_ s: FrameShape) -> Double { abs(log(s.width / s.height / ratio)) }
        cfg.layout = FrameShape.all.filter { $0.count == count }.min { distance($0) < distance($1) }!.id
        studio = .picture(cfg, name: blankName, picture: picture, notice: notice)
    }

    /// Brings in a frame from a text code of a friend.
    @discardableResult public func importCode(_ code: String) async -> SavedFrame? {
        guard !code.trimmed.isEmpty else { talk.say(L("공유 코드를 붙여 넣어 주세요")); return nil }
        guard let (name, cfg) = ShareCode.read(code) else { talk.say(L("올바른 공유 코드가 아니에요")); return nil }
        guard let (frame, _) = await add(FrameFile(name: name, cfg: cfg)) else { return nil }
        talk.say(L("\"{0}\" 프레임을 불러왔어요", frame.name))
        return frame
    }

    /// Puts a frame from outside on top of 내 프레임, with new ids for it and its pictures. It is free and uses no bought place.
    /// `lost` is the text for the person when the logo or a picture could not be read. nil when nothing was added (already said).
    func add(_ file: FrameFile) async -> (frame: SavedFrame, lost: String?)? {
        guard await makeRoom() else { return nil }
        var cfg = drawing.sanitize(file.cfg), lostLogo = false, lostPicture = false
        func readable(_ text: String) -> PictureURL? { PictureURL(text).flatMap { images.decode($0.bytes) == nil ? nil : $0 } }
        if let logo = cfg.logo, readable(logo.src) == nil { cfg.logo = nil }
        lostLogo = file.hadLogo && cfg.logo == nil
        var added: [String: String] = [:]
        let ok = stored {
            for id in Set(cfg.pictureIDs) {
                guard let text = file.images[id], text.utf8.count <= 12_000_000, let picture = readable(text) else { lostPicture = true; continue }
                added[id] = try store.addPicture(picture)
            }
            cfg.keepPictures { added[$1] != nil }
            if var overlay = cfg.overlay { overlay.pictures = overlay.pictures.compactMapValues { added[$0] }; cfg.overlay = overlay }
            if file.hadPictures && cfg.overlay == nil { lostPicture = true }
        }
        let frame = SavedFrame(name: file.name, cfg: cfg)
        guard ok, stored({ try store.add(frame) }) else { store.dropPictures(Array(added.values)); return nil }
        highlighted = frame.id
        let lost = lostLogo && lostPicture ? L("로고와 프레임 그림을 읽지 못해서 빼고 불러왔어요") : lostLogo ? L("로고를 읽지 못해서 빼고 불러왔어요")
            : lostPicture ? L("프레임 그림을 읽지 못해서 빼고 불러왔어요") : nil
        return (frame, lost)
    }
}
