#if canImport(AVFoundation) && canImport(CoreGraphics) && (os(iOS) || os(macOS))
import AVFoundation
import CoreGraphics
import Foundation
import MomentEngine
import MomentFeatures
import MomentServices

/// Silent films, as fast as the device can.
@MainActor public final class LiveVideoWriter: VideoWriter {
    private static let queue = DispatchQueue(label: "video writer", qos: .userInitiated)
    public init() {}

    public func write(_ plan: VideoPlan, progress: @escaping @Sendable (Double) -> Bool) async throws -> Data {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("momentcut-film-\(UUID().uuidString).mp4")
        defer { try? FileManager.default.removeItem(at: url) }
        let order = Order(plan: plan, url: url, progress: progress)
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            Self.queue.async { order.run { done.resume(with: $0) } }
        }
        return try Data(contentsOf: url)
    }
}

/// One film; used by the writer's queue only.
private final class Order: @unchecked Sendable {
    private let plan: VideoPlan, url: URL, progress: (Double) -> Bool
    init(plan: VideoPlan, url: URL, progress: @escaping (Double) -> Bool) { self.plan = plan; self.url = url; self.progress = progress }

    func run(_ done: @escaping (Result<Void, any Error>) -> Void) {
        do {
            let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
            do { try draw(into: writer) } catch {
                if writer.status == .writing { writer.cancelWriting() }
                throw error
            }
            writer.finishWriting { done(writer.status == .completed ? .success(()) : .failure(writer.error ?? APIError("video"))) }
        } catch { done(.failure(error)) }
    }

    private func draw(into writer: AVAssetWriter) throws {
        writer.shouldOptimizeForNetworkUse = true
        let colours: [String: Any] = [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ]
        let quality: [String: Any] = [AVVideoAverageBitRateKey: plan.bitRate, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: plan.width, AVVideoHeightKey: plan.height,
            AVVideoColorPropertiesKey: colours, AVVideoCompressionPropertiesKey: quality,
        ])
        input.expectsMediaDataInRealTime = false
        let frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: plan.width, kCVPixelBufferHeightKey as String: plan.height,
        ])
        guard !plan.times.isEmpty, writer.canAdd(input) else { throw APIError("video") }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? APIError("video") }
        writer.startSession(atSourceTime: .zero)
        for (n, time) in plan.times.enumerated() {
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing else { throw writer.error ?? APIError("video") }
                Thread.sleep(forTimeInterval: 0.002)
            }
            try autoreleasepool {
                let buffer = try copy(plan.picture(n), frames.pixelBufferPool)
                guard frames.append(buffer, withPresentationTime: Self.time(time)) else { throw writer.error ?? APIError("video") }
            }
            guard progress(Double(n + 1) / Double(plan.times.count)) else { throw CancellationError() }
        }
        input.markAsFinished()
        // The last picture stays until here.
        writer.endSession(atSourceTime: Self.time(plan.duration))
    }
    private static func time(_ seconds: Double) -> CMTime { CMTime(seconds: seconds, preferredTimescale: 600) }

    private func copy(_ picture: any CanvasImage, _ pool: CVPixelBufferPool?) throws -> CVPixelBuffer {
        var made: CVPixelBuffer?
        if let pool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made) }
        guard let made, let bitmap = picture.bitmap, let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw APIError("video") }
        CVPixelBufferLockBaseAddress(made, [])
        defer { CVPixelBufferUnlockBaseAddress(made, []) }
        let order = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let c = CGContext(data: CVPixelBufferGetBaseAddress(made), width: plan.width, height: plan.height, bitsPerComponent: 8,
                                bytesPerRow: CVPixelBufferGetBytesPerRow(made), space: space, bitmapInfo: order) else { throw APIError("video") }
        let all = CGRect(x: 0, y: 0, width: plan.width, height: plan.height)
        c.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        c.fill(all)
        c.draw(bitmap, in: all)
        return made
    }
}
#endif
