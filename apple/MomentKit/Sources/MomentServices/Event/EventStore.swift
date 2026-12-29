import Foundation
import MomentEngine
import Observation

/// 행사 모드 as it is kept on the device.
public struct EventMode: Codable, Equatable, Sendable {
    public static let idleChoices = [30, 60, 120]
    public var on = false
    /// Seconds without a touch until the app goes back to the start.
    public var idle = 60
    /// Every guest starts from `cfg`.
    public var lock = false
    public var edition = "basic"
    public var cfg: FrameConfig?
    /// The printer the host picked, so that guests print without a dialog. Stays when the mode is turned off.
    public var printer: String?
    public init() {}
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        on = (try? c.decode(Bool.self, forKey: .on)) ?? false
        idle = (try? c.decode(Int.self, forKey: .idle)).flatMap { Self.idleChoices.contains($0) ? $0 : nil } ?? 60
        lock = (try? c.decode(Bool.self, forKey: .lock)) ?? false
        edition = (try? c.decode(String.self, forKey: .edition)) ?? "basic"
        cfg = try? c.decode(FrameConfig.self, forKey: .cfg)
        printer = try? c.decode(String.self, forKey: .printer)
    }
}

/// One event: what its frame says, and where its photos go. The keys are the website's; a wrong value falls back to a sensible one.
public struct EventRecord: Codable, Equatable, Identifiable, Sendable {
    public struct OnlineAlbum: Codable, Equatable, Sendable {
        public var id: String
        /// ms since 1970
        public var expiresAt: Double
        public var viewUrl: String
        public init(id: String, expiresAt: Double, viewUrl: String) { self.id = id; self.expiresAt = expiresAt; self.viewUrl = viewUrl }
        public func isOver(at now: Date) -> Bool { expiresAt > 0 && expiresAt < now.timeIntervalSince1970 * 1000 }
    }
    public private(set) var id: String
    public private(set) var type: EventKind
    public private(set) var name: String
    public private(set) var date: String
    public private(set) var phrase: String
    public private(set) var hashtag: String
    public private(set) var monogram: String
    public private(set) var bg: String
    public private(set) var accent: String
    /// The frame in 내 프레임.
    public private(set) var frameId: String
    public private(set) var createdAt: Double
    /// Finished strips on this device go into this event's album. True for one event at most.
    public internal(set) var collect = false
    public var album: OnlineAlbum?
    /// Photo on this device → photo on the server.
    public var uploaded: [String: String] = [:]
    public var autoUpload = true
    /// Photos on the server that are deleted here and still have to go there.
    public var toDelete: [String] = []
    /// The last day ("2026-12-26") the host was asked whether the event is over.
    public var askedOver = ""

    public init(_ spec: EventSpec, frameID: String, id: String? = nil, createdAt: Date = Date()) {
        self.id = id ?? EventText.newID()
        type = spec.kind
        let clean = EventText.clean(spec.name, 22)
        name = clean.isEmpty ? spec.kind.korean : clean
        date = EventText.date(spec.date); phrase = EventText.clean(spec.phrase, 28); hashtag = EventText.hashtag(spec.hashtag); monogram = EventText.clean(spec.monogram, 7)
        bg = EventText.hex(spec.background, or: spec.kind.colors.background); accent = EventText.hex(spec.accent, or: spec.kind.colors.accent)
        frameId = frameID; self.createdAt = (createdAt.timeIntervalSince1970 * 1000).rounded()
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func text(_ key: CodingKeys) -> String { (try? c.decode(String.self, forKey: key)) ?? "" }
        let id = text(.id)
        guard id.wholeMatch(of: #/[a-z0-9]{4,24}/#) != nil else { throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "event id") }
        var spec = EventSpec(kind: EventKind(rawValue: text(.type)) ?? .other, name: text(.name))
        spec.date = text(.date); spec.phrase = text(.phrase); spec.hashtag = text(.hashtag); spec.monogram = text(.monogram)
        spec.background = text(.bg); spec.accent = text(.accent)
        self.init(spec, frameID: String(text(.frameId).prefix(40)), id: id)
        if let made = try? c.decode(Double.self, forKey: .createdAt), made > 0 { createdAt = made }
        collect = (try? c.decode(Bool.self, forKey: .collect)) ?? false
        autoUpload = (try? c.decode(Bool.self, forKey: .autoUpload)) ?? true
        if var album = try? c.decode(OnlineAlbum.self, forKey: .album), OnlineAlbumService.isAlbumID(album.id) {
            if !album.viewUrl.hasPrefix("https://") { album.viewUrl = "" }
            self.album = album
        }
        uploaded = ((try? c.decode([String: String].self, forKey: .uploaded)) ?? [:]).filter { OnlineAlbumService.isPhotoID($0.value) }
        toDelete = ((try? c.decode([String].self, forKey: .toDelete)) ?? []).filter(OnlineAlbumService.isPhotoID)
        askedOver = text(.askedOver)
    }
}

/// One photo of an event album. Its files are "events/<event>/<id>.jpg" and "events/<event>/<id>-small.jpg".
public struct EventPhoto: Codable, Equatable, Identifiable, Sendable {
    public enum Source: String, Codable, Sendable { case event, guest }
    public var id: String
    /// ms since 1970
    public var ts: Double
    public var w: Int
    public var h: Int
    /// "image/jpeg" or "image/png"
    public var type: String
    public var layout: String
    public var edition: String
    public var via: Source
    public var date: Date { Date(timeIntervalSince1970: ts / 1000) }
    public var fileExtension: String { type == "image/png" ? "png" : "jpg" }
}

/// Everything about events that stays on this device: 행사 모드, the events and their albums. One instance for the whole app, so that
/// the album, the collector and the uploader always see the same photos.
@MainActor @Observable public final class EventStore {
    public static let maxEvents = 20
    public enum PinAnswer: Equatable, Sendable { case right, wrong, locked }

