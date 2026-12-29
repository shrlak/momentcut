import Foundation

// Building blocks of the synthesiser. Each one follows the Web Audio node of the same kind as Chromium implements it, so that the
// app and the website play the same sound: band-limited oscillators, parameter ramps, filters, reverb and compressor.

/// A value over time, like an `AudioParam` with set, linear and exponential steps. Times are seconds from the start of the note.
struct SynthRamp {
    enum Step { case set, linear, exponential }
    private(set) var points: [(time: Double, value: Double, step: Step)]

    /// A value that never changes.
    init(_ value: Double) { points = [(0, value, .set)] }
    /// Starts at `from`, then moves in the given steps.
    init(from: Double, _ steps: (Step, Double, Double)...) {
        points = [(0, from, .set)] + steps.map { (time: $0.2, value: $0.1, step: $0.0) }
    }

    /// Value at `x` seconds.
    func value(at x: Double) -> Double {
        var one = 0.0
        withUnsafeMutablePointer(to: &one) { _ = fill($0, 1, x, 1) }
        return one
    }

    /// Writes `count` values starting at `x` seconds, `dt` apart. Returns true when all of them are the same.
    func fill(_ out: UnsafeMutablePointer<Double>, _ count: Int, _ x: Double, _ dt: Double) -> Bool {
        points.withUnsafeBufferPointer { p in
            var i = 0
            while i + 1 < p.count, p[i + 1].time <= x { i += 1 }
            var n = 0
            var same = true
            while n < count {
                let from = p[i]
                let now = x + Double(n) * dt
                guard i + 1 < p.count else {
                    if n > 0, out[n - 1] != from.value { same = false }
                    for j in n..<count { out[j] = from.value }
                    return same
                }
                let to = p[i + 1]
                // samples before the next point
                let left = Int(((to.time - now) / dt).rounded(.up))
                let end = left < count - n ? n + max(left, 0) : count
                if end > n {
                    switch to.step {
                    case .set:
                        if n > 0, out[n - 1] != from.value { same = false }
                        for j in n..<end { out[j] = from.value }
                    case .linear:
                        same = false
                        let slope = (to.value - from.value) / (to.time - from.time)
                        for j in n..<end { out[j] = from.value + slope * (x + Double(j) * dt - from.time) }
                    case .exponential:
                        same = false
                        let ratio = to.value / from.value
                        var v = from.value * pow(ratio, max(0, now - from.time) / (to.time - from.time))
                        let step = pow(ratio, dt / (to.time - from.time))
                        for j in n..<end { out[j] = v; v *= step }
                    }
                    n = end
                }
                i += 1
            }
            return same
        }
    }
}

/// In-place complex FFT for power-of-two sizes. No memory is requested while it runs.
final class SynthFFT {
    let size: Int
    private let cosine: UnsafeMutablePointer<Float>
    private let sine: UnsafeMutablePointer<Float>
    private let order: [Int]

    init(_ size: Int) {
        self.size = size
        cosine = .allocate(capacity: size)
        sine = .allocate(capacity: size)
        // the factors of every stage one after the other: 1, 2, 4 … size/2 values
        var at = 0
        var half = 1
        while half < size {
            for k in 0..<half {
                let a = Double.pi * Double(k) / Double(half)
                cosine[at] = Float(cos(a))
                sine[at] = Float(-sin(a))
                at += 1
            }
            half *= 2
        }
        let bits = size.trailingZeroBitCount
        order = (0..<size).map { i in
            var r = 0
            for b in 0..<bits where i & (1 << b) != 0 { r |= 1 << (bits - 1 - b) }
            return r
        }
    }
    deinit { cosine.deallocate(); sine.deallocate() }

    /// Forward transform. For the inverse, swap `re` and `im` and divide by `size`.
    func run(_ re: UnsafeMutablePointer<Float>, _ im: UnsafeMutablePointer<Float>) {
        order.withUnsafeBufferPointer { o in
            for i in 0..<size where o[i] > i {
                let j = o[i]
                let a = re[i], b = im[i]
                re[i] = re[j]; im[i] = im[j]
                re[j] = a; im[j] = b
            }
        }
        var half = 1
        var at = 0
        while half < size {
            let c = cosine + at, s = sine + at
            var start = 0
            while start < size {
                let r0 = re + start, i0 = im + start
                let r1 = r0 + half, i1 = i0 + half
                for k in 0..<half {
                    let tr = r1[k] * c[k] - i1[k] * s[k]
                    let ti = r1[k] * s[k] + i1[k] * c[k]
                    r1[k] = r0[k] - tr
                    i1[k] = i0[k] - ti
                    r0[k] += tr
                    i0[k] += ti
                }
                start += half * 2
            }
            at += half
            half *= 2
        }
    }
}

