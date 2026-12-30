import Foundation
import MomentServices

/// Who a layer shows. The host is the person who made the room.
public enum DuoPerson: String, CaseIterable, Sendable {
    case host, guest
    public var other: DuoPerson { self == .host ? .guest : .host }
}

/// One camera picture, as the drawing needs to know it.
public struct DuoCamera: Equatable, Sendable {
    /// Width and height of the upright camera picture.
    public var size: CGSize
    /// The box around the cut-out person, 0…1 of the camera picture, y downwards, not mirrored. nil: nobody was found.
    public var person: CGRect?
    public init(size: CGSize, person: CGRect? = nil) { self.size = size; self.person = person }
}

/// Red, green and blue from 0 to 1, or factors for them.
public struct DuoTone: Equatable, Sendable {
    public var r: Double, g: Double, b: Double
    public init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    public static let unchanged = DuoTone(r: 1, g: 1, b: 1)
}

/// Where everything goes in a picture of two people who stand in two places: only numbers, in pixels of that picture, y downwards.
/// The preview on both devices and the saved photo use the same numbers for their own size, so all three look the same.
///
/// How to draw: go through `layers` in order. Each one takes `source` of a camera picture and fills `target` with it
/// (mirrored inside `target` when `mirrored`), clipped to `clip`, multiplied by `tone`, and by the alpha of `fade`.
/// `.person` is the same picture multiplied by the person's mask.
public struct DuoStage: Equatable, Sendable {
    /// Alpha from left to right: `stops` between `from` and `to` (x in the picture), the first and last value outside.
    public struct Fade: Equatable, Sendable {
        public struct Stop: Equatable, Sendable { public var x: Double; public var alpha: Double }
        public var stops: [Stop]
        public var from: Double { stops.first?.x ?? 0 }
        public var to: Double { stops.last?.x ?? 0 }
        /// A soft S-curve: nobody sees where it begins or ends.
        static func rising(_ from: Double, _ to: Double) -> Fade { Fade(stops: (0...8).map { let t = Double($0) / 8; return Stop(x: from + (to - from) * t, alpha: t * t * (3 - 2 * t)) }) }
        public func alpha(at x: Double) -> Double {
            guard let first = stops.first, let last = stops.last else { return 1 }
            if x <= first.x { return first.alpha }
            if x >= last.x { return last.alpha }
            let i = stops.firstIndex { $0.x >= x }!, a = stops[i - 1], b = stops[i]
            return a.alpha + (b.alpha - a.alpha) * (x - a.x) / (b.x - a.x)
        }
    }
    public struct Picture: Equatable, Sendable {
        public var who: DuoPerson
        /// Part of the camera picture, in its pixels, not mirrored.
        public var source: CGRect
        public var target: CGRect
        /// The only area this layer may touch.
        public var clip: CGRect
        public var mirrored: Bool
        public var fade: Fade?
    }
    public enum Layer: Equatable, Sendable {
        /// The chosen background fills the whole picture (a photo: centre crop).
        case background(DuoBackground)
        /// The camera picture with its room.
        case room(Picture)
        /// Only the person, cut out.
        case person(Picture)
        /// The white line of 나란히, white with 60 % alpha.
        case line(CGRect)
    }

    public var size: CGSize
    public var layers: [Layer]
    /// Where each person really is: for the names, the drag handles and for finding who was touched.
    public var frames: [DuoPerson: CGRect]
    /// People from left to right.
    public var order: [DuoPerson]

    /// Size of the saved photo, 4:3 as on the website.
    public static let photo = CGSize(width: 1600, height: 1200)
    public static let preview = CGSize(width: 960, height: 720)
    /// Widest soft join of 자연스럽게 잇기, as part of the picture's width.
    static let join = 0.3
    /// Space above a head, as part of the picture's height.
    static let headroom = 0.03

