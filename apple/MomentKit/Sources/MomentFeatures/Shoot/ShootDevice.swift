import Foundation
import MomentEngine
import MomentServices

// What the camera screen needs from the device. The app implements these with AVFoundation, Vision and Speech; stand-ins are at the end.

// MARK: camera

/// Why there is no picture.
public enum CameraProblem: Error, Equatable, Sendable {
    /// The person (or a parental control) does not allow the camera.
    case denied
    /// There is no camera.
    case missing
    /// Another app has it, or the system took it away (split view, a call).
    case busy
    case failed
}

public struct CameraInfo: Identifiable, Equatable, Sendable {
    public enum Side: Sendable { case front, back, other }
    /// `AVCaptureDevice.uniqueID`
    public let id: String
    /// The system's name, for example "iPhone 카메라"; "" when it has none.
    public let name: String
    public let side: Side
    public init(id: String, name: String, side: Side) { self.id = id; self.name = name; self.side = side }
}

public enum CameraChoice: Equatable, Sendable {
    /// The front or back camera; when there is none on that side, the system's default camera (Mac: also 연속성 카메라).
    case front, back
    case camera(String)
    /// A drawn, moving picture instead of a camera: port of `startDemo` (index.html:2669), 1280×960 at 30 fps, with the edition's `Edition.demo`.
    /// For the simulator, App Review and a Mac without a camera.
    case demo(edition: String)
}

public enum CameraEvent {
    /// A camera was plugged in or out.
    case cameras([CameraInfo])
    /// One small picture for 움직이는 네컷, see `sendsFrames`.
    case frame(PixelData)
    /// The picture stopped (`wasInterrupted`, runtime error, camera unplugged).
    case interrupted(CameraProblem)
    /// The same camera runs again after an interruption.
    case resumed
}

/// How the picture looks on the screen, in the session video and (mirror only) in the photo.
public struct CameraLook: Equatable, Sendable {
    public var mirror = true
    /// Numbers of the live filter, nil for 원본. Use the same pixel math as `applyFilter` (Core Image kernel), so that preview and photo are equal.
    public var filter: PhotoFilter.Params?
    public init(mirror: Bool = true, filter: PhotoFilter.Params? = nil) { self.mirror = mirror; self.filter = filter }
}

/// What is drawn over the session video.
public struct VideoOverlay: Equatable, Sendable {
    /// The big number, "" for none: bold 170 px Jua, white, shadow blur 24, centred at 360,280.
    public var count = ""
    /// "3 / 8": 16 px Jua, white, at 18,32 from the top left.
    public var label = ""
    /// "Moment Cut" at the bottom right (italic 700 22 px Playfair Display, right aligned at 702,522): the free plan's mark.
    public var mark = false
    public init(count: String = "", label: String = "", mark: Bool = false) { self.count = count; self.label = label; self.mark = mark }
}

/// Both cameras in one picture, while 멀리 있는 친구와 찍기 runs.
public struct SharedStage {
    public var host: any VideoFeed, guest: any VideoFeed
    public var arrangement: DuoArrangement
    public var background: (any CanvasImage)?
    public var mirror: Bool
}

/// The camera of the shooting screen. One session gives the preview, the photo, the clips, the session video and the pictures for `HandDevice`.
/// The microphone is never used.
@MainActor public protocol CameraDevice: AnyObject {
    var onEvent: ((CameraEvent) -> Void)? { get set }
    /// The running picture; the preview view and `PeerLink.show` take it. nil while the camera is off.
    var feed: (any VideoFeed)? { get }
    /// Every camera that can be used. May be empty before the permission was given.
    var cameras: [CameraInfo] { get }
    /// Asks for the permission when needed, ends a camera that runs, and returns with the first picture of the new one. Wanted format: 4:3, about
    /// 1280×960 or better at 30 fps. Throws `CameraProblem`. The demo answers with id "demo".
    func start(_ choice: CameraChoice) async throws -> CameraInfo
    /// Turns the camera off at once (the light goes out). Also ends a session video.
    func stop()
    /// Applies to the preview, `take`, frames and video from now on.
    var look: CameraLook { get set }
    /// The picture of this moment: the largest 4:3 part from the middle, at most 1600 wide, height = round(width × 3/4), mirrored when `look.mirror`,
    /// never filtered (`captureVideo`, index.html:2711). Plays no shutter sound of its own where the law lets it; then `SoundDevice.shutter` is the only one.
    func take() async throws -> any CanvasImage
    /// While true, `.frame` comes ten times a second: 288×216 RGBA of the same 4:3 part, mirrored when `look.mirror`, not filtered.
    /// When `sharedStage` answers a stage, the frame is that stage (`DuoStage` in this size) instead of the own camera.
    var sendsFrames: Bool { get set }
    /// Asked for every frame and every picture of the video. nil: the own camera.
    var sharedStage: (() -> SharedStage?)? { get set }

