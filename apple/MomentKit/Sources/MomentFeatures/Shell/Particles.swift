import Foundation
import MomentEngine

/// The snow, petals, hearts and confetti behind the home screen: a port of `snow()` in index.html, numbers only.
/// The view draws `shapes` on a canvas once per display frame, after `step`.
public struct Particles: Sendable {
    public enum Shape: Equatable, Sendable {
        /// radius
        case circle
        /// radii `size` and `size * 0.6`
        case petal
        /// `heartPath` of the engine, `size` wide
        case heart
        /// a rectangle `size` wide and `height` high around its middle
        case paper(height: Double)
        /// a star with four points; `size` is the outer radius, the inner one a quarter of it
        case star
    }
    public struct Item: Equatable, Sendable {
        public var shape: Shape
        /// Middle, in parts of the page's width and height; may lie a little outside.
        public var x, y: Double
        /// In points
        public var size: Double
        /// In radians
        public var angle: Double
        public var opacity: Double
        /// "#rrggbb", with the tint of the frame already mixed in
        public var color: String
    }

    private struct Body: Sendable { var x, y, speed, phase, turn, spin, size: Double; var index: Int }
    public let edition: String
    private var flakes: [Body] = [], petals: [Body] = [], hearts: [Body] = [], confetti: [Body] = []
    private var random: any RandomNumberGenerator & Sendable
    private var time = 0.0

    public init(edition: String, random: any RandomNumberGenerator & Sendable = SystemRandomNumberGenerator()) {
        self.edition = edition; self.random = random
        func bodies(_ count: Int, speed: ClosedRange<Double>, size: ClosedRange<Double>, turn: ClosedRange<Double>, spin: Double, _ r: inout any RandomNumberGenerator & Sendable) -> [Body] {
            (0..<count).map { i in
                Body(x: .random(in: 0..<1, using: &r), y: .random(in: 0..<1, using: &r), speed: .random(in: speed, using: &r), phase: .random(in: 0..<7, using: &r),
                     turn: .random(in: turn, using: &r), spin: .random(in: -spin / 2...spin / 2, using: &r), size: .random(in: size, using: &r), index: i)
            }
        }
        switch edition {
        case "xmas", "ny":
            flakes = bodies(140, speed: 0.25...0.85, size: 0.8...3.4, turn: 0...0, spin: 0, &self.random)
            if edition == "ny" { petals = bodies(34, speed: 0.3...0.9, size: 3...6, turn: 0...7, spin: 0.03, &self.random) }
        case "val": hearts = bodies(30, speed: 0.3...0.8, size: 5...10, turn: -0.3...0.3, spin: 0, &self.random)
        case "grad", "bday": confetti = bodies(60, speed: 0.35...0.95, size: 3...6, turn: 0...7, spin: 0.08, &self.random)
        default: break
        }
    }
    /// Nothing falls in 일반.
    public var isEmpty: Bool { flakes.isEmpty && petals.isEmpty && hearts.isEmpty && confetti.isEmpty }

    /// Moves everything by `seconds`. The website moves a fixed way per frame at 60 frames a second.
    public mutating func step(_ seconds: Double) {
        let frames = min(seconds, 0.1) * 60
        time += min(seconds, 0.1) * 1000
        let time = time
        func fall(_ list: inout [Body], _ way: Double, _ wave: Double, _ sway: Double, _ edge: Double, _ r: inout any RandomNumberGenerator & Sendable) {
            for i in list.indices {
                list[i].y += list[i].speed * way * frames
                list[i].x += sin(time / wave + list[i].phase) * sway * frames
                list[i].turn += list[i].spin * frames
                if list[i].y > 1 + edge { list[i].y = -edge; list[i].x = .random(in: 0..<1, using: &r) }
            }
        }
        fall(&flakes, 0.0012, 1600, 0.00025, 0.02, &random)
        fall(&petals, 0.0009, 1900, 0.0004, 0.03, &random)
        fall(&hearts, 0.0008, 2100, 0.0004, 0.04, &random)
        fall(&confetti, 0.0009, 1700, 0.0004, 0.03, &random)
    }

    /// Everything to draw now, back to front.
    public func items(_ tint: Ambience) -> [Item] {
        let isNewYear = edition == "ny"
        var all: [Item] = []
        let snow = tint.mix(isNewYear ? "#c9a86a" : "#a3b4cb")
        // The website draws snow in a colour of 85 % and new year's gold dust in one of 80 %.
        for f in flakes where !isNewYear || f.index % 3 == 0 {
            all.append(Item(shape: .circle, x: f.x, y: f.y, size: f.size * (isNewYear ? 0.8 : 1), angle: 0, opacity: ((isNewYear ? 0.18 : 0.22) + f.size / 9) * (isNewYear ? 0.8 : 0.85), color: snow))
        }
        let pinks = ["#e8a3b5", "#f2c4cf", "#d98ca2", "#efb6c4"].map { tint.mix($0) }
        for p in petals { all.append(Item(shape: .petal, x: p.x, y: p.y, size: p.size, angle: p.turn, opacity: 0.42, color: pinks[p.index % 4])) }
        let reds = ["#d9798f", "#e9a9b7", "#b8456a", "#c45c78"].map { tint.mix($0) }
        for h in hearts { all.append(Item(shape: .heart, x: h.x, y: h.y, size: h.size * 2, angle: h.turn + sin(time / 1500 + h.phase) * 0.25, opacity: 0.36, color: reds[h.index % 4])) }
        let papers = (edition == "grad" ? ["#b99560", "#d6bd8a", "#2c4f8f", "#7f9be0", "#b99560"] : ["#e0a84a", "#d9668a", "#5fa8d3", "#9a7ad6", "#5fbf8f"]).map { tint.mix($0) }
        for c in confetti where edition == "bday" || c.index % 3 != 2 {
            all.append(Item(shape: .paper(height: c.size * 0.7 * abs(cos(c.turn * 1.3)) + 1), x: c.x, y: c.y, size: c.size * 2, angle: c.turn, opacity: 0.45, color: papers[c.index % 5]))
        }
        if edition == "bday" {
            let gold = tint.mix("#d9b56a")
            for c in confetti.prefix(14) {
                let glow = 0.5 + 0.5 * sin(time / 400 + c.phase * 3)
                all.append(Item(shape: .star, x: (c.phase * 0.137).truncatingRemainder(dividingBy: 1), y: (c.phase * 0.291 + Double(c.index) * 0.07).truncatingRemainder(dividingBy: 1),
                                size: 3 + glow * 4, angle: 0, opacity: 0.2 + glow * 0.45, color: gold))
            }
        }
        return all
    }
}
