import Foundation
import MomentEngine
import MomentServices

/// Logos and the pictures of own frames for the drawing code (`Engine.picture`), decoded once. A frame picture never changes under its id.
final class FramePictures: @unchecked Sendable {
    private let files: FileStore, images: any ImageTools
    private let lock = NSLock()
    /// The newest last
    private var ready: [(key: String, image: any CanvasImage)] = []
    private static let most = 12

    init(files: FileStore, images: any ImageTools) { self.files = files; self.images = images }
    /// `key`: "ov_…" or a data URL
    func picture(_ key: String) -> (any CanvasImage)? {
        lock.lock()
        defer { lock.unlock() }
        if let i = ready.firstIndex(where: { $0.key == key }) { let hit = ready.remove(at: i); ready.append(hit); return hit.image }
        guard let bytes = key.hasPrefix("data:") ? PictureURL(key)?.bytes : FrameStore.picture(key, in: files), let image = images.decode(bytes) else { return nil }
        ready.append((key, image))
        if ready.count > Self.most { ready.removeFirst() }
        return image
    }
}
