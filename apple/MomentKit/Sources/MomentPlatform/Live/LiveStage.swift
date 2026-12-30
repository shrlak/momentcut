#if canImport(AVFoundation) && canImport(SwiftUI) && canImport(Vision)
import CoreImage
import Foundation
import MomentEngine
import MomentFeatures
import MomentServices
import Observation
import QuartzCore

// Two people who stand in two places, in one picture. `DuoStage` says where everything goes; here it is drawn.

/// What is known about the person in front of one camera. Only used on the queue of `StageEngine`.
final class StagePerson: @unchecked Sendable {
    fileprivate lazy var finder = PersonFinder(.balanced)
    fileprivate var last: CVPixelBuffer?
    /// A picture and the mask that was made from it: with a newer picture the edge would run after the person.
    fileprivate var picture: CIImage?, mask: CIImage?
    fileprivate var box = DuoBox(), tone: DuoTone?
    fileprivate var looks = 0
    /// Nothing is looked for: the person was given.
    fileprivate var isFixed = false
    func fix(_ picture: CIImage, mask: CIImage, box: CGRect) {
        self.picture = picture; self.mask = mask; self.box.follow(box, at: 0); isFixed = true
        tone = StageEngine.shared.average(picture, without: nil)
    }
}

/// The background behind both people.
struct Backdrop: @unchecked Sendable {
    var image: CIImage
    var tone: DuoTone
    /// While the real one is not there yet.
    static let quiet = Backdrop(colour: "#e9e4da")
    init(image: CIImage, tone: DuoTone) { self.image = image; self.tone = tone }
    init(colour hex: String) {
        let n = Int(hex.dropFirst(), radix: 16) ?? 0xe9e4da
        tone = DuoTone(r: Double(n >> 16 & 255) / 255, g: Double(n >> 8 & 255) / 255, b: Double(n & 255) / 255)
        image = CIImage(color: CIColor(red: tone.r, green: tone.g, blue: tone.b))
    }
}

struct StageJob: @unchecked Sendable {
    var host: CVPixelBuffer, guest: CVPixelBuffer
    var hostPerson: StagePerson, guestPerson: StagePerson
    var arrangement: DuoArrangement
    var backdrop: Backdrop
    var mirror: Bool
    var filter: PhotoFilter.Params?
    /// Also a small picture for the clips
    var small: Bool
}
struct StagePicture: @unchecked Sendable { var shown: CVPixelBuffer; var small: PixelData?; var layout: DuoStage }

