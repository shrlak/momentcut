import Foundation

// 보정 and 배경 바꾸기 for one photo: pixel math and the picture of a cut-out person in front of another background.
// Who is a person in the photo is found outside (Vision); it comes in as a grey picture, white = person.
// The photo itself is never changed, so every step can be taken back.

/// What the user chose for one photo.
public struct PhotoEdit: Codable, Equatable, Sendable {
    /// "none", "blur", "upload" or the id of a scene
    public var background = "none"
    /// 피부 보정, 0…100
    public var skin = 0.0
    /// 밝기, −50…50
    public var bright = 0.0
    /// 대비, −50…50
    public var contrast = 0.0
    public init(background: String = "none", skin: Double = 0, bright: Double = 0, contrast: Double = 0) {
        self.background = background
        self.skin = min(100, max(0, jsRound(skin)))
        self.bright = min(50, max(-50, jsRound(bright)))
        self.contrast = min(50, max(-50, jsRound(contrast)))
    }
    /// No correction (a background may still be chosen).
    public var neutral: Bool { !(skin > 0 || bright != 0 || contrast != 0) }
}

/// Where the person is, with soft edges.
public struct PersonMask: Sendable {
    public var w: Int
    public var h: Int
    /// 0…255 per pixel, 255 = person
    public var a: [UInt8]
    /// Share of the picture that is a person, 0…1.
    public var cover: Double
    public var inverted: Bool
    /// Below this share the photo counts as one without a person and keeps its background.
    public static let least = 0.015
    public var found: Bool { cover >= Self.least }

    /// From the grey picture of a person finder (any size, about 512 wide is enough).
    public init(_ grey: PixelData) {
        let conf = (0..<grey.width * grey.height).map { Float(grey.data[$0 * 4]) / 255 }
        self = refineMask(conf, grey.width, grey.height)
    }
    init(w: Int, h: Int, a: [UInt8], cover: Double, inverted: Bool) {
        self.w = w; self.h = h; self.a = a; self.cover = cover; self.inverted = inverted
    }
}

/// Like writing into a `Uint8ClampedArray`: limited to 0…255, halves go to the even neighbour.
@inline(__always) private func clamped(_ v: Double) -> UInt8 {
    guard v > 0 else { return 0 }
    return v >= 255 ? 255 : UInt8(v.rounded(.toNearestOrEven))
}

// MARK: mask

/// Confidence 0…1 → soft edges. A mask that reads as "background" (the person is in the middle) is turned around.
func refineMask(_ conf: [Float], _ w: Int, _ h: Int) -> PersonMask {
    let W = Double(w), H = Double(h)
    var edge = 0.0, ne = 0, mid = 0.0, nm = 0
    for y in 0..<h {
        for x in 0..<w {
            let v = Double(conf[y * w + x]), px = Double(x), py = Double(y)
            if px < W * 0.08 || px > W * 0.92, py < H * 0.1 { edge += v; ne += 1 }
            if px > W * 0.35, px < W * 0.65, py > H * 0.3, py < H * 0.8 { mid += v; nm += 1 }
        }
    }
    let inverted = ne > 0 && nm > 0 && edge / Double(ne) > 0.75 && mid / Double(nm) < 0.25
    var cover = 0.0
    let soft = conf.map { c -> Float in
        let v = inverted ? 1 - Double(c) : Double(c)
        let t = clamp((v - 0.42) / (0.84 - 0.42), 0, 1)
        let s = t * t * (3 - 2 * t)
        cover += s
        return Float(s)
    }
    let r = max(1, Int(jsRound(W / 256)))
    let smooth = blurF(blurF(soft, w, h, r), w, h, r)
    return PersonMask(w: w, h: h, a: smooth.map { clamped(Double($0) * 255) }, cover: cover / Double(w * h), inverted: inverted)
}