    public private(set) var mode: EventMode
    /// Newest first.
    public private(set) var events: [EventRecord]
    private var albums: [String: [EventPhoto]] = [:]
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let secrets: any SecretStore
    @ObservationIgnored private let files: FileStore
    @ObservationIgnored private let now: () -> Date
    private static let modeKey = "momentcut:event", eventsKey = "momentcut:eventkit", pinKey = "momentcut:event-pin", backgroundFile = "event-mode/background.jpg"

    public init(store: any KeyValueStore, secrets: any SecretStore, files: FileStore, now: @escaping () -> Date = Date.init) {
        self.store = store; self.secrets = secrets; self.files = files; self.now = now
        mode = store.value(EventMode.self, Self.modeKey) ?? EventMode()
        events = Array((store.value(SavedEvents.self, Self.eventsKey)?.events ?? []).prefix(Self.maxEvents))
        var seen = false
        for i in events.indices where events[i].collect { events[i].collect = !seen; seen = true }
        for event in events { albums[event.id] = files.read(Self.index(event.id)).flatMap { try? JSONDecoder().decode([EventPhoto].self, from: $0) } ?? [] }
        if mode.on, pin == nil { mode.on = false }
    }

    // MARK: 행사 모드

    /// The PIN is in the Keychain. The hash only keeps it from being read by accident: four digits can always be tried out.
    private struct Pin: Codable { var hash: String; var wrong = 0; var lockedUntil = Date.distantPast }
    private var pin: Pin? {
        get { secrets.secret(Self.pinKey).flatMap { try? JSONDecoder().decode(Pin.self, from: $0) } }
        set { secrets.setSecret(newValue.flatMap { try? JSONEncoder().encode($0) }, for: Self.pinKey) }
    }
    /// The website's FNV-1a form of the hash.
    nonisolated static func hash(_ pin: String) -> String {
        "fnv:" + String("momentcut-event:\(pin)".utf16.reduce(UInt32(0x811c9dc5)) { ($0 ^ UInt32($1)) &* 16777619 }, radix: 16)
    }
    public nonisolated static func isPin(_ text: String) -> Bool { text.wholeMatch(of: #/[0-9]{4}/#) != nil }

    /// Turns the mode on. `cfg` and `background` (the person's own background photo, JPEG) are given when the frame is locked.
    public func turnOn(pin: String, idle: Int, edition: String, cfg: FrameConfig?, background: Data? = nil) {
        self.pin = Pin(hash: Self.hash(pin))
        mode.on = true; mode.idle = EventMode.idleChoices.contains(idle) ? idle : 60; mode.lock = cfg != nil; mode.edition = edition; mode.cfg = cfg
        files.remove(Self.backgroundFile)
        if let background { try? files.write(background, Self.backgroundFile) }
        store.store(mode, Self.modeKey)
    }
    /// Turns the mode off. Idle time, frame choice and printer are kept for the next time.
    public func turnOff() {
        pin = nil
        mode.on = false; mode.edition = "basic"; mode.cfg = nil
        files.remove(Self.backgroundFile)
        store.store(mode, Self.modeKey)
    }
    /// The locked frame's own background photo.
    public var lockedBackground: Data? { files.read(Self.backgroundFile) }
    public func usePrinter(_ id: String?) { mode.printer = id; store.store(mode, Self.modeKey) }

    /// Compares the PIN. The fifth wrong one in a row locks for 30 seconds; the count survives a restart, so closing the app does not help.
    public func check(pin typed: String) -> PinAnswer {
        guard var saved = pin else { return .wrong }
        let wait = saved.lockedUntil.timeIntervalSince(now())
        // More than 30 seconds means the clock was set back.
        if wait > 0, wait <= 30 { return .locked }
        defer { pin = saved }
        saved.lockedUntil = .distantPast
        if Self.hash(typed) == saved.hash { saved.wrong = 0; return .right }
        saved.wrong += 1
        guard saved.wrong >= 5 else { return .wrong }
        saved.wrong = 0; saved.lockedUntil = now().addingTimeInterval(30)
        return .locked
    }

    // MARK: events

    /// Reads a list even when single events in it are broken.
    private struct SavedEvents: Codable {
        var events: [EventRecord]
        init(_ events: [EventRecord]) { self.events = events }
        struct Maybe: Decodable { var event: EventRecord?; init(from decoder: Decoder) throws { event = try? EventRecord(from: decoder) } }
        init(from decoder: Decoder) throws { events = try decoder.container(keyedBy: CodingKeys.self).decode([Maybe].self, forKey: .events).compactMap(\.event) }
    }
    private func saveEvents() { store.store(SavedEvents(events), Self.eventsKey) }

    public func event(_ id: String) -> EventRecord? { events.first { $0.id == id } }
    /// The event whose album gets the finished strips.
    public var collecting: EventRecord? { events.first(where: \.collect) }

    /// Adds an event at the top. The caller has made room (`maxEvents`).
    public func add(_ event: EventRecord) { events.insert(event, at: 0); albums[event.id] = []; saveEvents() }
    public func update(_ id: String, _ change: (inout EventRecord) -> Void) {
        guard let i = events.firstIndex(where: { $0.id == id }) else { return }
        change(&events[i]); saveEvents()
    }
    /// Only one event collects at a time: starting one stops the other.
    public func setCollecting(_ id: String, _ on: Bool) {
        for i in events.indices { events[i].collect = events[i].id == id ? on : on ? false : events[i].collect }
        saveEvents()
    }
    /// Removes the event and its photos from this device.
    public func remove(_ id: String) {
        events.removeAll { $0.id == id }; albums[id] = nil
        files.remove("events/" + id); saveEvents()
    }
    /// Forgets all online albums. Call it after the account was deleted: the server has removed them.
    public func forgetOnlineAlbums() {
        for i in events.indices { events[i].album = nil; events[i].uploaded = [:]; events[i].toDelete = [] }
        saveEvents()
    }

    // MARK: photos

    /// Newest first.
    public func photos(_ event: String) -> [EventPhoto] { albums[event] ?? [] }
    public func url(_ photo: EventPhoto, of event: String) -> URL { files.url("events/\(event)/\(photo.id).\(photo.fileExtension)") }
    public func thumbnailURL(_ photo: EventPhoto, of event: String) -> URL { files.url("events/\(event)/\(photo.id)-small.jpg") }
    private static func index(_ event: String) -> String { "events/\(event)/photos.json" }

    /// Puts a photo into the album. nil when the event was deleted meanwhile; throws when the device is full.
    @discardableResult
    public func addPhoto(_ data: Data, thumbnail: Data?, width: Int, height: Int, layout: String = "", edition: String, via: EventPhoto.Source, to event: String) async throws -> EventPhoto? {
        let photo = EventPhoto(id: "p_" + EventText.newID(), ts: (now().timeIntervalSince1970 * 1000).rounded(), w: width, h: height,
                               type: data.starts(with: [0x89, 0x50, 0x4e, 0x47]) ? "image/png" : "image/jpeg", layout: layout, edition: edition, via: via)
        let big = "events/\(event)/\(photo.id).\(photo.fileExtension)", small = "events/\(event)/\(photo.id)-small.jpg", files = files
        do {
            try await Task.detached { try files.write(data, big); if let thumbnail { try files.write(thumbnail, small) } }.value
            guard self.event(event) != nil else { files.remove("events/" + event); return nil }
            let list = [photo] + photos(event)
            try files.write(JSONEncoder().encode(list), Self.index(event))
            albums[event] = list
        } catch {
            files.remove(big); files.remove(small)
            throw error
        }
        return photo
    }
    /// Deletes a photo here and, when it is online, remembers to delete it there too.
    public func removePhoto(_ id: String, of event: String) {
        guard let photo = photos(event).first(where: { $0.id == id }) else { return }
        for name in ["\(id).\(photo.fileExtension)", "\(id)-small.jpg"] { files.remove("events/\(event)/\(name)") }
        albums[event]?.removeAll { $0.id == id }
        try? files.write(JSONEncoder().encode(photos(event)), Self.index(event))
        if let online = self.event(event)?.uploaded[id] { update(event) { $0.uploaded[id] = nil; $0.toDelete.append(online) } }
    }
}
