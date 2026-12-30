import Foundation

// The two sounds of the camera. They go straight to the output, without the hall and the compressor of the music.

/// Countdown beep: 880 Hz for every second, 1320 Hz for the last one.
func beep(_ freq: Double = 880, _ dur: Double = 0.12, _ vol: Double = 0.18) -> SynthNote {
    let tone = SynthNote.Tone(shape: .sine, frequency: SynthRamp(freq))
    return SynthNote(start: 0, length: dur, tones: [tone], level: SynthRamp(from: vol, (.exponential, 0.001, dur)))
}

/// Shutter: a short burst of noise, a new one every time.
func shutter(_ sampleRate: Double, _ rand: Rand) -> SynthNote {
    let len = Int(sampleRate * 0.18)
    let samples = (0..<len).map { i in
        let t = Double(i) / Double(len)
        return Float((rand() * 2 - 1) * pow(1 - t, 3) * (t < 0.05 ? 1 : 0.6))
    }
    return SynthNote(start: 0, length: 0.18, noise: SynthNoise(samples), filter: SynthFilter(kind: .highpass, frequency: SynthRamp(900)), level: SynthRamp(0.5))
}

extension MusicSynth {
    /// Seconds left on the countdown → the beep for it.
    public func countdown(_ secondsLeft: Int) { beep(secondsLeft == 1 ? 1320 : 880) }
    public func beep(_ freq: Double = 880, _ dur: Double = 0.12, _ vol: Double = 0.18) { playNow(MomentEngine.beep(freq, dur, vol)) }
    public func shutter() { playNow(MomentEngine.shutter(sampleRate, Self.anyRandom)) }
    static let anyRandom: Rand = { Double.random(in: 0..<1) }
}
