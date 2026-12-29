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
    /// The shared picture while `sharedStage` answers one.
    public let stage = LiveStage()
    let stream = CameraStream()
    private var sendsPlain = false { didSet { if sendsPlain != oldValue { stream.set(sendsPlain: sendsPlain) } } }
    private var film: SessionFilm?
    private var demo: Task<Void, Never>?
    private var watchers: [any NSObjectProtocol] = []
    private var running: String?

    /// The camera that was started last, for the parts of the app that look at its pictures or need the device's camera for a while.
    private static weak var current: LiveCamera?
    /// The newest picture of the running camera (4:3, not filtered), nil when there is none. Answers on the camera's queue.
    public static func newest(_ use: @escaping @Sendable (CIImage?) -> Void) {
        guard let current else { return use(nil) }
        current.stream.newest(use)
    }
    /// Lets another recording use the camera: a running one rests until `giveBack`.
    static func lend() async { await current?.stream.rest() }
    static func giveBack() { current?.stream.goOn() }

    /// A picture instead of every camera, for pictures of the app without one.
    public static var sample: CGImage?
    /// The next start fails like this (screens for the design review).
    public static var fails: CameraProblem?

    public init() {
        stream.onPicture = { [weak self] shown, plain, small in MainActor.assumeIsolated { self?.show(shown, plain, small) } }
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

    private func show(_ shown: CVPixelBuffer, _ plain: CVPixelBuffer?, _ small: PixelData?) {
        guard let feed = feed as? PictureFeed else { return }
        feed.show(shown, plain: plain)
        if let shared = sharedStage?() {
            stage.draw(shared, filter: look.filter, small: small != nil) { [weak self] picture, clip in self?.record(picture, clip) }
        } else {
            stage.end()
            record(shown, small)
        }
        sendsPlain = feed.needsPlain
    }
    /// What both the film and the clips get: the own camera, or both people.
    private func record(_ picture: CVPixelBuffer, _ clip: PixelData?) {
        film?.add(picture)
        if let clip, sendsFrames { onEvent?(.frame(clip)) }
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
        Self.current = self
        if case .demo(let edition) = choice { return startDemo(edition) }
        if let problem = Self.fails { throw problem }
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
        feed = newFeed()
        stream.set(look: look); stream.set(sendsFrames: sendsFrames)
        do { try await stream.start(device) } catch { halt(); throw error as? CameraProblem ?? CameraProblem.failed }
        running = device.uniqueID
        return info(device)
    }

    private func newFeed() -> PictureFeed {
        let feed = PictureFeed()
        feed.still = { [stream] in await stream.still() }
        return feed
    }
    private func halt() {
        demo?.cancel(); demo = nil
        stage.end()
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
        feed = newFeed()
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
    /// The picture for the screen, the same one not mirrored and not filtered when wanted, and a small one ten times a second when wanted.
    /// Called on the main thread.
    var onPicture: ((CVPixelBuffer, CVPixelBuffer?, PixelData?) -> Void)?
    private let queue = DispatchQueue(label: "camera")
    private let output = AVCaptureVideoDataOutput()
    private let painter = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()])
    private var look = CameraLook(), sendsFrames = false, sendsPlain = false
    /// 4:3 from the middle: as wanted by `look.mirror`, and as the camera sees it.
    private var latest: CIImage?, unmirrored: CIImage?
    private let pool = PicturePool()
    private var lastSmall = 0.0
    private var first: CheckedContinuation<Void, any Error>?
    private var rests = false
    private var rotation: AVCaptureDevice.RotationCoordinator?, turning: NSKeyValueObservation?

    func set(look: CameraLook) { queue.async { self.look = look } }
    func set(sendsFrames: Bool) { queue.async { self.sendsFrames = sendsFrames } }
    func set(sendsPlain: Bool) { queue.async { self.sendsPlain = sendsPlain } }

    /// Returns with the first picture.
    func start(_ device: AVCaptureDevice) async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            queue.async {
                do { try self.connect(device) } catch { return done.resume(throwing: error) }
                self.first = done; self.rests = false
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
            self.rests = false
            self.latest = nil; self.unmirrored = nil; self.turning = nil; self.rotation = nil
            self.first?.resume(throwing: CancellationError()); self.first = nil
        }
    }

    /// Another recording needs the device's camera: it is free when this returns, everything stays connected.
    func rest() async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            queue.async {
                if self.session.isRunning { self.rests = true; self.session.stopRunning() }
                done.resume()
            }
        }
    }
    func goOn() {
        queue.async {
            guard self.rests else { return }
            self.rests = false
            self.session.startRunning()
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = sample.imageBuffer else { return }
        picture(CIImage(cvPixelBuffer: buffer))
        first?.resume(); first = nil
    }
    /// A drawn picture instead of a camera.
    func feed(_ image: CIImage) { queue.async { self.picture(image) } }

    /// The largest 4:3 part from the middle, from 0,0.
    private func middle(_ image: CIImage) -> CIImage {
        let e = image.extent
        var w = e.width, h = (w * 3 / 4).rounded(.down)
        if h > e.height { h = e.height; w = (h * 4 / 3).rounded(.down) }
        let part = image.cropped(to: CGRect(x: e.minX + ((e.width - w) / 2).rounded(.down), y: e.minY + ((e.height - h) / 2).rounded(.down), width: w, height: h))
        return part.transformed(by: CGAffineTransform(translationX: -part.extent.minX, y: -part.extent.minY))
    }
    private func picture(_ image: CIImage) {
        let own = middle(image)
        let part = look.mirror ? own.transformed(by: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: own.extent.width, ty: 0)) : own
        latest = part; unmirrored = own
        guard let shown = screen(part, look.filter) else { return }
        let plain = !sendsPlain ? nil : look.mirror || look.filter != nil ? screen(own, nil) : shown
        var clip: PixelData?
        let now = CACurrentMediaTime()
        if sendsFrames, now - lastSmall > 0.095 { lastSmall = now; clip = pixels(part) }
        let frame = clip
        DispatchQueue.main.async { self.onPicture?(shown, plain, frame) }
    }
    /// 1280×960 for the screen.
    private func screen(_ part: CIImage, _ filter: PhotoFilter.Params?) -> CVPixelBuffer? {
        guard let made = pool.picture(1280, 960) else { return nil }
        let k = 1280 / part.extent.width
        var small = part.transformed(by: CGAffineTransform(scaleX: k, y: k))
        if let filter { small = small.applying(filter) }
        painter.render(small, to: made, bounds: CGRect(x: 0, y: 0, width: 1280, height: 960), colorSpace: nil)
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
        await withCheckedContinuation { done in queue.async { done.resume(returning: self.draw()) } }
    }
    /// The same, for one who cannot wait.
    func photoNow() -> CGImage? { queue.sync { draw() } }
    private func draw() -> CGImage? {
        guard let part = latest else { return nil }
        let w = min(1600, part.extent.width).rounded(), k = w / part.extent.width
        return painter.createCGImage(part.transformed(by: CGAffineTransform(scaleX: k, y: k)), from: CGRect(x: 0, y: 0, width: w, height: (w * 3 / 4).rounded()),
                                     format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    }
    /// The picture of this moment as the camera sees it, at most 1600 wide.
    func still() async -> CIImage? {
        await withCheckedContinuation { done in
            queue.async {
                let own = self.unmirrored, k = min(1, 1600 / (own?.extent.width ?? 1600))
                done.resume(returning: own?.transformed(by: CGAffineTransform(scaleX: k, y: k)))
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
