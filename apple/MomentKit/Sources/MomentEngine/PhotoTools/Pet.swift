import Foundation

// 반려동물 모드: sounds that make a pet look at the camera, pet stickers and three pet frames.

// MARK: stickers

private func paw(_ c: Canvas2D, _ s: Double, _ col: String = "#6b4a2e") {
    c.save()
    c.fillStyle = col
    oval(c, 0, s * 0.12, s * 0.24, s * 0.2)
    for (x, y, r) in [(-0.27, -0.14, -0.35), (-0.1, -0.3, -0.12), (0.1, -0.3, 0.12), (0.27, -0.14, 0.35)] {
        oval(c, x * s, y * s, s * 0.09, s * 0.115, r)
    }
    c.restore()
}

private func oval(_ c: Canvas2D, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ turn: Double = 0, _ end: Double = 7) {
    c.beginPath()
    c.ellipse(x, y, rx, ry, turn, 0, end)
    c.fill()
}

private func disc(_ c: Canvas2D, _ x: Double, _ y: Double, _ r: Double) {
    c.beginPath()
    c.arc(x, y, r, 0, 7)
    c.fill()
}

private func triangle(_ c: Canvas2D, _ points: [(Double, Double)]) {
    c.beginPath()
    c.moveTo(points[0].0, points[0].1)
    c.lineTo(points[1].0, points[1].1)
    c.lineTo(points[2].0, points[2].1)
    c.closePath()
    c.fill()
}

private func bone(_ c: Canvas2D, _ s: Double) {
    let w = s * 0.34, h = s * 0.1, r = s * 0.11
    func knobs() {
        for (x, y) in [(-w, -h * 0.9), (-w, h * 0.9), (w, -h * 0.9), (w, h * 0.9)] {
            c.moveTo(x + r, y)
            c.arc(x, y, r, 0, 7)
        }
    }
    c.save()
    c.rotate(-0.5)
    c.fillStyle = "#fbf3e4"
    c.strokeStyle = "#b89a6e"
    c.lineWidth = s * 0.035
    c.beginPath()
    c.rect(-w, -h, w * 2, h * 2)
    knobs()
    c.fill()
    c.beginPath()
    knobs()
    c.stroke()
    c.fillRect(-w, -h + c.lineWidth / 2, w * 2, h * 2 - c.lineWidth)
    c.restore()
}

private func fish(_ c: Canvas2D, _ s: Double) {
    c.save()
    c.fillStyle = "#5aa7d6"
    c.strokeStyle = "#2f6f99"
    c.lineWidth = s * 0.03
    c.beginPath()
    c.moveTo(-s * 0.36, 0)
    c.quadraticCurveTo(-s * 0.05, -s * 0.28, s * 0.24, 0)
    c.quadraticCurveTo(-s * 0.05, s * 0.28, -s * 0.36, 0)
    c.fill()
    c.stroke()
    triangle(c, [(s * 0.2, 0), (s * 0.42, -s * 0.18), (s * 0.42, s * 0.18)])
    c.stroke()
    c.fillStyle = "#fff"
    disc(c, -s * 0.2, -s * 0.05, s * 0.05)
    c.fillStyle = "#16324a"
    disc(c, -s * 0.21, -s * 0.05, s * 0.025)
    c.strokeStyle = "rgba(255,255,255,.6)"
    c.beginPath()
    c.arc(-s * 0.02, 0, s * 0.1, -1, 1)
    c.stroke()
    c.restore()
}

