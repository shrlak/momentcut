import Foundation
import MomentEngine
import MomentServices

// What 꾸미기 and 완성 need from the device and nobody else does. Everything here is used from the main actor.

/// Finds the people in a photo, on the device. For another background, for skin and for the colours of clothes.
@MainActor public protocol PersonMaskDevice: AnyObject {
    /// White where a person is, black elsewhere, grey at the edges: the value is read from the red channel, alpha is 255. Any size with the photo's
    /// proportions, upright like the photo. All people together in one mask. Nobody there: an entirely black mask, not an error.
    ///
    /// `VNGeneratePersonSegmentationRequest`, `outputPixelFormat = kCVPixelFormatType_OneComponent8`, `qualityLevel` `.accurate`, or `.balanced`
    /// for `isFrame` (one of many small pictures of a moving photo, 288 × 216). Runs away from the main thread. Throws only when Vision fails.
    func mask(of photo: any CanvasImage, isFrame: Bool) async throws -> PixelData
}

/// A silent film, drawn picture by picture.
public struct VideoPlan {
    /// Even numbers of pixels
    public var width: Int, height: Int
    /// When each picture appears, in seconds, rising from 0. The last one stays until `duration`.
    public var times: [Double]
    public var duration: Double
    public var bitRate: Int
    /// Draws picture number `n` of `times`. Called for one after the other, from 0, never at the same time; the next call may reuse the canvas.
    public var picture: (Int) -> any CanvasImage
    public init(width: Int, height: Int, times: [Double], duration: Double, bitRate: Int, picture: @escaping (Int) -> any CanvasImage) {
        self.width = width; self.height = height; self.times = times; self.duration = duration; self.bitRate = bitRate; self.picture = picture
    }
}
@MainActor public protocol VideoWriter: AnyObject {
    /// Writes an H.264 MP4 without sound, colours Rec. 709, `moov` in front (`shouldOptimizeForNetworkUse`), as fast as the device can:
    /// `AVAssetWriter` with an `AVAssetWriterInputPixelBufferAdaptor`; every picture gets its time from `plan.times`. `picture` is called on a
    /// background queue. The website plays and saves the file, so it must be MP4 with `avc1`.
    /// `progress` gets 0…1 after every picture and answers false to stop: then delete the file and throw `CancellationError`.
    func write(_ plan: VideoPlan, progress: @escaping @Sendable (Double) -> Bool) async throws -> Data
}

/// Where the device is, for the city and the weather in the stamp.
@MainActor public protocol LocationDevice: AnyObject {
    /// Asks for permission when needed ("앱을 사용하는 동안", never always) and answers one rough place: `desiredAccuracy = kCLLocationAccuracyKilometer`;
    /// a place that is at most 10 minutes old is good enough; give up after 12 seconds. Reduced accuracy is fine, do not ask for the full one.
    func place() async throws(LocationProblem) -> (latitude: Double, longitude: Double)
}
public enum LocationProblem: Error, Equatable, Sendable {
    /// Refused, restricted, or location services are off.
    case denied
    case notFound
}

/// How the device is held, for 입체 사진.
@MainActor public protocol MotionSensor: AnyObject {
    /// false on the Mac and wherever `CMMotionManager.isDeviceMotionAvailable` is false.
    var isAvailable: Bool { get }
    /// Reports 30 times a second, on the main actor, until `stop()`. `CMDeviceMotion.attitude` in degrees: `side` = roll, bigger when the right edge
    /// goes down; `front` = pitch, bigger when the top edge comes up towards the person. Both follow the screen's orientation, so in landscape
    /// they are exchanged. Asks for no permission.
    func start(_ report: @escaping @MainActor (_ side: Double, _ front: Double) -> Void)
    func stop()
}

/// 복사하기.
@MainActor public protocol PasteboardDevice: AnyObject {
    /// Puts a picture on the clipboard as PNG (`UIPasteboard.general.setData(_:forPasteboardType: "public.png")`, `NSPasteboard` `.png`), so that
    /// other apps paste it as a photo. false when it did not work.
    func copy(png: Data) -> Bool
}

