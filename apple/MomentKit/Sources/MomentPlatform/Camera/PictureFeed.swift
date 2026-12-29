#if canImport(AVFoundation) && canImport(SwiftUI)
import AVFoundation
import CoreImage
import MomentFeatures
import SwiftUI

/// A running picture: the own camera, or a friend's. Views and the painter of 함께 take its newest picture.
@MainActor public final class PictureFeed: VideoFeed {
    public private(set) var hasPicture = false
    /// The newest picture, as it is shown.
    public private(set) var latest: CVPixelBuffer?
    private var screens: [ObjectIdentifier: (CVPixelBuffer) -> Void] = [:]
    public init() {}

    func show(_ picture: CVPixelBuffer) {
        latest = picture; hasPicture = true
        screens.values.forEach { $0(picture) }
    }
    func add(_ screen: AnyObject, _ show: @escaping (CVPixelBuffer) -> Void) { screens[ObjectIdentifier(screen)] = show; latest.map(show) }
    func remove(_ screen: AnyObject) { screens[ObjectIdentifier(screen)] = nil }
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