private func yarn(_ c: Canvas2D, _ s: Double) {
    let r = s * 0.3
    c.save()
    c.fillStyle = "#e8627c"
    disc(c, 0, 0, r)
    c.strokeStyle = "rgba(120,20,40,.45)"
    c.lineWidth = s * 0.025
    c.save()
    c.beginPath()
    c.arc(0, 0, r, 0, 7)
    c.clip()
    for i in -3...3 {
        c.beginPath()
        c.ellipse(Double(i) * r * 0.22, 0, r * 0.35, r * 1.1, 0.6, 0, 7)
        c.stroke()
    }
    c.restore()
    c.strokeStyle = "#e8627c"
    c.lineWidth = s * 0.03
    c.beginPath()
    c.moveTo(r * 0.7, r * 0.7)
    c.bezierCurveTo(r * 1.3, r * 0.9, r * 0.9, r * 1.5, r * 1.5, r * 1.4)
    c.stroke()
    c.restore()
}

private func dog(_ c: Canvas2D, _ s: Double) {
    c.save()
    c.fillStyle = "#8a5a35"
    for k in [-1.0, 1] { oval(c, k * s * 0.3, -s * 0.04, s * 0.11, s * 0.24, k * 0.35) }
    c.fillStyle = "#e8c08f"
    oval(c, 0, 0, s * 0.3, s * 0.28)
    c.fillStyle = "#fbe6c8"
    oval(c, 0, s * 0.11, s * 0.15, s * 0.12)
    c.fillStyle = "#2a1a0e"
    for k in [-1.0, 1] { disc(c, k * s * 0.11, -s * 0.05, s * 0.035) }
    oval(c, 0, s * 0.05, s * 0.055, s * 0.04)
    c.strokeStyle = "#2a1a0e"
    c.lineWidth = s * 0.02
    c.beginPath()
    c.moveTo(0, s * 0.09)
    c.quadraticCurveTo(-s * 0.05, s * 0.16, -s * 0.09, s * 0.12)
    c.moveTo(0, s * 0.09)
    c.quadraticCurveTo(s * 0.05, s * 0.16, s * 0.09, s * 0.12)
    c.stroke()
    c.fillStyle = "#ef7d95"
    oval(c, 0, s * 0.17, s * 0.035, s * 0.045, 0, .pi)
    c.restore()
}

private func cat(_ c: Canvas2D, _ s: Double) {
    c.save()
    c.fillStyle = "#9aa3ad"
    for k in [-1.0, 1] { triangle(c, [(k * s * 0.3, -s * 0.05), (k * s * 0.24, -s * 0.36), (k * s * 0.06, -s * 0.2)]) }
    c.fillStyle = "#f2b6c4"
    for k in [-1.0, 1] { triangle(c, [(k * s * 0.24, -s * 0.12), (k * s * 0.22, -s * 0.28), (k * s * 0.12, -s * 0.18)]) }
    c.fillStyle = "#b9c1ca"
    oval(c, 0, s * 0.02, s * 0.31, s * 0.26)
    c.fillStyle = "#1d2430"
    for k in [-1.0, 1] { oval(c, k * s * 0.12, -s * 0.02, s * 0.035, s * 0.055) }
    c.fillStyle = "#ef7d95"
    triangle(c, [(-s * 0.035, s * 0.07), (s * 0.035, s * 0.07), (0, s * 0.11)])
    c.strokeStyle = "#4a5260"
    c.lineWidth = s * 0.015
    for k in [-1.0, 1] {
        for i in [-1.0, 0, 1] {
            c.beginPath()
            c.moveTo(k * s * 0.1, s * 0.1 + i * s * 0.02)
            c.lineTo(k * s * 0.36, s * 0.07 + i * s * 0.05)
            c.stroke()
        }
    }
    c.restore()
}

private func pawHeart(_ c: Canvas2D, _ s: Double) {
    c.save()
    c.fillStyle = "#ff6f91"
    c.beginPath()
    c.moveTo(0, s * 0.32)
    c.bezierCurveTo(-s * 0.5, -s * 0.02, -s * 0.24, -s * 0.42, 0, -s * 0.14)
    c.bezierCurveTo(s * 0.24, -s * 0.42, s * 0.5, -s * 0.02, 0, s * 0.32)
    c.fill()
    c.translate(0, s * 0.02)
    paw(c, s * 0.42, "#ffffff")
    c.restore()
}

