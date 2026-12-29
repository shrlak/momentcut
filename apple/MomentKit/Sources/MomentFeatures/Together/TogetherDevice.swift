import Foundation
import MomentEngine
import MomentServices

// What 함께 needs from the device. MomentLive and MomentPlatform implement it; the stand-ins for tests and previews are at the end.

// MARK: connection between two devices

/// A running camera, the own one or the friend's. The stage and the painter read its newest picture; models only pass it on.
@MainActor public protocol VideoFeed: AnyObject {
    /// False until the first picture is there.
    var hasPicture: Bool { get }
}

public enum PeerEvent {
    /// Both sides can send now.
    case open
    case text(String)
    case bytes(Data)
    /// The other side's camera is there: sent with its first picture, and again when another feed replaces it.
    case video(any VideoFeed)
    /// Over, for whatever reason; nothing comes after it. `nil`: the other side ended it or the connection broke.
    /// Also sent when only the video call ended, because then the other side is gone too.
    case closed(PeerFailure?)
}

/// The connection with one other device: a data channel, and in both directions a camera picture without sound.
///
/// For the implementation (WebRTC with `PeerSignalling`): data and media are two peer connections, the data channel is ordered and
/// reliable, texts go out as text messages and bytes as binary ones (the website tells files from messages by that). Configuration:
/// `servers` as ICE servers, candidate pool 4. Only the ICE state `failed` or a closed channel ends it, `disconnected` does not,
/// and losing the line to the connection server does not either.
@MainActor public protocol PeerLink: AnyObject {
    /// The id of the other device at the connection server.
    var peer: String { get }
    var isOpen: Bool { get }
    /// Called on the main actor. Events that came before it was set are delivered when it is set.
    var onEvent: ((PeerEvent) -> Void)? { get set }
    /// Bytes handed over but not sent yet (`bufferedAmount` of the data channel).
    var unsent: Int { get }
    func send(_ text: String)
    func send(_ bytes: Data)
    /// Sends this camera to the other side. The side that joined places the call, the side that hosts answers it with its own
    /// camera (also when the call comes later). Called again with another camera, the picture changes without a new call.
    /// At most 1,000,000 bits per second, never any sound.
    func show(_ camera: any VideoFeed)
    /// Ends the connection after everything handed over has left, at the latest after 0.3 seconds. Sends no event.
    func close()
}

public enum PeerHostEvent {
    /// Registered: others can connect to this id.
    case open(id: String)
    /// Another device asks for a connection. It opens later (`PeerEvent.open`).
    case link(any PeerLink)
    /// The line to the connection server is down; open connections go on. `reconnect()` registers the same id again.
    case lost
    /// Not registered and nothing to mend: a new host is needed.
    case failed(PeerFailure)
}

/// This device, waiting for others under an id.
@MainActor public protocol PeerHost: AnyObject {
    var onEvent: ((PeerHostEvent) -> Void)? { get set }
    func reconnect()
    /// Ends the waiting and all connections. Sends no event.
    func close()
}

/// Makes connections.
@MainActor public protocol PeerNetwork: AnyObject {
    /// Waits for others under `id`; nil asks the server for a random one.
    func host(_ id: String?, servers: [IceServer]) -> any PeerHost
    /// Connects to the device that waits under `id`, with an own random id. While connected it mends its line to the connection server.
    func join(_ id: String, servers: [IceServer]) -> any PeerLink
}

// MARK: camera screen

/// The shooting part of the app, as 멀리 있는 친구와 찍기 needs it.
@MainActor public protocol DuoBooth: AnyObject {
    /// The camera that is on, or nil.
    var camera: (any VideoFeed)? { get }
    /// Turns the camera on when it is off and shows the camera screen. nil: it did not work, and the person has been told why.
    func openCamera() async -> (any VideoFeed)?
    /// Edition, frame, timer and "거울처럼 보기" as they are now.
    var settings: DuoSettings { get }
    /// A sequence of shots is running.
    var isShooting: Bool { get }
    /// The own photo behind the frame (`frame.bg == "image"`).
    var backgroundPhoto: (any CanvasImage)? { get }
    /// Friend's side: use the frame, timer and mirror of the host. Must not be saved as the person's own.
    func follow(_ settings: DuoSettings)
    /// Friend's side: the photo behind the host's frame.
    func followBackground(_ photo: any CanvasImage)
    /// Friend's side: the own frame, timer and mirror are back.
    func stopFollowing()
    /// Friend's side: a new session began. Throw the old shots away and record the video of the session.
    func beginFriendsSession()
    /// Friend's side: these shots came (number from 0). `all`: they replace everything; opens 고르기 unless the editor is open.
    func receive(_ shots: [Int: any CanvasImage], all: Bool)
    /// Host: stop the running sequence and throw its shots away.
    func cancelShooting()
    /// Friend's side: the short sound of the countdown; `last` is the higher one.
    func beep(last: Bool)
}

