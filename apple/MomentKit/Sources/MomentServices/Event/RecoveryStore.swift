import Foundation
import MomentEngine

/// An unfinished shoot on disk, so that nothing is lost when the app is closed: "recovery/shot-0.jpg" … and "recovery/session.json".
/// Not kept: drawings, retouching and clips.
public struct RecoveryStore: Sendable {
    public struct Session: Codable, Equatable, Sendable {
        public var edition: String
        public var cfg: FrameConfig
        /// Indexes of the chosen shots, in order.
        public var selected: [Int]
        public var stickers: [Sticker]
        /// ms since 1970
        public var ts: Double
        public init(edition: String, cfg: FrameConfig, selected: [Int], stickers: [Sticker], ts: Double = 0) {
            self.edition = edition; self.cfg = cfg; self.selected = selected; self.stickers = stickers; self.ts = ts
        }
    }
    /// Older shoots are not offered any more.
    public static let maxAge: TimeInterval = 3 * 3600
    private let files: FileStore
    private static let session = "recovery/session.json"
    public init(files: FileStore) { self.files = files }

    public func save(shot index: Int, _ jpeg: Data) throws { try files.write(jpeg, "recovery/shot-\(index).jpg") }
    public func save(_ session: Session) throws { try files.write(JSONEncoder().encode(session), Self.session) }
    /// The person's own background photo (JPEG); the website loses it here.
    public func save(background: Data?) throws { if let background { try files.write(background, "recovery/background.jpg") } else { files.remove("recovery/background.jpg") } }
    public var background: Data? { files.read("recovery/background.jpg") }
    public func clear() { files.remove("recovery") }

    /// The session, and how many shots it has from the first one up to a gap.
    public func load() -> (session: Session, count: Int)? {
        guard let session = files.read(Self.session).flatMap({ try? JSONDecoder().decode(Session.self, from: $0) }) else { return nil }
        return (session, (0...).first { !files.exists("recovery/shot-\($0).jpg") }!)
    }
    public func shot(_ index: Int) -> Data? { files.read("recovery/shot-\(index).jpg") }
}