/// Drawing of every pet sticker, centred on (0, 0) like those in `ART`.
let PET_ART: [String: (Canvas2D, Double) -> Void] = [
    "pet_paw": { c, s in paw(c, s) },
    "pet_paw_pink": { c, s in paw(c, s, "#e58aa8") },
    "pet_bone": bone, "pet_fish": fish, "pet_yarn": yarn, "pet_dog": dog, "pet_cat": cat, "pet_heart": pawHeart,
]

/// Pet stickers in the order of the tray, with their names.
public let PET_STICKERS: [(key: String, name: String)] = [
    ("pet_paw", "발자국"), ("pet_paw_pink", "분홍 발자국"), ("pet_bone", "뼈다귀"), ("pet_fish", "생선"),
    ("pet_yarn", "털실"), ("pet_dog", "강아지"), ("pet_cat", "고양이"), ("pet_heart", "발바닥 하트"),
]

// MARK: frames

/// The three pet frames as (name, frame), for "내 프레임".
public func petFrames(edition ed: String = "xmas", layout: String = "strip") -> [(name: String, cfg: FrameConfig)] {
    func feet(_ a: String, _ b: String) -> [FrameConfig.Pin] {
        let places: [(String, Double, Double, Double, Double)] = [(a, 0.075, 0.955, 44, -0.35), (b, 0.135, 0.985, 30, 0.3), (b, 0.865, 0.985, 30, -0.3), (a, 0.925, 0.955, 44, 0.35)]
        return places.enumerated().map { i, p in
            var pin = FrameConfig.Pin(id: "pet\(i)")
            (pin.a, pin.x, pin.y, pin.s, pin.r) = (p.0, p.1, p.2, p.3, p.4)
            return pin
        }
    }
    func frame(_ title: String, _ message: String, _ mood: String, _ bg: (mode: String, c1: String, c2: String, angle: Double, size: Double),
               _ titleColor: String, _ textColor: String, _ pins: [FrameConfig.Pin]) -> FrameConfig {
        var c = cfgFromPreset(edition(ed).first)
        c.layout = layout
        c.preset = ""
        c.bg = "studio"
        var fx = FrameConfig.BackgroundFx()
        (fx.mode, fx.c1, fx.c2, fx.angle, fx.size, fx.on) = (bg.mode, bg.c1, bg.c2, bg.angle, bg.size, true)
        c.bgFx = fx
        c.top = []
        c.corner = "none"
        c.bottom = "none"
        c.titleText = Engine.translate(title)
        c.message = Engine.translate(message)
        c.titleColor = titleColor
        c.textColor = textColor
        c.mood = mood
        c.frameStickers = pins
        return c
    }
    return [
        ("멍멍 발자국", frame("멍멍 네컷", "우리 강아지랑", "bright", ("dots", "#fff4e0", "#f3cf98", 0, 22), "#7a4a1e", "#6b4a2b", feet("pet_paw", "pet_bone"))),
        ("냥냥 생선", frame("냥냥 네컷", "우리 고양이랑", "calm", ("stripes", "#e6f1fb", "#d2e5f6", 45, 26), "#2f5d8a", "#3a4f66", feet("pet_fish", "pet_yarn"))),
        ("산책 가자", frame("산책 가자!", "오늘도 같이 걸어요", "cozy", ("grad", "#e2f5e9", "#a9dcc1", 180, 28), "#2e6b4a", "#2f5a44", feet("pet_heart", "pet_paw_pink"))),
    ]
}

// MARK: sounds

/// The sounds that make a pet look up, played just before each shot.
public enum PetSound: String, Codable, CaseIterable, Sendable {
    case mix, squeak, whistle, chime, bell, kiss

    public var name: String {
        switch self {
        case .mix: "골고루"
        case .squeak: "삑삑"
        case .whistle: "휘파람"
        case .chime: "이리 와"
        case .bell: "딸랑"
        case .kiss: "쪽쪽"
        }
    }

