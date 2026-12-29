#if canImport(CoreGraphics) && canImport(ImageIO)
import CoreGraphics
import Foundation
import ImageIO
import MomentEngine
import MomentFeatures
import MomentServices
import UniformTypeIdentifiers

extension CanvasImage {
    /// The bitmap of any picture the app makes.
    public var bitmap: CGImage? {
        if let picture = self as? MomentEngine.Picture { return picture.cgImage }
        return (self as? CGCanvas)?.cgImage
    }
}

/// Reads and writes picture files.
public struct LiveImages: ImageTools {
    public init() {}
    public func decode(_ data: Data) -> (any CanvasImage)? { MomentEngine.Picture(data: data) }
    public func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { file(image, .jpeg, [kCGImageDestinationLossyCompressionQuality: quality]) }
    public func png(_ image: any CanvasImage) -> Data? { file(image, .png, [:]) }
    private func file(_ image: any CanvasImage, _ type: UTType, _ options: [CFString: Any]) -> Data? {
        guard let bitmap = image.bitmap else { return nil }
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, type == .jpeg ? Self.onWhite(bitmap) : bitmap, options as CFDictionary)
        return CGImageDestinationFinalize(target) ? data as Data : nil
    }
    /// A JPEG has no transparency; without this, clear places turn black.
    private static func onWhite(_ image: CGImage) -> CGImage {
        guard ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo),
              let c = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image }
        let all = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)); c.fill(all); c.draw(image, in: all)
        return c.makeImage() ?? image
    }
    public func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage {
        let k = Double(side) / max(image.pixelWidth, image.pixelHeight)
        guard k < 1, let bitmap = image.bitmap else { return image }
        let w = max(1, Int((image.pixelWidth * k).rounded())), h = max(1, Int((image.pixelHeight * k).rounded()))
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        c.interpolationQuality = .high
        c.draw(bitmap, in: CGRect(x: 0, y: 0, width: w, height: h))
        return c.makeImage().map(MomentEngine.Picture.init) ?? image
    }
    public func pixels(_ image: any CanvasImage) -> PixelData {
        let w = Int(image.pixelWidth), h = Int(image.pixelHeight), c = CGCanvas(width: w, height: h)
        c.drawImage(image, 0, 0)
        return c.getImageData(0, 0, w, h)
    }
    public func image(_ pixels: PixelData) -> any CanvasImage {
        let c = CGCanvas(width: pixels.width, height: pixels.height)
        c.putImageData(pixels, 0, 0)
        return c.cgImage.map(MomentEngine.Picture.init) ?? c
    }
}

private func still(_ canvas: Canvas2D) -> any CanvasImage { (canvas as? CGCanvas)?.cgImage.map(MomentEngine.Picture.init) ?? canvas }