/// Wave forms without aliasing: one table per third of an octave, each with only the overtones that fit.
final class SynthWaves: @unchecked Sendable {
    enum Shape: Int, CaseIterable { case sine, sawtooth, square, triangle }
    static let size = 4096
    static let ranges = 36
    static let shared = SynthWaves()

    /// shape × range × (size + 1) samples; the extra one repeats the first
    private let table: UnsafeMutablePointer<Float>

    private init() {
        let size = Self.size, half = size / 2
        table = .allocate(capacity: Shape.allCases.count * Self.ranges * (size + 1))
        let fft = SynthFFT(size)
        let re = UnsafeMutablePointer<Float>.allocate(capacity: size), im = UnsafeMutablePointer<Float>.allocate(capacity: size)
        defer { re.deallocate(); im.deallocate() }
        for shape in Shape.allCases {
            var scale: Float = 1
            for range in 0..<Self.ranges {
                let partials = Int(pow(2, -Double(range) / 3) * Double(half))
                re.update(repeating: 0, count: size)
                im.update(repeating: 0, count: size)
                for n in 1..<half where n <= max(1, partials) {
                    im[n] = -Float(Self.overtone(shape, n))
                }
                fft.run(im, re)   // swapped: inverse transform, the wave ends up in re
                let out = start(shape, range)
                if range == 0 {
                    var peak: Float = 0
                    for i in 0..<size { peak = max(peak, abs(re[i])) }
                    scale = 1 / peak
                }
                for i in 0..<size { out[i] = re[i] * scale }
                out[size] = out[0]
            }
        }
    }

    /// Strength of the n-th sine overtone.
    private static func overtone(_ shape: Shape, _ n: Int) -> Double {
        let f = 2 / (Double(n) * .pi)
        switch shape {
        case .sine: return n == 1 ? 1 : 0
        case .sawtooth: return n % 2 == 1 ? f : -f
        case .square: return n % 2 == 1 ? 2 * f : 0
        case .triangle:
            if n % 2 == 0 { return 0 }
            return (n - 1) / 2 % 2 == 1 ? -2 * f * f : 2 * f * f
        }
    }

    func start(_ shape: Shape, _ range: Int) -> UnsafeMutablePointer<Float> {
        table + (shape.rawValue * Self.ranges + range) * (Self.size + 1)
    }

    /// The two tables for a frequency and how much of the second one is heard.
    func pick(_ shape: Shape, _ frequency: Double, _ sampleRate: Double) -> (UnsafeMutablePointer<Float>, UnsafeMutablePointer<Float>, Float) {
        let lowest = sampleRate / Double(Self.size)
        let ratio = frequency > 0 ? frequency / lowest : 0.5
        let range = min(max(1 + log2(ratio) * 3, 0), Double(Self.ranges - 1))
        let a = Int(range)
        let b = min(a + 1, Self.ranges - 1)
        return (start(shape, a), start(shape, b), Float(range - Double(a)))
    }
}

/// Low-, high- and band-pass filter of a note.
struct SynthFilter {
    enum Kind { case lowpass, highpass, bandpass }
    var kind: Kind
    var frequency: SynthRamp
    /// Decibels for low- and high-pass, a plain factor for band-pass (as in Web Audio).
    var q = 1.0

    struct Factors { var b0 = 0.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0 }

    func factors(_ frequency: Double, _ sampleRate: Double) -> Factors {
        let w = 2 * Double.pi * min(max(frequency / sampleRate, 0), 0.5)
        let c = cos(w), s = sin(w)
        let alpha = kind == .bandpass ? s / (2 * q) : s / (2 * pow(10, q / 20))
        let n = 1 / (1 + alpha)
        var f = Factors(a1: -2 * c * n, a2: (1 - alpha) * n)
        switch kind {
        case .lowpass: f.b1 = (1 - c) * n; f.b0 = f.b1 / 2; f.b2 = f.b0
        case .highpass: f.b1 = -(1 + c) * n; f.b0 = -f.b1 / 2; f.b2 = f.b0
        case .bandpass: f.b0 = alpha * n; f.b2 = -f.b0
        }
        return f
    }
}