/// Draws the shared picture. The implementation finds the people (Vision person segmentation: balanced for the preview, accurate for
/// the photo), keeps one `DuoBox` for each camera, and draws `DuoStage` for the wanted size.
@MainActor public protocol DuoPainter: AnyObject {
    /// The picture for a shot, `DuoStage.photo` large. `background` is the own photo behind both people. nil: a camera has no picture.
    func photo(host: any VideoFeed, guest: any VideoFeed, arrangement: DuoArrangement, background: (any CanvasImage)?, mirror: Bool) async -> (any CanvasImage)?
}

/// The camera screen of the device that is controlled by a phone (폰을 리모컨으로). Every function acts like a finger on that device.
@MainActor public protocol RemoteBooth: AnyObject {
    /// What the camera screen shows now. `label` in Korean, whatever the language of the app is.
    var status: RemoteStatus { get }
    /// Takes the waiting shot (수동) or starts the sequence.
    func press()
    /// Stops the sequence.
    func stop()
    /// 0, 3, 5 or 10 seconds, also saved as the person's setting.
    func setTimer(_ seconds: Int)
    /// Opens the camera for the last shot again and starts at once.
    func retakeLast()
}

// MARK: small things

/// Device functions that several parts of 함께 use.
@MainActor public protocol TogetherDevice: AnyObject {
    /// Puts a text on the clipboard; false when that did not work.
    func copy(_ text: String) -> Bool
    /// Keeps the screen on (true) until it is called with false. `reason` separates the callers.
    func keepAwake(_ on: Bool, reason: String)
    /// Puts pictures and films into Photos (add-only permission); on the Mac asks once for a folder. False: not saved.
    func save(_ files: [SendFile]) async -> Bool
    /// The same for files that are on this device already; their names are kept.
    func save(at files: [URL]) async -> Bool
    func tap(_ kind: TogetherTap)
}
public enum TogetherTap: Equatable, Sendable {
    /// shutter pressed
    case press
    /// next number of the countdown
    case count
    /// a photo was taken
    case shot
}

/// A finished file on its way to another device or to Photos.
public struct SendFile: Equatable, Sendable, Identifiable {
    public var name: String
    /// "image/png", "image/gif", "video/mp4" …
    public var type: String
    public var data: Data
    public var id: String { name }
    public init(name: String, type: String, data: Data) { self.name = name; self.type = type; self.data = data }
}

public enum CutCameraError: Error, Equatable, Sendable { case denied, missing, failed }

/// The small camera for one cut (릴레이, 돌려 찍기): preview plus one picture, no sequence.
@MainActor public protocol CutCamera: AnyObject {
    var feed: (any VideoFeed)? { get }
    /// Turns the camera on; the front camera is shown like a mirror. Throws `CutCameraError`.
    func start(front: Bool) async throws
    func stop()
    /// The picture of this moment: 4:3 from the middle, at most 1600 wide, mirrored with the front camera. Port of `cropFrom` in js/relay.js.
    func take() -> (any CanvasImage)?
    func beep(last: Bool)
}

/// Pictures that only the engine can make for a relay.
public struct RelayDrawing {
    /// `compose` of the engine on a canvas of layout size × scale, without the free plan's mark. Empty places draw the placeholder.
    public var compose: @MainActor (_ frame: FrameConfig, _ cuts: [(any CanvasImage)?], _ scale: Double) -> (any CanvasImage)?
    /// 4:3 from the middle, at most 1600 wide (`cropImage` in js/relay.js).
    public var cropped: @MainActor (any CanvasImage) -> any CanvasImage
    /// The picture on 1200×900; nil gives a plain picture in #e9e4da for an empty place.
    public var shot: @MainActor ((any CanvasImage)?) -> any CanvasImage
    public init(compose: @escaping @MainActor (FrameConfig, [(any CanvasImage)?], Double) -> (any CanvasImage)?, cropped: @escaping @MainActor (any CanvasImage) -> any CanvasImage,
                shot: @escaping @MainActor ((any CanvasImage)?) -> any CanvasImage) { self.compose = compose; self.cropped = cropped; self.shot = shot }
}

