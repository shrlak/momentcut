import Foundation
import MomentEngine
import MomentServices
import Observation

/// How a finished strip goes on paper: 4 × 6 inch, without margins.
public struct StripPrintJob: Equatable, Sendable {
    public struct Box: Equatable, Sendable {
        public var x: Double, y: Double, width: Double, height: Double
        public init(x: Double, y: Double, width: Double, height: Double) { self.x = x; self.y = y; self.width = width; self.height = height }
    }
    /// Paper in inches: 4 × 6, or 6 × 4 for pictures that are wider than high.
    public let width: Double
    public let height: Double
    /// Where the picture goes, in inches from the top left corner. It is never cut; what it leaves free stays white. The vertical strip is
    /// there twice, side by side, and fills the paper: one cut down the middle makes two.
    public let copies: [Box]
    public var isLandscape: Bool { width > height }

    /// `pictureWidth` and `pictureHeight` are the size of the finished strip in any unit.
    public init(layout: String, pictureWidth: Double, pictureHeight: Double) {
        let wide = pictureWidth > pictureHeight, pair = layout == "strip", columns = pair ? 2.0 : 1
        width = wide ? 6 : 4; height = wide ? 4 : 6
        let scale = min(width / (pictureWidth * columns), height / pictureHeight), w = pictureWidth * scale, h = pictureHeight * scale
        let left = (width - w * columns) / 2, top = (height - h) / 2
        copies = (0..<Int(columns)).map { Box(x: left + Double($0) * w, y: top, width: w, height: h) }
    }
}

/// 인쇄하기.
@MainActor @Observable public final class StripPrintModel {
    /// The button waits meanwhile, so that a second tap prints nothing twice.
    public private(set) var isPrinting = false
    private let printer: any PrinterDevice, store: EventStore, announcer: any Announcer
    public init(printer: any PrinterDevice, store: EventStore, announcer: any Announcer) { self.printer = printer; self.store = store; self.announcer = announcer }

    /// Prints the finished strip (`picture`: the export at scale 2, with the watermark of the free plan). True when it was printed; the caller then keeps
    /// the strip in 갤러리 as for the other ways out, and calls `EventModeModel.finished()`.
    /// In 행사 모드 it goes straight to the printer the host picked.
    public func print(layout: String, picture: () -> (any CanvasImage)?) async -> Bool {
        guard !isPrinting else { return false }
        isPrinting = true
        defer { isPrinting = false }
        guard let picture = picture() else { announcer.say(L("인쇄할 사진을 만들지 못했어요")); return false }
        let job = StripPrintJob(layout: layout, pictureWidth: picture.pixelWidth, pictureHeight: picture.pixelHeight)
        do { return try await printer.print(picture, job, printer: store.mode.on ? store.mode.printer : nil) } catch {
            announcer.say(L("인쇄를 시작하지 못했어요"))
            return false
        }
    }
    /// The host picks the printer guests use without a window. Closing the picker changes nothing.
    public func pickPrinter() async { if let picked = await printer.pickPrinter() { store.usePrinter(picked) } }
    public func forgetPrinter() { store.usePrinter(nil) }
    public var hasPrinter: Bool { store.mode.printer != nil }
}