/// The hall: 3.2 seconds of fading noise, different on both sides. Convolution in blocks of `block` samples.
final class SynthReverb {
    private let block: Int
    private let parts: Int
    private let fft: SynthFFT
    /// left + i·right of the hall, one spectrum per block
    private let hallRe: UnsafeMutablePointer<Float>, hallIm: UnsafeMutablePointer<Float>
    /// spectra of the last input blocks
    private let pastRe: UnsafeMutablePointer<Float>, pastIm: UnsafeMutablePointer<Float>
    private let sumRe: UnsafeMutablePointer<Float>, sumIm: UnsafeMutablePointer<Float>
    private let last: UnsafeMutablePointer<Float>
    private var newest = 0

    init(sampleRate: Double, seconds: Double, block: Int, _ rand: () -> Double) {
        self.block = block
        let len = Int(sampleRate * seconds), size = block * 2
        parts = (len + block - 1) / block
        fft = SynthFFT(size)
        func zeros(_ n: Int) -> UnsafeMutablePointer<Float> {
            let p = UnsafeMutablePointer<Float>.allocate(capacity: n)
            p.initialize(repeating: 0, count: n)
            return p
        }
        hallRe = zeros(size * parts); hallIm = zeros(size * parts)
        pastRe = zeros(size * parts); pastIm = zeros(size * parts)
        sumRe = zeros(size); sumIm = zeros(size); last = zeros(block)

        func side() -> [Float] {
            (0..<len).map { i in Float((rand() * 2 - 1) * pow(1 - Double(i) / Double(len), 2.6)) }
        }
        let left = side(), right = side()
        // Web Audio brings every hall to the same loudness
        var power = 0.0
        for v in left { power += Double(v) * Double(v) }
        for v in right { power += Double(v) * Double(v) }
        power = max((power / Double(2 * len)).squareRoot(), 0.000125)
        let scale = Float(1 / power * pow(10, -58 * 0.05) * 44100 / sampleRate) / Float(size)
        for i in 0..<len {
            let at = i / block * size + i % block
            hallRe[at] = left[i] * scale
            hallIm[at] = right[i] * scale
        }
        for p in 0..<parts { fft.run(hallRe + p * size, hallIm + p * size) }
    }
    deinit { for p in [hallRe, hallIm, pastRe, pastIm, sumRe, sumIm, last] { p.deallocate() } }

    /// Adds the echo of one block, times `level`, to both sides.
    func add(_ input: UnsafePointer<Float>, _ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ level: Float) {
        let size = block * 2
        newest = newest == 0 ? parts - 1 : newest - 1
        let re = pastRe + newest * size, im = pastIm + newest * size
        re.update(from: last, count: block)
        (re + block).update(from: input, count: block)
        im.update(repeating: 0, count: size)
        last.update(from: input, count: block)
        fft.run(re, im)
        sumRe.update(repeating: 0, count: size)
        sumIm.update(repeating: 0, count: size)
        for p in 0..<parts {
            var at = newest + p
            if at >= parts { at -= parts }
            let ar = pastRe + at * size, ai = pastIm + at * size
            let br = hallRe + p * size, bi = hallIm + p * size
            for k in 0..<size {
                sumRe[k] += ar[k] * br[k] - ai[k] * bi[k]
                sumIm[k] += ar[k] * bi[k] + ai[k] * br[k]
            }
        }
        fft.run(sumIm, sumRe)   // swapped: inverse
        for i in 0..<block {
            left[i] += sumRe[block + i] * level
            right[i] += sumIm[block + i] * level
        }
    }
}

/// The dynamics compressor of Chromium: soft knee, 6 ms look-ahead, release that adapts to the loudness, automatic make-up gain.
struct SynthCompressor {
    private let k: Double
    private let threshold: Double, kneeEnd: Double, kneeEndDb: Double, kneeOutDb: Double, slope: Double
    private let makeUp: Double
    private let attackFrames: Double, satReleaseFrames: Double
    private let release: (Double, Double, Double, Double, Double)
    private let delay: UnsafeMutablePointer<Float>
    private let delayFrames: Int
    private var at = 0
    private var detector = 0.0, gain = 1.0, maxAttackDb = -1.0

    private static func db(_ v: Double) -> Double { v > 0 ? 20 * log10(v) : -1000 }
    private static func linear(_ v: Double) -> Double { pow(10, 0.05 * v) }
    private static func knee(_ x: Double, _ k: Double, _ threshold: Double) -> Double {
        x < threshold ? x : threshold + (1 - exp(-k * (x - threshold))) / k
    }

