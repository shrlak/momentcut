import Foundation

/// Plays the songs and the camera sounds as stereo Float32 samples, the same sound as the website.
///
/// Create it once, then call `render` from the block of an `AVAudioSourceNode`. `play`, `stop`, `beep` and `shutter` may be called
/// from another thread (always the same one): they only leave a message that the next `render` picks up. `render` never waits for a lock.
public final class MusicSynth: @unchecked Sendable {
    public let sampleRate: Double
    /// The music is calculated in blocks of this many samples; a change of song starts at the next block.
    static let block = 1024

    /// All notes of one song, ready to play.
    final class Score: @unchecked Sendable {
        let notes: [SynthNote]
        /// seconds until the next song begins
        let next: Double
        init(_ song: Song, _ band: SynthBand) {
            band.notes = []
            let end = scheduleSong(band, song)
            notes = band.notes.enumerated().sorted { ($0.element.start, $0.offset) < ($1.element.start, $1.offset) }.map(\.element)
            band.notes = []
            next = end + 60 / song.bpm * 2.5
        }
    }

    /// A note that sounds.
    private struct Voice {
        var note: SynthNote
        /// start in samples, not rounded
        var begin: Double
        /// first sample, first sample without a source, first sample without a filter tail
        var first: Int, stop: Int, end: Int
        var phase = (0.0, 0.0, 0.0, 0.0)
        var vibratoPhase = 0.0
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
    }

    /// One playlist. During a change of song two of them sound together.
    private final class Bus {
        let scores: [Score]
        var index = 0
        var nextNote = 0
        /// where the current song starts, in samples
        var origin: Double
        var voices: [Voice] = []
        var level: SynthRamp
        /// sample at which `level` counts from
        var levelAt: Int
        /// silent from this sample on
        var off = Int.max
        init(_ scores: [Score], origin: Double, level: SynthRamp, at: Int) {
            self.scores = scores; self.origin = origin; self.level = level; levelAt = at
            voices.reserveCapacity(192)
        }
    }

    private enum Message {
        case play([Score], fade: Double)
        case stop(fade: Double)
        case sound(SynthNote)
    }
    private let lock = NSLock()
    private var inbox: [Message] = []
    /// finished playlists; freed outside the audio thread
    private var finished: [Bus] = []

    private let band: SynthBand
    private let reverb: SynthReverb
    private var compressor: SynthCompressor
    private let waves = SynthWaves.shared

    // Everything below belongs to the audio thread.
    private var buses: [Bus] = []
    private var sounds: [Voice] = []
    private var isFirst = true
    private var musicAt = 0
    private var outAt = 0
    private var ready = 0
    private let left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, dry: UnsafeMutablePointer<Float>
    private let busMix: UnsafeMutablePointer<Double>, mix: UnsafeMutablePointer<Double>, voiceMix: UnsafeMutablePointer<Double>
    private let ramp: UnsafeMutablePointer<Double>, wobble: UnsafeMutablePointer<Double>

    /// `random` makes the noise of hall and drums; the tests pass a seeded one.
    public init(sampleRate: Double = 44100, random: (() -> Double)? = nil) {
        self.sampleRate = sampleRate
        let rand = random ?? Self.anyRandom
        reverb = SynthReverb(sampleRate: sampleRate, seconds: 3.2, block: Self.block, rand)
        compressor = SynthCompressor(sampleRate: sampleRate, thresholdDb: -18, ratio: 3)
        band = SynthBand(sampleRate: sampleRate, rand: rand)
        left = .allocate(capacity: Self.block); right = .allocate(capacity: Self.block); dry = .allocate(capacity: Self.block)
        busMix = .allocate(capacity: Self.block); mix = .allocate(capacity: Self.block); voiceMix = .allocate(capacity: Self.block)
        ramp = .allocate(capacity: Self.block); wobble = .allocate(capacity: Self.block)
        buses.reserveCapacity(16)
        sounds.reserveCapacity(16)
    }
    deinit {
        for p in [left, right, dry] { p.deallocate() }
        for p in [busMix, mix, voiceMix, ramp, wobble] { p.deallocate() }
        compressor.free()
    }

    // MARK: messages

    /// Fades to these songs in `fade` seconds and repeats them in turn.
    public func play(_ songs: [Song], fade: Double) {
        guard !songs.isEmpty else { return }
        let scores = songs.map { Score($0, band) }
        send(.play(scores, fade: max(0.05, fade)))
    }
    /// Fades the music out.
    public func stop(fade: Double = 1) { send(.stop(fade: max(0.05, fade))) }
    /// Starts a single sound at once.
    func playNow(_ note: SynthNote) { send(.sound(note)) }

    private func send(_ m: Message) {
        lock.lock()
        inbox.append(m)
        let old = finished
        finished = []
        lock.unlock()
        _ = old
    }

    // MARK: audio thread