    /// `mirror`: the host's "거울처럼 보기"; it turns every camera inside itself, the two sides stay where they are.
    public init(size: CGSize, arrangement: DuoArrangement, host: DuoCamera, guest: DuoCamera, mirror: Bool) {
        self.size = size
        let places: [DuoPerson: DuoPlace] = [.host: arrangement.host, .guest: arrangement.guest], cameras: [DuoPerson: DuoCamera] = [.host: host, .guest: guest]
        let hostIsLeft = arrangement.host.x <= arrangement.guest.x
        order = hostIsLeft ? [.host, .guest] : [.guest, .host]
        frames = [:]
        layers = []
        // The larger person is nearer, so in front; with the same size the host is.
        let backToFront: [DuoPerson] = arrangement.guest.size > arrangement.host.size ? [.host, .guest] : [.guest, .host]
        let whole = CGRect(origin: .zero, size: size)

        func half(_ who: DuoPerson) -> CGRect {
            let middle = (size.width / 2).rounded()
            return who == order[0] ? CGRect(x: 0, y: 0, width: middle, height: size.height) : CGRect(x: middle, y: 0, width: size.width - middle, height: size.height)
        }
        /// Centre crop that fills one half (js/duo.js `drawHalf`).
        func halfRoom(_ who: DuoPerson) -> Picture {
            let area = half(who), camera = cameras[who]!.size, scale = max(area.width / camera.width, area.height / camera.height)
            let w = area.width / scale, h = area.height / scale
            return Picture(who: who, source: CGRect(x: (camera.width - w) / 2, y: (camera.height - h) / 2, width: w, height: h), target: area, clip: area, mirrored: mirror)
        }
        /// The box of the person inside the camera picture as it is shown.
        func shown(_ box: CGRect) -> CGRect { mirror ? CGRect(x: 1 - box.maxX, y: box.minY, width: box.width, height: box.height) : box }
        func placed(_ box: CGRect, in target: CGRect) -> CGRect {
            CGRect(x: target.minX + box.minX * target.width, y: target.minY + box.minY * target.height, width: box.width * target.width, height: box.height * target.height)
        }
        /// Size 1 is the size a person has in 나란히, so changing the mode does not make anyone jump.
        func scale(_ who: DuoPerson) -> Double {
            let camera = cameras[who]!.size
            return max(size.width / 2 / camera.width, size.height / camera.height) * places[who]!.size
        }
        /// The lower edge of the camera picture stays on the lower edge of the picture, so that nobody floats.
        /// Someone too tall for that sinks until the head is inside.
        func top(_ box: CGRect, _ height: Double) -> Double { max(size.height - height, size.height * Self.headroom - box.minY * height) }

        switch arrangement.mode {
        case .split:
            for who in order { layers.append(.room(halfRoom(who))); frames[who] = half(who) }
            let w = max(2, (size.width / 400).rounded())
            layers.append(.line(CGRect(x: (size.width / 2).rounded() - w / 2, y: 0, width: w, height: size.height)))

        case .one:
            layers.append(.background(arrangement.background))
            var people: [Layer] = []
            for who in backToFront {
                let camera = cameras[who]!
                guard camera.isUsable else { frames[who] = half(who); continue }
                // Nobody found: this side keeps its room, better than an empty place.
                guard let box = camera.person.map(shown) else { layers.append(.room(halfRoom(who))); frames[who] = half(who); continue }
                let s = scale(who), w = camera.size.width * s, h = camera.size.height * s
                let target = CGRect(x: places[who]!.x * size.width - box.midX * w, y: top(box, h), width: w, height: h)
                frames[who] = placed(box, in: target)
                people.append(.person(Picture(who: who, source: CGRect(origin: .zero, size: camera.size), target: target, clip: whole, mirrored: mirror)))
            }
            layers += people

        case .blend:
            guard host.isUsable, guest.isUsable else {
                for who in order { if cameras[who]!.isUsable { layers.append(.room(halfRoom(who))) }; frames[who] = half(who) }
                return
            }
            // The rooms meet between the two people, never so far out that one room is only a strip.
            let seam = min(0.65, max(0.35, (arrangement.host.x + arrangement.guest.x) / 2)) * size.width, soft = Self.join * size.width / 2
            var people: [DuoPerson: Picture] = [:]
            for who in order {
                let camera = cameras[who]!, isLeft = who == order[0]
                let area = isLeft ? CGRect(x: 0, y: 0, width: seam + soft, height: size.height) : CGRect(x: seam - soft, y: 0, width: size.width - seam + soft, height: size.height)
                let box = camera.person.map(shown) ?? CGRect(x: 0.25, y: 0.1, width: 0.5, height: 0.9)
                // A room has no hole: it is at least as large as its area, and moves only as far as it still covers it.
                // The person moves with the room, so the sharp cut-out lies exactly on the person in the room.
                let s = max(scale(who), area.width / camera.size.width, area.height / camera.size.height), w = camera.size.width * s, h = camera.size.height * s
                let x = min(area.minX, max(area.maxX - w, places[who]!.x * size.width - box.midX * w)), y = min(0, top(box, h))
                let target = CGRect(x: x, y: y, width: w, height: h)
                frames[who] = placed(box, in: target)
                let room = Picture(who: who, source: CGRect(origin: .zero, size: camera.size), target: target, clip: area, mirrored: mirror,
                                   fade: isLeft ? nil : .rising(seam - soft, seam + soft))
                layers.append(.room(room))
                if camera.person != nil { people[who] = Picture(who: who, source: room.source, target: target, clip: whole, mirrored: mirror) }
            }
            for who in backToFront { if let person = people[who] { layers.append(.person(person)) } }
        }
    }

