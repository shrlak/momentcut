import Foundation

/// Small parts that several makers use.

/// `v.toFixed(digits)` for numbers from 0 up.
func toFixed(_ v: Double, _ digits: Int) -> String {
    let unit = pow(10, Double(digits)), scaled = v * unit
    let isExact = (-scaled).addingProduct(v, unit) == 0
    // printf sends an exact half to the even neighbour, JavaScript sends it up
    let value = isExact && scaled - scaled.rounded(.down) == 0.5 ? (scaled + 0.5) / unit : v
    return String(format: "%.\(digits)f", value)
}

/// `rgba(…)` of a "#rrggbb" colour; black when the colour is unreadable.
func rgba(_ hex: String, _ alpha: Double) -> String {
    let c = hexRgb(hex) ?? [0, 0, 0]
    return "rgba(\(js(c[0])),\(js(c[1])),\(js(c[2])),\(js(alpha)))"
}

/// The second random generator of the web app, used by the scratch card and the event frames.
func lcg(_ seed: UInt32) -> Rand {
    var s = seed
    return {
        s = s &* 1664525 &+ 1013904223
        return Double(s) / 4294967296
    }
}

/// Pixels of the whole canvas.
func allPixels(_ c: Canvas2D) -> [UInt8] { c.getImageData(0, 0, c.width, c.height).data }

/// A picture in a new size on white, for a JPEG: small copies in the gallery, gifts and messages.
public func onWhite(_ image: any CanvasImage, _ w: Int, _ h: Int) -> Canvas2D {
    let c = Engine.makeCanvas(w, h)
    c.fillStyle = "#fff"
    c.fillRect(0, 0, Double(w), Double(h))
    c.drawImage(image, 0, 0, Double(w), Double(h))
    return c
}
/// Puts white under the transparent parts of a finished picture.
public func whiteUnder(_ c: Canvas2D) {
    c.setTransform(1, 0, 0, 1, 0, 0)
    c.globalCompositeOperation = "destination-over"
    c.fillStyle = "#fff"
    c.fillRect(0, 0, Double(c.width), Double(c.height))
    c.globalCompositeOperation = "source-over"
}

/// One try to make a GIF: size, number of frames and how to get the pixels.
struct GifTry {
    var width: Int
    var height: Int
    var count: Int
    /// milliseconds per frame
    var delay: Double
    var tolerance: Double
    /// pictures the colour table is made from
    var samples: () -> [[UInt8]]
    var frame: (Int) -> [UInt8]
}

/// Makes a GIF of at most `limit` bytes. When the first frames show that it will be too big, the next try (at most three) is made;
/// the last one is taken in any size. `progress` gets the finished part and the number of the try; false stops, and the result is nil.
func fittingGif(limit: Int, checkAfter: Int, progress: (Double, Int) -> Bool, attempt: (Int) -> GifTry) -> Data? {
    for number in 0..<3 {
        let now = attempt(number)
        let encoder = GifEncoder(width: now.width, height: now.height, palette: GifEncoder.palette(now.samples()), tolerance: now.tolerance)
        var isTooBig = false
        for j in 0..<now.count {
            encoder.addFrame(now.frame(j), delay: now.delay)
            if !progress(Double(j + 1) / Double(now.count), number) { return nil }
            let expected = Double(encoder.size) / Double(j + 1) * Double(now.count)
            if number < 2 && j >= checkAfter && expected > Double(limit) * 1.08 {
                isTooBig = true
                break
            }
        }
        if isTooBig { continue }
        let data = encoder.finish()
        if data.count <= limit || number == 2 { return data }
    }
    return nil
}
