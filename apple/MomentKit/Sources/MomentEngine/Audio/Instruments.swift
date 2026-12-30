import Foundation

// The small synth orchestra: strings, lead, music box, bass, timpani, sleigh bells, plucked strings, piano, brass, a drum kit and
// Korean percussion. Each function writes one note into the score; Synth.swift plays the score.

/// One note: tones or noise → filter → loudness curve. Times are seconds, `start` counts from the start of the song.
struct SynthNote {
    struct Tone {
        var shape: SynthWaves.Shape
        var frequency: SynthRamp
        /// Out of tune by this many hundredths of a semitone.
        var detune = 0.0
        var level = 1.0
        /// Pitch before the start time of a moving pitch: that of a new Web Audio oscillator (see `startLate` in Synth.swift).
        var before = 440.0
    }
    var start: Double
    /// Seconds until the sound source stops.
    var length: Double
    var tones: [Tone] = []
    var noise: SynthNoise?
    /// Speed in Hz and depth in Hz of the vibrato on all tones.
    var vibrato: (rate: Double, depth: SynthRamp)?
    var filter: SynthFilter?
    var level: SynthRamp
}

/// A short piece of noise.
final class SynthNoise: Sendable {
    let samples: [Float]
    init(_ samples: [Float]) { self.samples = samples }
}

/// Collects the notes of a song, and the noises that all songs share.
final class SynthBand {
    let sampleRate: Double
    let rand: Rand
    var notes: [SynthNote] = []
    private var sleighNoise: SynthNoise?, clickNoise: SynthNoise?, drumNoise: SynthNoise?

    init(sampleRate: Double, rand: @escaping Rand) { self.sampleRate = sampleRate; self.rand = rand }

    private func make(_ seconds: Double, _ fade: (Double) -> Double) -> SynthNoise {
        let len = Int(sampleRate * seconds)
        return SynthNoise((0..<len).map { Float((rand() * 2 - 1) * fade(1 - Double($0) / Double(len))) })
    }
    func bells() -> SynthNoise {
        if sleighNoise == nil { sleighNoise = make(0.12) { pow($0, 2) } }
        return sleighNoise!
    }
    func click() -> SynthNoise {
        if clickNoise == nil { clickNoise = make(0.09) { pow($0, 3) } }
        return clickNoise!
    }
    func drum() -> SynthNoise {
        if drumNoise == nil { drumNoise = make(0.3) { _ in 1 } }
        return drumNoise!
    }
}

/// Fade in, hold, fade out.
func env(_ atk: Double, _ dur: Double, _ rel: Double, _ vol: Double) -> SynthRamp {
    let hold = max(atk, dur)
    return SynthRamp(from: 0.0001, (.linear, vol, atk), (.set, vol, hold), (.exponential, 0.0001, hold + rel))
}
/// A hit: up in `atk`, gone after `len`.
private func hit(_ vol: Double, _ atk: Double, _ len: Double) -> SynthRamp {
    SynthRamp(from: 0.0001, (.exponential, vol, atk), (.exponential, 0.0001, len))
}
private func glide(_ from: Double, _ to: Double, _ time: Double) -> SynthRamp { SynthRamp(from: from, (.exponential, to, time)) }

func strings(_ out: SynthBand, _ f: Double, _ t: Double, _ dur: Double, _ vol: Double) {
    let tones = [-9.0, 0, 9].map { SynthNote.Tone(shape: .sawtooth, frequency: SynthRamp(f), detune: $0) }
    out.notes.append(SynthNote(start: t, length: dur + 1.1, tones: tones, filter: SynthFilter(kind: .lowpass, frequency: SynthRamp(1500), q: 0.5),
                               level: env(min(0.45, dur * 0.4), dur, 0.9, vol)))
}

