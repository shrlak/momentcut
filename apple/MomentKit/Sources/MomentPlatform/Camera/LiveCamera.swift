#if canImport(AVFoundation) && canImport(SwiftUI)
import AVFoundation
import CoreImage
import CoreText
import MomentEngine
import MomentFeatures

/// The camera of the device. One stream of pictures feeds the screen, the photo, the clips, the film of the session and the hand signs.
@MainActor public final class LiveCamera: CameraDevice {
    public var onEvent: ((CameraEvent) -> Void)?
    public private(set) var feed: (any VideoFeed)?
    public var look = CameraLook() { didSet { stream.set(look: look) } }
    public var sendsFrames = false { didSet { stream.set(sendsFrames: sendsFrames) } }
    public var sharedStage: (() -> SharedStage?)?
    public var overlay = VideoOverlay() { didSet { film?.overlay = overlay } }
    let stream = CameraStream()
    private var film: SessionFilm?
    private var demo: Task<Void, Never>?
    private var watchers: [any NSObjectProtocol] = []
    private var running: String?

    /// A picture instead of every camera, for pictures of the app without one.
    public static var sample: CGImage?

    public init() {
        stream.onPicture = { [weak self] shown, small in
            MainActor.assumeIsolated {
                guard let self, let feed = self.feed as? PictureFeed else { return }
                feed.show(shown)
                self.film?.add(shown)
                if let small { self.onEvent?(.frame(small)) }
            }
        }
        let center = NotificationCenter.default
        for name in [AVCaptureDevice.wasConnectedNotification, AVCaptureDevice.wasDisconnectedNotification] {
            watchers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let gone = name == AVCaptureDevice.wasDisconnectedNotification ? (note.object as? AVCaptureDevice)?.uniqueID : nil
                MainActor.assumeIsolated { self?.camerasChanged(gone) }
            })
        }
        watchers.append(center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: stream.session, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onEvent?(.interrupted(.busy)) }
        })
        watchers.append(center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: stream.session, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onEvent?(.resumed) }
        })
        watchers.append(center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: stream.session, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.onEvent?(.interrupted(.failed)) }
        })
    }

    // MARK: which camera

    private var found: [AVCaptureDevice] {
        #if os(macOS)
        let types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera, .external, .continuityCamera]
        #else
        let types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera, .external]
        #endif
        return AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .unspecified).devices
    }
    private func info(_ device: AVCaptureDevice) -> CameraInfo {
        CameraInfo(id: device.uniqueID, name: device.localizedName, side: device.position == .front ? .front : device.position == .back ? .back : .other)
    }
    public var cameras: [CameraInfo] { found.map(info) }

    private func camerasChanged(_ gone: String?) {
        onEvent?(.cameras(cameras))
        if let gone, gone == running { onEvent?(.interrupted(.missing)) }
    }

    public func start(_ choice: CameraChoice) async throws -> CameraInfo {
        discardVideo()
        halt()
        if case .demo(let edition) = choice { return startDemo(edition) }
        if Self.sample != nil { return startDemo("basic") }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined: guard await AVCaptureDevice.requestAccess(for: .video) else { throw CameraProblem.denied }
        default: throw CameraProblem.denied
        }
        let all = found
        let device: AVCaptureDevice? = switch choice {
        case .front: all.first { $0.position == .front } ?? AVCaptureDevice.default(for: .video)
        case .back: all.first { $0.position == .back } ?? AVCaptureDevice.default(for: .video)
        case .camera(let id): all.first { $0.uniqueID == id }
        case .demo: nil
        }
        guard let device else { throw CameraProblem.missing }
        feed = PictureFeed()
        stream.set(look: look); stream.set(sendsFrames: sendsFrames)
        do { try await stream.start(device) } catch { halt(); throw error as? CameraProblem ?? CameraProblem.failed }
        running = device.uniqueID
        return info(device)
    }

    private func halt() {
        demo?.cancel(); demo = nil
        stream.stop()
        running = nil; feed = nil
    }
    public func stop() { discardVideo(); halt() }

    // MARK: photo

    public func take() async throws -> any CanvasImage {
        guard let picture = await stream.photo() else { throw CameraProblem.failed }
        return Picture(picture)
    }

    // MARK: film

    public func startVideo() { discardVideo(); film = SessionFilm(); film?.overlay = overlay }
    public func flashVideo() { film?.flash() }
    public func finishVideo() async -> URL? { let film = film; self.film = nil; return await film?.finish() }
    public func discardVideo() { film?.discard(); film = nil }

    // MARK: without a camera

    /// A moving picture instead of a camera: for the simulator, App Review and a Mac without one.
    private func startDemo(_ edition: String) -> CameraInfo {
        feed = PictureFeed()
        stream.set(look: look); stream.set(sendsFrames: sendsFrames)
        let sign = MomentEngine.edition(edition).demo, began = ContinuousClock.now
        demo = Task { [stream] in
            while !Task.isCancelled, let sample = Self.sample {
                stream.feed(CIImage(cgImage: sample))
                try? await Task.sleep(for: .milliseconds(100))
            }
            while !Task.isCancelled {
                let t = Double((ContinuousClock.now - began).components.seconds) + Double((ContinuousClock.now - began).components.attoseconds) / 1e18
                stream.feed(Self.demoPicture(sign, t))
                try? await Task.sleep(for: .milliseconds(33))
            }
        }
        return CameraInfo(id: "demo", name: "", side: .other)
    }
    private static func demoPicture(_ sign: String, _ t: Double) -> CIImage {
        func colour(_ hue: Double, _ light: Double) -> CGColor {
            let h = hue.truncatingRemainder(dividingBy: 360) / 60, c = (1 - abs(2 * light - 1)) * 0.55, x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1)), m = light - c / 2
            let rgb: (Double, Double, Double) = switch Int(h) { case 0: (c, x, 0); case 1: (x, c, 0); case 2: (0, c, x); case 3: (0, x, c); case 4: (x, 0, c); default: (c, 0, x) }
            return CGColor(srgbRed: rgb.0 + m, green: rgb.1 + m, blue: rgb.2 + m, alpha: 1)
        }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let c = CGContext(data: nil, width: 1280, height: 960, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.drawLinearGradient(CGGradient(colorsSpace: space, colors: [colour(t * 20, 0.62), colour(t * 20 + 120, 0.5)] as CFArray, locations: [0, 1])!, start: CGPoint(x: 0, y: 960), end: CGPoint(x: 1280, y: 0), options: [])
        let line = CTLineCreateWithAttributedString(CFAttributedStringCreate(nil, sign as CFString, [kCTFontAttributeName: CTFontCreateWithName("AppleColorEmoji" as CFString, 300, nil)] as CFDictionary))
        let box = CTLineGetImageBounds(line, c)
        c.textPosition = CGPoint(x: 640 + sin(t * 1.5) * 180 - box.width / 2, y: 460 - cos(t * 2) * 40 - box.height / 2)
        CTLineDraw(line, c)
        return CIImage(cgImage: c.makeImage()!)
    }
}

