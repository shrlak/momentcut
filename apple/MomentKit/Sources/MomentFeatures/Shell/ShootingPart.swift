import Foundation
import MomentEngine
import MomentServices
import Observation

/// 촬영 as the rest of the app sees it: home screen, camera, 고르기, 꾸미기 and 완성 with everything that was shot.
///
/// One object for the whole life of the app, kept outside the views, so that another tab never costs a photo. It must be `@Observable`:
/// the tab bar, the page colours and the music follow `place`, `isShooting`, `frame` and `finishedStrip`.
@MainActor public protocol ShootingPart: AnyObject {
    /// The step the person is on.
    var place: EventModeModel.Place { get }
    /// A sequence of shots is running.
    var isShooting: Bool { get }
    /// Photos that would be lost.
    var shotCount: Int { get }
    /// As many photos are chosen as the frame needs.
    var isComplete: Bool { get }
    var edition: String { get }
    /// The frame on the home screen or, later, of the photos in work. `edition` is filled in.
    var frame: FrameConfig { get }
    /// The own photo behind the frame (`frame.bg == "image"`), decoded and as a file.
    var framePhoto: (any CanvasImage)? { get }
    var framePhotoData: Data? { get }
    /// Stickers lie on the photos in work; they are lost when the edition changes.
    var hasStickers: Bool { get }
    /// The finished strip in 꾸미기 and 완성, for the page colours. nil elsewhere.
    var finishedStrip: (any CanvasImage)? { get }

    /// The camera as 멀리 있는 친구와 찍기 and 폰을 리모컨으로 use it.
    var duoBooth: any DuoBooth { get }
    var remoteBooth: any RemoteBooth { get }

    /// Takes over a frame, for the next shoot or for the photos in work, and changes to its edition. Asks nothing; `photo` belongs behind it.
    func use(_ frame: FrameConfig, photo: (any CanvasImage)?)
    /// Ends whatever is running, deletes shots, stickers, drawings, messages and undo steps, and shows the home screen. `frame.cfg` nil: the first
    /// frame of the edition. `frame` nil: the frame stays. Asks nothing.
    func startOver(_ frame: EventStageFrame?)
    /// Opens 꾸미기 with these photos, all chosen in this order. False: it did not open.
    func decorate(_ shots: [any CanvasImage], frame: FrameConfig) -> Bool
    /// 이어서 하기: the camera when shots are missing, else 고르기.
    func resume(_ kept: RecoveryModel.Resumed)
    /// Opens the camera. `demo`: the drawn picture instead of a camera.
    func openCamera(demo: Bool)

    /// Another section or app is in front now: the camera goes off, everything else stays. With `keepsCamera` (a friend is connected) it runs on.
    func left(keepsCamera: Bool)
    /// 촬영 is in front again, on the same step; the camera goes on again when `place` is `.camera`.
    func returned()
    /// Writes the shoot down for 이어서 하기 (`RecoveryModel.save`).
    func keepForLater()

    /// Space, Esc, Return, the arrows, ⌘S and so on; only commands that `KeyState` allows arrive here.
    func perform(_ command: KeyCommand)
    /// For `KeyState`: something is chosen in 꾸미기, and what can be undone.
    var hasSelection: Bool { get }
    var canUndo: Bool { get }
    var canRedo: Bool { get }
}

/// 꾸미기, 완성 and 프레임 스튜디오, as the app frame needs them. Their models are made by `Makers`.
@MainActor public protocol WorkModel: AnyObject {
    /// Asks when something would be lost. False: stay.
    func mayClose() async -> Bool
    /// The window went away.
    func closed()
    func perform(_ command: KeyCommand)
    var hasSelection: Bool { get }
    var canUndo: Bool { get }
    var canRedo: Bool { get }
}

// The three bridges and the app model hold each other: there is one app model, and it lives as long as the app.

/// What the event models need from 촬영.
@MainActor final class EventBridge: EventStage {
    private let app: AppModel
    init(_ app: AppModel) { self.app = app }
    var frame: EventStageFrame { EventStageFrame(edition: app.shooting.edition, cfg: app.shooting.frame, background: app.shooting.framePhotoData) }
    func startOver(_ frame: EventStageFrame) { app.showHome(); app.shooting.startOver(frame) }
    func choose(_ frame: EventStageFrame) {
        if let cfg = frame.cfg { app.shooting.use(cfg, photo: frame.background.flatMap(app.devices.images.decode)) }
        app.showHome()
    }
}

/// What 함께 needs from the rest of the app.
@MainActor final class TogetherBridge: TogetherExits {
    private let app: AppModel
    init(_ app: AppModel) { self.app = app }
    var frame: FrameConfig { app.shooting.frame }
    var framePhoto: (any CanvasImage)? { app.shooting.framePhoto }
    func decorate(_ shots: [any CanvasImage], frame: FrameConfig) -> Bool {
        guard app.shooting.decorate(shots, frame: frame) else { return false }
        app.showHome()
        return true
    }
    func addToGallery(_ jpeg: Data, frame: FrameConfig, via: String) async {
        app.keeper.keep(received: jpeg, type: "image/jpeg", layout: frame.layout, edition: frame.edition, KeepReason(rawValue: via) ?? .relay)
    }
}

