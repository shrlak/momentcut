import Foundation
import MomentEngine
import Observation

/// A frame in 내 프레임.
public struct SavedFrame: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var name: String
    /// Milliseconds since 1970, as on the website.
    public var at: Double
    public var cfg: FrameConfig
    public init(id: String = FrameStore.newID(), name: String, at: Date = Date(), cfg: FrameConfig) {
        self.id = id; self.at = (at.timeIntervalSince1970 * 1000).rounded(); self.cfg = cfg
        let clean = name.trimmed.limited(30)
        self.name = clean.isEmpty ? L("내 프레임") : clean
    }
}

/// The one unfinished edit of the frame studio. It survives a restart, its undo steps do not.
public struct FrameDraft: Codable, Equatable, Sendable {
    /// The saved frame being changed, nil for a new one.
    public var id: String?
    public var name: String
    public var cfg: FrameConfig
    /// The frame as it was when it was opened, to see whether something changed.
    public var base: FrameConfig?
    public var baseName = ""
    /// Pictures added during the edit; they are deleted when no frame ends up using them.
    public var pictures: [String] = []
    public init(id: String? = nil, name: String, cfg: FrameConfig, base: FrameConfig? = nil, baseName: String = "", pictures: [String] = []) {
        self.id = id; self.name = name; self.cfg = cfg; self.base = base; self.baseName = baseName; self.pictures = pictures
    }
}

public enum FrameStoreError: Error { case noSpace, failed }

/// 내 프레임 on this device: the frames (newest first), their pictures, the unfinished edit, and which frames used a bought place.
/// Nothing of it goes to the server.
@MainActor @Observable public final class FrameStore {
    public static let limit = AppConfig.maxSavedFrames
    public private(set) var frames: [SavedFrame]
    public private(set) var draft: FrameDraft?
    /// Ids of frames that used a bought place. Deleting such a frame gives its place back.
    private var paidIDs: [String]
    /// Pictures the frames for the next shoot use (one frame per edition); the app sets it.
    @ObservationIgnored public var picturesInUse: () -> Set<String> = { [] }

    @ObservationIgnored private let files: FileStore
    @ObservationIgnored private let values: any KeyValueStore
    nonisolated private static let pictures = "frames/pictures/"
    private static let list = "frames/frames.json", draftFile = "frames/draft.json", paidKey = "momentcut:frames:paid:v1"

    public init(files: FileStore, values: any KeyValueStore) {
        self.files = files; self.values = values
        frames = files.read(Self.list).flatMap { try? JSONDecoder().decode([SavedFrame].self, from: $0) } ?? []
        draft = files.read(Self.draftFile).flatMap { try? JSONDecoder().decode(FrameDraft.self, from: $0) }
        paidIDs = values.value([String].self, Self.paidKey) ?? []
    }

    /// The website's kind of id: time and five random characters, a–z and 0–9.
    public nonisolated static func newID() -> String {
        String(Int(Date().timeIntervalSince1970 * 1000), radix: 36) + String((0..<5).map { _ in "0123456789abcdefghijklmnopqrstuvwxyz".randomElement()! })
    }

    public func frame(_ id: String) -> SavedFrame? { frames.first { $0.id == id } }
    public var isFull: Bool { frames.count >= Self.limit }

    // MARK: changing the list

    /// Puts a frame at the top. When the list is full the oldest frame goes; ask before.
    public func add(_ frame: SavedFrame) throws {
        let gone = frames.dropFirst(Self.limit - 1)
        try save([frame] + frames.prefix(Self.limit - 1))
        dropPictures(gone.flatMap(\.cfg.pictureIDs))
    }
    /// Overwrites a saved frame and keeps its place in the list.
    public func update(_ frame: SavedFrame) throws {
        guard let i = frames.firstIndex(where: { $0.id == frame.id }) else { throw FrameStoreError.failed }
        let old = frames[i].cfg.pictureIDs
        var list = frames
        list[i] = frame
        try save(list)
        dropPictures(old)
    }
    /// A copy right behind the original, named "이름 (2)". Pictures are shared, not copied.
    public func duplicate(_ id: String) throws -> SavedFrame {
        guard !isFull, let i = frames.firstIndex(where: { $0.id == id }) else { throw FrameStoreError.failed }
        let base = frames[i].name.replacing(#/ \(\d+\)$/#, with: "").limited(25)
        var n = 2
        while frames.contains(where: { $0.name == "\(base) (\(n))" }) { n += 1 }
        let copy = SavedFrame(name: "\(base) (\(n))", cfg: frames[i].cfg)
        var list = frames
        list.insert(copy, at: i + 1)
        try save(list)
        return copy
    }
    public func delete(_ ids: Set<String>) throws {
        let gone = frames.filter { ids.contains($0.id) }
        try save(frames.filter { !ids.contains($0.id) })
        dropPictures(gone.flatMap(\.cfg.pictureIDs))
    }
    private func save(_ list: [SavedFrame]) throws {
        try write(list, Self.list)
        frames = list
    }
    private func write(_ value: some Encodable, _ name: String) throws { try write(Data(value.jsonText().utf8), name) }
    private func write(_ data: Data, _ name: String) throws {
        do { try files.write(data, name) } catch {
            let cause = (error as NSError).userInfo[NSUnderlyingErrorKey] as? NSError
            throw (error as? CocoaError)?.code == .fileWriteOutOfSpace || cause?.code == Int(ENOSPC) ? FrameStoreError.noSpace : .failed
        }
    }

    // MARK: the unfinished edit

    /// Keeps the edit; `nil` forgets it and the pictures only it used.
    public func saveDraft(_ new: FrameDraft?) {
        let old = draft
        draft = new
        if let new { try? write(new, Self.draftFile) } else { files.remove(Self.draftFile) }
        if let old { dropPictures(old.pictures + old.cfg.pictureIDs) }
    }

    // MARK: pictures

    /// Stores a frame picture and returns its id for `cfg.overlay`.
    public func addPicture(_ picture: PictureURL) throws -> String {
        let id = "ov_" + Self.newID()
        try write(picture.bytes, Self.pictures + id)
        return id
    }
    /// The bytes of a picture, from any thread.
    nonisolated public static func picture(_ id: String, in files: FileStore) -> Data? { isOverlayID(id) ? files.read(pictures + id) : nil }
    public func picture(_ id: String) -> PictureURL? { files.read(Self.pictures + id).flatMap(PictureURL.init(bytes:)) }
    /// Deletes those of the pictures that nothing uses any more.
    public func dropPictures(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        let used = picturesInUse().union(frames.flatMap(\.cfg.pictureIDs)).union(draft.map { $0.cfg.pictureIDs + $0.pictures } ?? [])
        for id in Set(ids).subtracting(used) { files.remove(Self.pictures + id) }
    }
    /// Bytes on this device, for 설정 › 저장 공간.
    public var size: Int { files.size(of: "frames") }

    // MARK: bought places

    /// Frames that take a bought place now.
    public var paidFrames: [SavedFrame] { frames.filter { paidIDs.contains($0.id) } }
    /// Marks a saved frame as one that used a bought place.
    public func claimPlace(_ id: String) {
        paidIDs = paidFrames.map(\.id).filter { $0 != id } + [id]
        values.store(paidIDs, Self.paidKey)
    }
}