/// Albums, time capsules and cards, like the website draws them (js/ouralbum.js, js/capsule.js, js/cards.js).
@MainActor public final class LiveKeepsakeDrawing: KeepsakeDrawing {
    public init() {}
    private static let sans = "'IBM Plex Sans KR','Apple SD Gothic Neo',sans-serif", serif = "'Playfair Display', Georgia, serif"
    private func page(_ w: Int, _ h: Int, _ draw: (Canvas2D) -> Void) -> any CanvasImage {
        let c = Engine.makeCanvas(w, h)
        c.textAlign = "center"; c.textBaseline = "middle"
        draw(c)
        return still(c)
    }
    private func fade(_ c: Canvas2D, _ x: Double, _ y: Double, _ from: String, _ to: String) -> CanvasGradient {
        let g = c.createLinearGradient(0, 0, x, y)
        g.addColorStop(0, from); g.addColorStop(1, to)
        return g
    }
    /// A photo on white paper with a shadow.
    private func photo(_ c: Canvas2D, _ photo: any CanvasImage, _ box: AlbumLayout.Box, shadow: Double, blur: Double, down: Double) {
        c.save()
        c.shadowColor = "rgba(0,0,0,\(shadow))"; c.shadowBlur = blur; c.shadowOffsetY = down; c.fillStyle = "#fff"
        c.fillRect(box.x, box.y, box.w, box.h)
        c.restore()
        c.drawImage(photo, box.x, box.y, box.w, box.h)
    }
    public func albumCover(_ cover: AlbumCover) -> any CanvasImage {
        page(AlbumLayout.pageWidth, AlbumLayout.pageHeight) { c in
            let w = Double(AlbumLayout.pageWidth), h = Double(AlbumLayout.pageHeight)
            c.fillStyle = fade(c, w, h, "#2a2860", "#16153a"); c.fillRect(0, 0, w, h)
            c.strokeStyle = "rgba(242,193,78,.55)"; c.lineWidth = 4
            c.beginPath(); c.roundRect(70, 70, w - 140, h - 140, 18); c.stroke()
            c.font = "150px \(EMOJI_FONT)"; c.fillText(cover.emoji.isEmpty ? "📚" : cover.emoji, w / 2, h * 0.36)
            c.fillStyle = "#f2c14e"; c.font = "italic 104px \(Self.serif)"; c.fillText(cover.name, w / 2, h * 0.52, w - 220)
            c.fillStyle = "#b6bdd5"; c.font = "500 40px \(Self.sans)"
            c.fillText(cover.months, w / 2, h * 0.6); c.fillText(cover.count, w / 2, h * 0.64)
            c.fillStyle = "#d8c48f"; c.font = "italic 44px \(Self.serif)"; c.fillText("Moment Cut", w / 2, h - 150)
        }
    }
    public func albumPage(photo: any CanvasImage, date: String, number: Int) -> any CanvasImage {
        page(AlbumLayout.pageWidth, AlbumLayout.pageHeight) { c in
            let w = Double(AlbumLayout.pageWidth), h = Double(AlbumLayout.pageHeight), box = AlbumLayout.pagePhoto(width: photo.pixelWidth, height: photo.pixelHeight)
            c.fillStyle = "#f6f1e7"; c.fillRect(0, 0, w, h)
            c.fillStyle = fade(c, 60, 0, "rgba(0,0,0,.14)", "rgba(0,0,0,0)"); c.fillRect(0, 0, 60, h)
            self.photo(c, photo, box, shadow: 0.28, blur: 34, down: 12)
            c.fillStyle = "#5b524a"; c.font = "500 40px \(Self.sans)"; c.fillText(date, w / 2, box.y + box.h + 90)
            c.fillStyle = "#9a8f84"; c.font = "32px \(Self.sans)"; c.fillText("\(number)", w / 2, h - 90)
        }
    }
    public func albumLong(_ part: AlbumLayout.LongImage, cover: AlbumCover, photos: [any CanvasImage], dates: [String]) -> any CanvasImage {
        page(AlbumLayout.longWidth, part.height) { c in
            let w = Double(AlbumLayout.longWidth), h = Double(part.height), pages = "\(part.number)/\(part.count)"
            c.fillStyle = fade(c, 0, h, "#24224c", "#141329"); c.fillRect(0, 0, w, h)
            if part.isFirst {
                c.fillStyle = "#f2c14e"; c.font = "italic 76px \(Self.serif)"; c.fillText(cover.emoji.isEmpty ? cover.name : cover.emoji + " " + cover.name, w / 2, 140, w - 120)
                c.fillStyle = "#b6bdd5"; c.font = "500 32px \(Self.sans)"; c.fillText(part.count > 1 ? "\(cover.count) · \(pages)" : cover.count, w / 2, 220)
            } else {
                c.fillStyle = "#b6bdd5"; c.font = "500 32px \(Self.sans)"; c.fillText("\(cover.name) · \(pages)", w / 2, 90)
            }
            for (place, (photo, date)) in zip(part.photos, zip(photos, dates)) {
                self.photo(c, photo, place.box, shadow: 0.4, blur: 24, down: 8)
                c.fillStyle = "#b6bdd5"; c.font = "500 30px \(Self.sans)"; c.fillText(date, w / 2, place.box.y + place.box.h + 55)
            }
            c.fillStyle = "#d8c48f"; c.font = "italic 38px \(Self.serif)"; c.fillText("Moment Cut", w / 2, h - 70)
        }
    }
    public func sideBySide(_ before: any CanvasImage, _ today: any CanvasImage, title: String, taken: Date, now: Date) -> any CanvasImage {
        still(combineCapsule(before, today, title: title, created: taken, now: now))
    }
    public func card(_ design: CardDesign, page: CardPage, photo: any CanvasImage) -> any CanvasImage {
        let t = design.template
        let art = CardArt(kind: CardArt.Kind(rawValue: design.kind.rawValue) ?? .postcard, id: t.id, paper: t.paper, ink: t.ink, accent: t.accent, motif: t.motif,
                          texts: Dictionary(uniqueKeysWithValues: CardField.allCases.map { ($0.rawValue, design.text($0)) }))
        // The stamp shows the first photo; the shape of the picture tells which layout it has.
        let shape = photo.pixelWidth / photo.pixelHeight
        let layout = LAYOUTS.map { getLayout($0.id) }.first { abs($0.W / $0.H - shape) < 0.01 }
        return still(Cards.render(page.rawValue, art, photo: photo, layout: layout))
    }
}

