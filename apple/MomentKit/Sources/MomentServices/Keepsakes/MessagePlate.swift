import Foundation

/// The white plate with the QR in a bottom corner of the photo, in layout units (js/message.js `plateRect`).
public struct MessagePlate: Equatable, Sendable {
    public enum Corner: String, Codable, CaseIterable, Sendable { case right, left }
    public enum Size: String, Codable, CaseIterable, Sendable {
        case normal, large
        var units: Double { self == .large ? 200 : 150 }
        /// Printed width in centimetres (every layout prints at 300 dots per inch).
        public var centimetres: Double { units / 300 * 2.54 }
    }
    public let x, y, w, h: Double
    /// Side of the QR part, quiet zone included; the label is under it.
    public let qrSide: Double
    public let labelHeight: Double
    /// The address in the QR: error correction L, quiet zone 2 modules.
    public let url: URL
    public let kind: MessageKind

    public init(width: Double, height: Double, corner: Corner, size: Size, url: URL, kind: MessageKind) {
        func round(_ v: Double) -> Double { (v + 0.5).rounded(.down) }
        let short = min(width, height), inset = max(10, round(short * 0.012))
        qrSide = round(min(size.units, short * 0.4))
        labelHeight = round(qrSide * 0.17)
        w = qrSide; h = qrSide + labelHeight
        x = corner == .left ? inset : width - w - inset
        y = height - h - inset
        self.url = url; self.kind = kind
    }
    /// The line under the QR, printed into the photo.
    public var label: String { kind == .video ? L("찍으면 영상 편지 ▶") : L("찍으면 목소리 메시지 ▶") }
}