    /// Writes the next `frames` samples of both sides.
    public func render(_ outLeft: UnsafeMutablePointer<Float>, _ outRight: UnsafeMutablePointer<Float>, _ frames: Int) {
        readInbox()
        var n = 0
        while n < frames {
            if ready == 0 {
                musicBlock()
                ready = Self.block
            }
            let count = min(ready, frames - n)
            let from = Self.block - ready
            (outLeft + n).update(from: left + from, count: count)
            (outRight + n).update(from: right + from, count: count)
            if !sounds.isEmpty {
                mix.update(repeating: 0, count: count)
                play(&sounds, outAt, count, mix)
                for i in 0..<count {
                    outLeft[n + i] += Float(mix[i])
                    outRight[n + i] += Float(mix[i])
                }
            }
            n += count
            outAt += count
            ready -= count
        }
    }

    private func readInbox() {
        guard lock.try() else { return }
        defer { lock.unlock() }
        if buses.contains(where: { $0.off <= musicAt }) {
            finished.append(contentsOf: buses.filter { $0.off <= musicAt })
            buses.removeAll { $0.off <= musicAt }
        }
        guard !inbox.isEmpty else { return }
        for m in inbox {
            switch m {
            case .sound(let note):
                sounds.append(voice(note, Double(outAt)))
            case .stop(let fade):
                fadeOut(fade)
            case .play(let scores, let fade):
                fadeOut(fade)
                let wait = isFirst ? 0.25 : 0.08
                isFirst = false
                let level = SynthRamp(from: 0.0001, (.linear, 0.9, fade))
                buses.append(Bus(scores, origin: Double(musicAt) + wait * sampleRate, level: level, at: musicAt))
            }
        }
        inbox.removeAll(keepingCapacity: true)
    }

    private func fadeOut(_ fade: Double) {
        for b in buses where b.off == Int.max {
            let now = b.level.value(at: Double(musicAt - b.levelAt) / sampleRate)
            b.level = SynthRamp(from: max(0.0001, min(0.9, now)), (.linear, 0.0001, fade))
            b.levelAt = musicAt
            b.off = musicAt + Int((fade + 0.6) * sampleRate)
        }
    }

    private func voice(_ note: SynthNote, _ origin: Double) -> Voice {
        let begin = origin + note.start * sampleRate
        // rounded up to a whole sample, but not because of a rounding error
        func whole(_ frame: Double) -> Int { Int(((frame * 1024).rounded() / 1024).rounded(.up)) }
        let stop = whole(begin + note.length * sampleRate)
        let tail = note.filter == nil ? 0 : Int(sampleRate / 50)
        return Voice(note: note, begin: begin, first: whole(begin), stop: stop, end: stop + tail)
    }

    /// Buses → hall → compressor → output level.
    private func musicBlock() {
        let count = Self.block
        dry.update(repeating: 0, count: count)
        for b in buses where b.off > musicAt {
            let end = Double(musicAt + count)
            while true {
                let score = b.scores[b.index]
                if b.nextNote == score.notes.count {
                    let next = b.origin + score.next * sampleRate
                    if next >= end { break }
                    b.origin = next
                    b.nextNote = 0
                    b.index = (b.index + 1) % b.scores.count
                    continue
                }
                let note = score.notes[b.nextNote]
                if b.origin + note.start * sampleRate >= end { break }
                b.voices.append(voice(note, b.origin))
                b.nextNote += 1
            }
            busMix.update(repeating: 0, count: count)
            play(&b.voices, musicAt, count, busMix)
            _ = b.level.fill(ramp, count, Double(musicAt - b.levelAt) / sampleRate, 1 / sampleRate)
            for i in 0..<count { dry[i] += Float(busMix[i] * ramp[i]) }
        }
        left.update(from: dry, count: count)
        right.update(from: dry, count: count)
        reverb.add(dry, left, right, 0.42)
        compressor.run(left, right, count, 0.55)
        musicAt += count
    }

    /// Adds all voices to `out` and drops the finished ones.
    private func play(_ voices: inout [Voice], _ at: Int, _ count: Int, _ out: UnsafeMutablePointer<Double>) {
        var i = 0
        while i < voices.count {
            play(&voices[i], at, count, out)
            if voices[i].end <= at + count {
                voices.swapAt(i, voices.count - 1)
                voices.removeLast()
            } else {
                i += 1
            }
        }
    }

