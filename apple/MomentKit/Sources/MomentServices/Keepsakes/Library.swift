import Foundation
import Observation

/// One finished photo in the gallery. Same fields as on the website.
public struct GalleryPhoto: Codable, Identifiable, Equatable, Sendable {
    public struct CapsuleTag: Codable, Equatable, Sendable { public var id: String; public var due: Day; public init(id: String, due: Day) { self.id = id; self.due = due } }
    public let id: String
    /// "local", "u:<user id>" or "ev:<event id>"
    public internal(set) var owner: String
    /// When it was kept.
    public let ts: Millis
    public let w: Int
    public let h: Int
    /// "image/jpeg" or "image/png"
    public let type: String
    public let size: Int
    public let layout: String
    public let edition: String
    /// What put it here: "save", "qr", "copy", "print", "capsule", "receive" …
    public let via: String
    public internal(set) var capsule: CapsuleTag?
    public var date: Date { Date(millis: ts) }
    var fileName: String { "gallery/\(id).\(type == "image/png" ? "png" : "jpg")" }
    var thumbName: String { "gallery/\(id)-s.jpg" }
}

public enum LibraryError: Error, Equatable {
    /// 600 photos are kept already.
    case full
    /// The device has no room left.
    case noSpace
    /// The list of photos cannot be read right now (for example before the phone was unlocked for the first time).
    case unreadable
}

/// The gallery of this device: a list (`gallery/index.json`) and two files for each photo. Nothing is uploaded.
/// Each account has its own gallery; the limit counts all of them together.
@MainActor @Observable public final class Library {
    public nonisolated static let thumbWidth = 360
    public static let local = "local"
    /// The gallery that is open now. The app changes it when someone signs in or out.
    public var owner = Library.local
    /// False when the list could not be read. Nothing is written then, so no photo is lost.
    public private(set) var isReadable = true
    /// Every photo on this device, all accounts and events, newest first.
    public private(set) var all: [GalleryPhoto] = []

    @ObservationIgnored private let files: FileStore
    @ObservationIgnored private var lastTime: Millis = 0
    @ObservationIgnored var now: () -> Date = { Date() }
    private static let index = "gallery/index.json"

    public init(files: FileStore) { self.files = files; reload() }

    public func reload() {
        guard files.exists(Self.index) else { all = []; isReadable = true; return }
        guard let data = files.read(Self.index), let list = try? JSONDecoder().decode([GalleryPhoto].self, from: data) else { isReadable = false; return }
        all = Self.sorted(list); isReadable = true
        lastTime = all.first?.ts ?? 0
    }
    private static func sorted(_ list: [GalleryPhoto]) -> [GalleryPhoto] { list.sorted { $0.ts == $1.ts ? $0.id > $1.id : $0.ts > $1.ts } }

    /// The gallery of a person: "u:<id>" with a real login, otherwise "local".
    public static func owner(of user: User?) -> String { user.map { $0.isAnonymous || $0.id.isEmpty ? local : "u:" + $0.id } ?? local }

    /// The photos of the open gallery, newest first.
    public var photos: [GalleryPhoto] { photos(of: owner) }
    public func photos(of owner: String) -> [GalleryPhoto] { all.filter { $0.owner == owner } }
    public func photo(_ id: String) -> GalleryPhoto? { all.first { $0.id == id } }

    public func url(_ photo: GalleryPhoto) -> URL { files.url(photo.fileName) }
    public func thumbnailURL(_ photo: GalleryPhoto) -> URL { files.url(photo.thumbName) }
    public func data(_ photo: GalleryPhoto) -> Data? { files.read(photo.fileName) }
    public func thumbnail(_ photo: GalleryPhoto) -> Data? { files.read(photo.thumbName) }
    /// Bytes used by all galleries of this device.
    public var bytes: Int { files.size(of: "gallery") }

    /// Keeps a photo. `thumbnail` is a JPEG of at most 360 pixels width.
    @discardableResult public func add(_ data: Data, thumbnail: Data, width: Int, height: Int, type: String = "image/jpeg", layout: String, edition: String, via: String, owner: String? = nil) throws -> GalleryPhoto {
        guard isReadable else { throw LibraryError.unreadable }
        guard all.count < AppConfig.maxGalleryPhotos else { throw LibraryError.full }
        // Two photos kept in the same millisecond still have an order.
        lastTime = max(now().millis, lastTime + 1)
        let photo = GalleryPhoto(id: KeepsakeText.newID("p_", now: Date(millis: lastTime)), owner: owner ?? self.owner, ts: lastTime, w: width, h: height, type: type, size: data.count, layout: layout, edition: edition, via: via)
        do {
            try files.write(data, photo.fileName)
            try files.write(thumbnail, photo.thumbName)
            try save([photo] + all)
        } catch {
            files.remove(photo.fileName); files.remove(photo.thumbName)
            throw LibraryError.noSpace
        }
        return photo
    }

    @discardableResult public func remove(_ ids: some Sequence<String>) throws -> Int {
        let gone = Set(ids), leaving = all.filter { gone.contains($0.id) }
        guard !leaving.isEmpty else { return 0 }
        try save(all.filter { !gone.contains($0.id) })
        for photo in leaving { files.remove(photo.fileName); files.remove(photo.thumbName) }
        return leaving.count
    }
    /// Removes every photo on this device, of all accounts and events.
    public func removeAll() throws { try remove(all.map(\.id)) }

    /// Gives the photos of one gallery to another; the files stay where they are.
    @discardableResult public func move(from: String, to: String) throws -> Int {
        let moved = photos(of: from).count
        guard from != to, moved > 0 else { return 0 }
        try save(all.map { var p = $0; if p.owner == from { p.owner = to }; return p })
        return moved
    }

    public func mark(_ id: String, capsule: GalleryPhoto.CapsuleTag?) throws {
        guard all.contains(where: { $0.id == id }) else { return }
        try save(all.map { var p = $0; if p.id == id { p.capsule = capsule }; return p })
    }

    private func save(_ list: [GalleryPhoto]) throws {
        guard isReadable else { throw LibraryError.unreadable }
        do { try files.write(JSONEncoder().encode(list), Self.index) } catch { throw LibraryError.noSpace }
        all = list
    }
}