/// 내 프레임, as the event models need it.
@MainActor final class ShelfBridge: EventFrameShelf {
    private let store: FrameStore, sanitize: (FrameConfig) -> FrameConfig
    init(_ store: FrameStore, sanitize: @escaping (FrameConfig) -> FrameConfig) { self.store = store; self.sanitize = sanitize }
    // Bought frames are never the ones that have to go: they cost money.
    var oldestWhenFull: (id: String, name: String)? {
        guard store.isFull else { return nil }
        let paid = Set(store.paidFrames.map(\.id))
        return (store.frames.filter { !paid.contains($0.id) }.min { $0.at < $1.at } ?? store.frames.min { $0.at < $1.at }).map { ($0.id, $0.name) }
    }
    func frame(_ id: String) -> FrameConfig? { store.frame(id)?.cfg }
    func addPicture(_ png: Data) throws -> String {
        guard let picture = PictureURL(bytes: png) else { throw FrameStoreError.failed }
        return try store.addPicture(picture)
    }
    func dropPictures(_ ids: [String]) { store.dropPictures(ids) }
    func add(_ cfg: FrameConfig, name: String, replacing: String?) throws -> String {
        let old = replacing.flatMap(store.frame)
        if let old { try store.delete([old.id]) }
        let new = SavedFrame(name: name, cfg: sanitize(cfg))
        // Without room for the new one the old one comes back.
        do { try store.add(new) } catch { if let old { try? store.add(old) }; throw error }
        return new.id
    }
}

// MARK: Stand-in

/// 촬영 without a camera, for tests and for previews of the other sections.
@MainActor @Observable public final class PreviewShooting: ShootingPart {
    public var place = EventModeModel.Place.start
    public var isShooting = false
    public var isComplete = false
    public var hasStickers = false
    public var hasSelection = false
    public var canUndo = false
    public var canRedo = false
    public var shotCount = 0
    public private(set) var edition = "basic"
    public private(set) var frame: FrameConfig
    public private(set) var framePhoto: (any CanvasImage)?
    public var framePhotoData: Data? { framePhoto.flatMap { PreviewImageTools().jpeg($0, quality: 0.9) } }
    public var finishedStrip: (any CanvasImage)?
    @ObservationIgnored public let duo = PreviewDuoBooth()
    @ObservationIgnored public let remote = PreviewRemoteBooth()
    public var duoBooth: any DuoBooth { duo }
    public var remoteBooth: any RemoteBooth { remote }
    /// What was asked for, in order.
    @ObservationIgnored public private(set) var log: [String] = []
    @ObservationIgnored public private(set) var commands: [KeyCommand] = []

    public init(edition: String = "basic") { self.edition = edition; frame = cfgFromPreset(MomentEngine.edition(edition).first, edition) }
    public func use(_ frame: FrameConfig, photo: (any CanvasImage)?) { edition = frame.edition; self.frame = frame; framePhoto = photo; log.append("use " + frame.edition) }
    public func startOver(_ frame: EventStageFrame?) {
        if let frame { edition = frame.edition; self.frame = frame.cfg ?? cfgFromPreset(MomentEngine.edition(edition).first, edition); framePhoto = frame.background.flatMap(PreviewImageTools().decode) }
        shotCount = 0; isShooting = false; isComplete = false; hasStickers = false; finishedStrip = nil; place = .start; log.append("startOver")
    }
    public func decorate(_ shots: [any CanvasImage], frame: FrameConfig) -> Bool { use(frame, photo: nil); shotCount = shots.count; isComplete = true; place = .edit; return true }
    public func resume(_ kept: RecoveryModel.Resumed) { use(kept.session.cfg, photo: kept.background.flatMap(PreviewImageTools().decode)); shotCount = kept.shots.count; place = kept.missing > 0 ? .camera : .choose }
    public func openCamera(demo: Bool) { place = .camera; log.append(demo ? "demo" : "camera") }
    public func left(keepsCamera: Bool) { log.append(keepsCamera ? "left, camera on" : "left") }
    public func returned() { log.append("returned") }
    public func keepForLater() { log.append("kept") }
    public func perform(_ command: KeyCommand) { commands.append(command) }
}

/// 꾸미기, 완성 or 프레임 스튜디오 with nothing in it.
@MainActor public final class PreviewWork: WorkModel {
    public var closes = true, hasSelection = false, canUndo = false, canRedo = false
    public private(set) var isClosed = false
    public private(set) var commands: [KeyCommand] = []
    public init() {}
    public func mayClose() async -> Bool { closes }
    public func closed() { isClosed = true }
    public func perform(_ command: KeyCommand) { commands.append(command) }
}
