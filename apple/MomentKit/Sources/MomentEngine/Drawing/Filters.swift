import Foundation

/// The photo filters as pixel math, the same on every platform.

public func filterParams(_ id: String) -> PhotoFilter.Params? {
    (FILTERS.first { $0.id == id } ?? FILTERS[0]).p
}

/// Writes a number into 8 bits like `Uint8ClampedArray`: limited to 0…255, halves go to the even neighbour.
private func clamped(_ v: Double) -> UInt8 {
    guard v > 0 else { return 0 }
    return v >= 255 ? 255 : UInt8(v.rounded(.toNearestOrEven))
}

/// Applies a filter to straight RGBA pixels. Alpha stays.
public func applyFilter(_ p: PhotoFilter.Params, _ pixels: inout PixelData) {
    let k = (255 - p.lift) / 255
    let end = pixels.data.count - pixels.data.count % 4
    pixels.data.withUnsafeMutableBufferPointer { d in
        var i = 0
        while i < end {
            var r = Double(d[i])
            var g = Double(d[i + 1])
            var b = Double(d[i + 2])
            let l = 0.299 * r + 0.587 * g + 0.114 * b
            r = l + (r - l) * p.s
            g = l + (g - l) * p.s
            b = l + (b - l) * p.s
            r = (r - 128) * p.c + 128 + p.b
            g = (g - 128) * p.c + 128 + p.b
            b = (b - 128) * p.c + 128 + p.b
            r *= p.rm
            g *= p.gm
            b *= p.bm
            d[i] = clamped(p.lift + r * k)
            d[i + 1] = clamped(p.lift + g * k)
            d[i + 2] = clamped(p.lift + b * k)
            i += 4
        }
    }
}

/// The photo with a filter, as a new picture. Without a filter it is the photo itself.
/// Keeping the result for the next drawing is up to the caller.
public func filtered(_ image: any CanvasImage, _ filter: String) -> any CanvasImage {
    guard let p = filterParams(filter) else { return image }
    let c = Engine.makeCanvas(Int(image.pixelWidth), Int(image.pixelHeight))
    c.drawImage(image, 0, 0)
    var pixels = c.getImageData(0, 0, c.width, c.height)
    applyFilter(p, &pixels)
    c.putImageData(pixels, 0, 0)
    return c
}
