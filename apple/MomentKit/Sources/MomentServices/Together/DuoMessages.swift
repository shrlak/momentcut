import Foundation
import MomentEngine

/// How the two cameras become one picture.
public enum DuoMode: String, Codable, CaseIterable, Sendable {
    /// 한 배경: both people in front of one background
    case one
    /// 자연스럽게 잇기: both real rooms, softly joined
    case blend
    /// 나란히: two halves with a line, as on the website
    case split
}

/// Where a person stands: the middle of the person from 0 (left edge) to 1 (right edge), and the size (1 = as the camera sees them).
public struct DuoPlace: Codable, Equatable, Sendable {
    public static let sizes = 0.6...1.4
    public let x: Double
    public let size: Double
    public init(x: Double, size: Double = 1) {
        self.x = x.isFinite ? min(1, max(0, x)) : 0.5
        self.size = size.isFinite ? min(Self.sizes.upperBound, max(Self.sizes.lowerBound, size)) : 1
    }
    var wire: [String: Any] { ["x": x, "s": size] }
    init?(wire: Any?) {
        guard let m = wire as? [String: Any], let x = Wire.number(m["x"]) else { return nil }
        self.init(x: x, size: Wire.number(m["s"]) ?? 1)
    }
}

/// The one background behind both people.
public enum DuoBackground: Equatable, Sendable {
    /// "#rrggbb"
    case color(String)
    /// A drawn background of the app, by its id ("xmas_street" …)
    case scene(String)
    /// An own photo; the picture travels separately.
    case photo

    var wire: [String: Any] {
        switch self {
        case .color(let hex): ["kind": "color", "value": hex]
        case .scene(let id): ["kind": "preset", "id": id]
        case .photo: ["kind": "photo"]
        }
    }
    init?(wire: Any?) {
        guard let m = wire as? [String: Any] else { return nil }
        switch m["kind"] as? String {
        case "color":
            let hex = Wire.string(m["value"])
            guard hex.wholeMatch(of: #/\#[0-9a-fA-F]{6}/#) != nil else { return nil }
            self = .color(hex)
        case "preset": self = .scene(Wire.string(m["id"]))
        case "photo": self = .photo
        default: return nil
        }
    }
}

/// Everything both devices must agree on to show the same picture.
public struct DuoArrangement: Equatable, Sendable {
    public var mode = DuoMode.one
    public var host = DuoPlace(x: 1.0 / 3)
    public var guest = DuoPlace(x: 2.0 / 3)
    public var background = DuoBackground.color("#e9e4da")
    public init() {}
    /// What a device without this function shows: the host left, the friend right, a line between.
    public static let website: DuoArrangement = { var a = DuoArrangement(); a.mode = .split; return a }()

    var wire: [String: Any] { ["mode": mode.rawValue, "host": host.wire, "guest": guest.wire, "bg": background.wire] }
    init?(wire: Any?) {
        guard let m = wire as? [String: Any], let mode = DuoMode(rawValue: Wire.string(m["mode"])) else { return nil }
        self.init()
        self.mode = mode
        host = DuoPlace(wire: m["host"]) ?? host
        guest = DuoPlace(wire: m["guest"]) ?? guest
        background = DuoBackground(wire: m["bg"]) ?? background
    }
}
extension DuoArrangement: Codable {
    private struct Box: Codable { var json: String }
    public init(from decoder: Decoder) throws { self = DuoArrangement(wire: Wire.read(try Box(from: decoder).json)) ?? DuoArrangement() }
    public func encode(to encoder: Encoder) throws { try Box(json: Wire.text(wire)).encode(to: encoder) }
}

/// The frame, timer and mirror of the host, which count for both.
public struct DuoSettings: Equatable, Sendable {
    public var edition: String
    public var frame: FrameConfig
    public var timer: Int
    public var mirror: Bool
    /// Only between two apps; nil from or to the website.
    public var arrangement: DuoArrangement?
    public init(edition: String, frame: FrameConfig, timer: Int, mirror: Bool, arrangement: DuoArrangement? = nil) {
        self.edition = edition; self.frame = frame; self.timer = timer; self.mirror = mirror; self.arrangement = arrangement
    }
}

/// Text messages of 멀리 있는 친구와 찍기. The website reads the same ones; fields and messages it does not know it skips
/// (`duo` in hello and cfg, `stage`, `place`, `swap`, `duobg`), so new and old work together.
public enum DuoMessage: Equatable, Sendable {
    public enum Files: String, Sendable {
        case shots
        /// own photo as background of the frame
        case background = "bg"
        /// own photo as background behind both people (only between two apps)
        case stage = "duobg"
    }
    /// guest: I am here. `arranges`: this is an app that knows `DuoArrangement`.
    case hello(arranges: Bool)
    case settings(DuoSettings)
    /// Every change of the big countdown text; `manual`: the hint to press the shutter.
    case count(String, manual: Bool)
    /// The line under the camera. Always the Korean text ("1 / 8", "3번 컷", "촬영 끝!"): the website reads it.
    case label(String)
    case flash(Int)
    /// The host is back at the camera.
    case camera
    /// Files follow: shot numbers, bytes of each, `full` = a new session.
    case files(Files, numbers: [Int], sizes: [Int], full: Bool, total: Int?)
    case done(Files)
    /// host, between two apps: the arrangement changed (small, for every step of a drag)
    case stage(DuoArrangement)
    /// guest, between two apps: I would like to stand here
    case place(DuoPlace)
    /// guest, between two apps: please change sides
    case swap
    case got, busy, ping, bye