func lead(_ out: SynthBand, _ f: Double, _ t: Double, _ dur: Double, _ vol: Double) {
    let tones = [
        SynthNote.Tone(shape: .sawtooth, frequency: SynthRamp(f), detune: -5, level: 0.5),
        SynthNote.Tone(shape: .sawtooth, frequency: SynthRamp(f), detune: 5, level: 0.5),
        SynthNote.Tone(shape: .triangle, frequency: SynthRamp(f), level: 0.8),
    ]
    let depth = SynthRamp(from: 0, (.linear, f * 0.005, min(0.4, dur)))
    out.notes.append(SynthNote(start: t, length: dur + 0.4, tones: tones, vibrato: (5.2, depth),
                               filter: SynthFilter(kind: .lowpass, frequency: SynthRamp(2600)), level: env(0.05, dur * 0.9, 0.3, vol)))
}

/// Glockenspiel and music box.
func glock(_ out: SynthBand, _ f: Double, _ t: Double, _ vol: Double) {
    let tones = [(1.0, 1.0), (2.76, 0.25), (5.4, 0.08)].map { SynthNote.Tone(shape: .sine, frequency: SynthRamp(f * $0.0), level: $0.1) }
    out.notes.append(SynthNote(start: t, length: 1.5, tones: tones, level: hit(vol, 0.004, 1.4)))
}

func bass(_ out: SynthBand, _ f: Double, _ t: Double, _ dur: Double, _ vol: Double) {
    let tones = [SynthNote.Tone(shape: .sawtooth, frequency: SynthRamp(f)), SynthNote.Tone(shape: .sine, frequency: SynthRamp(f))]
    out.notes.append(SynthNote(start: t, length: dur + 0.6, tones: tones, filter: SynthFilter(kind: .lowpass, frequency: SynthRamp(450)),
                               level: env(0.06, dur * 0.85, 0.5, vol)))
}

func timpani(_ out: SynthBand, _ f: Double, _ t: Double, _ vol: Double) {
    let tone = SynthNote.Tone(shape: .sine, frequency: glide(f * 1.6, f, 0.07))
    out.notes.append(SynthNote(start: t, length: 1.2, tones: [tone], level: hit(vol, 0.008, 1.1)))
}

func sleigh(_ out: SynthBand, _ t: Double, _ vol: Double) {
    out.notes.append(SynthNote(start: t, length: 0.12, noise: out.bells(), filter: SynthFilter(kind: .highpass, frequency: SynthRamp(6500)), level: SynthRamp(vol)))
}

/// Gayageum-like plucked string.
func pluck(_ out: SynthBand, _ f: Double, _ t: Double, _ dur: Double, _ vol: Double) {
    let len = min(2.4, dur * 1.6 + 0.5)
    let tones = [(SynthWaves.Shape.triangle, 1.0, 0.9), (.sine, 2, 0.35), (.sine, 3.01, 0.12)].map {
        SynthNote.Tone(shape: $0.0, frequency: glide(f * $0.1 * 1.012, f * $0.1, 0.06), level: $0.2)
    }
    let depth = SynthRamp(from: 0, (.set, 0, 0.22), (.linear, f * 0.008, min(len, 0.6)))
    out.notes.append(SynthNote(start: t, length: len, tones: tones, vibrato: (5, depth),
                               filter: SynthFilter(kind: .lowpass, frequency: SynthRamp(3200)), level: hit(vol, 0.004, len)))
}

/// Hourglass drum: deong (both sides), kung (left), deok (right).
func janggu(_ out: SynthBand, _ t: Double, _ kind: String) {
    let both = kind == "deong"
    if both || kind == "kung" {
        let tone = SynthNote.Tone(shape: .sine, frequency: both ? glide(120, 62, 0.12) : glide(190, 118, 0.12))
        out.notes.append(SynthNote(start: t, length: 0.5, tones: [tone], level: hit(both ? 0.32 : 0.2, 0.005, both ? 0.45 : 0.25)))
    }
    if both || kind == "deok" {
        out.notes.append(SynthNote(start: t, length: 0.09, noise: out.click(), filter: SynthFilter(kind: .bandpass, frequency: SynthRamp(2600), q: 1.4),
                                   level: SynthRamp(both ? 0.12 : 0.16)))
    }
}

