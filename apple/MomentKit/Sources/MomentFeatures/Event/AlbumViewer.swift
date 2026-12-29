import Foundation
import MomentServices
import Observation

/// One photo at a time, full screen, for the host's and the guest's album. The order is the one of the grid: newest first, next is older.
@MainActor @Observable public final class AlbumViewer {
    /// The photo shown, nil while closed.
    public private(set) var current: String?
    private let list: () -> [String]
    /// Place of the photo in the list, kept so that after deleting its neighbour shows.
    private var place = 0
    init(_ list: @escaping () -> [String]) { self.list = list }

    public func open(_ id: String) { if let i = list().firstIndex(of: id) { place = i; current = id } }
    /// Esc
    public func close() { current = nil }
    public var hasNext: Bool { current.flatMap { list().firstIndex(of: $0) }.map { $0 + 1 < list().count } ?? false }
    public var hasPrevious: Bool { current.flatMap { list().firstIndex(of: $0) }.map { $0 > 0 } ?? false }
    /// →, or a swipe to the left
    public func next() { move(1) }
    /// ←
    public func previous() { move(-1) }
    private func move(_ step: Int) {
        guard let current, let i = list().firstIndex(of: current), list().indices.contains(i + step) else { return }
        open(list()[i + step])
    }
    /// "3 / 24"
    public var caption: String { current.flatMap { list().firstIndex(of: $0) }.map { "\($0 + 1) / \(list().count)" } ?? "" }
    /// The photo shown was deleted: its neighbour, or closed when it was the last one.
    func deleted() { let rest = list(); if rest.isEmpty { close() } else { open(rest[min(place, rest.count - 1)]) } }
}

/// Every photo for 5 seconds, newest first, again and again. A photo that arrives meanwhile is shown next, then it goes on where it was.
@MainActor @Observable public final class AlbumSlideshow {
    /// The photo shown, nil while closed. The view fades for 0.45 s, or not at all with reduced motion.
    public private(set) var current: String?
    public private(set) var position = 0
    public private(set) var total = 0
    private let list: () -> [String], system: any SystemDevice, sleep: EventSleep
    private var known = Set<String>()
    /// Where the usual order is.
    private var regular: String?
    private var place = 0
    private var running: Task<Void, Never>?
    init(_ list: @escaping () -> [String], system: any SystemDevice, sleep: @escaping EventSleep) { self.list = list; self.system = system; self.sleep = sleep }

    public func start() {
        guard current == nil, let first = list().first else { return }
        known = Set(list()); regular = first; place = 0
        show(first); system.keepAwake(true, reason: "slideshow")
        running = Task { [weak self, sleep] in
            while !Task.isCancelled {
                await sleep(5)
                guard !Task.isCancelled, let self else { return }
                advance()
            }
        }
    }
    func advance() {
        let ids = list()
        guard !ids.isEmpty else { return stop() }
        if let new = ids.last(where: { !known.contains($0) }) { known.insert(new); return show(new) }
        // When the photo it was at is deleted, it goes on at the same place.
        let next = regular.flatMap { ids.firstIndex(of: $0) }.map { ($0 + 1) % ids.count } ?? min(place, ids.count - 1)
        place = next; regular = ids[next]
        show(regular!)
    }
    private func show(_ id: String) { current = id; total = list().count; position = (list().firstIndex(of: id) ?? 0) + 1 }
    /// 닫기 or Esc
    public func stop() { running?.cancel(); running = nil; current = nil; system.keepAwake(false, reason: "slideshow") }
}

/// Files that are offered to the person: written to a folder of their own and deleted afterwards.
enum AlbumFiles {
    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("album-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    struct Entry: Sendable {
        var name: String; var file: URL; var date: Date
        var type: String { name.hasSuffix(".png") ? "image/png" : name.hasSuffix(".webp") ? "image/webp" : "image/jpeg" }
    }
    /// Writes a ZIP into a folder of its own. Photos that cannot be read are left out; `count` is what is inside.
    struct Zip: Sendable {
        var file: URL; var count: Int
        var outgoing: OutgoingFile { OutgoingFile(name: file.lastPathComponent, type: "application/zip", url: file) }
    }
    static func zip(_ entries: [Entry], named name: @escaping @Sendable (_ count: Int) -> String) async throws -> Zip {
        try await Task.detached {
            let folder = try folder(), part = folder.appendingPathComponent("part.zip")
            do {
                let zip = try ZipWriter(part)
                var count = 0
                for entry in entries {
                    guard let data = try? Data(contentsOf: entry.file) else { continue }
                    try zip.add(entry.name, data, date: entry.date); count += 1
                }
                try zip.finish()
                guard count > 0 else { throw CocoaError(.fileReadNoSuchFile) }
                let file = folder.appendingPathComponent(name(count))
                try FileManager.default.moveItem(at: part, to: file)
                return Zip(file: file, count: count)
            } catch { try? FileManager.default.removeItem(at: folder); throw error }
        }.value
    }
    /// The files under names people understand (hard links, no second copy on disk).
    static func named(_ entries: [Entry]) throws -> (folder: URL, files: [OutgoingFile]) {
        let folder = try folder()
        return (folder, try entries.map { entry in
            let file = folder.appendingPathComponent(entry.name)
            do { try FileManager.default.linkItem(at: entry.file, to: file) } catch { try FileManager.default.copyItem(at: entry.file, to: file) }
            return OutgoingFile(name: entry.name, type: entry.type, url: file)
        })
    }
}