extension EventDrawing {
    public static var live: EventDrawing {
        EventDrawing(overlay: { spec, layout in still(EventOverlay(spec).picture(layout, EventFrame.config(spec, edition: "basic", layout: layout))) },
                     preview: { spec, cfg, scale in
                         let L = getLayout(cfg.layout, cfg), c = Engine.makeCanvas(1, 1)
                         compose(c, cfg, sampleImages(), scale: scale, layers: [StudioLayer()])
                         c.save(); c.setTransform(1, 0, 0, 1, 0, 0)
                         c.drawImage(EventOverlay(spec).picture(cfg.layout, cfg, scale: scale), 0, 0, L.W * scale, L.H * scale)
                         c.restore()
                         return still(c)
                     })
    }
}

extension EventOverlay {
    init(_ spec: EventSpec) {
        self.init(type: Kind(rawValue: spec.kind.rawValue) ?? .other, name: spec.name, bg: spec.background, accent: spec.accent, monogram: spec.monogram)
    }
}

extension FrameDrawing {
    public static var live: FrameDrawing {
        FrameDrawing(preview: { frame, scale in let c = Engine.makeCanvas(1, 1); compose(c, frame, sampleImages(), scale: scale, layers: [StudioLayer()]); return still(c) },
                     full: { frame, withPhotos in still(frameCanvas(frame, photos: withPhotos ? sampleImages() : nil)) })
    }
}

extension RelayDrawing {
    @MainActor public static var live: RelayDrawing {
        RelayDrawing(compose: { frame, cuts, scale in
            let c = Engine.makeCanvas(1, 1)
            MomentEngine.compose(c, frame, cuts.enumerated().map { $1 ?? placeholder($0) }, scale: scale, layers: [StudioLayer()])
            return still(c)
        }, cropped: { image in middle(image, most: 1600) }, shot: { image in
            let c = Engine.makeCanvas(1200, 900)
            c.fillStyle = "#e9e4da"; c.fillRect(0, 0, 1200, 900)
            if let image { c.drawImage(middle(image, most: 1200), 0, 0, 1200, 900) }
            return still(c)
        })
    }
}

/// The largest 4:3 part from the middle, at most `most` wide.
func middle(_ image: any CanvasImage, most: Double) -> any CanvasImage {
    var w = image.pixelWidth, h = w * 3 / 4
    if h > image.pixelHeight { h = image.pixelHeight; w = h * 4 / 3 }
    let width = min(w, most).rounded(), c = Engine.makeCanvas(Int(width), Int((width * 3 / 4).rounded()))
    c.drawImage(image, (image.pixelWidth - w) / 2, (image.pixelHeight - h) / 2, w, h, 0, 0, Double(c.width), Double(c.height))
    return still(c)
}

extension DrawingRoom {
    /// The drawing of a pose, for the camera.
    public func figure(_ id: String, size: Int) -> CGImage? {
        guard let pose = pose(id) else { return nil }
        let c = CGCanvas(width: size, height: size)
        pose.draw(c, 0, 0, Double(size))
        return c.cgImage
    }
}
#endif
