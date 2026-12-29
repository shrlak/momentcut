#if canImport(AVFoundation) && canImport(SwiftUI)
import AVFoundation
import MomentEngine
import MomentFeatures

/// The small camera for one cut. The camera screen's own camera must be off: a device gives its camera to one of them.
@MainActor public final class LiveCutCamera: CutCamera {
    public private(set) var feed: (any VideoFeed)?
    private let stream = CameraStream()
    /// Counts the starts, so that an old one cannot turn off a newer one.
    private var number = 0

    public init() {
        stream.onPicture = { [weak self] shown, plain, _ in
            MainActor.assumeIsolated { (self?.feed as? PictureFeed)?.show(shown, plain: plain) }
        }
    }

    public func start(front: Bool) async throws {
        stop()
        let mine = number
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined: guard await AVCaptureDevice.requestAccess(for: .video) else { throw CutCameraError.denied }
        default: throw CutCameraError.denied
        }
        guard mine == number else { throw CutCameraError.failed }
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: front ? .front : .back) ?? AVCaptureDevice.default(for: .video)
        guard let device else { throw CutCameraError.missing }
        feed = PictureFeed()
        stream.set(look: CameraLook(mirror: front))
        do { try await stream.start(device) } catch {
            if mine == number { stop() }
            throw CutCameraError.failed
        }
    }
    public func stop() {
        number += 1
        stream.stop()
        feed = nil
    }
    public func take() -> (any CanvasImage)? { feed == nil ? nil : stream.photoNow().map(MomentEngine.Picture.init) }
}
#endif
