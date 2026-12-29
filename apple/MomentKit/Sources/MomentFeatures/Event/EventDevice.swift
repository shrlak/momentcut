import Foundation
import MomentEngine
import MomentServices

// What the event models need from outside: the device, the drawing code, and parts of the app that belong to others (the home screen, 내 프레임).

/// Kiosk, files, clipboard and printer of the device.
@MainActor public protocol EventDevice: AnyObject {
    /// 행사 모드 on or off. On: the screen stays awake (`isIdleTimerDisabled`; Mac `ProcessInfo.beginActivity`); on the Mac also full screen with
    /// `presentationOptions` that hide Dock and menu bar and switch off process switching, and ⌘W / ⌘Q call `EventModeModel.askToQuit()` first
    /// (`applicationShouldTerminate`). iOS lets no app block the Home gesture: the host starts 사용법 유도 for that.
    func setKiosk(_ on: Bool)
    /// True while 사용법 유도 runs (`UIAccessibility.isGuidedAccessEnabled`). Always true on the Mac, where nothing has to be started.
    var isGuidedAccessOn: Bool { get }
    /// Keeps the screen awake during a slideshow. Must not switch off what `setKiosk` switched on.
    func keepAwake(_ on: Bool)
    /// Asks for Face ID, Touch ID or the device passcode (`LAContext`, `.deviceOwnerAuthentication`) and answers whether it was the owner.
    /// False when the device has no passcode.
    func unlockAsOwner(reason: String) async -> Bool
    /// Offers a file under its own name: share sheet on iPhone and iPad (with 사진 저장 for pictures), save panel on the Mac. The file is deleted
    /// after the answer, so copy it before. True when it was kept or sent, false when the person closed the window; throws when it failed.
    func offer(_ file: URL) async throws -> Bool
    /// Adds pictures to Photos in this order (`PHPhotoLibrary`, add only). False when the person did not allow it.
    func addToPhotos(_ files: [URL]) async throws -> Bool
    /// Text to the clipboard. False when that failed.
    func copy(_ text: String) -> Bool
    /// Prints one page as `job` says: white sheet, no margins, photo quality, the picture once in every rectangle of `job.copies`.
    /// `printer` is what `pickPrinter` answered: then print without a window (`UIPrintInteractionController.print(to:)`), otherwise show the
    /// system's print window. True when it was printed, false when the person closed the window; throws when printing could not start.
    func print(_ picture: any CanvasImage, _ job: StripPrintJob, printer: String?) async throws -> Bool
    /// Lets the host pick a printer once (`UIPrinterPickerController`, answer its URL as text; Mac: the printer's name). nil when closed.
    func pickPrinter() async -> String?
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

/// Remembers what was asked of the device.
@MainActor public final class PreviewEventDevice: EventDevice {
    public private(set) var kiosk = false, awake = false
    public var isGuidedAccessOn = false
    public var isOwner = false, accepts = true, fails = false
    public private(set) var offered: [(name: String, data: Data)] = [], photos: [String] = [], copied: [String] = []
    public private(set) var printed: [(job: StripPrintJob, printer: String?)] = []
    public var printer: String?
    public init() {}
    public func setKiosk(_ on: Bool) { kiosk = on }
    public func keepAwake(_ on: Bool) { awake = on }
    public func unlockAsOwner(reason: String) async -> Bool { isOwner }
    public func offer(_ file: URL) async throws -> Bool {
        if fails { throw CocoaError(.fileWriteUnknown) }
        if accepts { offered.append((file.lastPathComponent, (try? Data(contentsOf: file)) ?? Data())) }
        return accepts
    }
    public func addToPhotos(_ files: [URL]) async throws -> Bool {
        if fails { throw CocoaError(.fileWriteUnknown) }
        if accepts { photos += files.map(\.lastPathComponent) }
        return accepts
    }
    public func copy(_ text: String) -> Bool { if !fails { copied.append(text) }; return !fails }
    public func print(_ picture: any CanvasImage, _ job: StripPrintJob, printer: String?) async throws -> Bool {
        if fails { throw CocoaError(.fileWriteUnknown) }
        if accepts { printed.append((job, printer)) }
        return accepts
    }
    public func pickPrinter() async -> String? { printer }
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
