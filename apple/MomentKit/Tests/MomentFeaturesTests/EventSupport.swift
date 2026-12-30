import Foundation
import MomentEngine
@testable import MomentFeatures
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

let eventAlbumID = "AbCdEfGhIjKlMnOpQrSt_-"
let eventJPEG = Data([0xff, 0xd8, 0xff, 0xe0])

/// The album server in memory.
final class EventServer: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var log: [(path: String, body: Data)] = [], fails: [(part: String, status: Int, json: String, times: Int)] = []
    private var made = 0
    var photos = ["0123456789abcdef", "fedcba9876543210"]
    var calls: [String] { lock.withLock { log.map(\.path).filter { !$0.contains("accounts") } } }
    func count(_ part: String) -> Int { calls.filter { $0.contains(part) }.count }
    func body(_ part: String) -> [String: String]? { lock.withLock { log.last { $0.path.contains(part) } }.flatMap { try? JSONDecoder().decode([String: String].self, from: $0.body) } }
    /// Answers with an error, `times` times.
    func fail(_ part: String, _ status: Int, _ json: String = "{}", times: Int = 1000) { lock.withLock { fails.append((part, status, json, times)) } }
    func heal() { lock.withLock { fails = [] } }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let path = request.url!.path + (request.url!.query.map { "?" + $0 } ?? "")
        let (status, text): (Int, String) = lock.withLock {
            log.append((path, request.httpBody ?? Data()))
            if let i = fails.firstIndex(where: { path.contains($0.part) && $0.times > 0 }) { fails[i].times -= 1; return (fails[i].status, fails[i].json) }
            if path.contains("accounts:signUp") { return (200, #"{"idToken":"T","refreshToken":"R","expiresIn":"3600","localId":"u"}"#) }
            if path.contains("album-create") { return (200, #"{"albumId":"\#(eventAlbumID)","expiresAt":\#(Int(Date().timeIntervalSince1970 + 86400 * 90) * 1000),"viewUrl":null,"maxPhotos":300}"#) }
            if path.contains("album-upload") { made += 1; return (200, #"{"photoId":"\#(String(format: "photo%011d", made))"}"#) }
            if path.contains("album-delete") { return (200, #"{"ok":true}"#) }
            let album = #"{"id":"\#(eventAlbumID)","title":"우리 파티","eventType":"birthday","date":"2026-12-25","phrase":"문구","count":2,"createdAt":1,"expiresAt":1806300000000}"#
            if path.contains("album-mine") { return (200, #"{"albums":[\#(album)]}"#) }
            if path.contains("album-view") { return (200, #"{"album":\#(album),"photos":[\#(photos.map { #"{"id":"\#($0)","w":1,"h":2,"ts":1000}"# }.joined(separator: ","))],"owner":false}"#) }
            return (200, "picture")
        }
        if status == 0 { throw APIError("network") }
        return (Data(text.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}

/// Time that only moves when a test says so. `sleep` waits for `pass`.
final class EventClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time = Date(), sleepers: [(until: Date, go: CheckedContinuation<Void, Never>)] = []
    var now: Date { lock.withLock { time } }
    var waiting: Int { lock.withLock { sleepers.count } }
    var sleep: EventSleep {
        { seconds in await withCheckedContinuation { go in self.lock.withLock { self.sleepers.append((self.time.addingTimeInterval(seconds), go)) } } }
    }
    @MainActor func pass(_ seconds: Double) async {
        await eventSettle()
        let due = lock.withLock { () -> [CheckedContinuation<Void, Never>] in
            time += seconds
            let due = sleepers.filter { $0.until <= time }.map(\.go)
            sleepers.removeAll { $0.until <= time }
            return due
        }
        due.forEach { $0.resume() }
        await eventSettle()
    }
}
/// Lets waiting tasks go on.
@MainActor func eventSettle() async { for _ in 0..<20 { await Task.yield(); try? await Task.sleep(for: .milliseconds(1)) } }

/// Everything the event models need, on one clock.
@MainActor final class EventWorld {
    let clock = EventClock(), server = EventServer(), values = MemoryStore(), secrets = MemoryStore()
    let files = FileStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("event-\(UUID())"))
    let say = PreviewAnnouncer(), plans = PreviewPlanGate(), kiosk = PreviewKiosk(), system = PreviewSystem(), sharing = PreviewSharing(), photos = PreviewPhotos(), printer = PreviewPrinter(), stage = PreviewEventStage(), shelf = PreviewFrameShelf(), tools = PreviewImageTools()
    var signedIn = true, loginWorks = true
    let store: EventStore, service: OnlineAlbumService, uploader: EventUploader, collector: EventCollector, recovery: RecoveryModel
    private(set) var mode: EventModeModel!
    lazy var saver = PhotoSaver(photos: photos, system: system, announcer: say)
    /// The file that was offered last.
    var offered: (name: String, data: Data)? { sharing.shared.last?.files.first.map { ($0.name, sharing.contents[0]) } }
    init() {
        let clock = clock
        store = EventStore(store: values, secrets: secrets, files: files, now: { clock.now })
        service = OnlineAlbumService(api: APIClient(transport: server, session: AuthSession(transport: server, secrets: secrets)))
        var signed: () -> Bool = { true }
        uploader = EventUploader(store: store, service: service, tools: tools, announcer: say, isSignedIn: { signed() }, sleep: clock.sleep)
        collector = EventCollector(store: store, uploader: uploader, tools: tools, announcer: say, now: { clock.now }, sleep: clock.sleep)
        recovery = RecoveryModel(files: files, events: store, tools: tools, announcer: say, now: { clock.now }, sleep: clock.sleep)
        signed = { [unowned self] in signedIn }
        mode = EventModeModel(store: store, plans: plans, announcer: say, kiosk: kiosk, system: system, stage: stage, collector: collector, recovery: recovery,
                              isSignedIn: { [unowned self] in signedIn }, signIn: { [unowned self] in signedIn = loginWorks; return loginWorks }, now: { clock.now })
    }
    func addEvent(_ name: String = "파티", date: String = "", collect: Bool = true) -> String {
        var spec = EventSpec(kind: .birthday, name: name)
        spec.date = date
        let event = EventRecord(spec, frameID: "f", createdAt: clock.now)
        store.add(event)
        if collect { store.setCollecting(event.id, true) }
        return event.id
    }
    @discardableResult func addPhotos(_ count: Int, to event: String, _ data: Data = eventJPEG) async throws -> [EventPhoto] {
        var all: [EventPhoto] = []
        for _ in 0..<count { all.append(try await store.addPhoto(data, thumbnail: nil, width: 1200, height: 3600, edition: "basic", via: .event, to: event)!) }
        return all
    }
    func album(_ event: String) -> EventAlbumModel { EventAlbumModel(event: event, store: store, uploader: uploader, collector: collector, announcer: say, sharing: sharing, system: system, sleep: clock.sleep) }
    func online(_ event: String) -> OnlineAlbumModel {
        OnlineAlbumModel(event: event, store: store, service: service, uploader: uploader, plans: plans, announcer: say, system: system, isSignedIn: { self.signedIn },
                         signIn: { self.signedIn = self.loginWorks; return self.loginWorks }, now: { self.clock.now })
    }
    func kit() -> EventKitModel {
        let drawing = EventDrawing(overlay: { StubImage("\($0.kind)-\($1)", 1, 1) }, preview: { spec, cfg, _ in StubImage("\(spec.name)-\(cfg.layout)", 1, 1) })
        return EventKitModel(store: store, service: service, shelf: shelf, drawing: drawing, tools: tools, plans: plans, announcer: say, stage: stage, mode: mode, isSignedIn: { self.signedIn })
    }
    func turnOn(lock: Bool = false, idle: Int = 30) async {
        await mode.open(lock: lock)
        mode.setup!.pin = "1234"; mode.setup!.again = "1234"; mode.setup!.idle = idle
        mode.turnOn()
    }
}