/// Average over a square of 2r+1 pixels, one value per pixel.
func blurF(_ src: [Float], _ w: Int, _ h: Int, _ r: Int) -> [Float] {
    let d = Double(2 * r + 1)
    var tmp = [Float](repeating: 0, count: src.count)
    var dst = tmp
    src.withUnsafeBufferPointer { src in
        tmp.withUnsafeMutableBufferPointer { tmp in
            for y in 0..<h {
                let o = y * w
                var acc = 0.0
                for k in -r...r { acc += Double(src[o + max(0, min(w - 1, k))]) }
                for x in 0..<w {
                    tmp[o + x] = Float(acc / d)
                    acc += Double(src[o + min(w - 1, x + r + 1)]) - Double(src[o + max(0, x - r)])
                }
            }
        }
    }
    tmp.withUnsafeBufferPointer { tmp in
        dst.withUnsafeMutableBufferPointer { dst in
            for x in 0..<w {
                var acc = 0.0
                for k in -r...r { acc += Double(tmp[max(0, min(h - 1, k)) * w + x]) }
                for y in 0..<h {
                    dst[y * w + x] = Float(acc / d)
                    acc += Double(tmp[min(h - 1, y + r + 1) * w + x]) - Double(tmp[max(0, y - r) * w + x])
                }
            }
        }
    }
    return dst
}

/// Average over a square of 2r+1 pixels for red, green and blue. Alpha stays.
func boxBlurRGB(_ src: [UInt8], _ W: Int, _ H: Int, _ r: Int) -> [UInt8] {
    let d = Double(2 * r + 1)
    var tmp = [UInt8](repeating: 0, count: src.count)
    var dst = src
    src.withUnsafeBufferPointer { src in
        tmp.withUnsafeMutableBufferPointer { tmp in
            for y in 0..<H {
                let row = y * W * 4
                for c in 0..<3 {
                    var acc = 0
                    for k in -r...r { acc += Int(src[row + max(0, min(W - 1, k)) * 4 + c]) }
                    for x in 0..<W {
                        tmp[row + x * 4 + c] = clamped(Double(acc) / d)
                        acc += Int(src[row + min(W - 1, x + r + 1) * 4 + c]) - Int(src[row + max(0, x - r) * 4 + c])
                    }
                }
            }
        }
    }
    let line = W * 4
    tmp.withUnsafeBufferPointer { tmp in
        dst.withUnsafeMutableBufferPointer { dst in
            for x in 0..<W {
                for c in 0..<3 {
                    let at = x * 4 + c
                    var acc = 0
                    for k in -r...r { acc += Int(tmp[max(0, min(H - 1, k)) * line + at]) }
                    for y in 0..<H {
                        dst[y * line + at] = clamped(Double(acc) / d)
                        acc += Int(tmp[min(H - 1, y + r + 1) * line + at]) - Int(tmp[max(0, y - r) * line + at])
                    }
                }
            }
        }
    }
    return dst
}

// MARK: skin, brightness, contrast

/// The smoothed photo and how much of it each pixel gets. Slow to make, does not depend on the strength.
struct SkinPrep {
    var blur: [UInt8]
    var w: [UInt8]
}

/// Skin-coloured pixels away from strong detail (eyes, brows, lips, hair edges), inside the person when a mask is there.
func skinPrep(_ d: [UInt8], _ W: Int, _ H: Int, _ mask: PersonMask?) -> SkinPrep {
    let r = max(2, Int(jsRound(Double(W) / 170)))
    let blur = boxBlurRGB(boxBlurRGB(d, W, H, r), W, H, r)
    var weight = [Float](repeating: 0, count: W * H)
    weight.withUnsafeMutableBufferPointer { weight in
        d.withUnsafeBufferPointer { d in
            blur.withUnsafeBufferPointer { blur in
                for y in 0..<H {
                    for x in 0..<W {
                        let i = y * W + x
                        var s = skinWeight(d, blur, i * 4)
                        if s <= 0 { continue }
                        if let mask {
                            let my = min(mask.h - 1, y * mask.h / H)
                            let mx = min(mask.w - 1, x * mask.w / W)
                            s *= Double(mask.a[my * mask.w + mx]) / 255
                        }
                        weight[i] = Float(s)
                    }
                }
            }
        }
    }
    let smooth = blurF(weight, W, H, max(1, Int(jsRound(Double(W) / 400))))
    return SkinPrep(blur: blur, w: smooth.map { clamped(Double($0) * 255) })
}

