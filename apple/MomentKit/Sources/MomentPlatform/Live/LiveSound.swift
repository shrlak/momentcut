#if canImport(AVFoundation)
import AVFoundation
import MomentEngine
import MomentFeatures

/// Everything the app plays: the background music and the short sounds. All of it is calculated while it plays; there are no sound files.
@MainActor public final class LiveSound: SoundDevice, MusicDevice {
    private let music = Player(), short = Player(), loud = Player()
    public init() {}

    /// One synthesizer behind an audio engine that runs only while there is something to hear.
    private final class Player {
        private let engine = AVAudioEngine()
        private(set) var synth: MusicSynth?
        private var rest: Task<Void, Never>?

        /// `seconds`: how long it is needed; nil for music.
        func start(for seconds: Double?) -> MusicSynth? {
            rest?.cancel()
            if synth == nil {
                let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate, made = MusicSynth(sampleRate: rate > 0 ? rate : 44100)
                guard let format = AVAudioFormat(standardFormatWithSampleRate: rate > 0 ? rate : 44100, channels: 2) else { return nil }
                let source = AVAudioSourceNode(format: format) { _, _, frames, list in
                    let sides = UnsafeMutableAudioBufferListPointer(list)
                    guard sides.count > 1, let left = sides[0].mData?.assumingMemoryBound(to: Float.self), let right = sides[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
                    made.render(left, right, Int(frames))
                    return noErr
                }
                engine.attach(source); engine.connect(source, to: engine.mainMixerNode, format: format)
                synth = made
            }
            if !engine.isRunning { do { try engine.start() } catch { return nil } }
            if let seconds {
                rest = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(seconds))
                    if !Task.isCancelled { self?.engine.pause() }
                }
            }
            return synth
        }
    }

    /// `.ambient`: silent with the silent switch, other apps' music goes on.
    private func session(loud: Bool) {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        // While a message is recorded or played, that part of the app has the session.
        guard session.category != .playAndRecord else { return }
        try? session.setCategory(loud ? .playback : .ambient, options: .mixWithOthers)
        try? session.setActive(true)
        #endif
    }

    // MARK: short sounds

    public func beep(last: Bool) { session(loud: false); short.start(for: 3)?.countdown(last ? 1 : 2) }
    public func shutter() { session(loud: false); short.start(for: 3)?.shutter() }
    @discardableResult public func call(_ sound: PetSound, volume: Double) -> Bool {
        session(loud: true)
        guard let synth = loud.start(for: 6) else { return false }
        synth.play(sound, volume: volume)
        return true
    }
    public func chime() {
        session(loud: false)
        guard let synth = short.start(for: 4) else { return }
        for (i, tone) in [1046.5, 1318.5, 1568, 2093].enumerated() {
            Task { try? await Task.sleep(for: .seconds(0.09 * Double(i))); synth.beep(tone, 0.7, 0.18) }
        }
    }

    // MARK: music

    public func play(_ songs: [Song], fade: Double) { session(loud: false); music.start(for: nil)?.play(songs, fade: fade) }
    public func stopMusic() {
        guard let synth = music.synth else { return }
        synth.stop(fade: 1)
        _ = music.start(for: 1.5)
    }
    public var otherMusicPlays: Bool {
        #if os(iOS)
        AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint
        #else
        false
        #endif
    }
}
#endif