final class StageEngine: @unchecked Sendable {
    static let shared = StageEngine()
    private let queue = DispatchQueue(label: "stage", qos: .userInteractive)
    private let painter = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()])
    private let pool = PicturePool()
    /// Seconds for cutting one person out, and whose turn it is when there is no time for both.
    private var cost = 0.0, turn = 0

    /// One camera at this moment. `picture` begins at 0,0; `mask` has its size.
    private struct Side { var picture: CIImage; var mask: CIImage?; var box: CGRect?; var tone: DuoTone }

    // MARK: live

    func live(_ job: StageJob, _ done: @escaping @MainActor (StagePicture?) -> Void) {
        queue.async {
            let made = autoreleasepool { self.make(job) }
            DispatchQueue.main.async { MainActor.assumeIsolated { done(made) } }
        }
    }
    private func make(_ job: StageJob) -> StagePicture? {
        let cuts = job.arrangement.mode != .split, both = cost < 0.013
        let cameras = [(job.hostPerson, job.host), (job.guestPerson, job.guest)]
        // On a slower device the two take turns: the picture stays at 30 a second, each person moves with 15.
        for (i, camera) in cameras.enumerated() where both || i == turn || camera.0.picture == nil { look(camera.0, camera.1, cuts: cuts) }
        turn = 1 - turn
        guard let host = side(job.hostPerson), let guest = side(job.guestPerson) else { return nil }
        let (image, layout) = draw(DuoStage.preview, job.arrangement, host, guest, job.backdrop, mirror: job.mirror)
        guard let shown = pool.picture(Int(DuoStage.preview.width), Int(DuoStage.preview.height)) else { return nil }
        painter.render(job.filter.map { image.applying($0) } ?? image, to: shown, bounds: image.extent, colorSpace: nil)
        return StagePicture(shown: shown, small: job.small ? pixels(image, 288, 216) : nil, layout: layout)
    }
    private func look(_ person: StagePerson, _ buffer: CVPixelBuffer, cuts: Bool) {
        guard !person.isFixed, person.last !== buffer || cuts && person.looks == 0 else { return }
        person.last = buffer
        let picture = CIImage(cvPixelBuffer: buffer)
        guard cuts else { person.picture = picture; person.mask = nil; person.looks = 0; return }
        let began = CACurrentMediaTime(), found = try? person.finder.mask(picture), box = found.flatMap(PersonFinder.box)
        cost += (CACurrentMediaTime() - began - cost) * 0.1
        person.box.follow(box, at: began)
        person.looks += 1
        // One missed detection: the picture before stays, so that nobody blinks away.
        if box == nil, person.box.box != nil, person.mask != nil { return }
        person.picture = picture
        person.mask = found.map { Self.soft($0, picture.extent.size) }
        if person.looks % 6 == 1 {
            let new = average(picture, without: box == nil ? nil : found), old = person.tone ?? new
            person.tone = DuoTone(r: old.r + (new.r - old.r) * 0.2, g: old.g + (new.g - old.g) * 0.2, b: old.b + (new.b - old.b) * 0.2)
        }
    }
    private func side(_ person: StagePerson) -> Side? {
        person.picture.map { Side(picture: $0, mask: person.mask, box: person.mask == nil ? nil : person.box.box, tone: person.tone ?? DuoTone(r: 0, g: 0, b: 0)) }
    }

    // MARK: photo

    /// The same picture in full size, with a finer mask.
    func photo(host: (CIImage, StagePerson), guest: (CIImage, StagePerson), _ arrangement: DuoArrangement, _ backdrop: Backdrop, mirror: Bool) async -> CGImage? {
        await withCheckedContinuation { (done: CheckedContinuation<CGImage?, Never>) in
            queue.async {
                let cuts = arrangement.mode != .split
                let (image, _) = self.draw(DuoStage.photo, arrangement, self.fine(host.0, host.1, cuts), self.fine(guest.0, guest.1, cuts), backdrop, mirror: mirror)
                done.resume(returning: self.painter.createCGImage(image, from: image.extent, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!))
            }
        }
    }
    private func fine(_ picture: CIImage, _ person: StagePerson, _ cuts: Bool) -> Side {
        if person.isFixed, let side = side(person) { return side }
        guard cuts, let found = try? PersonFinder(.accurate).mask(picture), let box = PersonFinder.box(found) else {
            return Side(picture: picture, mask: nil, box: nil, tone: person.tone ?? average(picture, without: nil))
        }
        return Side(picture: picture, mask: Self.soft(found, picture.extent.size), box: person.box.box ?? box, tone: person.tone ?? average(picture, without: found))
    }

    // MARK: drawing

    private func draw(_ size: CGSize, _ arrangement: DuoArrangement, _ host: Side, _ guest: Side, _ backdrop: Backdrop, mirror: Bool) -> (CIImage, DuoStage) {
        let layout = DuoStage(size: size, arrangement: arrangement, host: DuoCamera(size: host.picture.extent.size, person: host.box),
                              guest: DuoCamera(size: guest.picture.extent.size, person: guest.box), mirror: mirror)
        let sides: [DuoPerson: Side] = [.host: host, .guest: guest], tones = Self.tones(arrangement.mode, host.tone, guest.tone, backdrop.tone)
        let whole = CGRect(origin: .zero, size: size)
        var image = CIImage(color: .black).cropped(to: whole)
        for layer in layout.layers {
            switch layer {
            case .background: image = Self.filling(backdrop.image, whole).composited(over: image)
            case .line(let line): image = CIImage(color: CIColor(red: 1, green: 1, blue: 1, alpha: 0.6)).cropped(to: Self.upward(line, size.height)).composited(over: image)
            case .room(let place):
                guard let side = sides[place.who] else { continue }
                let tone = arrangement.mode == .blend ? tones[place.who] : nil
                let room = Self.placed(side.picture, place, size.height, tone)
                image = place.fade.map { Self.blend(room, Self.ramp($0), over: image) } ?? room.composited(over: image)
            case .person(let place):
                // A filter that adds something also adds it outside of the mask, which then has no end and no place of its own.
                guard let side = sides[place.who], let mask = side.mask?.cropped(to: side.picture.extent) else { continue }
                image = Self.blend(Self.placed(side.picture, place, size.height, tones[place.who]), Self.placed(mask, place, size.height, nil), over: image)
            }
        }
        return (image.cropped(to: whole), layout)
    }

    /// `DuoStage` counts y downwards, Core Image upwards.
    private static func upward(_ r: CGRect, _ height: CGFloat) -> CGRect { CGRect(x: r.minX, y: height - r.maxY, width: r.width, height: r.height) }

    private static func placed(_ image: CIImage, _ place: DuoStage.Picture, _ height: CGFloat, _ tone: DuoTone?) -> CIImage {
        let from = upward(place.source, image.extent.height), to = upward(place.target, height)
        let kx = to.width / from.width, ky = to.height / from.height
        let move = CGAffineTransform(a: place.mirrored ? -kx : kx, b: 0, c: 0, d: ky,
                                     tx: place.mirrored ? to.maxX + kx * from.minX : to.minX - kx * from.minX, ty: to.minY - ky * from.minY)
        // Without the clamp the outermost pixels would be half clear.
        let moved = image.clampedToExtent().transformed(by: move).cropped(to: to.intersection(upward(place.clip, height)))
        guard let tone else { return moved }
        return moved.applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: tone.r, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: tone.g, z: 0, w: 0),
                                                                  "inputBVector": CIVector(x: 0, y: 0, z: tone.b, w: 0)])
    }
    private static func blend(_ image: CIImage, _ mask: CIImage, over back: CIImage) -> CIImage {
        // Outside of the picture nothing is drawn, whatever the mask says.
        let mask = mask.cropped(to: image.extent)
        return image.applyingFilter("CIBlendWithRedMask", parameters: [kCIInputBackgroundImageKey: back, kCIInputMaskImageKey: mask])
    }
    /// The S-curve of `Fade`, from black to white.
    private static func ramp(_ fade: DuoStage.Fade) -> CIImage {
        CIFilter(name: "CISmoothLinearGradient", parameters: ["inputPoint0": CIVector(x: fade.from, y: 0), "inputPoint1": CIVector(x: fade.to, y: 0),
                                                              "inputColor0": CIColor.black, "inputColor1": CIColor.white])?.outputImage ?? CIImage(color: .white)
    }
    /// Centre crop.
    private static func filling(_ image: CIImage, _ area: CGRect) -> CIImage {
        let e = image.extent
        guard !e.isInfinite else { return image.cropped(to: area) }
        let k = max(area.width / e.width, area.height / e.height)
        return image.clampedToExtent().transformed(by: CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: area.midX - e.midX * k, ty: area.midY - e.midY * k)).cropped(to: area)
    }
    /// As large as the picture. The faint outermost edge goes, because the old room shines through there.
    private static func soft(_ mask: CVPixelBuffer, _ size: CGSize) -> CIImage {
        let small = PersonFinder.image(mask), whole = CGRect(origin: .zero, size: size)
        let none = CIVector(x: 0, y: 0, z: 0, w: 0)
        return small.clampedToExtent().transformed(by: CGAffineTransform(scaleX: size.width / small.extent.width, y: size.height / small.extent.height)).cropped(to: whole)
            .applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: 1.4, y: 0, z: 0, w: 0), "inputGVector": none, "inputBVector": none, "inputBiasVector": CIVector(x: -0.3, y: 0, z: 0, w: 0)])
            .applyingFilter("CIColorClamp")
    }

    // MARK: light

    private static func tones(_ mode: DuoMode, _ host: DuoTone, _ guest: DuoTone, _ back: DuoTone) -> [DuoPerson: DuoTone] {
        guard mode != .split else { return [:] }
        let matched = DuoStage.matched(host: host, guest: guest)
        guard mode == .one else { return matched }
        // Both now have the light of the middle between their rooms. A small step on to the light of the background, small so that a face stays a face.
        func step(_ a: Double, _ b: Double, _ back: Double) -> Double {
            guard a > 0.02, b > 0.02 else { return 1 }
            return min(1.12, max(0.88, pow(max(back, 0.02) / (a * b).squareRoot(), 0.2)))
        }
        let r = step(host.r, guest.r, back.r), g = step(host.g, guest.g, back.g), b = step(host.b, guest.b, back.b)
        return matched.mapValues { DuoTone(r: $0.r * r, g: $0.g * g, b: $0.b * b) }
    }
    /// The average colour, without the people in `mask` when enough is left.
    func average(_ image: CIImage, without mask: CVPixelBuffer?) -> DuoTone {
        let w = 32, h = 24, p = pixels(image, w, h).data
        var people = [Bool](repeating: false, count: w * h)
        if let mask {
            CVPixelBufferLockBaseAddress(mask, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
            if let bytes = CVPixelBufferGetBaseAddress(mask)?.assumingMemoryBound(to: UInt8.self) {
                let mw = CVPixelBufferGetWidth(mask), mh = CVPixelBufferGetHeight(mask), row = CVPixelBufferGetBytesPerRow(mask)
                for y in 0..<h { for x in 0..<w { people[y * w + x] = bytes[(2 * y + 1) * mh / (2 * h) * row + (2 * x + 1) * mw / (2 * w)] > 60 } }
            }
        }
        let all = Array(0..<w * h), room = all.filter { !people[$0] }, used = room.count > 40 ? room : all
        func mean(_ channel: Int) -> Double {
            let sum = used.reduce(0) { $0 + Int(p[$1 * 4 + channel]) }
            return Double(sum) / Double(used.count) / 255
        }
        return DuoTone(r: mean(0), g: mean(1), b: mean(2))
    }
    private func pixels(_ image: CIImage, _ w: Int, _ h: Int) -> PixelData {
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let small = image.transformed(by: CGAffineTransform(scaleX: CGFloat(w) / image.extent.width, y: CGFloat(h) / image.extent.height))
        painter.render(small, toBitmap: &data, rowBytes: w * 4, bounds: CGRect(x: 0, y: 0, width: w, height: h), format: .RGBA8, colorSpace: nil)
        return PixelData(width: w, height: h, data: data)
    }
}