/// Ways from 함께 to the other parts of the app.
@MainActor public protocol TogetherExits: AnyObject {
    /// The frame on the home screen, `edition` filled in.
    var frame: FrameConfig { get }
    /// The own photo behind that frame (`frame.bg == "image"`).
    var framePhoto: (any CanvasImage)? { get }
    /// Opens the editor with these shots, all chosen in this order, in this frame. False: it did not open.
    func decorate(_ shots: [any CanvasImage], frame: FrameConfig) -> Bool
    /// Adds a finished picture to the gallery of the app.
    func addToGallery(_ jpeg: Data, frame: FrameConfig, via: String) async
}

// MARK: - stand-ins

@MainActor public final class PreviewFeed: VideoFeed {
    public var hasPicture: Bool
    public init(hasPicture: Bool = true) { self.hasPicture = hasPicture }
}

/// One end of a connection between two models in the same test. What one end sends arrives at the other at once.
@MainActor public final class PreviewLink: PeerLink {
    public let peer: String
    public private(set) var isOpen = false
    public var onEvent: ((PeerEvent) -> Void)? { didSet { if let onEvent { let old = held; held = []; old.forEach(onEvent) } } }
    public var unsent = 0
    public private(set) var sentTexts: [String] = []
    public private(set) var sentBytes: [Data] = []
    public private(set) var shown: (any VideoFeed)?
    public private(set) var isClosed = false
    public weak var other: PreviewLink?
    /// Nothing arrives at the other end any more, as with a dead network.
    public var isCut = false
    private var held: [PeerEvent] = []
    private var keep: PreviewLink?
    public init(peer: String) { self.peer = peer }
    /// Two ends that belong together.
    public static func pair(host: String = "mchost", guest: String = "guest") -> (host: PreviewLink, guest: PreviewLink) {
        let a = PreviewLink(peer: guest), b = PreviewLink(peer: host)
        a.other = b; b.other = a; a.keep = b
        return (a, b)
    }
    public func deliver(_ event: PeerEvent) {
        guard !isClosed else { return }
        if case .open = event { isOpen = true }
        if case .closed = event { isOpen = false; isClosed = true }
        if let onEvent { onEvent(event) } else { held.append(event) }
    }
    /// The connection stands: both ends hear it.
    public func open() { deliver(.open); other?.deliver(.open) }
    public func send(_ text: String) { guard isOpen else { return }; sentTexts.append(text); if !isCut { other?.deliver(.text(text)) } }
    public func send(_ bytes: Data) { guard isOpen else { return }; sentBytes.append(bytes); if !isCut { other?.deliver(.bytes(bytes)) } }
    public func show(_ camera: any VideoFeed) { shown = camera; other?.answer(camera) }
    private func answer(_ camera: any VideoFeed) { deliver(.video(camera)) }
    public func close() { guard !isClosed else { return }; isOpen = false; isClosed = true; if !isCut { other?.deliver(.closed(nil)) } }
}

@MainActor public final class PreviewHost: PeerHost {
    public var onEvent: ((PeerHostEvent) -> Void)?
    public let id: String
    public private(set) var isClosed = false
    public private(set) var reconnects = 0
    public init(id: String) { self.id = id }
    public func reconnect() { reconnects += 1 }
    public func close() { isClosed = true }
    public func deliver(_ event: PeerHostEvent) { if !isClosed { onEvent?(event) } }
}

/// Hosts and joined connections are kept in lists; a test decides what happens to them.
@MainActor public final class PreviewNetwork: PeerNetwork {
    public private(set) var hosts: [PreviewHost] = []
    public private(set) var joined: [PreviewLink] = []
    public private(set) var servers: [[IceServer]] = []
    /// Connects `join` with a host of the same network by itself.
    public var isAutomatic: Bool
    public init(isAutomatic: Bool = false) { self.isAutomatic = isAutomatic }
    public func host(_ id: String?, servers: [IceServer]) -> any PeerHost {
        let host = PreviewHost(id: id ?? "random\(hosts.count)")
        hosts.append(host); self.servers.append(servers)
        if isAutomatic { Task { host.deliver(.open(id: host.id)) } }
        return host
    }
    public func join(_ id: String, servers: [IceServer]) -> any PeerLink {
        let (there, here) = PreviewLink.pair(host: id, guest: "guest\(joined.count)")
        joined.append(here); links.append(there); self.servers.append(servers)
        if isAutomatic {
            Task {
                guard let host = hosts.last(where: { $0.id == id && !$0.isClosed }) else { here.deliver(.closed(.unavailable)); return }
                host.deliver(.link(there)); there.open()
            }
        }
        return here
    }
    /// The far ends of `joined`.
    public private(set) var links: [PreviewLink] = []
}