    init(sampleRate: Double, thresholdDb: Double, kneeDb: Double = 30, ratio: Double, attack: Double = 0.003, releaseTime: Double = 0.25) {
        let t = Self.linear(thresholdDb)
        let endDb = thresholdDb + kneeDb, end = Self.linear(endDb)
        // the knee must end with the slope of the ratio
        var low = 0.1, high = 10000.0, k = 5.0
        for _ in 0..<15 {
            let a = Self.db(Self.knee(end, k, t)), b = Self.db(Self.knee(end * 1.001, k, t))
            let s = end < t ? 1 : (b - a) / (Self.db(end * 1.001) - Self.db(end))
            if s < 1 / ratio { high = k } else { low = k }
            k = (low * high).squareRoot()
        }
        self.k = k
        threshold = t; kneeEnd = end; kneeEndDb = endDb; slope = 1 / ratio
        kneeOutDb = Self.db(Self.knee(end, k, t))
        let full = 1 < end ? Self.knee(1, k, t) : Self.linear(kneeOutDb + slope * -endDb)
        makeUp = pow(1 / full, 0.6)
        attackFrames = max(0.001, attack) * sampleRate
        satReleaseFrames = 0.0025 * sampleRate
        let r = sampleRate * releaseTime
        let y1 = r * 0.09, y2 = r * 0.16, y3 = r * 0.42, y4 = r * 0.98
        // curve through the four release zones
        let a = y1
        let b = -1.5788320352845888 * y1 + 2.3305837032074286 * y2 - 0.9141194204840429 * y3 + 0.1623677525612032 * y4
        let c = 0.5334142869106424 * y1 - 1.272736789213631 * y2 + 0.9258856042207512 * y3 - 0.18656310191776226 * y4
        let d = 0.08783463138207234 * y1 - 0.1694162967925622 * y2 + 0.08588057951595272 * y3 - 0.00429891410546283 * y4
        let e = -0.042416883008123074 * y1 + 0.1115693827987602 * y2 - 0.09764676325265872 * y3 + 0.028494263462021576 * y4
        release = (a, b, c, d, e)
        delayFrames = Int(0.006 * sampleRate)
        delay = .allocate(capacity: delayFrames * 2)
        delay.initialize(repeating: 0, count: delayFrames * 2)
    }

    private func shaped(_ x: Double) -> Double {
        x < kneeEnd ? Self.knee(x, k, threshold) : Self.linear(kneeOutDb + slope * (Self.db(x) - kneeEndDb))
    }

    /// Works in place, `frames` must be a multiple of 32.
    mutating func run(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>, _ frames: Int, _ level: Double) {
        var n = 0
        while n < frames {
            let wanted = asin(min(1, detector)) / (.pi / 2)
            let releasing = wanted > gain
            var diff = releasing ? -1.0 : 1.0
            if gain > 0, wanted > 0 { diff = Self.db(gain / wanted) }
            let rate: Double
            if releasing {
                maxAttackDb = -1
                let x = 0.25 * (min(0, max(-12, diff)) + 12)
                let x2 = x * x
                let frames = release.0 + release.1 * x + release.2 * x2 + release.3 * x2 * x + release.4 * x2 * x2
                rate = Self.linear(5 / frames)
            } else {
                if maxAttackDb == -1 || maxAttackDb < diff { maxAttackDb = diff }
                rate = 1 - pow(0.25 / max(0.5, maxAttackDb), 1 / attackFrames)
            }
            for i in n..<(n + 32) {
                let l = left[i], r = right[i]
                let x = Double(max(abs(l), abs(r)))
                let attenuation = x <= 0.0001 ? 1 : shaped(x) / x
                if attenuation > detector {
                    let db = max(2, -Self.db(attenuation))
                    detector += (attenuation - detector) * (Self.linear(db / satReleaseFrames) - 1)
                } else {
                    detector = attenuation
                }
                detector = min(1, detector)
                if rate < 1 { gain += (wanted - gain) * rate } else { gain = min(1, gain * rate) }
                let total = Float(makeUp * sin(.pi / 2 * gain) * level)
                left[i] = delay[at * 2] * total
                right[i] = delay[at * 2 + 1] * total
                delay[at * 2] = l
                delay[at * 2 + 1] = r
                at += 1
                if at == delayFrames { at = 0 }
            }
            n += 32
        }
    }
    func free() { delay.deallocate() }
}