    /// The sound for the n-th time (from 0): "골고루" goes through all of them.
    public func turn(_ n: Int) -> PetSound {
        self == .mix ? [.squeak, .chime, .whistle, .kiss, .bell][n % 5] : self
    }

    /// Seconds it lasts.
    var length: Double {
        switch self {
        case .mix: 0
        case .squeak: 0.32
        case .whistle, .bell: 0.6
        case .chime: 1
        case .kiss: 0.42
        }
    }

    /// One tone that may glide from `f0` to `f1`.
    private static func tone(_ shape: SynthWaves.Shape, _ f0: Double, _ f1: Double, _ t: Double, _ dur: Double, _ peak: Double, _ atk: Double, _ volume: Double) -> SynthNote {
        // a level pitch is written as a move too, because the web app schedules it (see `startLate` in Synth.swift)
        let pitch = f1 == f0 ? SynthRamp(from: f0, (.linear, f0, dur)) : SynthRamp(from: f0, (.exponential, f1, dur * 0.9))
        return SynthNote(start: t, length: dur + 0.05, tones: [SynthNote.Tone(shape: shape, frequency: pitch)], level: swell(peak, atk, dur, volume))
    }
    private static func swell(_ peak: Double, _ atk: Double, _ dur: Double, _ volume: Double) -> SynthRamp {
        SynthRamp(from: 0.0001 * volume, (.exponential, max(0.0002, peak) * volume, atk), (.exponential, 0.0001 * volume, dur))
    }

    func notes(_ volume: Double) -> [SynthNote] {
        switch self {
        case .mix: return []
        case .squeak:   // a squeaky toy: two quick rising chirps
            return [0, 0.16].flatMap { d in
                [Self.tone(.triangle, 1600, 2900, d, 0.11, 0.5, 0.008, volume), Self.tone(.sine, 3200, 5600, d, 0.1, 0.12, 0.01, volume)]
            }
        case .whistle:   // up, then a little down
            let pitch = SynthRamp(from: 1300, (.exponential, 2500, 0.24), (.exponential, 1700, 0.5))
            return [SynthNote(start: 0, length: 0.6, tones: [SynthNote.Tone(shape: .sine, frequency: pitch)],
                              vibrato: (rate: 7, depth: SynthRamp(40)), level: Self.swell(0.45, 0.04, 0.55, volume))]
        case .chime:   // three bell notes: E6, C6, G6
            return [(1318.5, 0.0), (1046.5, 0.2), (1568.0, 0.4)].flatMap { (f: Double, d: Double) -> [SynthNote] in
                [Self.tone(.sine, f, f, d, 0.6, 0.36, 0.005, volume), Self.tone(.sine, f * 2.01, f * 2.01, d, 0.35, 0.1, 0.005, volume),
                 Self.tone(.sine, f * 3.98, f * 3.98, d, 0.18, 0.04, 0.003, volume)]
            }
        case .bell:   // a jingle bell shaken four times
            return (0..<4).flatMap { i in
                let odd = Double(i % 2)
                return [2650.0, 3970, 5310, 6800].enumerated().map { j, f in
                    let pitch = f * (1 + odd * 0.012)
                    return Self.tone(.sine, pitch, pitch, Double(i) * 0.085 + odd * 0.01, 0.28 - Double(j) * 0.05, 0.22 / Double(j + 1), 0.002, volume)
                }
            }
        case .kiss:   // quick chirps that cats often turn to
            return (0..<5).map { Self.tone(.sine, 3400, 5200, Double($0) * 0.075, 0.035, 0.35, 0.003, volume) }
        }
    }
}

extension MusicSynth {
    /// Plays a pet sound now. `volume` 0.2…1; `turn` counts the shots, for "골고루".
    public func play(_ sound: PetSound, volume: Double = 0.8, turn: Int = 0) {
        for note in sound.turn(turn).notes(min(1, max(0.2, volume))) { playNow(note) }
    }
}