// MARK: - background

extension DrawingRoom {
    /// A background of the app: a picture that comes with it, or a drawn one as large as the photo.
    func scene(_ id: String) -> CGImage? {
        if let url = Bundle.main.url(forResource: "backdrop-" + id, withExtension: "jpg"), let data = try? Data(contentsOf: url), let picture = MomentEngine.Picture(data: data) { return picture.cgImage }
        return (sceneCanvas(id, Int(DuoStage.photo.width), Int(DuoStage.photo.height)) as? CGCanvas)?.cgImage
    }
}

/// Keeps the background that is in use.
@MainActor final class Backdrops {
    static let shared = Backdrops()
    private var scene: (id: String, made: Backdrop)?, photo: (from: any CanvasImage, made: Backdrop)?
    private var drawing = ""

    /// At once; a scene that is still being drawn or a photo on its way shows a quiet colour.
    func now(_ background: DuoBackground, _ picture: (any CanvasImage)?) -> Backdrop {
        switch background {
        case .color(let hex): return Backdrop(colour: hex)
        case .scene(let id):
            if let scene, scene.id == id { return scene.made }
            if drawing != id { drawing = id; Task { _ = await draw(id) } }
            return .quiet
        case .photo:
            guard let picture, let bitmap = picture.bitmap else { return .quiet }
            if let photo, photo.from === picture { return photo.made }
            let made = Self.made(bitmap)
            photo = (picture, made)
            return made
        }
    }
    /// The real one, for the photo.
    func ready(_ background: DuoBackground, _ picture: (any CanvasImage)?) async -> Backdrop {
        if case .scene(let id) = background { return await draw(id) }
        return now(background, picture)
    }
    private func draw(_ id: String) async -> Backdrop {
        if let scene, scene.id == id { return scene.made }
        drawing = id
        guard let bitmap = await DrawingRoom.shared.scene(id) else { return .quiet }
        let made = Self.made(bitmap)
        if drawing == id { scene = (id, made) }
        return made
    }
    private static func made(_ bitmap: CGImage) -> Backdrop {
        let image = CIImage(cgImage: bitmap)
        return Backdrop(image: image, tone: StageEngine.shared.average(image, without: nil))
    }
}