/// Large gong (jing) or small gong (kkwaenggwari).
func metalHit(_ out: SynthBand, _ t: Double, _ kind: String) {
    if kind == "jing" {
        let tones = [180.0, 271, 393].map { SynthNote.Tone(shape: .sine, frequency: glide($0 * 1.01, $0, 0.8), before: $0) }
        out.notes.append(SynthNote(start: t, length: 3.25, tones: tones, level: hit(0.06, 0.04, 3.2)))
    } else {
        let tones = [1310.0, 1870, 2630, 3420].map { SynthNote.Tone(shape: .square, frequency: SynthRamp($0 * (1 + out.rand() * 0.01))) }
        out.notes.append(SynthNote(start: t, length: 0.27, tones: tones, level: hit(0.03, 0.002, 0.22)))
    }
}

func bukHit(_ out: SynthBand, _ t: Double, _ v: Double = 0.3) {
    let tone = SynthNote.Tone(shape: .sine, frequency: glide(95, 48, 0.18))
    out.notes.append(SynthNote(start: t, length: 0.55, tones: [tone], level: hit(v, 0.006, 0.5)))
}

func piano(_ out: SynthBand, _ f: Double, _ t: Double, _ dur: Double, _ vol: Double) {
    let len = min(3, max(0.6, dur * 1.3 + 0.4))
    let tones = [(SynthWaves.Shape.triangle, 1.0, 0.8, 0.0), (.sine, 2, 0.3, 3), (.sine, 3, 0.1, -3)].map {
        SynthNote.Tone(shape: $0.0, frequency: SynthRamp(f * $0.1), detune: $0.3, level: $0.2)
    }
    let level = SynthRamp(from: 0.0001, (.exponential, vol, 0.006), (.exponential, vol * 0.35, 0.25), (.exponential, 0.0001, len))
    out.notes.append(SynthNote(start: t, length: len + 0.05, tones: tones,
                               filter: SynthFilter(kind: .lowpass, frequency: glide(min(9000, f * 8), max(600, f * 2), 0.8)), level: level))
}

func brass(_ out: SynthBand, _ f: Double, _ t: Double, _ dur: Double, _ vol: Double) {
    let tones = [-6.0, 6].map { SynthNote.Tone(shape: .sawtooth, frequency: SynthRamp(f), detune: $0) }
    let opening = SynthRamp(from: f * 1.2, (.linear, f * 5, 0.08), (.linear, f * 3, max(0.1, dur * 0.8)))
    out.notes.append(SynthNote(start: t, length: dur + 0.3, tones: tones, filter: SynthFilter(kind: .lowpass, frequency: opening, q: 1.2),
                               level: env(0.04, dur * 0.88, 0.18, vol)))
}

func kick(_ out: SynthBand, _ t: Double, _ v: Double = 0.42) {
    let tone = SynthNote.Tone(shape: .sine, frequency: glide(140, 45, 0.12))
    out.notes.append(SynthNote(start: t, length: 0.35, tones: [tone], level: hit(v, 0.004, 0.32)))
}

func snare(_ out: SynthBand, _ t: Double, _ v: Double = 0.14) {
    out.notes.append(SynthNote(start: t, length: 0.2, noise: out.drum(), filter: SynthFilter(kind: .bandpass, frequency: SynthRamp(1800), q: 0.8),
                               level: glide(v, 0.0001, 0.18)))
    let tone = SynthNote.Tone(shape: .triangle, frequency: glide(220, 160, 0.08))
    out.notes.append(SynthNote(start: t, length: 0.12, tones: [tone], level: glide(v * 0.8, 0.0001, 0.1)))
}

func hat(_ out: SynthBand, _ t: Double, _ v: Double = 0.04) {
    out.notes.append(SynthNote(start: t, length: 0.06, noise: out.drum(), filter: SynthFilter(kind: .highpass, frequency: SynthRamp(7000)),
                               level: glide(v, 0.0001, 0.05)))
}

