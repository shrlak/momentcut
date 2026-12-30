#if canImport(AVFoundation) && canImport(SwiftUI)
import AVFoundation
import CoreImage
import MomentEngine
import MomentFeatures

/// The film of a shooting session: 720×540, H.264 with the app's own music and beeps. The microphone is never used.
@MainActor final class SessionFilm {
    /// Drawn over the film from now on.
    var overlay = VideoOverlay() { didSet { if overlay != oldValue { let picture = Self.draw(overlay); reel.queue.async { [reel] in reel.overlay = picture } } } }
    private let reel = FilmReel()

    init() { AppSound.shared.film = { [reel] buffer, time in reel.queue.async { reel.add(buffer, at: time) } } }

    func add(_ picture: CVPixelBuffer) {
        let now = CACurrentMediaTime()
        reel.queue.async { [reel] in reel.add(picture, at: now) }
    }
    /// White, then .08 less with every picture.
    func flash() { reel.queue.async { [reel] in reel.flash = 1 } }
    func finish() async -> URL? {
        AppSound.shared.film = nil
        return await withCheckedContinuation { done in reel.queue.async { [reel] in reel.finish { done.resume(returning: $0) } } }
    }
    func discard() {
        AppSound.shared.film = nil
        reel.queue.async { [reel] in reel.discard() }
    }

    /// The big number, "3 / 8" and the mark of the free plan (index.html, `drawRecFrame`).
    private static func draw(_ o: VideoOverlay) -> CIImage? {
        guard o != VideoOverlay() else { return nil }
        let c = CGCanvas(width: 720, height: 540)
        c.fillStyle = "#ffffff"
        if !o.count.isEmpty {
            c.save()
            c.font = "bold 170px Jua, sans-serif"; c.textAlign = "center"; c.textBaseline = "middle"
            c.shadowColor = "rgba(0,0,0,.6)"; c.shadowBlur = 24
            c.fillText(o.count, 360, 280)
            c.restore()
        }
        if !o.label.isEmpty { c.font = "16px Jua, sans-serif"; c.textAlign = "left"; c.fillText(o.label, 18, 32) }
        if o.mark { c.font = "italic 700 22px 'Playfair Display', serif"; c.textAlign = "right"; c.fillText("Moment Cut", 702, 522) }
        return c.cgImage.map { CIImage(cgImage: $0) }
    }
}

/// Writes the pictures and sounds; everything here happens on `queue`.
private final class FilmReel: @unchecked Sendable {
    let queue = DispatchQueue(label: "film")
    var overlay: CIImage?, flash = 0.0
    private let url = FileManager.default.temporaryDirectory.appendingPathComponent("momentcut-session-\(UUID().uuidString).mp4")
    private let painter = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()])
    private var writer: AVAssetWriter?, video: AVAssetWriterInput?, sound: AVAssetWriterInput?, frames: AVAssetWriterInputPixelBufferAdaptor?
    private var began = 0.0, last = -1.0, over = false

    private func open(at now: Double) {
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { over = true; return }
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 720, AVVideoHeightKey: 540,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 2_500_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
        ])
        let sound = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 128_000])
        for input in [video, sound] { input.expectsMediaDataInRealTime = true; if writer.canAdd(input) { writer.add(input) } }
        frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: 720, kCVPixelBufferHeightKey as String: 540,
        ])
        guard writer.startWriting() else { over = true; return }
        writer.startSession(atSourceTime: CMTime(seconds: now, preferredTimescale: 600))
        self.writer = writer; self.video = video; self.sound = sound; began = now
    }

    func add(_ picture: CVPixelBuffer, at now: Double) {
        guard !over else { return }
        if writer == nil { open(at: now) }
        // At most 30 pictures a second, each later than the one before.
        guard let video, let frames, let pool = frames.pixelBufferPool, video.isReadyForMoreMediaData, now - last > 0.03 else { return }
        var made: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
        guard let made else { return }
        let whole = CGRect(x: 0, y: 0, width: 720, height: 540)
        var image = CIImage(cvPixelBuffer: picture)
        image = image.transformed(by: CGAffineTransform(scaleX: 720 / image.extent.width, y: 540 / image.extent.height))
        if let overlay { image = overlay.composited(over: image) }
        if flash > 0 {
            image = CIImage(color: CIColor(red: 1, green: 1, blue: 1, alpha: flash)).cropped(to: whole).composited(over: image)
            flash -= 0.08
        }
        painter.render(image, to: made, bounds: whole, colorSpace: nil)
        if frames.append(made, withPresentationTime: CMTime(seconds: now, preferredTimescale: 600)) { last = now }
    }

    func add(_ buffer: AVAudioPCMBuffer, at time: Double) {
        guard !over, let sound, sound.isReadyForMoreMediaData, time >= began, buffer.frameLength > 0 else { return }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(buffer.format.sampleRate)), presentationTimeStamp: CMTime(seconds: time, preferredTimescale: 48000), decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreate(allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil, formatDescription: buffer.format.formatDescription,
                             sampleCount: CMItemCount(buffer.frameLength), sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample)
        guard let sample, CMSampleBufferSetDataBufferFromAudioBufferList(sample, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil, flags: 0, bufferList: buffer.audioBufferList) == noErr else { return }
        sound.append(sample)
    }

    func finish(_ done: @escaping (URL?) -> Void) {
        guard !over, let writer, last > began else { discard(); return done(nil) }
        over = true
        video?.markAsFinished(); sound?.markAsFinished()
        writer.endSession(atSourceTime: CMTime(seconds: last + 1 / 30, preferredTimescale: 600))
        writer.finishWriting { [url] in done(writer.status == .completed ? url : nil) }
    }
    func discard() {
        guard !over else { return }
        over = true
        writer?.cancelWriting()
        try? FileManager.default.removeItem(at: url)
    }
}
#endif
