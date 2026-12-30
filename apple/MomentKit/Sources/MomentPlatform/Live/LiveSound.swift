#if canImport(AVFoundation)
import AVFoundation
import MomentEngine
import MomentFeatures

/// Everything the app plays goes through one audio engine, which runs only while there is something to hear. There are no sound files:
/// the music and the sounds are calculated while they play.
@MainActor final class AppSound {
    static let shared = AppSound()
    enum Voice: CaseIterable { case music, short, loud }

    /// Gets everything that is heard, with the time in seconds, while a session is filmed.
    nonisolated(unsafe) var film: ((AVAudioPCMBuffer, Double) -> Void)? { didSet { Task { @MainActor in self.update() } } }

    private let engine = AVAudioEngine()
    private var synths: [Voice: MusicSynth] = [:]
    /// Until when a voice is needed.
    private var needed: [Voice: Date] = [:]
    private var rest: Task<Void, Never>?
    private var watcher: (any NSObjectProtocol)?

    private init() {
        // Headphones in or out stop the engine.
        watcher = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    private func build() {
        let found = engine.outputNode.outputFormat(forBus: 0).sampleRate, rate = found > 0 ? found : 44100
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2) else { return }
        for voice in Voice.allCases {
            let synth = MusicSynth(sampleRate: rate)
            let source = AVAudioSourceNode(format: format) { _, _, frames, list in
                let sides = UnsafeMutableAudioBufferListPointer(list)
                guard sides.count > 1, let left = sides[0].mData?.assumingMemoryBound(to: Float.self), let right = sides[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
                synth.render(left, right, Int(frames))
                return noErr
            }
            engine.attach(source); engine.connect(source, to: engine.mainMixerNode, format: format)
            synths[voice] = synth
        }
        engine.mainMixerNode.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, time in
            self?.film?(buffer, AVAudioTime.seconds(forHostTime: time.hostTime))
        }
    }

    /// The synthesizer of a voice, ready to play for `seconds`.
    func voice(_ voice: Voice, for seconds: Double) -> MusicSynth? {
        if synths.isEmpty { build() }
        needed[voice] = seconds == .infinity ? .distantFuture : Date.now.addingTimeInterval(seconds)
        update()
        return engine.isRunning ? synths[voice] : nil
    }
    /// The synthesizer of a voice that has played already.
    func playing(_ voice: Voice) -> MusicSynth? { synths[voice] }

    /// Starts or stops the engine: it runs while a voice is needed, and through a whole film so that its sound has no gaps.
    private func update() {
        guard !synths.isEmpty else { return }
        rest?.cancel(); rest = nil
        let end = needed.values.max() ?? .distantPast, left = end.timeIntervalSinceNow
        guard film != nil || left > 0 else { return engine.pause() }
        if !engine.isRunning { try? engine.start() }
        guard film == nil, end != .distantFuture else { return }
        rest = Task { [weak self] in
            try? await Task.sleep(for: .seconds(min(left, 60 * 60)))
            if !Task.isCancelled { self?.update() }
        }
    }
}

@MainActor public final class LiveSound: SoundDevice, MusicDevice {
    public init() {}

    /// `.ambient`: silent with the silent switch, and other apps' music goes on.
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

    public func beep(last: Bool) { session(loud: false); AppSound.shared.voice(.short, for: 3)?.countdown(last ? 1 : 2) }
    public func shutter() { session(loud: false); AppSound.shared.voice(.short, for: 3)?.shutter() }
    @discardableResult public func call(_ sound: PetSound, volume: Double) -> Bool {
        session(loud: true)
        guard let synth = AppSound.shared.voice(.loud, for: 6) else { return false }
        synth.play(sound, volume: volume)
        return true
    }
    public func chime() {
        session(loud: false)
        guard let synth = AppSound.shared.voice(.short, for: 4) else { return }
        for (i, tone) in [1046.5, 1318.5, 1568, 2093].enumerated() {
            Task { try? await Task.sleep(for: .seconds(0.09 * Double(i))); synth.beep(tone, 0.7, 0.18) }
        }
    }

    // MARK: music

    public func play(_ songs: [Song], fade: Double) {
        session(loud: false)
        AppSound.shared.voice(.music, for: .infinity)?.play(songs, fade: fade)
    }
    public func stopMusic() {
        guard AppSound.shared.playing(.music) != nil else { return }
        AppSound.shared.voice(.music, for: 1)?.stop(fade: 0.4)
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
