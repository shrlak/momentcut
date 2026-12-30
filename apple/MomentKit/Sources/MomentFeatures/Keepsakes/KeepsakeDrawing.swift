import Foundation
import MomentEngine
import MomentServices

/// The pictures that the engine draws for the keepsakes. The names in the comments are the functions of the website that hold the drawing.
@MainActor public protocol KeepsakeDrawing: AnyObject {
    /// js/ouralbum.js `coverCanvas`, 1240×1754.
    func albumCover(_ cover: AlbumCover) -> any CanvasImage
    /// js/ouralbum.js `photoCanvas`, 1240×1754; the photo stands at `AlbumLayout.pagePhoto`.
    func albumPage(photo: any CanvasImage, date: String, number: Int) -> any CanvasImage
    /// js/ouralbum.js `exportLong`, 1080 wide and `part.height` high. `photos` and `dates` belong to `part.photos` in the same order.
    func albumLong(_ part: AlbumLayout.LongImage, cover: AlbumCover, photos: [any CanvasImage], dates: [String]) -> any CanvasImage
    /// js/capsule.js `combine`: last year's photo and today's in one picture. The years and dates under them come from the two dates.
    func sideBySide(_ before: any CanvasImage, _ today: any CanvasImage, title: String, taken: Date, now: Date) -> any CanvasImage
    /// js/cards.js `render`: one side or print sheet in full size (`CardPage.pixels`). Fill the holes of the postage stamp with the paper colour
    /// instead of erasing them: the website erases, and erased pixels are black in a JPEG.
    func card(_ design: CardDesign, page: CardPage, photo: any CanvasImage) -> any CanvasImage
}

/// What the first page of an album says.
public struct AlbumCover: Equatable, Sendable {
    public var emoji: String
    public var name: String
    /// "2026년 3월 – 2026년 12월", or one month.
    public var months: String
    /// "네컷 12장"
    public var count: String
}

/// Answers empty pictures of the right size.
@MainActor public final class PreviewKeepsakeDrawing: KeepsakeDrawing {
    public private(set) var drawn: [String] = []
    public init() {}
    private func picture(_ name: String, _ w: Int, _ h: Int) -> any CanvasImage { drawn.append(name); return StubImage(name, Double(w), Double(h)) }
    public func albumCover(_ cover: AlbumCover) -> any CanvasImage { picture("cover " + cover.name, AlbumLayout.pageWidth, AlbumLayout.pageHeight) }
    public func albumPage(photo: any CanvasImage, date: String, number: Int) -> any CanvasImage { picture("page \(number)", AlbumLayout.pageWidth, AlbumLayout.pageHeight) }
    public func albumLong(_ part: AlbumLayout.LongImage, cover: AlbumCover, photos: [any CanvasImage], dates: [String]) -> any CanvasImage { picture("long \(part.number)", AlbumLayout.longWidth, part.height) }
    public func sideBySide(_ before: any CanvasImage, _ today: any CanvasImage, title: String, taken: Date, now: Date) -> any CanvasImage { picture("both " + title, 2000, 1800) }
    public func card(_ design: CardDesign, page: CardPage, photo: any CanvasImage) -> any CanvasImage { let s = page.pixels(design.kind); return picture("card " + page.rawValue, s.width, s.height) }
}

/// The finished photo as the decorating screen exports it: frame at double size with stickers, texts and the QR of a message.
public struct FinishedPhoto {
    public var image: any CanvasImage
    public var frame: FrameConfig
    /// "strip", "wide", "square", "grid6", "grid6w" or "grid9"
    public var layout: String
    public var edition: String
    /// Own pictures the frame uses, by id. A time capsule keeps them, so the frame also works in a year.
    public var pictures: [String: Data]
    /// A text that changes with everything that changes the picture: frame, stickers, chosen shots, retouching, doodles.
    /// The same text means the same photo, so that PNG, JPG and QR of one result give one photo in the gallery.
    public var signature: String
    public init(image: any CanvasImage, frame: FrameConfig, layout: String, edition: String, pictures: [String: Data] = [:], signature: String) {
        self.image = image; self.frame = frame; self.layout = layout; self.edition = edition; self.pictures = pictures; self.signature = signature
    }
    var width: Int { Int(image.pixelWidth) }
    var height: Int { Int(image.pixelHeight) }
}

extension ImageTools {
    /// Size after the longer side was limited; never bigger than before.
    func fitted(_ image: any CanvasImage, scale: Double) -> any CanvasImage {
        scale >= 1 ? image : fitted(image, side: max(1, Int((max(image.pixelWidth, image.pixelHeight) * scale).rounded())))
    }
    /// The copy for the gallery and its small picture. Both are JPEGs of at most 360 pixels width / full size.
    func galleryCopy(_ image: any CanvasImage) -> (photo: Data, thumbnail: Data)? {
        guard let photo = jpeg(image, quality: 0.92), let small = jpeg(fitted(image, scale: Double(Library.thumbWidth) / image.pixelWidth), quality: 0.82) else { return nil }
        return (photo, small)
    }
    /// The picture for a gift: width and height limited, then smaller and smaller until it fits (js/gift.js `jpegUnder`).
    func giftJPEG(_ image: any CanvasImage, maxBytes: Int, width cap: Double) -> (data: Data, width: Int, height: Int)? {
        var scale = min(1, cap / image.pixelWidth, cap * 2.2 / image.pixelHeight)
        for _ in 0..<4 {
            let small = fitted(image, scale: scale)
            for quality in [0.88, 0.8, 0.7] { if let data = jpeg(small, quality: quality), data.count <= maxBytes { return (data, Int(small.pixelWidth), Int(small.pixelHeight)) } }
            scale *= 0.8
        }
        return nil
    }
    /// The small copy on the page that plays a message (js/message.js `thumbJpeg`).
    func messageJPEG(_ image: any CanvasImage, maxBytes: Int) -> Data? {
        for (side, quality) in [(960, 0.82), (800, 0.74), (640, 0.7), (480, 0.66)] {
            if let data = jpeg(fitted(image, scale: Double(side) / max(image.pixelWidth, image.pixelHeight)), quality: quality), data.count <= maxBytes { return data }
        }
        return nil
    }
}
