#if canImport(AVFoundation) && canImport(SwiftUI)
import AVFoundation
import CoreImage
import MomentFeatures
import MomentServices
import Observation
import SwiftUI

/// Records a voice or a video message.
@MainActor @Observable public final class LiveRecorder: RecorderDevice {
    /// The mirrored, silent preview while a video is recorded.
    public private(set) var feed: (any VideoFeed)?
    @ObservationIgnored private var voice: AVAudioRecorder?
    @ObservationIgnored private var film: MessageFilm?
    @ObservationIgnored private var file: URL?
    public init() {}

    public func start(_ kind: MessageKind) async throws {
        cancel()
        guard await Microphone.isAllowed() else { throw RecorderProblem.denied }
        if kind == .video { guard await Microphone.allowed(.video) else { throw RecorderProblem.denied } }
        guard let microphone = AVCaptureDevice.default(for: .audio) else { throw RecorderProblem.noDevice }
        do {
            switch kind {
            case .voice: try startVoice()
            case .video: try await startVideo(microphone)
            }
        } catch {
            cancel()
            throw error as? RecorderProblem ?? RecorderProblem.failed
        }
    }
    private static func newFile(_ end: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("momentcut-message-\(UUID().uuidString).\(end)")
    }
    private func startVoice() throws {
        let url = Self.newFile("m4a")
        file = url
        try Microphone.open(isTalk: true)
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 32000]
        let recorder = try AVAudioRecorder(url: url, settings: settings)
        voice = recorder
        recorder.isMeteringEnabled = true
        guard recorder.record() else { throw RecorderProblem.failed }
    }
    private func startVideo(_ microphone: AVCaptureDevice) async throws {
        let front = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        guard let camera = front ?? AVCaptureDevice.default(for: .video) else { throw RecorderProblem.noDevice }
        let url = Self.newFile("mp4"), picture = PictureFeed()
        file = url
        let film = MessageFilm(url)
        self.film = film
        film.onPicture = { [weak picture] shown in MainActor.assumeIsolated { picture?.show(shown) } }
        await LiveCamera.lend()
        try Microphone.open(isTalk: true)
        try await film.start(camera, microphone)
        feed = picture
    }

    public var level: Double {
        if let voice {
            voice.updateMeters()
            return Self.loudness(Double(voice.peakPower(forChannel: 0)))
        }
        return film.map { Self.loudness($0.peak) } ?? 0
    }
    /// From decibels below full scale to the highest sample.
    private static func loudness(_ decibels: Double) -> Double { min(1, pow(10, decibels / 20) / 0.55) }

    public func stop() async -> Recording? {
        guard let file else { return nil }
        let mime = voice == nil ? "video/mp4" : "audio/mp4"
        voice?.stop()
        if let film { await film.finish() }
        end()
        self.file = nil
        defer { try? FileManager.default.removeItem(at: file) }
        guard let data = try? Data(contentsOf: file), !data.isEmpty, let length = try? await AVURLAsset(url: file).load(.duration), length.seconds > 0 else { return nil }
        return Recording(data: data, mime: mime, milliseconds: Int((length.seconds * 1000).rounded()))
    }
    public func cancel() {
        guard let file else { return }
        voice?.stop()
        film?.discard()
        end()
        self.file = nil
        try? FileManager.default.removeItem(at: file)
    }
    /// Gives the microphone and the booth's camera back, the camera as soon as the film has let go of it.
    private func end() {
        film?.whenIdle { MainActor.assumeIsolated { LiveCamera.giveBack() } }
        voice = nil; film = nil; feed = nil
        Microphone.close()
    }
}

/// The preview while a video message is recorded; empty otherwise.
public struct RecorderPicture: View {
    private let recorder: any RecorderDevice
    public init(_ recorder: any RecorderDevice) { self.recorder = recorder }
    public var body: some View { FeedView((recorder as? LiveRecorder)?.feed) }
}

