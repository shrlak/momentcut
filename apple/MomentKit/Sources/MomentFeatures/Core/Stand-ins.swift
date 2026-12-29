import Foundation
import MomentEngine
import MomentServices

// Stand-ins for tests and Xcode previews.

@MainActor public final class PreviewAnnouncer: Announcer {
    public private(set) var said: [String] = []
    public private(set) var asked: [Question] = []
    /// The answer to every question.
    public var answer = true
    public init() {}
    public func say(_ text: String) { said.append(text) }
    public func ask(_ question: Question) async -> Bool { asked.append(question); return answer }
}

@MainActor public final class PreviewPlanGate: PlanGate {
    public var open: Set<Feature>
    public private(set) var required: [Feature] = []
    public init(open: Set<Feature> = Set(Feature.allCases)) { self.open = open }
    public func isOpen(_ feature: Feature) -> Bool { open.contains(feature) }
    public func require(_ feature: Feature) async -> Bool { required.append(feature); return open.contains(feature) }
}

/// Keeps pictures as labelled bytes; enough to follow a photo through the function code without a real decoder.
public struct PreviewImageTools: ImageTools {
    public init() {}
    public func decode(_ data: Data) -> (any CanvasImage)? { data.isEmpty ? nil : StubImage(String(decoding: data, as: UTF8.self), 1280, 960) }
    public func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { Data("jpeg:\((image as? StubImage)?.name ?? "picture")".utf8) }
    public func png(_ image: any CanvasImage) -> Data? { Data("png:\((image as? StubImage)?.name ?? "picture")".utf8) }
    public func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage { image }
    public func pixels(_ image: any CanvasImage) -> PixelData { PixelData(width: Int(image.pixelWidth), height: Int(image.pixelHeight)) }
    public func image(_ pixels: PixelData) -> any CanvasImage { StubImage("pixels", Double(pixels.width), Double(pixels.height)) }
}
