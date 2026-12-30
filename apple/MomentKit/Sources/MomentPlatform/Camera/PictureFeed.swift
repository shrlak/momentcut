#if canImport(AVFoundation) && canImport(SwiftUI)
import AVFoundation
import CoreImage
import MomentFeatures
import SwiftUI

/// A running picture: the own camera, or a friend's. Views and the painter of 함께 take its newest picture.
@MainActor public class PictureFeed: VideoFeed {
    public private(set) var hasPicture = false
    /// The newest picture, as it is shown.
    public private(set) var latest: CVPixelBuffer?
    /// The newest picture as the camera sees it, not mirrored and without the filter: for the friend and for the shared picture.
    /// The own camera makes it only while `needsPlain`; a friend's camera has no other one.
    fileprivate(set) var plain: CVPixelBuffer?
    var needsPlain: Bool { isOnStage || !senders.isEmpty }
    var isOnStage = false
    /// The person in front of this camera, for the shared picture.
    let person = StagePerson()
    /// The own camera has more pixels than it shows.
    var still: (() async -> CIImage?)?
    private var screens: [ObjectIdentifier: (CVPixelBuffer) -> Void] = [:]
    private var senders: [ObjectIdentifier: (CVPixelBuffer) -> Void] = [:]
    public init() {}

    func show(_ picture: CVPixelBuffer, plain: CVPixelBuffer? = nil) {
        latest = picture; hasPicture = true
        screens.values.forEach { $0(picture) }
        self.plain = plain
        if let plain { senders.values.forEach { $0(plain) } }
    }
    /// The plain picture of this moment for a photo.
    func sharpest() async -> CIImage? {
        if let still { return await still() }
        return plain.map { CIImage(cvPixelBuffer: $0) }
    }
    /// Every plain picture from now on.
    func send(to sender: AnyObject, _ use: @escaping (CVPixelBuffer) -> Void) { senders[ObjectIdentifier(sender)] = use; plain.map(use) }
    func stopSending(to sender: AnyObject) { senders[ObjectIdentifier(sender)] = nil }
    func add(_ screen: AnyObject, _ show: @escaping (CVPixelBuffer) -> Void) { screens[ObjectIdentifier(screen)] = show; latest.map(show) }
    func remove(_ screen: AnyObject) { screens[ObjectIdentifier(screen)] = nil }
}

/// A person who is cut out already, for pictures of the app without a camera (design review).
@MainActor public final class StillFeed: PictureFeed {
    /// `person` has a clear background; both pictures are laid on 1280×960.
    public init?(person: CGImage, room: CGImage) {
        super.init()
        let whole = CGRect(x: 0, y: 0, width: 1280, height: 960), figure = CIImage(cgImage: person), wall = CIImage(cgImage: room)
        let high = whole.height * 0.94, scale = high / figure.extent.height, wide = figure.extent.width * scale
        let cut = figure.transformed(by: CGAffineTransform(scaleX: scale, y: scale)).transformed(by: CGAffineTransform(translationX: (whole.width - wide) / 2, y: 0))
        let picture = cut.composited(over: wall.transformed(by: CGAffineTransform(scaleX: whole.width / wall.extent.width, y: whole.height / wall.extent.height))).cropped(to: whole)
        guard let buffer = PicturePool().picture(1280, 960) else { return nil }
        CIContext(options: [.workingColorSpace: NSNull()]).render(picture, to: buffer)
        show(buffer, plain: buffer)
        // The clear parts of the person as black, the rest as white.
        let alpha = CIVector(x: 0, y: 0, z: 0, w: 1), none = CIVector(x: 0, y: 0, z: 0, w: 0)
        let mask = cut.composited(over: CIImage(color: .clear).cropped(to: whole)).cropped(to: whole)
            .applyingFilter("CIColorMatrix", parameters: ["inputRVector": alpha, "inputGVector": alpha, "inputBVector": alpha, "inputAVector": none, "inputBiasVector": alpha])
            .cropped(to: whole)
        self.person.fix(CIImage(cvPixelBuffer: buffer), mask: mask, box: CGRect(x: (1 - wide / whole.width) / 2, y: 0.06, width: wide / whole.width, height: 0.94))
    }
}

extension StillFeed {
    /// The same picture once more: a connection needs a steady stream, like that of a camera.
    public func again() { if let latest { show(latest, plain: latest) } }
}

/// Buffers for finished pictures, used again and again. Not for two queues at once.
final class PicturePool: @unchecked Sendable {
    private var pool: CVPixelBufferPool?, size = (0, 0)
    func picture(_ width: Int, _ height: Int) -> CVPixelBuffer? {
        if pool == nil || size != (width, height) {
            pool = nil; size = (width, height)
            CVPixelBufferPoolCreate(nil, nil, [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey: width, kCVPixelBufferHeightKey: height,
                                               kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary, kCVPixelBufferMetalCompatibilityKey: true] as CFDictionary, &pool)
        }
        var made: CVPixelBuffer?
        if let pool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) }
        return made
    }
}

/// Shows a feed. It fills its place; what is too much is cut off.
public struct FeedView {
    let feed: (any VideoFeed)?
    public init(_ feed: (any VideoFeed)?) { self.feed = feed }

    @MainActor public final class Screen: PlatformView {
        private let video = AVSampleBufferDisplayLayer()
        private weak var feed: PictureFeed?

        init() {
            super.init(frame: .zero)
            #if os(macOS)
            wantsLayer = true
            layer?.addSublayer(video)
            #else
            layer.addSublayer(video)
            #endif
            video.videoGravity = .resizeAspectFill
            video.masksToBounds = true
        }
        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        func show(_ new: (any VideoFeed)?) {
            let new = new as? PictureFeed
            guard new !== feed else { return }
            feed?.remove(self); feed = new
            if new == nil { video.sampleBufferRenderer.flush(removingDisplayedImage: true, completionHandler: nil) }
            new?.add(self) { [weak self] in self?.show($0) }
        }
        private func show(_ picture: CVPixelBuffer) {
            var format: CMVideoFormatDescription?, sample: CMSampleBuffer?
            var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid)
            CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: picture, formatDescriptionOut: &format)
            guard let format else { return }
            CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: picture, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sample)
            guard let sample else { return }
            if let list = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true) as? [NSMutableDictionary] {
                list.first?[kCMSampleAttachmentKey_DisplayImmediately] = true
            }
            let renderer = video.sampleBufferRenderer
            if renderer.status == .failed { renderer.flush() }
            if renderer.isReadyForMoreMediaData { renderer.enqueue(sample) }
        }
        private func place() {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            video.frame = bounds
            CATransaction.commit()
        }
        #if os(macOS)
        public override func layout() { super.layout(); place() }
        #else
        public override func layoutSubviews() { super.layoutSubviews(); place() }
        #endif
    }
}

#if os(macOS)
public typealias PlatformView = NSView
extension FeedView: NSViewRepresentable {
    public func makeNSView(context: Context) -> Screen { Screen() }
    public func updateNSView(_ view: Screen, context: Context) { view.show(feed) }
    public static func dismantleNSView(_ view: Screen, coordinator: ()) { view.show(nil) }
}
#else
public typealias PlatformView = UIView
extension FeedView: UIViewRepresentable {
    public func makeUIView(context: Context) -> Screen { Screen() }
    public func updateUIView(_ view: Screen, context: Context) { view.show(feed) }
    public static func dismantleUIView(_ view: Screen, coordinator: ()) { view.show(nil) }
}
#endif
#endif