// MARK: - for the screens

/// The shared picture while it runs. `LiveCamera.stage` draws it with every picture of the own camera, for the host and for the friend.
/// Show `feed` in a `FeedView` while `isOn`.
@MainActor @Observable public final class LiveStage {
    public private(set) var isOn = false
    /// Where each person is, 0…1 of the picture, y downwards: for the names and the handles.
    public private(set) var frames: [DuoPerson: CGRect] = [:]
    @ObservationIgnored public let feed = PictureFeed()
    @ObservationIgnored private var layout: DuoStage?
    @ObservationIgnored private var used: [PictureFeed] = []
    @ObservationIgnored private var isBusy = false
    @ObservationIgnored private var owesSmall = false
    /// Without "움직임 줄이기" people walk to their new place after 자리 바꾸기.
    @ObservationIgnored public var moves = true
    @ObservationIgnored private var walking: [DuoPerson: Double] = [:]
    /// The backgrounds that come with the app, in the order they are offered. Each is "backdrop-<id>.jpg".
    public static let scenes = ["sunset", "studio", "room", "sea", "blossom", "forest", "night", "snow"]
    init() {}

    /// A quarter of the way with every picture. Under a finger people follow at once.
    private func eased(_ all: DuoArrangement) -> DuoArrangement {
        var all = all
        func step(_ who: DuoPerson, _ x: Double) -> Double {
            let old = walking[who] ?? x, way = x - old, now = !moves || abs(way) < 0.08 ? x : old + way * 0.25
            walking[who] = now
            return now
        }
        all.host = DuoPlace(x: step(.host, all.host.x), size: all.host.size); all.guest = DuoPlace(x: step(.guest, all.guest.x), size: all.guest.size)
        return all
    }