    // MARK: brightness and colour

    /// Factors that bring two pictures together: both move half of the way (geometric mean), never so far that a face looks wrong.
    /// `host` and `guest` are the average colours of the rooms without the people (or of the whole picture when nobody was found).
    /// Multiply room and person of each side by them in `blend`, only the person in `one`, nothing in `split`.
    public static func matched(host: DuoTone, guest: DuoTone) -> [DuoPerson: DuoTone] {
        func factor(_ own: Double, _ other: Double) -> Double {
            guard own > 0.02, other > 0.02 else { return 1 }
            return min(1.35, max(0.74, (other / own).squareRoot()))
        }
        func tone(_ a: DuoTone, _ b: DuoTone) -> DuoTone { DuoTone(r: factor(a.r, b.r), g: factor(a.g, b.g), b: factor(a.b, b.b)) }
        return [.host: tone(host, guest), .guest: tone(guest, host)]
    }

    // MARK: moving a person

    /// The places people like: left third, middle, right third.
    public static let magnets = [1.0 / 3, 0.5, 2.0 / 3]
    static let pull = 0.02

    /// The place after dragging from `start` by `dx` and pinching by `zoom` in a picture shown `width` wide.
    /// `snapped`: the person has just been caught by a magnet (a light tap can be felt).
    public static func moved(_ start: DuoPlace, dx: Double, zoom: Double = 1, width: Double) -> (place: DuoPlace, snapped: Bool) {
        let x = start.x + (width > 0 ? dx / width : 0), size = start.size * zoom
        let magnet = dx == 0 ? nil : magnets.first { abs($0 - x) <= pull }
        return (DuoPlace(x: magnet ?? x, size: abs(size - 1) <= 0.03 ? 1 : size), magnet != nil)
    }
    /// Who is at this point of the picture; the person in front first.
    public func person(at point: CGPoint) -> DuoPerson? {
        let front = layers.reversed().compactMap { if case .person(let p) = $0 { p.who } else { nil } }
        return (front + order.filter { !front.contains($0) }).first { frames[$0]?.contains(point) == true }
    }
}

extension DuoCamera { var isUsable: Bool { size.width > 0 && size.height > 0 } }

/// Keeps a person's box calm in the live picture. Without it the picture would follow every nod (and cancel it), and one missed
/// detection would make a person jump to the half picture. The photo uses the same box as the preview, so it shows what was seen.
public struct DuoBox: Equatable, Sendable {
    public private(set) var box: CGRect?
    private var seen: Double?
    private var last = 0.0
    public init() {}
    static let patience = 1.0, calm = 0.7

    /// `time` in seconds, always rising.
    public mutating func follow(_ found: CGRect?, at time: Double) {
        defer { last = time }
        guard let found, found.width > 0, found.height > 0 else {
            if let seen, time - seen > Self.patience { box = nil; self.seen = nil }
            return
        }
        seen = time
        guard let old = box else { box = found; return }
        let k = 1 - exp(-max(0, time - last) / Self.calm)
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * k }
        let left = mix(old.minX, found.minX), top = mix(old.minY, found.minY)
        box = CGRect(x: left, y: top, width: mix(old.maxX, found.maxX) - left, height: mix(old.maxY, found.maxY) - top)
    }
}

extension DuoArrangement {
    /// "자리 바꾸기": both change their place; everyone keeps the own size.
    public mutating func swap() {
        let x = host.x
        host = DuoPlace(x: guest.x, size: host.size)
        guest = DuoPlace(x: x, size: guest.size)
    }
}
