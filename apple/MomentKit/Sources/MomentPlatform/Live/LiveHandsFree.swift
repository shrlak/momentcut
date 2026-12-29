#if canImport(Vision) && canImport(Speech) && canImport(AVFoundation) && canImport(SwiftUI)
import AVFoundation
import CoreImage
import MomentEngine
import MomentFeatures
import Speech
import Vision

/// Looks for a V sign or an open palm in the pictures of the running camera.
@MainActor public final class LiveHand: HandDevice {
    private var looking: Task<Void, Never>?
    public init() {}
    public var isAvailable: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        !VNDetectHumanHandPoseRequest.supportedRevisions.isEmpty
        #endif
    }
    public func start(_ report: @escaping (HandSign?) -> Void) {
        stop()
        looking = Task {
            while !Task.isCancelled {
                let sign = await Self.look()
                if Task.isCancelled { return }
                report(sign)
                try? await Task.sleep(for: .milliseconds(160))
            }
        }
    }
    public func stop() { looking?.cancel(); looking = nil }

    private nonisolated static let queue = DispatchQueue(label: "hands", qos: .userInitiated)
    private static func look() async -> HandSign? {
        await withCheckedContinuation { done in
            LiveCamera.newest { picture in
                // Not on the camera's queue: the preview must not wait.
                queue.async { done.resume(returning: picture.flatMap(sign)) }
            }
        }
    }

    /// The order `HandSign` wants: wrist, then every finger from the palm to the tip.
    private nonisolated static let joints: [VNHumanHandPoseObservation.JointName] = [
        .wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip, .indexMCP, .indexPIP, .indexDIP, .indexTip, .middleMCP, .middlePIP, .middleDIP, .middleTip,
        .ringMCP, .ringPIP, .ringDIP, .ringTip, .littleMCP, .littlePIP, .littleDIP, .littleTip,
    ]
    /// The clearest sign. Vision has no figure for a whole sign, so the mean certainty of the hand's points counts.
    private nonisolated static func sign(in picture: CIImage) -> HandSign? {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 2
        try? VNImageRequestHandler(ciImage: picture).perform([request])
        var best: (sign: HandSign, certainty: Double)?
        for hand in request.results ?? [] {
            guard let found = try? hand.recognizedPoints(.all) else { continue }
            let points = joints.compactMap { found[$0] }
            guard points.count == joints.count else { continue }
            let certainty = points.reduce(0.0) { $0 + Double($1.confidence) } / Double(points.count)
            guard certainty >= SignHold.minScore, certainty > best?.certainty ?? 0 else { continue }
            let w = Double(picture.extent.width), h = Double(picture.extent.height)
            let places: [(x: Double, y: Double)] = points.map { (x: Double($0.location.x) * w, y: Double($0.location.y) * h) }
            if let sign = HandSign(points: places) { best = (sign, certainty) }
        }
        return best?.sign
    }
}

/// Listens for a word.
@MainActor public final class LiveVoice: VoiceDevice {
    private let engine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?, request: SFSpeechAudioBufferRecognitionRequest?, task: SFSpeechRecognitionTask?
    private var words: [String] = [], report: ((VoiceEvent) -> Void)?
    /// `phrase` numbers what is said; everything from an earlier number is old.
    private var phrase = 0, failures = 0, isOpen = false
    private var next: Task<Void, Never>?, watcher: (any NSObjectProtocol)?
    public init() {}

    public var isAvailable: Bool { ["ko-KR", "en-US"].contains { SFSpeechRecognizer(locale: Locale(identifier: $0)) != nil } }

    public func start(language: String, words: [String], _ report: @escaping (VoiceEvent) -> Void) {
        stop()
        self.words = words; self.report = report; failures = 0
        next = Task {
            let mayListen = await Microphone.isAllowed()
            let maySpeak = mayListen ? await Self.mayRecognize() : false
            if Task.isCancelled { return }
            guard maySpeak else { return report(.denied) }
            recognizer = SFSpeechRecognizer(locale: Locale(identifier: language))
            guard recognizer != nil, (try? Microphone.open(isTalk: false)) != nil else { return giveUp() }
            isOpen = true
            // Headphones in or out stop the microphone.
            watcher = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.again() }
            }
            listen()
        }
    }
    private nonisolated static func mayRecognize() async -> Bool {
        if SFSpeechRecognizer.authorizationStatus() == .authorized { return true }
        return await withCheckedContinuation { done in SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0 == .authorized) } }
    }

    private func listen() {
        hush()
        phrase += 1
        let mine = phrase, format = engine.inputNode.outputFormat(forBus: 0)
        guard let recognizer, recognizer.isAvailable, format.sampleRate > 0, format.channelCount > 0 else { return failed() }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.contextualStrings = words
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        Self.connect(engine.inputNode, format, to: request)
        self.request = request
        engine.prepare()
        do { try engine.start() } catch { return failed() }
        task = Self.recognize(recognizer, request) { [weak self] texts, isEnd, isSilence in self?.heard(mine, texts, isEnd, isSilence) }
    }
    // Both handlers are called on other threads.
    private nonisolated static func connect(_ microphone: AVAudioInputNode, _ format: AVAudioFormat, to request: SFSpeechAudioBufferRecognitionRequest) {
        microphone.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
    }
    private nonisolated static func recognize(_ recognizer: SFSpeechRecognizer, _ request: SFSpeechRecognitionRequest,
                                              _ report: @escaping @MainActor @Sendable (_ texts: [String], _ isEnd: Bool, _ isSilence: Bool) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let texts = result?.transcriptions.map(\.formattedString) ?? []
            let isEnd = error != nil || result?.isFinal == true
            // "No speech detected"
            let isSilence = (error as NSError?)?.code == 1110
            DispatchQueue.main.async { MainActor.assumeIsolated { report(texts, isEnd, isSilence) } }
        }
    }

    private func heard(_ number: Int, _ texts: [String], _ isEnd: Bool, _ isSilence: Bool) {
        guard number == phrase, isOpen else { return }
        let said = texts.filter { !$0.isEmpty }
        if !said.isEmpty { failures = 0; report?(.heard(phrase: number, alternatives: said)) }
        // The report may have stopped the listening.
        guard isEnd, number == phrase, isOpen else { return }
        // Nobody said anything: that is no failure. After a phrase it ends as well.
        if said.isEmpty, !isSilence { failed() } else { again() }
    }
    private func failed() {
        failures += 1
        if failures < 5 { again() } else { giveUp() }
    }
    private func again() {
        hush()
        phrase += 1
        next?.cancel()
        next = Task {
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { listen() }
        }
    }
    private func giveUp() {
        let report = report
        stop()
        report?(.failed)
    }
    /// Ends the running recognition.
    private func hush() {
        task?.cancel(); task = nil
        request?.endAudio()
        if request != nil { engine.stop(); engine.inputNode.removeTap(onBus: 0) }
        request = nil
    }
    public func stop() {
        next?.cancel(); next = nil
        phrase += 1
        hush()
        if let watcher { NotificationCenter.default.removeObserver(watcher) }
        watcher = nil; report = nil; recognizer = nil
        if isOpen { isOpen = false; Microphone.close() }
    }
}
#endif
