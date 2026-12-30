import Foundation

/// 움직이는 네컷 (js/motion.js): around every photo the camera keeps two seconds of small pictures. The finished strip is drawn again with
/// moving photos and saved as a GIF or a short video.
public enum Motion {
    /// Size of the small pictures, and how many there are in a second.
    public static let FW = 288, FH = 216, FPS = 10
    /// Pictures before and after the photo.
    public static let PRE = 12, POST = 7
    public static let LEN = PRE + 1 + POST
    /// Number of the picture of the photo itself.
    public static let AT = PRE
    public static let gifLimit = 4 * 1024 * 1024

    /// The order of the pictures: forward and back again, without showing the ends twice.
    public static func seqOf() -> [Int] { Array(0..<LEN) + (1...(LEN - 2)).reversed() }

    /// Takes one small picture from the camera, cut to 4:3 like the photo.
    public static func grab(_ x: Canvas2D, _ camera: any CanvasImage, mirror: Bool) {
        let vw = camera.pixelWidth, vh = camera.pixelHeight
        var sw = vw, sh = vw * 3 / 4
        if sh > vh {
            sh = vh
            sw = vh * 4 / 3
        }
        saved(x) {
            if mirror {
                x.translate(Double(FW), 0)
                x.scale(-1, 1)
            }
            x.drawImage(camera, (vw - sw) / 2, (vh - sh) / 2, sw, sh, 0, 0, Double(FW), Double(FH))
        }
    }

    static func gifScale(_ L: StripLayout, _ shrink: Double = 1) -> Double {
        min(640 / L.W, 960 / L.H, (380000 / (L.W * L.H)).squareRoot()) * shrink
    }
    static func videoScale(_ L: StripLayout) -> Double { min(720 / L.W, 960 / L.H) }

    /// The pictures of the video and when each one appears, in seconds. The first one stays a little longer.
    public static func videoPlan() -> (frames: [(picture: Int, at: Double)], duration: Double) {
        var frames = [(picture: 0, at: 0.0)]
        let order = seqOf() + [0]
        for (j, t) in order.enumerated() { frames.append((t, 0.15 + Double(j) / Double(FPS))) }
        return (frames, 0.15 + Double(order.count) / Double(FPS) + 0.12)
    }
}

/// The two seconds around one photo.
public struct MotionClip<Frame> {
    public let id: Int
    /// The photo it belongs to.
    public let shot: UUID
    /// Always `Motion.LEN` pictures.
    public let frames: [Frame]
}

/// Collects the small pictures while the camera is shooting. Call `tick` ten times a second and `shutter` with every photo.
public struct MotionRecorder<Frame> {
    private struct Pending {
        var index: Int
        var shot: UUID
        var frames: [Frame]
        var at: Int
        var need: Int
    }
    private var ring: [Frame] = []
    private var pending: [Pending] = []
    private var clips: [Int: MotionClip<Frame>] = [:]
    private var lastID = 0
    public init() {}

    /// `isShooting`: the camera screen is open and a series is running. `frame` is nil when the camera gave nothing.
    public mutating func tick(_ frame: Frame?, isShooting: Bool) {
        if !isShooting && pending.isEmpty {
            ring = []
            return
        }
        if let frame {
            ring.append(frame)
            if ring.count > Motion.PRE { ring.removeFirst() }
        }
        for i in pending.indices {
            if let frame { pending[i].frames.append(frame) }
            pending[i].need -= 1
        }
        finish { $0.need <= 0 }
    }
    /// Photo number `index` was taken; `shot` names it, `now` is the small picture of the same moment.
    public mutating func shutter(_ index: Int, shot: UUID, now: Frame?) {
        pending.removeAll { $0.index == index }
        clips[index] = nil
        var frames = ring
        if let frame = now ?? ring.last { frames.append(frame) }
        pending.append(Pending(index: index, shot: shot, frames: frames, at: max(0, frames.count - 1), need: Motion.POST))
    }
    public mutating func reset() {
        ring = []
        pending = []
        clips = [:]
    }
    /// Turned off in the settings: the finished clips stay.
    public mutating func stop() {
        ring = []
        pending = []
    }
    /// The clips of the chosen photos, or nil when one of them has none (imported or retaken photos).
    public mutating func clips(for chosen: [(index: Int, shot: UUID)]) -> [MotionClip<Frame>]? {
        finish { _ in true }
        let found = chosen.compactMap { c in clips[c.index].flatMap { $0.shot == c.shot ? $0 : nil } }
        return found.count == chosen.count && !chosen.isEmpty ? found : nil
    }