@inline(__always)
private func skinWeight(_ d: UnsafeBufferPointer<UInt8>, _ blur: UnsafeBufferPointer<UInt8>, _ j: Int) -> Double {
    let R = Double(d[j]), G = Double(d[j + 1]), B = Double(d[j + 2])
    let Y = 0.299 * R + 0.587 * G + 0.114 * B
    let Cb = 128 - 0.168736 * R - 0.331264 * G + 0.5 * B
    let Cr = 128 + 0.5 * R - 0.418688 * G - 0.081312 * B
    let cb = (Cb - 109) / 21, cr = (Cr - 152) / 17
    var s = clamp((1.7 - (cb * cb + cr * cr)) / 0.8, 0, 1)
    if Y < 50 { s *= max(0, (Y - 20) / 30) }
    if s <= 0 { return 0 }
    let smooth = 0.299 * Double(blur[j]) + 0.587 * Double(blur[j + 1]) + 0.114 * Double(blur[j + 2])
    let e = clamp(1 - abs(Y - smooth) / 24, 0, 1)
    return s * (e * e)
}

/// Brightness and contrast as a table: old value → new value.
func bcLUT(_ bright: Double, _ contrast: Double) -> [UInt8] {
    let cf = 1 + contrast / 100
    let bf = bright * 1.4
    return (0..<256).map { clamped((Double($0) - 128) * cf + 128 + bf) }
}

/// Changes the pixels in place. Alpha stays.
func applyAdjust(_ d: inout [UInt8], _ prep: SkinPrep?, _ skin: Double, _ bright: Double, _ contrast: Double) {
    if skin > 0, let prep {
        let k = clamp(skin / 100, 0, 1) * 0.92
        d.withUnsafeMutableBufferPointer { d in
            prep.blur.withUnsafeBufferPointer { b in
                for (i, a) in prep.w.enumerated() where a > 0 {
                    let t = k * Double(a) / 255
                    let lift = t * 5
                    for j in i * 4..<i * 4 + 3 {
                        let old = Double(d[j])
                        d[j] = clamped(old + t * (Double(b[j]) - old) + lift)
                    }
                }
            }
        }
    }
    if bright != 0 || contrast != 0 {
        let lut = bcLUT(bright, contrast)
        d.withUnsafeMutableBufferPointer { d in
            for i in 0..<d.count / 4 {
                for j in i * 4..<i * 4 + 3 { d[j] = lut[Int(d[j])] }
            }
        }
    }
}

// MARK: another background

func maskCanvas(_ mask: PersonMask) -> Canvas2D {
    var im = PixelData(width: mask.w, height: mask.h, data: [UInt8](repeating: 255, count: mask.w * mask.h * 4))
    for (i, a) in mask.a.enumerated() { im.data[i * 4 + 3] = a }
    let c = Engine.makeCanvas(mask.w, mask.h)
    c.putImageData(im, 0, 0)
    return c
}

/// The new background in the size of the photo. nil when there is none (unknown id, no own picture).
/// - "blur": the photo's own background out of focus, like a portrait lens
/// - "upload": the user's own picture, filling the photo
func backdrop(_ id: String, _ base: any CanvasImage, _ W: Int, _ H: Int, upload: (any CanvasImage)? = nil) -> Canvas2D? {
    let w = Double(W), h = Double(H)
    if id == "blur" {
        let tw = max(8, Int(jsRound(w / 8)))
        let th = max(6, Int(jsRound(h / 8)))
        let t = Engine.makeCanvas(tw, th)
        t.imageSmoothingQuality = "high"
        t.drawImage(base, 0, 0, Double(tw), Double(th))
        var im = t.getImageData(0, 0, tw, th)
        let r = max(1, Int(jsRound(Double(tw) / 60)))
        for _ in 0..<3 { im.data = boxBlurRGB(im.data, tw, th, r) }
        t.putImageData(im, 0, 0)
        let c = Engine.makeCanvas(W, H)
        c.imageSmoothingQuality = "high"
        c.drawImage(t, 0, 0, w, h)
        return c
    }
    if id == "upload" {
        guard let upload else { return nil }
        let c = Engine.makeCanvas(W, H)
        c.imageSmoothingQuality = "high"
        let s = max(w / upload.pixelWidth, h / upload.pixelHeight)
        let iw = upload.pixelWidth * s
        let ih = upload.pixelHeight * s
        c.drawImage(upload, (w - iw) / 2, (h - ih) / 2, iw, ih)
        return c
    }
    return sceneCanvas(id, W, H)
}

