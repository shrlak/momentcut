import Foundation
import MomentEngine
import MomentServices

// What the event models need from outside: the device, the drawing code, and parts of the app that belong to others (the home screen, 내 프레임).

/// Locks the app for 행사 모드.
@MainActor public protocol KioskDevice: AnyObject {
    /// 행사 모드 on or off. On the Mac: full screen with `presentationOptions` that hide Dock and menu bar and switch off process switching, and
    /// ⌘W / ⌘Q call `EventModeModel.askToQuit()` first (`applicationShouldTerminate`). iOS lets no app block the Home gesture: the host starts
    /// 사용법 유도 for that. The screen stays on through `SystemDevice.keepAwake`.
    func setKiosk(_ on: Bool)
    /// True while 사용법 유도 runs (`UIAccessibility.isGuidedAccessEnabled`). Always true on the Mac, where nothing has to be started.
    var isGuidedAccessOn: Bool { get }
    /// Asks for Face ID, Touch ID or the device passcode (`LAContext`, `.deviceOwnerAuthentication`) and answers whether it was the owner.
    /// False when the device has no passcode.
    func unlockAsOwner(reason: String) async -> Bool
}

/// The home screen and the shooting flow, as far as events touch them.
@MainActor public protocol EventStage: AnyObject {
    /// Edition, frame and own background photo (JPEG, only when `cfg.bg == "image"`) that the home screen shows now.
    var frame: EventStageFrame { get }
    /// Ends the current session whatever it is doing and shows the home screen: stops the countdown, closes sheets, deletes shots, stickers, drawings,
    /// messages and undo steps, and shows `frame` (`cfg` nil: the edition's first frame). The camera may stay on, so that the next start is quick.
    /// Asks nothing, and leaves `RecoveryModel` alone: at launch the kept shoot is still to be offered.
    func startOver(_ frame: EventStageFrame)
    /// Shows the home screen with this frame chosen, for the host.
    func choose(_ frame: EventStageFrame)
}
public struct EventStageFrame: Equatable, Sendable {
    public var edition: String
    public var cfg: FrameConfig?
    public var background: Data?
    public init(edition: String, cfg: FrameConfig?, background: Data? = nil) { self.edition = edition; self.cfg = cfg; self.background = background }
}

/// 내 프레임 (`FrameStore`), as far as events need it.
@MainActor public protocol EventFrameShelf: AnyObject {
    /// The frame that has to go when one more is added; nil while there is room.
    var oldestWhenFull: (id: String, name: String)? { get }
    func frame(_ id: String) -> FrameConfig?
    /// Stores a frame picture (PNG) and answers its id ("ov_…").
    func addPicture(_ png: Data) throws -> String
    /// Deletes pictures that no frame uses.
    func dropPictures(_ ids: [String])
    /// Adds a frame, cleaned with `FrameConfig.sanitized`, deletes `replacing`, and answers the new id. Event frames use no bought place.
    func add(_ cfg: FrameConfig, name: String, replacing: String?) throws -> String
}

/// The drawing code of MomentEngine that events need. Names in quotes are the JavaScript ones, all in js/eventkit.js.
public struct EventDrawing {
    /// The see-through frame picture of one layout at twice the layout units: "overlayCanvas(spec, layout)".
    public var overlay: (_ spec: EventSpec, _ layout: String) -> (any CanvasImage)?
    /// The whole strip with sample people for the form: the frame `cfg` with the drawing of `spec` over it ("drawDeco"), in the shape of
    /// `cfg.layout`, at `scale` times the layout units.
    public var preview: (_ spec: EventSpec, _ cfg: FrameConfig, _ scale: Double) -> (any CanvasImage)?
    public init(overlay: @escaping (EventSpec, String) -> (any CanvasImage)?, preview: @escaping (EventSpec, FrameConfig, Double) -> (any CanvasImage)?) {
        self.overlay = overlay; self.preview = preview
    }
}

/// Waits. Tests pass their own.
public typealias EventSleep = @Sendable (_ seconds: Double) async -> Void
public let eventSleep: EventSleep = { try? await Task.sleep(for: .seconds($0)) }

// MARK: stand-ins

@MainActor public final class PreviewKiosk: KioskDevice {
    public private(set) var isKiosk = false
    public var isGuidedAccessOn = false, isOwner = false
    public init() {}
    public func setKiosk(_ on: Bool) { isKiosk = on }
    public func unlockAsOwner(reason: String) async -> Bool { isOwner }
}

@MainActor public final class PreviewEventStage: EventStage {
    public var frame = EventStageFrame(edition: "basic", cfg: FrameConfig())
    public private(set) var startedOver: [EventStageFrame] = [], chosen: [EventStageFrame] = []
    public init() {}
    public func startOver(_ frame: EventStageFrame) { startedOver.append(frame) }
    public func choose(_ frame: EventStageFrame) { chosen.append(frame); self.frame = frame }
}

@MainActor public final class PreviewFrameShelf: EventFrameShelf {
    public var frames: [(id: String, name: String, cfg: FrameConfig)] = []
    public private(set) var pictures: [String: Data] = [:]
    public var limit = 20, fails = false
    public init() {}
    public var oldestWhenFull: (id: String, name: String)? { frames.count < limit ? nil : frames.last.map { ($0.id, $0.name) } }
    public func frame(_ id: String) -> FrameConfig? { frames.first { $0.id == id }?.cfg }
    public func addPicture(_ png: Data) throws -> String { let id = "ov_\(pictures.count)"; pictures[id] = png; return id }
    public func dropPictures(_ ids: [String]) { ids.forEach { pictures[$0] = nil } }
    public func add(_ cfg: FrameConfig, name: String, replacing: String?) throws -> String {
        if fails { throw CocoaError(.fileWriteOutOfSpace) }
        frames.removeAll { $0.id == replacing }
        frames.insert(("f\(pictures.count)-\(frames.count)", name, cfg), at: 0)
        return frames[0].id
    }
}