    /// Who is at this point (0…1), the person in front first.
    public func person(at point: CGPoint) -> DuoPerson? {
        layout.flatMap { $0.person(at: CGPoint(x: point.x * $0.size.width, y: point.y * $0.size.height)) }
    }

    /// Draws the newest pictures of both cameras. What comes while the last picture is still being made is left out.
    func draw(_ shared: SharedStage, filter: PhotoFilter.Params?, small: Bool, _ done: @escaping @MainActor (CVPixelBuffer, PixelData?) -> Void) {
        owesSmall = owesSmall || small
        guard let host = shared.host as? PictureFeed, let guest = shared.guest as? PictureFeed else { return }
        use([host, guest])
        guard !isBusy, let a = host.plain, let b = guest.plain else { return }
        isBusy = true
        let job = StageJob(host: a, guest: b, hostPerson: host.person, guestPerson: guest.person, arrangement: eased(shared.arrangement),
                           backdrop: Backdrops.shared.now(shared.arrangement.background, shared.background), mirror: shared.mirror, filter: filter, small: owesSmall)
        owesSmall = false
        StageEngine.shared.live(job) { [weak self] made in
            guard let self else { return }
            isBusy = false
            guard let made, !used.isEmpty else { return }
            show(made)
            done(made.shown, made.small)
        }
    }
    private func show(_ made: StagePicture) {
        layout = made.layout
        feed.show(made.shown)
        if !isOn { isOn = true }
        let new = made.layout.frames.mapValues { Self.part($0, of: made.layout.size) }
        // Thirty tiny changes a second would redraw the screen for nothing.
        let moved = new.count != frames.count || new.contains { who, box in frames[who].map { Self.differs($0, box) } ?? true }
        if moved { frames = new }
    }
    private static func part(_ r: CGRect, of size: CGSize) -> CGRect { CGRect(x: r.minX / size.width, y: r.minY / size.height, width: r.width / size.width, height: r.height / size.height) }
    private static func differs(_ a: CGRect, _ b: CGRect) -> Bool {
        [a.minX - b.minX, a.maxX - b.maxX, a.minY - b.minY, a.maxY - b.maxY].contains { abs($0) > 0.006 }
    }
    private func use(_ feeds: [PictureFeed]) {
        guard !used.elementsEqual(feeds, by: ===) else { return }
        used.forEach { $0.isOnStage = false }
        used = feeds
        used.forEach { $0.isOnStage = true }
    }
    func end() {
        guard !used.isEmpty else { return }
        use([])
        isOn = false; frames = [:]; layout = nil; owesSmall = false; walking = [:]
    }
}

@MainActor public final class LiveDuoPainter: DuoPainter {
    public init() {}
    public func photo(host: any VideoFeed, guest: any VideoFeed, arrangement: DuoArrangement, background: (any CanvasImage)?, mirror: Bool) async -> (any CanvasImage)? {
        guard let host = host as? PictureFeed, let guest = guest as? PictureFeed else { return nil }
        // Both pictures first: they belong to this moment, whatever the background takes.
        async let hostPicture = host.sharpest(), guestPicture = guest.sharpest()
        guard let a = await hostPicture, let b = await guestPicture else { return nil }
        let backdrop = await Backdrops.shared.ready(arrangement.background, background)
        return await StageEngine.shared.photo(host: (a, host.person), guest: (b, guest.person), arrangement, backdrop, mirror: mirror).map(MomentEngine.Picture.init)
    }
}
#endif
