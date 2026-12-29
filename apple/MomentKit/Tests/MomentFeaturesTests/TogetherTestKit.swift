import Foundation
import MomentEngine
@testable import MomentFeatures
import MomentServices
import Testing
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A server for the tests of 함께: rooms, connection servers and relays answer as told.
final class TogetherServer: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var answers: [String: (Int, String)] = [:]
    private var log: [(name: String, body: String, url: String)] = []
    var rooms = 0
    static let relay = "abcdefghijklmnopqrstuv"
    /// Answer for everything whose path ends or starts with this name.
    func on(_ name: String, _ status: Int = 200, _ json: String) { lock.withLock { answers[name] = (status, json) } }
    func calls(_ name: String) -> [String] { lock.withLock { log.filter { $0.name == name }.map(\.body) } }
    func urls(_ name: String) -> [String] { lock.withLock { log.filter { $0.name == name }.map(\.url) } }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url!.path, name = path.hasPrefix("/relay/") ? "picture" : path.split(separator: "/").last.map(String.init) ?? "", text = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        let answer: (Int, String) = lock.withLock {
            log.append((name, text, request.url!.absoluteString))
            if name.contains("signUp") { return (200, #"{"idToken":"T","refreshToken":"R","expiresIn":"3600","localId":"u"}"#) }
            if let told = answers[name] { return told }
            switch name {
            case "room-create":
                if text.contains(#""create""#) { rooms += 1; return (200, #"{"roomId":"r\#(rooms)","code":"00000\#(rooms)","peerId":"mc\#(String(repeating: "\(rooms % 10)", count: 32))","expiresAt":4000000000000}"#) }
                return (200, #"{"ok":true,"expiresAt":4000000000000}"#)
            case "room-join": return (200, #"{"peerId":"mc\#(String(repeating: "1", count: 32))"}"#)
            case "turn-credentials": return (200, #"{"iceServers":[{"urls":["stun:a:1"]}],"expiresAt":4000000000000}"#)
            default: return (404, #"{"error":"not_found"}"#)
            }
        }
        if answer.0 == 0 { throw APIError("network") }
        return (Data(answer.1.utf8), HTTPURLResponse(url: request.url!, statusCode: answer.0, httpVersion: nil, headerFields: nil)!)
    }
}

/// Everything a model of 함께 needs, all stand-ins.
@MainActor final class TogetherBench {
    let server = TogetherServer(), time = ManualClock(), plans = PreviewPlanGate(), announcer = PreviewAnnouncer(), system = PreviewSystem(), sharing = PreviewSharing(), photos = PreviewPhotos(), sound = PreviewSound(), store = MemoryStore()
    let network = PreviewNetwork(isAutomatic: true), images = PreviewImageTools(), exits = PreviewTogetherExits()
    let booth = PreviewDuoBooth(), painter = PreviewDuoPainter()
    lazy var api = APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))
    lazy var rooms = RoomService(api: api, clock: time.clock)
    nonisolated let folder = FileManager.default.temporaryDirectory.appendingPathComponent("together-\(UUID().uuidString)")
    lazy var files = FileStore(root: folder)
    lazy var outbox = Outbox(files: files)
    lazy var saver = PhotoSaver(photos: photos, system: system, announcer: announcer)
    /// Names of the files that went to Photos.
    var saved: [String] { photos.added.flatMap { $0.files.map(\.name) } }
    init() { Localizer.shared.language = .ko }
    func wait(_ seconds: Double = 0) async { await time.advance(seconds) }

    func duo(network: PreviewNetwork? = nil, booth: PreviewDuoBooth? = nil, store: MemoryStore? = nil) -> DuoModel {
        DuoModel(rooms: rooms, network: network ?? self.network, plans: plans, announcer: announcer, images: images, system: system, sound: sound, booth: booth ?? self.booth, painter: painter, store: store ?? self.store, clock: time.clock)
    }
}

extension PreviewLink {
    /// A text from the other side.
    func hear(_ text: String) { deliver(.text(text)) }
    var texts: [String] { sentTexts.filter { $0 != #"{"t":"ping"}"# } }
}

/// The tests of the models run one after the other: they share the main actor and move the time by hand.
@Suite(.serialized) enum TogetherModelTests {}
