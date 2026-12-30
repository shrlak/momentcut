import Foundation

// 동작 셔터: a V sign or an open palm held for half a second, or the word "김치", presses the shutter.

/// A hand sign that presses the shutter.
public enum HandSign: String, Codable, Sendable {
    case victory = "Victory"
    case openPalm = "Open_Palm"
    public var label: String { self == .victory ? "✌️ 브이" : "✋ 손바닥" }

    /// Reads the sign from the 21 points of a hand, in a picture whose x and y have the same scale (either direction of y).
    /// Order as in MediaPipe: wrist, then four points per finger from the palm to the tip: thumb, index, middle, ring, little finger.
    /// The web app gets the sign ready-made from MediaPipe's recognizer; Vision on Apple devices gives only the points.
    public init?(points p: [(x: Double, y: Double)]) {
        guard p.count == 21 else { return nil }
        func far(_ a: Int, _ b: Int) -> Double { hypot(p[a].x - p[b].x, p[a].y - p[b].y) }
        /// Cosine of the bend at `b`: 1 = straight on.
        func straight(_ a: Int, _ b: Int, _ c: Int) -> Double {
            let l = far(a, b) * far(b, c)
            guard l > 0 else { return 0 }
            return ((p[b].x - p[a].x) * (p[c].x - p[b].x) + (p[b].y - p[a].y) * (p[c].y - p[b].y)) / l
        }
        let palm = far(0, 9)
        guard palm > 0 else { return nil }
        func open(_ first: Int) -> Bool {
            straight(first, first + 1, first + 3) > 0.8 && far(0, first + 3) > far(0, first + 1) * 1.12
        }
        func closed(_ first: Int) -> Bool { far(0, first + 3) < far(0, first + 1) * 1.05 }
        let gap = far(8, 12)
        if open(5), open(9), closed(13), closed(17), gap > palm * 0.3 { self = .victory; return }
        // the thumb points away from the little finger
        if open(5), open(9), open(13), open(17), far(4, 17) > far(2, 17) * 1.1 { self = .openPalm; return }
        return nil
    }
}

/// Decides from one look at a time (about six per second) when a held sign presses the shutter.
public struct SignHold: Sendable {
    public static let holdMs = 500.0, frameMs = 160.0, rearmMs = 450.0, cooldownMs = 1400.0, minScore = 0.6

    public enum Step: Equatable, Sendable {
        /// nothing new
        case none
        /// the sign is held: how far, 0…1
        case hold(HandSign, Double)
        /// press the shutter
        case fire(HandSign)
        /// the hold was broken off
        case lost
    }

    private var holdStart: Double?
    private var sign: HandSign?
    private var misses = 0
    /// After a shot the hand has to go down once.
    private var armed = true
    private var lastSeen = 0.0
    private var lastFire: Double?

    public init() {}

    /// For the comparison with the web app.
    var testState: String { "\(armed)" + (holdStart == nil ? "0" : "1") }

    /// Forgets the held sign (the camera was left, a countdown began).
    public mutating func reset() { holdStart = nil }

    /// `t` in milliseconds.
    public mutating func feed(_ seen: HandSign?, _ t: Double) -> Step {
        guard let seen else {
            misses += 1
            var step = Step.none
            if misses >= 2, holdStart != nil { holdStart = nil; step = .lost }
            if !armed, t - lastSeen >= Self.rearmMs { armed = true }
            return step
        }
        lastSeen = t
        misses = 0
        if !armed { return .none }
        if let lastFire, t - lastFire < Self.cooldownMs { return .none }
        if holdStart == nil || sign != seen { holdStart = t; sign = seen }
        let p = (t - holdStart!) / Self.holdMs
        if p >= 1 {
            armed = false
            holdStart = nil
            lastFire = t
            return .fire(seen)
        }
        return .hold(seen, p)
    }

    /// The surest of several recognized hands.
    public static func best(_ hands: [(sign: HandSign, score: Double)]) -> HandSign? {
        hands.filter { $0.score >= minScore }.reduce(nil as (sign: HandSign, score: Double)?) { top, g in
            top == nil || g.score > top!.score ? g : top
        }?.sign
    }
}

/// Whether someone said "김치" or "치즈", or the word of another language for it.
public func saidCheese(_ transcript: String) -> Bool {
    transcript.range(of: "김치|김\\s?치|치즈|kimchi|cheese|チーズ|茄子|patata|сыр", options: [.regularExpression, .caseInsensitive]) != nil
}