/// Camera and microphone into one small MP4 file. Everything but the start and the end happens on `queue`.
private final class MessageFilm: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// The newest picture, mirrored. Called on the main thread.
    var onPicture: ((CVPixelBuffer) -> Void)?
    /// Decibels below full scale.
    var peak: Double { lock.withLock { loudest } }
    private let url: URL, lock = NSLock()
    private var loudest = -160.0
    private let queue = DispatchQueue(label: "message film"), session = AVCaptureSession()
    private let pictures = AVCaptureVideoDataOutput(), sounds = AVCaptureAudioDataOutput()
    private let painter = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()])
    private var writer: AVAssetWriter?, video: AVAssetWriterInput?, sound: AVAssetWriterInput?
    private var began: CheckedContinuation<Void, any Error>?
    private var isOver = false, isWritten = false, waiting: [CheckedContinuation<Void, Never>] = []
    private var watcher: (any NSObjectProtocol)?

    init(_ url: URL) { self.url = url }
    deinit { if let watcher { NotificationCenter.default.removeObserver(watcher) } }

    /// Returns when the first picture is in the file.
    func start(_ camera: AVCaptureDevice, _ microphone: AVCaptureDevice) async throws {
        // A call or another app: what was recorded until then is kept.
        watcher = NotificationCenter.default.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) { [weak self] _ in
            guard let self else { return }
            self.queue.async { self.close() }
        }
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            queue.async {
                do { try self.connect(camera, microphone) } catch { return done.resume(throwing: error) }
                self.began = done
                self.session.startRunning()
                self.queue.asyncAfter(deadline: .now() + 8) { self.answer(RecorderProblem.failed) }
            }
        }
    }
    private func answer(_ problem: RecorderProblem?) {
        if let problem { began?.resume(throwing: problem) } else { began?.resume() }
        began = nil
    }
    private func connect(_ camera: AVCaptureDevice, _ microphone: AVCaptureDevice) throws {
        try arrange(camera, microphone)
        let speed = CMTime(value: 1, timescale: 24)
        let fits = camera.activeFormat.videoSupportedFrameRateRanges.contains { $0.minFrameDuration <= speed && speed <= $0.maxFrameDuration }
        if fits, (try? camera.lockForConfiguration()) != nil {
            camera.activeVideoMinFrameDuration = speed; camera.activeVideoMaxFrameDuration = speed
            camera.unlockForConfiguration()
        }
        guard let link = pictures.connection(with: .video) else { throw RecorderProblem.failed }
        if link.isVideoMirroringSupported { link.automaticallyAdjustsVideoMirroring = false; link.isVideoMirrored = false }
        // Upright as the device is held now; the size of a film cannot change later.
        let angle = AVCaptureDevice.RotationCoordinator(device: camera, previewLayer: nil).videoRotationAngleForHorizonLevelCapture
        if link.isVideoRotationAngleSupported(angle) { link.videoRotationAngle = angle }
    }
    private func arrange(_ camera: AVCaptureDevice, _ microphone: AVCaptureDevice) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        #if os(iOS)
        session.automaticallyConfiguresApplicationAudioSession = false
        #endif
        for device in [camera, microphone] {
            guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else { throw RecorderProblem.failed }
            session.addInput(input)
        }
        if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
        pictures.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        guard session.canAddOutput(pictures), session.canAddOutput(sounds) else { throw RecorderProblem.failed }
        session.addOutput(pictures); session.addOutput(sounds)
        pictures.setSampleBufferDelegate(self, queue: queue)
        sounds.setSampleBufferDelegate(self, queue: queue)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !isOver else { return }
        if output === sounds {
            let now = connection.audioChannels.map { Double($0.peakHoldLevel) }.max() ?? -160
            lock.withLock { loudest = now }
            if let sound, sound.isReadyForMoreMediaData { sound.append(sample) }
            return
        }
        guard let picture = sample.imageBuffer else { return }
        if writer == nil {
            do { try open(CVPixelBufferGetWidth(picture), CVPixelBufferGetHeight(picture), at: sample.presentationTimeStamp) } catch {
                isOver = true
                session.stopRunning()
                return answer(.failed)
            }
        }
        if let video, video.isReadyForMoreMediaData, video.append(sample) { answer(nil) }
        if let shown = mirrored(picture) { DispatchQueue.main.async { self.onPicture?(shown) } }
    }
    /// The largest size that fits 640×480, upright or lying like the picture.
    private func open(_ width: Int, _ height: Int, at time: CMTime) throws {
        let k = min(1, 640 / Double(max(width, height)))
        let w = Int(Double(width) * k / 2) * 2, h = Int(Double(height) * k / 2) * 2
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true
        let quality: [String: Any] = [AVVideoAverageBitRateKey: 600_000, AVVideoExpectedSourceFrameRateKey: 24]
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h, AVVideoCompressionPropertiesKey: quality,
        ])
        let sound = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 32000,
        ])
        for input in [video, sound] {
            input.expectsMediaDataInRealTime = true
            guard writer.canAdd(input) else { throw RecorderProblem.failed }
            writer.add(input)
        }
        guard writer.startWriting() else { throw RecorderProblem.failed }
        writer.startSession(atSourceTime: time)
        self.writer = writer; self.video = video; self.sound = sound
    }
    private func mirrored(_ picture: CVPixelBuffer) -> CVPixelBuffer? {
        let w = CVPixelBufferGetWidth(picture), h = CVPixelBufferGetHeight(picture)
        let kind = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary, kCVPixelBufferMetalCompatibilityKey: true] as CFDictionary
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_32BGRA, kind, &made)
        guard let made else { return nil }
        let turned = CIImage(cvPixelBuffer: picture).transformed(by: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: CGFloat(w), ty: 0))
        painter.render(turned, to: made, bounds: CGRect(x: 0, y: 0, width: w, height: h), colorSpace: nil)
        return made
    }

    /// Returns when the file is finished.
    func finish() async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            queue.async {
                self.close()
                if self.isWritten { done.resume() } else { self.waiting.append(done) }
            }
        }
    }
    private func close() {
        guard !isOver else { return }
        isOver = true
        answer(.failed)
        session.stopRunning()
        guard let writer, writer.status == .writing else { return written() }
        video?.markAsFinished(); sound?.markAsFinished()
        writer.finishWriting { self.queue.async { self.written() } }
    }
    private func written() {
        isWritten = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
    /// Calls `then` on the main thread after everything that was asked before.
    func whenIdle(_ then: @escaping @Sendable () -> Void) { queue.async { DispatchQueue.main.async(execute: then) } }
    func discard() {
        queue.async {
            guard !self.isOver else { return }
            self.isOver = true
            self.answer(.failed)
            self.session.stopRunning()
            if self.writer?.status == .writing { self.writer?.cancelWriting() }
        }
    }
}
#endif