    private func play(_ v: inout Voice, _ at: Int, _ count: Int, _ out: UnsafeMutablePointer<Double>) {
        let from = max(0, v.first - at), to = min(count, v.end - at)
        guard from < to else { return }
        let n = to - from, sounding = max(0, min(count, v.stop - at) - from)
        let time = (Double(at + from) - v.begin) / sampleRate, dt = 1 / sampleRate
        let own = voiceMix
        own.update(repeating: 0, count: n)

        if let noise = v.note.noise {
            addNoise(noise, Double(at + from) - v.begin, own, sounding)
        }
        var hasVibrato = false
        if let vibrato = v.note.vibrato {
            hasVibrato = true
            _ = vibrato.depth.fill(wobble, sounding, time, dt)
            if at + from == v.first { v.vibratoPhase = time * vibrato.rate }
            let step = vibrato.rate * dt
            for i in 0..<sounding {
                wobble[i] *= sin(2 * .pi * v.vibratoPhase)
                v.vibratoPhase += step
            }
            v.vibratoPhase = v.vibratoPhase.truncatingRemainder(dividingBy: 1)
            if at + from == v.first { startLate(wobble, sounding, at + from, 0) }
        }
        for (i, tone) in v.note.tones.enumerated() {
            var phase = i == 0 ? v.phase.0 : i == 1 ? v.phase.1 : i == 2 ? v.phase.2 : v.phase.3
            let begins = at + from == v.first
            addTone(tone, &phase, time, own, sounding, hasVibrato, begins ? at + from : nil)
            switch i {
            case 0: v.phase.0 = phase
            case 1: v.phase.1 = phase
            case 2: v.phase.2 = phase
            default: v.phase.3 = phase
            }
        }
        if let filter = v.note.filter { run(filter, &v, time, own, n) }
        if v.note.level.fill(ramp, n, time, dt) {
            let g = ramp[0]
            for i in 0..<n { out[from + i] += own[i] * g }
        } else {
            for i in 0..<n { out[from + i] += own[i] * ramp[i] }
        }
    }

    /// A moving pitch arrives late in Chromium: during the first 128-sample step of a tone, the pitch is read from the beginning of the
    /// step instead of the start of the tone. This gives drums and plucked strings their attack, so it is kept.
    private func startLate(_ values: UnsafeMutablePointer<Double>, _ count: Int, _ first: Int, _ before: Double) {
        let late = first % 128
        var i = min(128 - late, count) - 1
        while i >= 0 {
            values[i] = i < late ? before : values[i - late]
            i -= 1
        }
    }

    private func addNoise(_ noise: SynthNoise, _ position: Double, _ out: UnsafeMutablePointer<Double>, _ count: Int) {
        noise.samples.withUnsafeBufferPointer { s in
            var p = Int(max(0, position))
            let share = max(0, position) - Double(p)
            for i in 0..<count {
                guard p < s.count else { return }
                let a = Double(s[p]), b = p + 1 < s.count ? Double(s[p + 1]) : a
                out[i] += a + (b - a) * share
                p += 1
            }
        }
    }

    /// `phase` is a place in the wave table. `first` is the number of the sample when the tone starts in this block.
    private func addTone(_ tone: SynthNote.Tone, _ phase: inout Double, _ time: Double, _ out: UnsafeMutablePointer<Double>, _ count: Int,
                         _ hasVibrato: Bool, _ first: Int?) {
        guard count > 0 else { return }
        let size = Double(SynthWaves.size), scale = size / sampleRate
        let tune = tone.detune == 0 ? 1 : pow(2, tone.detune / 1200)
        let level = tone.level
        let still = tone.frequency.points.count == 1
        let steady = tone.frequency.fill(ramp, count, time, 1 / sampleRate) && !hasVibrato
        if let first {
            phase = 0
            if still && !hasVibrato {
                phase = (ramp[0] * tune * time * size).truncatingRemainder(dividingBy: size)
            } else if !still {
                startLate(ramp, count, first, tone.before)
            }
        }
        var p = phase
        var i = 0
        while i < count {
            // the pair of tables is chosen again every 16 samples while the pitch moves
            let end = steady ? count : min(count, i + 16)
            let (a, b, share) = waves.pick(tone.shape, (ramp[i] + (hasVibrato ? wobble[i] : 0)) * tune, sampleRate)
            let fixed = ramp[i] * tune * scale
            while i < end {
                let k = Int(p)
                let f = Float(p - Double(k))
                let x = a[k] + (a[k + 1] - a[k]) * f
                let y = b[k] + (b[k + 1] - b[k]) * f
                out[i] += Double(x + (y - x) * share) * level
                if steady {
                    p += fixed
                } else {
                    p += (ramp[i] + (hasVibrato ? wobble[i] : 0)) * tune * scale
                }
                if p >= size { p -= size }
                i += 1
            }
        }
        phase = p
    }

    private func run(_ filter: SynthFilter, _ v: inout Voice, _ time: Double, _ data: UnsafeMutablePointer<Double>, _ count: Int) {
        let steady = filter.frequency.fill(ramp, count, time, 1 / sampleRate)
        var f = filter.factors(ramp[0], sampleRate)
        var x1 = v.x1, x2 = v.x2, y1 = v.y1, y2 = v.y2
        for i in 0..<count {
            if !steady { f = filter.factors(ramp[i], sampleRate) }
            let x = data[i]
            let y = f.b0 * x + f.b1 * x1 + f.b2 * x2 - f.a1 * y1 - f.a2 * y2
            x2 = x1; x1 = x
            y2 = y1; y1 = y
            data[i] = y
        }
        v.x1 = x1; v.x2 = x2; v.y1 = y1; v.y2 = y2
    }
}