    public init?(_ text: String) {
        guard let m = Wire.read(text), let t = m["t"] as? String else { return nil }
        switch t {
        case "hello": self = .hello(arranges: (Wire.int(m["duo"]) ?? 0) >= 1)
        case "cfg":
            self = .settings(DuoSettings(edition: TogetherLink.known(Wire.string(m["edition"])), frame: Wire.value(m["cfg"]) ?? FrameConfig(), timer: Wire.int(m["timer"]) ?? 5,
                                         mirror: Wire.flag(m["mirror"]), arrangement: DuoArrangement(wire: m["duo"])))
        case "count": self = .count(Wire.string(m["n"]), manual: Wire.flag(m["small"]))
        case "label": self = .label(Wire.string(m["s"]))
        case "flash": self = .flash(Wire.int(m["i"]) ?? 0)
        case "cam": self = .camera
        case "stage":
            guard let arrangement = DuoArrangement(wire: m["duo"]) else { return nil }
            self = .stage(arrangement)
        case "place":
            guard let place = DuoPlace(wire: m) else { return nil }
            self = .place(place)
        case "swap": self = .swap
        case "got": self = .got
        case "busy": self = .busy
        case "ping": self = .ping
        case "bye": self = .bye
        default:
            if let kind = Files(rawValue: t) { self = .files(kind, numbers: Wire.ints(m["idx"]), sizes: Wire.ints(m["sizes"]), full: Wire.flag(m["full"]), total: Wire.int(m["total"])) }
            else if t.hasSuffix("-done"), let kind = Files(rawValue: String(t.dropLast(5))) { self = .done(kind) }
            else { return nil }
        }
    }

    public var text: String {
        switch self {
        case .hello(let arranges): return Wire.text(arranges ? ["t": "hello", "v": 1, "duo": 1] : ["t": "hello", "v": 1])
        case .settings(let s):
            var m: [String: Any] = ["t": "cfg", "edition": s.edition, "cfg": Wire.object(s.frame), "timer": s.timer, "mirror": s.mirror]
            // Beside `cfg`, not inside: the website stores the inner object as the person's frame.
            m["duo"] = s.arrangement?.wire
            return Wire.text(m)
        case .count(let n, let manual): return Wire.text(["t": "count", "n": n, "small": manual])
        case .label(let s): return Wire.text(["t": "label", "s": s])
        case .flash(let i): return Wire.text(["t": "flash", "i": i])
        case .camera: return Wire.text(["t": "cam"])
        case .files(let kind, let numbers, let sizes, let full, let total):
            var m: [String: Any] = ["t": kind.rawValue, "idx": numbers, "sizes": sizes]
            if kind == .shots { m["full"] = full; m["total"] = total ?? numbers.count }
            return Wire.text(m)
        case .done(let kind): return Wire.text(["t": kind.rawValue + "-done"])
        case .stage(let arrangement): return Wire.text(["t": "stage", "duo": arrangement.wire])
        case .place(let place): return Wire.text(place.wire.merging(["t": "place"]) { a, _ in a })
        case .swap: return Wire.text(["t": "swap"])
        case .got: return Wire.text(["t": "got"])
        case .busy: return Wire.text(["t": "busy"])
        case .ping: return Wire.text(["t": "ping"])
        case .bye: return Wire.text(["t": "bye"])
        }
    }
}