    /// Starts the film of a session: 720×540, 30 fps, H.264 about 2.5 Mbit/s with AAC in an .mp4 (websites play it), with `look`, `overlay`, the app's
    /// own music and beeps, never the microphone (`startRec`, index.html:1616). Throws away an earlier one that was not finished.
    func startVideo()
    /// Drawn over the film from now on.
    var overlay: VideoOverlay { get set }
    /// The white flash in the film: opacity 1, then .08 less with every picture.
    func flashVideo()
    /// Ends the film and answers its file in a temporary folder; nil when there is none.
    func finishVideo() async -> URL?
    func discardVideo()
}

// MARK: shutter without touching


/// Finds a V sign or an open palm in the camera picture.
@MainActor public protocol HandDevice: AnyObject {
    /// False on devices that cannot do it; the option is hidden then.
    var isAvailable: Bool { get }
    /// Looks at the running camera every 160 ms (`VNDetectHumanHandPoseRequest`, up to 2 hands) and reports the clearest sign with a confidence of at
    /// least 0.6, or nil. V: index and middle finger stretched, ring and little finger bent. Palm: all five stretched. Nothing leaves the device.
    func start(_ report: @escaping (HandSign?) -> Void)
    func stop()
}

public enum VoiceEvent: Equatable, Sendable {
    /// Something was understood, also while the person is still speaking. `phrase` stays the same as long as it is the same phrase.
    case heard(phrase: Int, alternatives: [String])
    /// Microphone or speech recognition is not allowed.
    case denied
    /// The recogniser gave up and will not come back by itself.
    case failed
}

/// Listens for a word.
@MainActor public protocol VoiceDevice: AnyObject {
    /// False when there is no recogniser for the language; the option is hidden then.
    var isAvailable: Bool { get }
    /// Asks for microphone and speech recognition when needed and listens (`SFSpeechRecognizer`, on the device where that is supported, partial results,
    /// `contextualStrings` = `words`). `language`: "ko-KR" or "en-US". Starts again by itself 400 ms after the recogniser ended a phrase; after five
    /// failures without a result it sends `.failed`. Shares the audio session with countdown sounds and music.
    func start(language: String, words: [String], _ report: @escaping (VoiceEvent) -> Void)
    func stop()
}

// MARK: - stand-ins

@MainActor public final class PreviewCamera: CameraDevice {
    public var onEvent: ((CameraEvent) -> Void)?
    public private(set) var feed: (any VideoFeed)?
    public var cameras: [CameraInfo]
    /// Thrown by the next `start`.
    public var problem: CameraProblem?
    /// `take` fails.
    public var takeFails = false
    public var look = CameraLook()
    public var overlay = VideoOverlay() { didSet { if overlay != oldValue { overlays.append(overlay) } } }
    public private(set) var overlays: [VideoOverlay] = []
    public var sendsFrames = false
    public var sharedStage: (() -> SharedStage?)?
    public private(set) var started: [CameraChoice] = []
    public private(set) var taken = 0
    public private(set) var log: [String] = []
    public init(cameras: [CameraInfo] = [CameraInfo(id: "f", name: "", side: .front), CameraInfo(id: "b", name: "", side: .back)]) { self.cameras = cameras }
    public func start(_ choice: CameraChoice) async throws -> CameraInfo {
        started.append(choice)
        await Task.yield()
        if case .demo = choice { feed = PreviewFeed(); return CameraInfo(id: "demo", name: "", side: .other) }
        if let problem { feed = nil; throw problem }
        feed = PreviewFeed()
        switch choice {
        case .camera(let id): return cameras.first { $0.id == id } ?? cameras[0]
        case .back: return cameras.first { $0.side == .back } ?? cameras[0]
        default: return cameras.first { $0.side == .front } ?? cameras[0]
        }
    }
    public func stop() { feed = nil; log.append("off") }
    public func take() async throws -> any CanvasImage {
        if takeFails { throw CameraProblem.failed }
        taken += 1
        return StubImage("photo \(taken)", 1600, 1200)
    }
    public func startVideo() { log.append("video") }
    public func flashVideo() { log.append("flash") }
    public func finishVideo() async -> URL? { log.append("film"); return URL(fileURLWithPath: "/tmp/session.mp4") }
    public func discardVideo() { log.append("no film") }
}

@MainActor public final class PreviewHand: HandDevice {
    public var isAvailable = true
    public private(set) var report: ((HandSign?) -> Void)?
    public init() {}
    public func start(_ report: @escaping (HandSign?) -> Void) { self.report = report }
    public func stop() { report = nil }
}

@MainActor public final class PreviewVoice: VoiceDevice {
    public var isAvailable = true
    public private(set) var report: ((VoiceEvent) -> Void)?
    public private(set) var language = ""
    public init() {}
    public func start(language: String, words: [String], _ report: @escaping (VoiceEvent) -> Void) { self.language = language; self.report = report }
    public func stop() { report = nil }
}