/// The pictures of the running camera, on a queue of their own.
final class CameraStream: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    /// The picture for the screen and, ten times a second when wanted, a small one. Called on the main thread.
    var onPicture: ((CVPixelBuffer, PixelData?) -> Void)?
    private let queue = DispatchQueue(label: "camera")
    private let output = AVCaptureVideoDataOutput()
    private let painter = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()])
    private var look = CameraLook(), sendsFrames = false
    private var latest: CIImage?
    private var pool: CVPixelBufferPool?, lastSmall = 0.0
    private var first: CheckedContinuation<Void, any Error>?
    private var rotation: AVCaptureDevice.RotationCoordinator?, turning: NSKeyValueObservation?

    func set(look: CameraLook) { queue.async { self.look = look } }
    func set(sendsFrames: Bool) { queue.async { self.sendsFrames = sendsFrames } }

    /// Returns with the first picture.
    func start(_ device: AVCaptureDevice) async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            queue.async {
                do { try self.connect(device) } catch { return done.resume(throwing: error) }
                self.first = done
                self.session.startRunning()
                self.queue.asyncAfter(deadline: .now() + 8) { self.first?.resume(throwing: CameraProblem.busy); self.first = nil }
            }
        }
    }
    private func connect(_ device: AVCaptureDevice) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.inputs.forEach(session.removeInput); session.outputs.forEach(session.removeOutput)
        guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else { throw CameraProblem.busy }
        #if os(iOS)
        session.sessionPreset = .inputPriority
        session.automaticallyConfiguresApplicationAudioSession = false
        #endif
        session.addInput(input)
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(output) else { throw CameraProblem.failed }
        session.addOutput(output)
        if let best = Self.format(device), (try? device.lockForConfiguration()) != nil {
            device.activeFormat = best
            let speed = CMTime(value: 1, timescale: 30)
            if best.videoSupportedFrameRateRanges.contains(where: { $0.minFrameDuration <= speed && speed <= $0.maxFrameDuration }) {
                device.activeVideoMinFrameDuration = speed; device.activeVideoMaxFrameDuration = speed
            }
            device.unlockForConfiguration()
        }
        let link = output.connection(with: .video)
        if link?.isVideoMirroringSupported == true { link?.automaticallyAdjustsVideoMirroring = false; link?.isVideoMirrored = false }
        // Keeps the picture upright however the device is held.
        let rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        self.rotation = rotation
        turning = rotation.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.initial, .new]) { [weak link] rotation, _ in
            let angle = rotation.videoRotationAngleForHorizonLevelCapture
            if let link, link.isVideoRotationAngleSupported(angle) { link.videoRotationAngle = angle }
        }
    }
    /// 4:3 with at least 1600 pixels when there is one, not larger than needed; else the largest.
    private static func format(_ device: AVCaptureDevice) -> AVCaptureDevice.Format? {
        let all = device.formats.filter { $0.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 30 } }
        func size(_ f: AVCaptureDevice.Format) -> (w: Int, h: Int) { let d = CMVideoFormatDescriptionGetDimensions(f.formatDescription); return (Int(d.width), Int(d.height)) }
        let fits = all.filter { let s = size($0); return s.w * 3 == s.h * 4 && s.w >= 1600 && s.w <= 2600 }
        return fits.min { size($0).w < size($1).w } ?? all.filter { size($0).w <= 2600 }.max { size($0).w * size($0).h < size($1).w * size($1).h }
    }
    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
            self.latest = nil; self.turning = nil; self.rotation = nil
            self.first?.resume(throwing: CancellationError()); self.first = nil
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = sample.imageBuffer else { return }
        picture(CIImage(cvPixelBuffer: buffer))
        first?.resume(); first = nil
    }
    /// A drawn picture instead of a camera.
    func feed(_ image: CIImage) { queue.async { self.picture(image) } }

    /// The largest 4:3 part from the middle, mirrored when wanted, from 0,0.
    private func middle(_ image: CIImage) -> CIImage {
        let e = image.extent
        var w = e.width, h = (w * 3 / 4).rounded(.down)
        if h > e.height { h = e.height; w = (h * 4 / 3).rounded(.down) }
        let part = image.cropped(to: CGRect(x: e.minX + ((e.width - w) / 2).rounded(.down), y: e.minY + ((e.height - h) / 2).rounded(.down), width: w, height: h))
        let atZero = part.transformed(by: CGAffineTransform(translationX: -part.extent.minX, y: -part.extent.minY))
        return look.mirror ? atZero.transformed(by: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: w, ty: 0)) : atZero
    }
    private func picture(_ image: CIImage) {
        let part = middle(image)
        latest = part
        guard let shown = buffer() else { return }
        let k = 1280 / part.extent.width
        var small = part.transformed(by: CGAffineTransform(scaleX: k, y: k))
        if let filter = look.filter { small = small.applying(filter) }
        painter.render(small, to: shown, bounds: CGRect(x: 0, y: 0, width: 1280, height: 960), colorSpace: nil)
        var clip: PixelData?
        let now = CACurrentMediaTime()
        if sendsFrames, now - lastSmall > 0.095 { lastSmall = now; clip = pixels(part) }
        let ready = shown, frame = clip
        DispatchQueue.main.async { self.onPicture?(ready, frame) }
    }
    private func buffer() -> CVPixelBuffer? {
        if pool == nil {
            CVPixelBufferPoolCreate(nil, nil, [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey: 1280, kCVPixelBufferHeightKey: 960,
                                               kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary, kCVPixelBufferMetalCompatibilityKey: true] as CFDictionary, &pool)
        }
        var made: CVPixelBuffer?
        if let pool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) }
        return made
    }
    /// 288×216 for 움직이는 네컷.
    private func pixels(_ image: CIImage) -> PixelData {
        var data = [UInt8](repeating: 0, count: 288 * 216 * 4)
        let k = 288 / image.extent.width
        painter.render(image.transformed(by: CGAffineTransform(scaleX: k, y: k)), toBitmap: &data, rowBytes: 288 * 4, bounds: CGRect(x: 0, y: 0, width: 288, height: 216), format: .RGBA8, colorSpace: nil)
        return PixelData(width: 288, height: 216, data: data)
    }
    /// The picture of this moment without the filter, at most 1600 wide.
    func photo() async -> CGImage? {
        await withCheckedContinuation { done in
            queue.async {
                guard let part = self.latest else { return done.resume(returning: nil) }
                let w = min(1600, part.extent.width).rounded(), k = w / part.extent.width
                done.resume(returning: self.painter.createCGImage(part.transformed(by: CGAffineTransform(scaleX: k, y: k)), from: CGRect(x: 0, y: 0, width: w, height: (w * 3 / 4).rounded()),
                                                                  format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!))
            }
        }
    }
    /// For the hand signs.
    func newest(_ use: @escaping @Sendable (CIImage?) -> Void) { queue.async { use(self.latest) } }
}

extension CIImage {
    /// The live filter, with the same steps as `applyFilter`: first saturation around the brightness, then contrast, brightness, tint and lifted blacks.
    /// All of it is linear, so it is one colour matrix.
    func applying(_ p: PhotoFilter.Params) -> CIImage {
        let k = (255 - p.lift) / 255, luma = [0.299, 0.587, 0.114], tint = [p.rm, p.gm, p.bm]
        func row(_ i: Int) -> CIVector {
            let v = (0..<3).map { j in (luma[j] * (1 - p.s) + (i == j ? p.s : 0)) * p.c * tint[i] * k }
            return CIVector(x: v[0], y: v[1], z: v[2], w: 0)
        }
        func bias(_ i: Int) -> CGFloat { (p.lift + (128 * (1 - p.c) + p.b) * tint[i] * k) / 255 }
        return applyingFilter("CIColorMatrix", parameters: ["inputRVector": row(0), "inputGVector": row(1), "inputBVector": row(2), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                                                           "inputBiasVector": CIVector(x: bias(0), y: bias(1), z: bias(2), w: 0)])
    }
}
#endif