/// The person from the photo in front of a new background. The small mask is scaled up smoothly, which gives feathered edges.
func composite(_ base: any CanvasImage, _ mask: any CanvasImage, _ bgId: String, upload: (any CanvasImage)? = nil) -> any CanvasImage {
    let W = Int(base.pixelWidth), H = Int(base.pixelHeight)
    guard let back = backdrop(bgId, base, W, H, upload: upload) else { return base }
    let person = Engine.makeCanvas(W, H)
    person.drawImage(base, 0, 0, Double(W), Double(H))
    person.globalCompositeOperation = "destination-in"
    person.imageSmoothingEnabled = true
    person.imageSmoothingQuality = "high"
    person.drawImage(mask, 0, 0, Double(W), Double(H))
    let out = Engine.makeCanvas(W, H)
    out.drawImage(back, 0, 0)
    out.drawImage(person, 0, 0)
    return out
}

// MARK: one photo, and one frame of a moving photo

/// Edits one photo again and again (a slider moves) and keeps the slow parts between the calls.
/// Not for use from several threads at once.
public final class PhotoEditor {
    /// Width the editing works in; photos on a printed strip are never wider than about 1080 pixels.
    static let workMax = 1280.0
    public let source: any CanvasImage
    /// The person in this photo. nil: not looked for yet. The background changes only when a person was found.
    public var mask: PersonMask? { didSet { cut = nil; prep = nil; out = nil } }
    /// The user's own background picture for "upload".
    public var upload: (any CanvasImage)? { didSet { if cut?.background == "upload" { cut = nil; prep = nil; out = nil } } }
    private var work: (any CanvasImage)?
    private var cut: (background: String, picture: any CanvasImage)?
    private var prep: (key: String, data: SkinPrep)?
    private var out: (edit: PhotoEdit, picture: any CanvasImage)?

    public init(_ source: any CanvasImage, mask: PersonMask? = nil, upload: (any CanvasImage)? = nil) {
        self.source = source
        self.mask = mask
        self.upload = upload
    }

    /// The edited photo, or nil when the photo stays as it is.
    public func picture(_ edit: PhotoEdit) -> (any CanvasImage)? {
        var background = edit.background
        if background == "upload", upload == nil { background = "none" }
        if let mask, !mask.found { background = "none" }
        if edit.skin == 0 { prep = nil }
        if background == "none" { cut = nil }
        if background == "none", edit.neutral { out = nil; return nil }
        var base = small()
        var key = "none"
        if background != "none", let mask {
            if cut?.background != background { cut = (background, composite(base, maskCanvas(mask), background, upload: upload)) }
            base = cut!.picture
            key = background
        }
        if edit.neutral { out = nil; return base }
        var wanted = edit
        wanted.background = key
        if let out, out.edit == wanted { return out.picture }
        let W = Int(base.pixelWidth), H = Int(base.pixelHeight)
        let c = Engine.makeCanvas(W, H)
        c.drawImage(base, 0, 0)
        var im = c.getImageData(0, 0, W, H)
        if edit.skin > 0, prep?.key != key { prep = (key, skinPrep(im.data, W, H, mask)) }
        applyAdjust(&im.data, prep?.data, edit.skin, edit.bright, edit.contrast)
        c.putImageData(im, 0, 0)
        out = (wanted, c)
        return c
    }

    private func small() -> any CanvasImage {
        if let work { return work }
        let w = min(Self.workMax, source.pixelWidth)
        if w == source.pixelWidth { work = source; return source }
        let h = jsRound(source.pixelHeight * w / source.pixelWidth)
        let c = Engine.makeCanvas(Int(w), Int(h))
        c.imageSmoothingQuality = "high"
        c.drawImage(source, 0, 0, w, h)
        work = c
        return c
    }
}

/// 움직이는 네컷: the same edit for one frame. nil when the frame stays as it is.
public func motionFrame(_ frame: PixelData, _ edit: PhotoEdit, mask: PersonMask? = nil, upload: (any CanvasImage)? = nil) -> PixelData? {
    var background = edit.background
    if background == "upload" && upload == nil || mask == nil { background = "none" }
    if background == "none", edit.neutral { return nil }
    let person = background != "none" && mask!.found ? mask : nil
    var out = frame
    if let person {
        let c = Engine.makeCanvas(frame.width, frame.height)
        c.putImageData(frame, 0, 0)
        if let new = composite(c, maskCanvas(person), background, upload: upload) as? Canvas2D { out = new.getImageData(0, 0, frame.width, frame.height) }
    }
    if edit.neutral { return out }
    let prep = edit.skin > 0 ? skinPrep(out.data, out.width, out.height, person) : nil
    applyAdjust(&out.data, prep, edit.skin, edit.bright, edit.contrast)
    return out
}
