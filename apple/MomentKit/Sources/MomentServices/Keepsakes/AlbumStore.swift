import Foundation
import Observation

/// An album of 우리 앨범.
public struct Album: Codable, Identifiable, Equatable, Sendable {
    public static let covers = ["📚", "💛", "👨‍👩‍👧", "💑", "🫶", "🎄", "🧧", "🎓", "⛪", "✈️"]
    public static let nameLength = 20
    public let id: String
    public internal(set) var name: String
    /// The picture on the cover: one of `covers`.
    public internal(set) var emoji: String
    /// The gallery it belongs to, see `GalleryPhoto.owner`.
    public internal(set) var owner: String
    public let created: Millis
}

/// The albums of this device: a name, a cover and the list of their gallery photos. A photo can be in several albums.
@MainActor @Observable public final class AlbumStore {
    /// Format of the website: {"groups": […], "tags": {"<photo>": ["<album>", …]}}
    private struct Saved: Codable, Equatable { var groups: [Album] = []; var tags: [String: [String]] = [:] }
    private static let key = "momentcut:ouralbum:v1"
    private var saved: Saved
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let library: Library

    public init(store: any KeyValueStore, library: Library) {
        self.store = store; self.library = library
        saved = store.value(Saved.self, Self.key) ?? Saved()
    }

    /// The albums of the open gallery, oldest first.
    public var albums: [Album] { saved.groups.filter { $0.owner == library.owner } }
    public func album(_ id: String) -> Album? { saved.groups.first { $0.id == id } }
    /// The photos of an album, oldest first. A photo that was deleted from the gallery is no longer in it.
    public func photos(in album: String) -> [GalleryPhoto] { library.photos.reversed().filter { contains($0.id, in: album) } }
    public func contains(_ photo: String, in album: String) -> Bool { saved.tags[photo]?.contains(album) == true }

    @discardableResult public func create(name: String, cover: String, photos: Set<String> = []) -> Album {
        let album = Album(id: KeepsakeText.newID("ga_", letters: 5), name: KeepsakeText.clean(name, max: Album.nameLength), emoji: Self.cover(cover), owner: library.owner, created: Date().millis)
        change { $0.groups.append(album) }
        set(photos, in: album.id)
        return album
    }
    public func change(_ id: String, name: String, cover: String, photos: Set<String>) {
        change { s in
            guard let i = s.groups.firstIndex(where: { $0.id == id }) else { return }
            s.groups[i].name = KeepsakeText.clean(name, max: Album.nameLength); s.groups[i].emoji = Self.cover(cover)
        }
        set(photos, in: id)
    }
    public func delete(_ id: String) {
        change { s in s.groups.removeAll { $0.id == id }; for photo in s.tags.keys { Self.tag(&s, photo, id, false) } }
    }
    public func put(_ photo: String, in album: String, _ on: Bool) {
        guard self.album(album) != nil else { return }
        change { Self.tag(&$0, photo, album, on) }
    }
    /// Moves the albums together with the photos of a gallery (`Library.move`); otherwise they would stay behind empty.
    public func move(from: String, to: String) { change { s in for i in s.groups.indices where s.groups[i].owner == from { s.groups[i].owner = to } } }

    /// Forgets photos that are no longer on this device. Never after a failed read: the photos would only seem to be gone.
    public func forgetDeletedPhotos() {
        guard library.isReadable else { return }
        let known = Set(library.all.map(\.id))
        if saved.tags.keys.contains(where: { !known.contains($0) }) { change { $0.tags = $0.tags.filter { known.contains($0.key) } } }
    }

    /// Says exactly which photos of the open gallery are in the album.
    private func set(_ photos: Set<String>, in album: String) {
        let mine = library.photos.map(\.id)
        change { s in for photo in mine { Self.tag(&s, photo, album, photos.contains(photo)) } }
    }
    private static func tag(_ s: inout Saved, _ photo: String, _ album: String, _ on: Bool) {
        var list = (s.tags[photo] ?? []).filter { $0 != album }
        if on { list.append(album) }
        s.tags[photo] = list.isEmpty ? nil : list
    }
    private static func cover(_ emoji: String) -> String { Album.covers.contains(emoji) ? emoji : Album.covers[0] }
    private func change(_ body: (inout Saved) -> Void) {
        var next = saved
        body(&next)
        if next != saved { saved = next; store.store(next, Self.key) }
    }
}
