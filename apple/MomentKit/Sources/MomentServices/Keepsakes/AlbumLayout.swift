import Foundation

/// Sizes and positions of the pictures made from an album (js/ouralbum.js). The drawing code uses only these numbers.
public enum AlbumLayout {
    /// One PDF page in pixels and in points (A5).
    public static let pageWidth = 1240, pageHeight = 1754
    public static let paperWidth = 420.0, paperHeight = 595.0
    /// Photos in one PDF; a bigger album becomes several files.
    public static let photosPerPDF = 150
    public static let longWidth = 1080, longMaxHeight = 15000

    public struct Box: Equatable, Sendable { public var x, y, w, h: Double; public init(x: Double, y: Double, w: Double, h: Double) { self.x = x; self.y = y; self.w = w; self.h = h } }

    /// Where the photo stands on a PDF page (`photoCanvas`): the date is centred 90 under it, the page number 90 above the bottom.
    public static func pagePhoto(width: Double, height: Double) -> Box {
        let maxW = Double(pageWidth - 200), maxH = Double(pageHeight - 420), k = min(maxW / width, maxH / height)
        let w = width * k, h = height * k
        return Box(x: (Double(pageWidth) - w) / 2, y: 120 + (maxH - h) / 2, w: w, h: h)
    }

    /// One of the long images of an album.
    public struct LongImage: Equatable, Sendable {
        public let number: Int
        public let count: Int
        public let height: Int
        /// The photos in it: index in the album and place. The date is centred 55 under the photo.
        public let photos: [(index: Int, box: Box)]
        /// The first one has a title (baseline middle at 140) and the number of photos (220), the others one line (90).
        public var isFirst: Bool { number == 1 }
        public static func == (a: Self, b: Self) -> Bool { a.number == b.number && a.count == b.count && a.height == b.height && a.photos.map(\.index) == b.photos.map(\.index) && a.photos.map(\.box) == b.photos.map(\.box) }
    }

    /// Splits an album into long images of at most 15,000 pixels height.
    public static func longImages(_ sizes: [(width: Int, height: Int)]) -> [LongImage] {
        let margin = 60, head = 300, laterHead = 160, caption = 110, foot = 140, inner = longWidth - margin * 2
        let heights = sizes.map { Int((Double($0.height) * Double(inner) / Double($0.width) + 0.5).rounded(.down)) }
        var parts: [[Int]] = [], current: [Int] = [], total = head
        for (i, h) in heights.enumerated() {
            if !current.isEmpty, total + h + caption + foot > longMaxHeight { parts.append(current); current = []; total = laterHead }
            current.append(i); total += h + caption
        }
        if !current.isEmpty { parts.append(current) }
        return parts.enumerated().map { p, indexes in
            var y = p == 0 ? head : laterHead
            let photos = indexes.map { i in defer { y += heights[i] + caption }; return (index: i, box: Box(x: Double(margin), y: Double(y), w: Double(inner), h: Double(heights[i]))) }
            return LongImage(number: p + 1, count: parts.count, height: y + foot, photos: photos)
        }
    }

    /// An album's name as part of a file name.
    public static func fileName(_ name: String) -> String {
        var out = "", gap = false
        for c in name { if "\\/:*?\"<>|".contains(c) || c.isWhitespace { if !gap { out += "-" }; gap = true } else { out.append(c); gap = false } }
        let cut = KeepsakeText.limited(out, 30)
        return cut.isEmpty ? L("앨범") : cut
    }
}

/// A PDF of full-page JPEGs. The JPEGs go in unchanged, so nothing is drawn or compressed twice.
public struct JPEGPDF {
    public struct Page { public var jpeg: Data; public var pixels: (width: Int, height: Int); public var points: (width: Double, height: Double)
        public init(jpeg: Data, pixels: (width: Int, height: Int), points: (width: Double, height: Double)) { self.jpeg = jpeg; self.pixels = pixels; self.points = points } }

    public static func make(_ pages: [Page], title: String) -> Data {
        var out = Data(), offsets: [Int] = []
        func put(_ s: String) { out.append(contentsOf: s.utf8) }
        func object(_ body: () -> Void) { offsets.append(out.count); put("\(offsets.count) 0 obj\n"); body(); put("\nendobj\n") }
        func num(_ v: Double) -> String { v == v.rounded() ? "\(Int(v))" : String(format: "%.2f", v) }
        put("%PDF-1.4\n"); out.append(contentsOf: [0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A])
        object { put("<< /Type /Catalog /Pages 2 0 R >>") }
        object { put("<< /Type /Pages /Kids [" + pages.indices.map { "\(3 + $0 * 3) 0 R" }.joined(separator: " ") + "] /Count \(pages.count) >>") }
        for (i, page) in pages.enumerated() {
            let id = 3 + i * 3, w = num(page.points.width), h = num(page.points.height), draw = "q \(w) 0 0 \(h) 0 0 cm /Im\(i) Do Q"
            object { put("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(w) \(h)] /Resources << /XObject << /Im\(i) \(id + 2) 0 R >> >> /Contents \(id + 1) 0 R >>") }
            object { put("<< /Length \(draw.utf8.count) >>\nstream\n\(draw)\nendstream") }
            object {
                put("<< /Type /XObject /Subtype /Image /Width \(page.pixels.width) /Height \(page.pixels.height) /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length \(page.jpeg.count) >>\nstream\n")
                out.append(page.jpeg); put("\nendstream")
            }
        }
        let name = "FEFF" + title.utf16.map { String(format: "%04X", $0) }.joined()
        object { put("<< /Title <\(name)> /Producer (Moment Cut) /Creator (Moment Cut) >>") }
        let xref = out.count, total = offsets.count + 1
        put("xref\n0 \(total)\n0000000000 65535 f \n" + offsets.map { String(format: "%010d 00000 n \n", $0) }.joined())
        put("trailer\n<< /Size \(total) /Root 1 0 R /Info \(total - 1) 0 R >>\nstartxref\n\(xref)\n%%EOF\n")
        return out
    }
}