/// One bar of the drum kit with `m` beats.
func drumBar(_ out: SynthBand, _ x: Double, _ beat: Double, _ m: Int, _ kind: String) {
    switch kind {
    case "march":
        kick(out, x, 0.36)
        snare(out, x + beat, 0.1)
        if m > 2 { kick(out, x + beat * 2, 0.28) }
        if m > 3 {
            snare(out, x + beat * 3, 0.1)
            snare(out, x + beat * 3.5, 0.07)
        }
    case "swing":
        kick(out, x, 0.32)
        if m > 2 { kick(out, x + beat * 2, 0.26) }
        for b in stride(from: 1, to: m, by: 2) { snare(out, x + Double(b) * beat, 0.07) }
        for b in 0..<m {
            hat(out, x + Double(b) * beat, 0.035)
            hat(out, x + (Double(b) + 0.66) * beat, 0.022)
        }
    default:
        kick(out, x, 0.4)
        if m == 3 {
            snare(out, x + beat, 0.08)
            snare(out, x + beat * 2, 0.08)
        } else {
            snare(out, x + beat, 0.12)
            kick(out, x + beat * 2, 0.32)
            kick(out, x + beat * 2.5, 0.2)
            snare(out, x + beat * 3, 0.12)
        }
        for b in 0..<(m * 2) { hat(out, x + Double(b) * beat / 2, b % 2 == 1 ? 0.022 : 0.035) }
    }
}

/// Writes all notes of a song, starting at 0 seconds. Returns the length in seconds.
func scheduleSong(_ out: SynthBand, _ S: Song) -> Double {
    let beat = 60 / S.bpm, mul = pow(2, Double(S.oct))
    var t = 0.0
    for (n, b) in parseSeq(S.mel) {
        if n != "R" {
            let f = hz(n) * mul
            switch S.inst {
            case "pluck": pluck(out, f * 2, t, b * beat, 0.16)
            case "piano": piano(out, f, t, b * beat, 0.12)
            case "brass": brass(out, f, t, b * beat, 0.055)
            case "box": glock(out, f, t, 0.09)
            default: lead(out, f, t, b * beat, 0.07)
            }
            if S.pluck2 { pluck(out, f * 2, t, b * beat, 0.07) }
            if S.glock { glock(out, f * 2, t, 0.035) }
        }
        t += b * beat
    }
    let end = t
    t = 0
    var first = true
    for (c, b) in parseSeq(S.ch) {
        let dur = b * beat
        if let ch = CHORDS[c] {
            // chord notes from F up are played an octave lower
            func high(_ n: String) -> Bool { SEMI[n.first!]! >= 5 }
            for n in ch { strings(out, hz(n + (high(n) ? "3" : "4")), t, dur, 0.018 * S.pad) }
            strings(out, hz(ch[0] + "4") * (high(ch[0]) ? 1 : 2), t, dur, 0.008 * S.pad)
            bass(out, hz(ch[0] + "2"), t, dur, 0.11 * S.pad)
            if S.timp && (first || b >= 2) { timpani(out, hz(ch[0] + "2"), t, 0.22) }
        }
        first = false
        t += dur
    }
    if S.sleigh {
        var x = 0.0
        while x < end - 0.01 {
            sleigh(out, x, jsMod(jsRound(x / beat * 2), 2) != 0 ? 0.05 : 0.09)
            x += beat / 2
        }
    }
    if S.samul {
        var x = 0.0, bar = 0
        while x < end - 0.01 {
            if bar % 4 == 0 { metalHit(out, x, "jing") }
            bukHit(out, x, 0.26)
            bukHit(out, x + beat * 2, 0.14)
            for o in [0, 1, 1.5, 2, 2.5] { metalHit(out, x + o * beat, "kkw") }
            x += beat * 3
            bar += 1
        }
    }
    if S.janggu {
        var x = 0.0
        while x < end - 0.01 {
            janggu(out, x, "deong")
            janggu(out, x + beat, "kung")
            janggu(out, x + beat * 2, "deok")
            janggu(out, x + beat * 2.5, "deok")
            x += beat * 3
        }
    }
    if let drums = S.drums {
        var x = Double(S.pick) * beat
        while x < end - 0.01 {
            drumBar(out, x, beat, S.meter, drums)
            x += beat * Double(S.meter)
        }
    }
    return end
}
