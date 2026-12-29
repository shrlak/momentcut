import MomentPlatform
import MomentServices
import SwiftUI

/// A finished picture from a file or from the network, read away from the main thread in the size it is needed. It keeps its shape while it loads.
struct StoredPicture: View {
    private let key: String
    private let ratio: CGFloat
    private let side: Int
    private let read: @Sendable () async -> Data?
    @State private var image: CGImage?

    /// `side`: the longer side in pixels.
    init(key: String, ratio: CGFloat = 1 / 3, side: Int = 1800, read: @escaping @Sendable () async -> Data?) {
        self.key = "\(key) \(side)"; self.ratio = ratio; self.side = side; self.read = read
        _image = State(initialValue: Self.memory.object(forKey: self.key as NSString))
    }
    /// `small` is shown until the large file is read.
    init(file: URL, small: URL? = nil, ratio: CGFloat = 1 / 3, side: Int = 1800) {
        self.init(key: file.path, ratio: ratio, side: side) { try? Data(contentsOf: file) }
        if let small, Self.memory.object(forKey: key as NSString) == nil { _image = State(initialValue: Self.memory.object(forKey: "\(small.path) \(Self.thumb)" as NSString)) }
    }

    /// The size in which the grid reads its pictures.
    static let thumb = 1080
    private static let memory: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 160 << 20
        return cache
    }()

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1).resizable().interpolation(.high)
            } else {
                Rectangle().fill(Tokens.Colors.fill)
            }
        }
        .aspectRatio(image.map { CGFloat($0.width) / CGFloat($0.height) } ?? ratio, contentMode: .fit)
        .task(id: key) { await load() }
    }

    private func load() async {
        if let kept = Self.memory.object(forKey: key as NSString) { image = kept; return }
        let read = read, side = side
        let made: Picture? = await Task.detached(priority: .userInitiated) {
            guard let data = await read() else { return nil }
            return Picture(data: data, side: side)
        }.value
        guard let made, !Task.isCancelled else { return }
        Self.memory.setObject(made.cgImage, forKey: key as NSString, cost: made.cgImage.bytesPerRow * made.cgImage.height)
        image = made.cgImage
    }
}

extension GalleryPhoto {
    var ratio: CGFloat { CGFloat(max(1, w)) / CGFloat(max(1, h)) }
}
