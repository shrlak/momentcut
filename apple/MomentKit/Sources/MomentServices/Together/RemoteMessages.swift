import Foundation

/// 폰으로 셔터: what the phone asks for.
public enum RemoteCommand: Equatable, Sendable {
    case hello, ping, shoot, stop, retake
    case timer(Int)

    public init?(_ text: String) {
        guard let m = RemoteEvent.read(text) else { return nil }
        switch m["t"] as? String {
        case "hello": self = .hello
        case "ping": self = .ping
        case "shoot": self = .shoot
        case "stop": self = .stop
        case "retake": self = .retake
        case "timer": self = .timer(Wire.int(m["v"]) ?? Int(m["v"] as? String ?? "") ?? -1)
        default: return nil
        }
    }
    public var text: String {
        switch self {
        case .hello: Wire.text(["t": "hello", "v": 1])
        case .ping: Wire.text(["t": "ping"])
        case .shoot: Wire.text(["t": "shoot"])
        case .stop: Wire.text(["t": "stop"])
        case .retake: Wire.text(["t": "retake"])
        case .timer(let seconds): Wire.text(["t": "timer", "v": seconds])
        }
    }
}

/// What the camera device is doing, as the phone sees it.
public struct RemoteStatus: Equatable, Sendable {
    public enum Screen: String, Sendable { case cam, select, edit, other }
    public var screen = Screen.other
    public var isShooting = false
    /// Shots taken, and shots of the whole session.
    public var taken = 0, total = 8
    /// The number of the countdown, 0 without one.
    public var count = 0
    /// Manual timer: the camera waits for the shutter.
    public var isWaiting = false
    public var timer = 0
    /// The line under the camera, always Korean on the wire.
    public var label = ""
    /// The shot that is taken again, or nil.
    public var retake: Int?
    public var canRetake = false, canStart = false
    /// The camera device follows a friend's camera.
    public var isLedByFriend = false
    public init() {}
}

/// What the camera device tells the phone.
public enum RemoteEvent: Equatable, Sendable {
    case status(RemoteStatus)
    /// A shot was taken; 1-based.
    case shot(Int)
    case say(String)
    case busy, bye

    /// Messages longer than this are ignored by both sides.
    static let longest = 512
    static func read(_ text: String) -> [String: Any]? { text.utf16.count <= longest ? Wire.read(text) : nil }

    public init?(_ text: String) {
        guard let m = Self.read(text) else { return nil }
        func clamped(_ key: String, _ low: Int) -> Int { max(low, min(99, Wire.int(m[key]) ?? 0)) }
        switch m["t"] as? String {
        case "st":
            var s = RemoteStatus()
            s.screen = RemoteStatus.Screen(rawValue: m["scr"] as? String ?? "") ?? .other
            s.isShooting = Wire.flag(m["shooting"]); s.taken = clamped("n", 0)
            s.total = (Wire.int(m["total"]) ?? 0) == 0 ? 8 : clamped("total", 1)
            s.count = clamped("count", 0); s.isWaiting = Wire.flag(m["waiting"])
            let timer = Wire.int(m["timer"]) ?? 0
            s.timer = Preferences.timers.contains(timer) ? timer : 0
            s.label = String(Wire.string(m["label"]).prefix(60))
            s.retake = Wire.int(m["retake"]).flatMap { $0 >= 0 ? $0 : nil }
            s.canRetake = Wire.flag(m["canRetake"]); s.canStart = Wire.flag(m["canStart"]); s.isLedByFriend = Wire.flag(m["guest"])
            self = .status(s)
        case "shot": self = .shot(Wire.int(m["n"]) ?? 0)
        case "msg": self = .say(String(Wire.string(m["text"]).prefix(80)))
        case "busy": self = .busy
        case "bye": self = .bye
        default: return nil
        }
    }
    public var text: String {
        switch self {
        case .status(let s):
            Wire.text(["t": "st", "scr": s.screen.rawValue, "shooting": s.isShooting, "n": s.taken, "total": s.total, "count": s.count, "waiting": s.isWaiting,
                       "timer": s.timer, "label": String(s.label.prefix(60)), "retake": s.retake ?? -1, "canRetake": s.canRetake, "canStart": s.canStart, "guest": s.isLedByFriend])
        case .shot(let n): Wire.text(["t": "shot", "n": n])
        case .say(let text): Wire.text(["t": "msg", "text": String(text.prefix(80))])
        case .busy: Wire.text(["t": "busy"])
        case .bye: Wire.text(["t": "bye"])
        }
    }
}