/// The drawn stickers of the engine. They are not public there: `list` is every key of `ART_KEYS` whose `ART_ED` is the edition, with `ART_NAMES`;
/// `draw` is `(ART[id] ?? PET_ART[id])?(canvas, size)`, centred on the canvas' origin.
public struct StickerArt {
    public var list: (_ edition: String) -> [(id: String, name: String)]
    public var draw: (_ canvas: Canvas2D, _ id: String, _ size: Double) -> Void
    public init(list: @escaping (String) -> [(id: String, name: String)], draw: @escaping (Canvas2D, String, Double) -> Void) { self.list = list; self.draw = draw }
}

/// Everything above in one place; the app fills it once.
public struct EditDevices {
    public var person: any PersonMaskDevice
    public var video: any VideoWriter
    public var location: any LocationDevice
    public var motion: any MotionSensor
    public var pasteboard: any PasteboardDevice
    public var stickers: StickerArt
    public init(person: any PersonMaskDevice, video: any VideoWriter, location: any LocationDevice, motion: any MotionSensor, pasteboard: any PasteboardDevice, stickers: StickerArt) {
        self.person = person; self.video = video; self.location = location; self.motion = motion; self.pasteboard = pasteboard; self.stickers = stickers
    }
    /// Stand-ins for all of them.
    @MainActor public static var preview: EditDevices {
        EditDevices(person: PreviewPerson(), video: PreviewVideo(), location: PreviewLocation(), motion: PreviewMotion(), pasteboard: PreviewPasteboard(),
                    stickers: StickerArt(list: { $0 == "bday" ? [("b_cake", "생일 케이크"), ("b_hat", "고깔모자"), ("b_gift", "선물")] : [] }, draw: { _, _, _ in }))
    }
}

// MARK: Stand-ins

@MainActor public final class PreviewPerson: PersonMaskDevice {
    /// Is there somebody in this photo?
    public var finds: (any CanvasImage) -> Bool = { _ in true }
    public var fails = false
    public private(set) var asked: [Bool] = []
    public init() {}
    public func mask(of photo: any CanvasImage, isFrame: Bool) async throws -> PixelData {
        asked.append(isFrame)
        if fails { throw APIError("vision") }
        let w = 32, h = 24
        var mask = PixelData(width: w, height: h, data: [UInt8](repeating: 255, count: w * h * 4))
        for i in 0..<w * h { let on = finds(photo) && (8..<24).contains(i % w) && i / w > 5; for c in 0..<3 { mask.data[i * 4 + c] = on ? 255 : 0 } }
        return mask
    }
}
@MainActor public final class PreviewVideo: VideoWriter {
    public var fails = false
    /// The size and length of every film.
    public private(set) var written: [(width: Int, height: Int, count: Int, duration: Double, bitRate: Int)] = []
    public init() {}
    public func write(_ plan: VideoPlan, progress: @escaping @Sendable (Double) -> Bool) async throws -> Data {
        if fails { throw APIError("video") }
        guard progress(0.5) else { throw CancellationError() }
        await Task.yield()
        guard progress(1), !Task.isCancelled else { throw CancellationError() }
        written.append((plan.width, plan.height, plan.times.count, plan.duration, plan.bitRate))
        return Data("video".utf8)
    }
}
@MainActor public final class PreviewLocation: LocationDevice {
    public var answer: Result<(latitude: Double, longitude: Double), LocationProblem> = .success((37.5665, 126.978))
    public init() {}
    public func place() async throws(LocationProblem) -> (latitude: Double, longitude: Double) { try answer.get() }
}
@MainActor public final class PreviewMotion: MotionSensor {
    public var isAvailable = true
    public private(set) var report: (@MainActor (Double, Double) -> Void)?
    public init() {}
    public func start(_ report: @escaping @MainActor (Double, Double) -> Void) { self.report = report }
    public func stop() { report = nil }
}
@MainActor public final class PreviewPasteboard: PasteboardDevice {
    public var works = true
    public private(set) var copied: [Data] = []
    public init() {}
    public func copy(png: Data) -> Bool { if works { copied.append(png) }; return works }
}