    private mutating func finish(_ isDone: (Pending) -> Bool) {
        for p in pending where isDone(p) && !p.frames.isEmpty {
            let last = p.frames.count - 1, at = min(p.at, last)
            let frames = (0..<Motion.LEN).map { p.frames[max(0, min(last, at - Motion.AT + $0))] }
            lastID += 1
            clips[p.index] = MotionClip(id: lastID, shot: p.shot, frames: frames)
        }
        pending.removeAll(where: isDone)
    }
}

/// The finished strip with moving photos.
public final class MotionStrip {
    public let clips: [MotionClip<PixelData>]
    let cfg: FrameConfig
    let stickers: [Sticker]
    let bgImage: (any CanvasImage)?
    let layers: [StripLayer]
    /// Background change and retouching of one small picture, before the filter: number of the photo in the strip, pictures of the clip, time.
    let retouch: ((Int, PixelData, Int) -> PixelData)?
    private let slot: [Canvas2D]
    private var done: [String: PixelData] = [:]

    /// `layers` are those of the printed strip (doodle, frame pictures, message plate).
    public init(_ clips: [MotionClip<PixelData>], _ cfg: FrameConfig, stickers: [Sticker] = [], bgImage: (any CanvasImage)? = nil, layers: [StripLayer] = [],
                retouch: ((Int, PixelData, Int) -> PixelData)? = nil) {
        self.clips = clips; self.cfg = cfg; self.stickers = stickers; self.bgImage = bgImage; self.layers = layers; self.retouch = retouch
        slot = clips.map { _ in Engine.makeCanvas(Motion.FW, Motion.FH) }
    }

    public var layout: StripLayout { getLayout(cfg.layout, cfg) }
    public static func size(_ L: StripLayout, _ scale: Double) -> (w: Int, h: Int) { (Int(jsRound(L.W * scale)), Int(jsRound(L.H * scale))) }

    /// Draws the strip at the moment `t` (0 ..< Motion.LEN).
    public func draw(_ t: Int, _ target: Canvas2D, scale: Double) {
        for (k, clip) in clips.enumerated() { slot[k].putImageData(picture(k, clip, max(0, min(Motion.LEN - 1, t))), 0, 0) }
        draw(slot, target, scale: scale)
    }
    func draw(_ photos: [any CanvasImage], _ target: Canvas2D, scale: Double) {
        compose(target, cfg, photos, scale: scale, stickers: stickers, active: -1, bgImage: bgImage, layers: layers)
    }
    private func picture(_ k: Int, _ clip: MotionClip<PixelData>, _ t: Int) -> PixelData {
        let key = "\(k):\(t)"
        if let ready = done[key] { return ready }
        var frame = clip.frames[t]
        if let retouch { frame = retouch(k, frame, t) }
        if let p = filterParams(cfg.filter) { applyFilter(p, &frame) }
        done[key] = frame
        return frame
    }

    /// The GIF. Takes a few seconds, so call it away from the main thread. `progress` answers false to stop.
    public func makeGif(limit: Int = Motion.gifLimit, progress: (Double, Int) -> Bool = { _, _ in true }) -> Data? {
        let target = Engine.makeCanvas(1, 1)
        return Self.makeGif(layout, limit: limit, progress: progress) { t, scale in
            self.draw(t, target, scale: scale)
            return allPixels(target)
        }
    }
    static func makeGif(_ L: StripLayout, limit: Int, zoom: Double = 1, progress: (Double, Int) -> Bool, pixels: @escaping (Int, Double) -> [UInt8]) -> Data? {
        let seq = Motion.seqOf()
        var shrink = 1.0, tolerance = 8.0
        return fittingGif(limit: limit, checkAfter: 6, progress: progress) { _ in
            defer {
                shrink *= 0.8
                tolerance += 4
            }
            let scale = Motion.gifScale(L, shrink) * zoom, size = size(L, scale)
            var cache: [Int: [UInt8]] = [:]
            func at(_ t: Int) -> [UInt8] {
                if let ready = cache[t] { return ready }
                let px = pixels(t, scale)
                cache[t] = px
                return px
            }
            return GifTry(width: size.w, height: size.h, count: seq.count, delay: 1000 / Double(Motion.FPS), tolerance: tolerance,
                          samples: { [at(0), at(Motion.AT), at(Motion.LEN - 1)] }, frame: { at(seq[$0]) })
        }
    }

    /// The pictures of the video, `Motion.LEN` of them; `Motion.videoPlan` says when each one is shown.
    public func videoFrame(_ t: Int) -> Canvas2D {
        let scale = Motion.videoScale(layout), size = Self.size(layout, scale)
        let full = Engine.makeCanvas(size.w, size.h)
        draw(t, full, scale: scale)
        // video sizes are even
        let w = size.w & ~1, h = size.h & ~1
        let c = Engine.makeCanvas(w, h)
        c.drawImage(full, 0, 0, Double(w), Double(h))
        return c
    }
}
