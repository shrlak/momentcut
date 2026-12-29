#if canImport(Vision) && canImport(CoreImage)
import CoreImage
import Foundation
import MomentEngine
import MomentFeatures
import Vision

/// Cuts people out of pictures. One for each camera, because it also learns from the picture before; use it from one queue.
final class PersonFinder: @unchecked Sendable {
    private let request = VNGeneratePersonSegmentationRequest()
    private let handler = VNSequenceRequestHandler()
    init(_ quality: VNGeneratePersonSegmentationRequest.QualityLevel) {
        request.qualityLevel = quality
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
    }
    /// White where people are, in a size of its own.
    func mask(_ picture: CIImage) throws -> CVPixelBuffer {
        try handler.perform([request], on: picture)
        guard let mask = request.results?.first?.pixelBuffer else { throw CocoaError(.featureUnsupported) }
        return mask
    }
    static func image(_ mask: CVPixelBuffer) -> CIImage { CIImage(cvPixelBuffer: mask, options: [.colorSpace: NSNull()]) }

    /// The box around all people, 0…1, y downwards. nil: nobody.
    static func box(_ mask: CVPixelBuffer) -> CGRect? {
        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(mask) else { return nil }
        let w = CVPixelBufferGetWidth(mask), h = CVPixelBufferGetHeight(mask), row = CVPixelBufferGetBytesPerRow(mask), step = max(1, w / 192)
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        var columns = [Int](repeating: 0, count: w / step + 1), rows = [Int](repeating: 0, count: h / step + 1), all = 0
        for y in stride(from: 0, to: h, by: step) {
            for x in stride(from: 0, to: w, by: step) where bytes[y * row + x] > 127 { columns[x / step] += 1; rows[y / step] += 1; all += 1 }
        }
        // A few stray dots are nobody.
        guard all * step * step * 100 > w * h else { return nil }
        guard let left = columns.firstIndex(where: { $0 > 1 }), let right = columns.lastIndex(where: { $0 > 1 }),
              let top = rows.firstIndex(where: { $0 > 1 }), let bottom = rows.lastIndex(where: { $0 > 1 }) else { return nil }
        let kx = Double(step) / Double(w), ky = Double(step) / Double(h)
        let box = CGRect(x: Double(left) * kx, y: Double(top) * ky, width: Double(right - left + 1) * kx, height: Double(bottom - top + 1) * ky)
        return box.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    }
}

@MainActor public final class LivePersonMask: PersonMaskDevice {
    private nonisolated static let queue = DispatchQueue(label: "person mask", qos: .userInitiated)
    private nonisolated static let painter = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()])
    public init() {}

    public func mask(of photo: any CanvasImage, isFrame: Bool) async throws -> PixelData {
        guard let bitmap = photo.bitmap else { throw CocoaError(.featureUnsupported) }
        return try await withCheckedThrowingContinuation { (done: CheckedContinuation<PixelData, any Error>) in
            Self.queue.async { done.resume(with: Result { try Self.find(bitmap, isFrame) }) }
        }
    }
    private nonisolated static func find(_ photo: CGImage, _ isFrame: Bool) throws -> PixelData {
        let found = try PersonFinder(isFrame ? .balanced : .accurate).mask(CIImage(cgImage: photo))
        let mask = PersonFinder.image(found), longest = Double(max(photo.width, photo.height))
        // Vision has its own proportions; the answer has those of the photo.
        let k = min(1, Double(max(mask.extent.width, mask.extent.height)) / longest)
        let w = max(1, Int((Double(photo.width) * k).rounded())), h = max(1, Int((Double(photo.height) * k).rounded()))
        let red = CIVector(x: 1, y: 0, z: 0, w: 0), none = CIVector(x: 0, y: 0, z: 0, w: 0)
        let grey = mask.clampedToExtent()
            .transformed(by: CGAffineTransform(scaleX: CGFloat(w) / mask.extent.width, y: CGFloat(h) / mask.extent.height))
            .applyingFilter("CIColorMatrix", parameters: ["inputRVector": red, "inputGVector": red, "inputBVector": red, "inputAVector": none, "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 1)])
        var data = [UInt8](repeating: 0, count: w * h * 4)
        painter.render(grey, toBitmap: &data, rowBytes: w * 4, bounds: CGRect(x: 0, y: 0, width: w, height: h), format: .RGBA8, colorSpace: nil)
        return PixelData(width: w, height: h, data: data)
    }
}
#endif
