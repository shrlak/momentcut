import Foundation

/// The drawing surface every frame, sticker and card is drawn on.
///
/// It has the same calls, state and rules as the web canvas (`CanvasRenderingContext2D`), because the frames were first drawn
/// for the web app and both apps must print the same picture. Two implementations exist:
/// `CGCanvas` (CoreGraphics, used by the app) and `RecordingCanvas` (writes the calls down, used by the tests).
open class Canvas2D: CanvasImage {
    public struct State {
        public var fillStyle: any CanvasPaint = "#000000"
        public var strokeStyle: any CanvasPaint = "#000000"
        public var lineWidth = 1.0
        public var lineCap = "butt"
        public var lineJoin = "miter"
        public var miterLimit = 10.0
        public var lineDash: [Double] = []
        public var lineDashOffset = 0.0
        public var globalAlpha = 1.0
        public var globalCompositeOperation = "source-over"
        public var shadowColor = "rgba(0,0,0,0)"
        public var shadowBlur = 0.0
        public var shadowOffsetX = 0.0
        public var shadowOffsetY = 0.0
        public var font = "10px sans-serif"
        public var textAlign = "start"
        public var textBaseline = "alphabetic"
        public var letterSpacing = "0px"
        public var imageSmoothingEnabled = true
        public var imageSmoothingQuality = "low"
        public init() {}
    }

    /// One saved property, so that an implementation can react to a change.
    public enum Key: String {
        case fillStyle, strokeStyle, lineWidth, lineCap, lineJoin, miterLimit, lineDash, lineDashOffset, globalAlpha
        case globalCompositeOperation, shadowColor, shadowBlur, shadowOffsetX, shadowOffsetY, font, textAlign, textBaseline
        case letterSpacing, imageSmoothingEnabled, imageSmoothingQuality
    }

    public private(set) var width: Int
    public private(set) var height: Int
    public var pixelWidth: Double { Double(width) }
    public var pixelHeight: Double { Double(height) }
    public private(set) var state = State()
    private var saved: [State] = []

