#if canImport(CoreGraphics) && canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO
import MomentEngine

/// Draws frames and strips for the screens, away from the main thread and one at a time (the engine keeps its settings in shared
/// state). A picture that was just drawn comes from memory.
public actor DrawingRoom {
    public static let shared = DrawingRoom()

    private let made: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 160 << 20
        return cache
    }()

    /// Everything that decides how a strip looks.
    public struct Strip: Sendable {
        public var frame: FrameConfig
        public var photos: [Picture?]
        /// Names the photos for the memory: two strips with the same key have the same photos.
        public var photosKey: String
        public var stickers: [Sticker]
        public var background: Picture?
        /// Pixels per unit of the layout; 1 is the size that is saved.
        public var scale: Double

        public init(_ frame: FrameConfig, photos: [Picture?] = [], photosKey: String = "", stickers: [Sticker] = [], background: Picture? = nil, scale: Double) {
            self.frame = frame; self.photos = photos; self.photosKey = photosKey
            self.stickers = stickers; self.background = background; self.scale = scale
        }
    }

    /// The drawn couple in a frame that has no photos yet.
    nonisolated(unsafe) private static var samples: [any CanvasImage] = []

    /// Call once at the start of the app, before anything is drawn. `samples`: pictures for frames without photos.
    public static func prepare(samples: [Picture] = []) {
        Self.samples = samples
        Engine.makeCanvas = { CGCanvas(width: $0, height: $1) }
        resetPlaceholders()
    }

    public func draw(_ strip: Strip) -> CGImage? {
        let frame = (try? JSONEncoder.sorted.encode(strip.frame)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        let key = "\(strip.scale)|\(strip.photosKey)|\(strip.stickers.hashText)|\(strip.background.map { "\(ObjectIdentifier($0))" } ?? "")|\(frame)" as NSString
        if let hit = made.object(forKey: key) { return hit }
        if Task.isCancelled { return nil }
        let canvas = CGCanvas(width: 1, height: 1)
        let photos: [any CanvasImage] = strip.photos.isEmpty ? Self.samples : strip.photos.enumerated().map { $1 ?? placeholder($0) }
        compose(canvas, strip.frame, photos, scale: strip.scale, stickers: strip.stickers, bgImage: strip.background, layers: [StudioLayer()])
        guard let image = canvas.cgImage else { return nil }
        made.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }

    /// The width of a strip divided by its height.
    public nonisolated static func ratio(_ frame: FrameConfig) -> Double {
        let layout = getLayout(frame.layout, frame)
        return layout.W / layout.H
    }
}

extension JSONEncoder {
    static let sorted: JSONEncoder = { let e = JSONEncoder(); e.outputFormatting = .sortedKeys; return e }()
}

extension [Sticker] {
    var hashText: String { isEmpty ? "" : ((try? JSONEncoder.sorted.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? "") }
}

extension Picture {
    /// Reads a JPEG, PNG or HEIC, upright, at most `side` pixels wide and high.
    public convenience init?(data: Data, side: Int = 4096) {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side, kCGImageSourceShouldCacheImmediately: true]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        self.init(image)
    }
}
#endif