@MainActor public final class PreviewTogetherDevice: TogetherDevice {
    public private(set) var copied: [String] = []
    public private(set) var saved: [SendFile] = []
    public private(set) var taps: [TogetherTap] = []
    public private(set) var awake: Set<String> = []
    public var works = true
    public init() {}
    public func copy(_ text: String) -> Bool { if works { copied.append(text) }; return works }
    public func keepAwake(_ on: Bool, reason: String) { if on { awake.insert(reason) } else { awake.remove(reason) } }
    public func save(_ files: [SendFile]) async -> Bool { if works { saved += files }; return works }
    public private(set) var savedURLs: [URL] = []
    public func save(at files: [URL]) async -> Bool { if works { savedURLs += files }; return works }
    public func tap(_ kind: TogetherTap) { taps.append(kind) }
}

@MainActor public final class PreviewDuoBooth: DuoBooth {
    public var camera: (any VideoFeed)?
    public var cameraWorks = true
    public var settings: DuoSettings
    public var backgroundPhoto: (any CanvasImage)?
    public var isShooting = false
    public private(set) var followed: DuoSettings?
    public private(set) var log: [String] = []
    public private(set) var shots: [Int: any CanvasImage] = [:]
    public init(edition: String = "basic", frame: FrameConfig = FrameConfig(), timer: Int = 3, mirror: Bool = true) {
        settings = DuoSettings(edition: edition, frame: frame, timer: timer, mirror: mirror)
    }
    public func openCamera() async -> (any VideoFeed)? { log.append("camera"); if cameraWorks, camera == nil { camera = PreviewFeed() }; return cameraWorks ? camera : nil }
    public func follow(_ settings: DuoSettings) { followed = settings; log.append("follow") }
    public func followBackground(_ photo: any CanvasImage) { log.append("background") }
    public func stopFollowing() { followed = nil; log.append("own") }
    public func beginFriendsSession() { shots = [:]; log.append("session") }
    public func receive(_ shots: [Int: any CanvasImage], all: Bool) { if all { self.shots = shots } else { self.shots.merge(shots) { $1 } }; log.append(all ? "all" : "some") }
    public func cancelShooting() { isShooting = false; log.append("cancel") }
    public func beep(last: Bool) { log.append(last ? "beep high" : "beep") }
}

@MainActor public final class PreviewDuoPainter: DuoPainter {
    public private(set) var asked: [(arrangement: DuoArrangement, hasBackground: Bool, mirror: Bool)] = []
    public init() {}
    public func photo(host: any VideoFeed, guest: any VideoFeed, arrangement: DuoArrangement, background: (any CanvasImage)?, mirror: Bool) async -> (any CanvasImage)? {
        asked.append((arrangement, background != nil, mirror))
        return StubImage("duo", DuoStage.photo.width, DuoStage.photo.height)
    }
}

@MainActor public final class PreviewRemoteBooth: RemoteBooth {
    public var status = RemoteStatus()
    public private(set) var log: [String] = []
    public init() {}
    public func press() { log.append("press") }
    public func stop() { log.append("stop"); status.isShooting = false }
    public func setTimer(_ seconds: Int) { log.append("timer \(seconds)"); status.timer = seconds }
    public func retakeLast() { log.append("retake") }
}

@MainActor public final class PreviewCutCamera: CutCamera {
    public var feed: (any VideoFeed)?
    public var error: CutCameraError?
    public private(set) var log: [String] = []
    private var count = 0
    public init() {}
    public func start(front: Bool) async throws { if let error { feed = nil; throw error }; feed = PreviewFeed(); log.append(front ? "front" : "back") }
    public func stop() { feed = nil; log.append("stop") }
    public func take() -> (any CanvasImage)? { count += 1; return feed == nil ? nil : StubImage("cut\(count)", 1280, 960) }
    public func beep(last: Bool) { log.append(last ? "beep high" : "beep") }
}

@MainActor public final class PreviewTogetherExits: TogetherExits {
    public var frame: FrameConfig
    public var framePhoto: (any CanvasImage)?
    public var opens = true
    public private(set) var decorated: (shots: [any CanvasImage], frame: FrameConfig)?
    public private(set) var added: [(jpeg: Data, via: String)] = []
    public init(frame: FrameConfig = FrameConfig()) { self.frame = frame }
    public func decorate(_ shots: [any CanvasImage], frame: FrameConfig) -> Bool { if opens { decorated = (shots, frame) }; return opens }
    public func addToGallery(_ jpeg: Data, frame: FrameConfig, via: String) async { added.append((jpeg, via)) }
}

extension RelayDrawing {
    public static let preview = RelayDrawing(compose: { frame, cuts, scale in StubImage("strip \(cuts.compactMap { $0 }.count) @\(scale)", 600 * scale, 1800 * scale) },
                                             cropped: { $0 }, shot: { $0 ?? StubImage("empty", 1200, 900) })
}