    public init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
    }

    // MARK: state

    public var fillStyle: any CanvasPaint { get { state.fillStyle } set { state.fillStyle = newValue; didSet(.fillStyle) } }
    public var strokeStyle: any CanvasPaint { get { state.strokeStyle } set { state.strokeStyle = newValue; didSet(.strokeStyle) } }
    public var lineWidth: Double { get { state.lineWidth } set { if newValue > 0, newValue.isFinite { state.lineWidth = newValue; didSet(.lineWidth) } } }
    public var lineCap: String { get { state.lineCap } set { state.lineCap = newValue; didSet(.lineCap) } }
    public var lineJoin: String { get { state.lineJoin } set { state.lineJoin = newValue; didSet(.lineJoin) } }
    public var miterLimit: Double { get { state.miterLimit } set { state.miterLimit = newValue; didSet(.miterLimit) } }
    public var lineDashOffset: Double { get { state.lineDashOffset } set { state.lineDashOffset = newValue; didSet(.lineDashOffset) } }
    public var globalAlpha: Double { get { state.globalAlpha } set { if (0...1).contains(newValue) { state.globalAlpha = newValue; didSet(.globalAlpha) } } }
    public var globalCompositeOperation: String { get { state.globalCompositeOperation } set { state.globalCompositeOperation = newValue; didSet(.globalCompositeOperation) } }
    public var shadowColor: String { get { state.shadowColor } set { state.shadowColor = newValue; didSet(.shadowColor) } }
    public var shadowBlur: Double { get { state.shadowBlur } set { if newValue >= 0, newValue.isFinite { state.shadowBlur = newValue; didSet(.shadowBlur) } } }
    public var shadowOffsetX: Double { get { state.shadowOffsetX } set { state.shadowOffsetX = newValue; didSet(.shadowOffsetX) } }
    public var shadowOffsetY: Double { get { state.shadowOffsetY } set { state.shadowOffsetY = newValue; didSet(.shadowOffsetY) } }
    public var font: String { get { state.font } set { state.font = newValue; didSet(.font) } }
    public var textAlign: String { get { state.textAlign } set { state.textAlign = newValue; didSet(.textAlign) } }
    public var textBaseline: String { get { state.textBaseline } set { state.textBaseline = newValue; didSet(.textBaseline) } }
    public var letterSpacing: String { get { state.letterSpacing } set { state.letterSpacing = newValue; didSet(.letterSpacing) } }
    public var imageSmoothingEnabled: Bool { get { state.imageSmoothingEnabled } set { state.imageSmoothingEnabled = newValue; didSet(.imageSmoothingEnabled) } }
    public var imageSmoothingQuality: String { get { state.imageSmoothingQuality } set { state.imageSmoothingQuality = newValue; didSet(.imageSmoothingQuality) } }
    public func setLineDash(_ pattern: [Double]) { state.lineDash = pattern; didSet(.lineDash) }
    public func getLineDash() -> [Double] { state.lineDash }

    /// Called after a state property changed.
    open func didSet(_ key: Key) {}

    open func save() { saved.append(state) }
    open func restore() { if let last = saved.popLast() { state = last } }

    /// Gives the canvas a new size and, like the web canvas, clears it and resets its state.
    open func resize(width: Int, height: Int) {
        self.width = max(1, width); self.height = max(1, height)
        state = State(); saved = []
    }

    // MARK: transform

    open func translate(_ x: Double, _ y: Double) {}
    open func rotate(_ angle: Double) {}
    open func scale(_ x: Double, _ y: Double) {}
    open func transform(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) {}
    open func setTransform(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ e: Double, _ f: Double) {}

    // MARK: path

    open func beginPath() {}
    open func closePath() {}
    open func moveTo(_ x: Double, _ y: Double) {}
    open func lineTo(_ x: Double, _ y: Double) {}
    open func quadraticCurveTo(_ cx: Double, _ cy: Double, _ x: Double, _ y: Double) {}
    open func bezierCurveTo(_ c1x: Double, _ c1y: Double, _ c2x: Double, _ c2y: Double, _ x: Double, _ y: Double) {}
    open func arc(_ x: Double, _ y: Double, _ r: Double, _ start: Double, _ end: Double, _ counterclockwise: Bool = false) {}
    open func arcTo(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ r: Double) {}
    open func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rotation: Double, _ start: Double, _ end: Double, _ counterclockwise: Bool = false) {}
    open func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {}
    open func roundRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) {}
    open func fill(_ rule: String = "nonzero") {}
    open func stroke() {}
    open func clip(_ rule: String = "nonzero") {}

    // MARK: rectangles, text, pictures

    open func fillRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {}
    open func strokeRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {}
    open func clearRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {}
    open func fillText(_ text: String, _ x: Double, _ y: Double, _ maxWidth: Double? = nil) {}
    open func strokeText(_ text: String, _ x: Double, _ y: Double, _ maxWidth: Double? = nil) {}
    /// Width of the text in the current font (`measureText(text).width` on the web).
    open func measureText(_ text: String) -> Double { 0 }
    /// Draws the part (sx, sy, sw, sh) of the picture into the rectangle (dx, dy, dw, dh).
    open func drawImage(_ image: any CanvasImage, _ sx: Double, _ sy: Double, _ sw: Double, _ sh: Double, _ dx: Double, _ dy: Double, _ dw: Double, _ dh: Double) {}
    public func drawImage(_ image: any CanvasImage, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        drawImage(image, 0, 0, image.pixelWidth, image.pixelHeight, x, y, w, h)
    }
    public func drawImage(_ image: any CanvasImage, _ x: Double, _ y: Double) {
        drawImage(image, 0, 0, image.pixelWidth, image.pixelHeight, x, y, image.pixelWidth, image.pixelHeight)
    }

    public func createLinearGradient(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> CanvasGradient { CanvasGradient(.linear(x0, y0, x1, y1)) }
    public func createRadialGradient(_ x0: Double, _ y0: Double, _ r0: Double, _ x1: Double, _ y1: Double, _ r1: Double) -> CanvasGradient { CanvasGradient(.radial(x0, y0, r0, x1, y1, r1)) }
    public func createPattern(_ image: any CanvasImage, _ repetition: String = "repeat") -> CanvasPattern { CanvasPattern(image, repetition) }

    // MARK: pixels

    /// The pixels as straight (not premultiplied) RGBA, 8 bits each, like `getImageData`.
    open func getImageData(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> PixelData { PixelData(width: w, height: h) }
    open func putImageData(_ pixels: PixelData, _ x: Int, _ y: Int) {}
}

/// Something `drawImage` can draw: a photo, a decoded picture or another canvas.
public protocol CanvasImage: AnyObject {
    var pixelWidth: Double { get }
    var pixelHeight: Double { get }
}

/// A colour string ("#rrggbb", "rgba(…)"), a gradient or a pattern.
public protocol CanvasPaint {}
extension String: CanvasPaint {}

public final class CanvasGradient: CanvasPaint {
    public enum Shape {
        case linear(Double, Double, Double, Double)
        case radial(Double, Double, Double, Double, Double, Double)
    }
    public let shape: Shape
    public private(set) var stops: [(offset: Double, color: String)] = []
    public init(_ shape: Shape) { self.shape = shape }
    public func addColorStop(_ offset: Double, _ color: String) { stops.append((offset, color)) }
}

public final class CanvasPattern: CanvasPaint {
    public let image: any CanvasImage
    public let repetition: String
    public init(_ image: any CanvasImage, _ repetition: String) { self.image = image; self.repetition = repetition }
}

/// Straight RGBA pixels.
public struct PixelData {
    public var width: Int
    public var height: Int
    public var data: [UInt8]
    public init(width: Int, height: Int) { self.width = width; self.height = height; data = [UInt8](repeating: 0, count: max(0, width * height * 4)) }
    public init(width: Int, height: Int, data: [UInt8]) { self.width = width; self.height = height; self.data = data }
}
