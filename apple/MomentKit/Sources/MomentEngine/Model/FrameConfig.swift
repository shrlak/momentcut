import Foundation

/// Everything that describes one frame: layout, background, decorations, texts, studio extras.
///
/// The JSON is the same as the web app's `cfg` object. Frame files, market frames, share codes and saved frames move between the
/// website and this app, so key names and value ranges must not change (rules: `FrameConfig.sanitized`, from `js/studio.js`).
public struct FrameConfig: Codable, Equatable, Sendable {
    public var layout = "strip"
    public var preset = ""
    public var bg = "mcb_ivory"
    public var bgColor = "#2a4d7a"
    public var top: [String] = []
    public var corner = "none"
    public var bottom = "none"
    public var border = "none"
    public var borderColor = "#ffffff"
    public var titleText = ""
    public var titleFont = "serif"
    public var titleColor = "#ffffff"
    public var textColor = "#cfe0ff"
    public var message = ""
    public var dateOn = true
    public var dateFmt = "dot"
    public var brandOn = true
    public var brandText = "MOMENT CUT"
    public var filter = "none"
    public var edition = "basic"
    public var mood = ""
    public var v: Int?
    public var bdayName: String?
    public var bdayAge: String?

    // Frame studio extras. nil means "not set": the original look.
    public var bgFx: BackgroundFx?
    public var slotRadius: Double?
    public var slotGap: Double?
    public var slotMargin: Double?
    public var slotShadow: Double?
    public var slotBorder: SlotBorder?
    public var logo: Logo?
    public var overlay: Overlay?
    public var texts: [FreeText]?
    public var frameStickers: [Pin]?
    public var layers: Layers?

    public init() {}

    public struct BackgroundFx: Codable, Equatable, Sendable {
        /// solid | grad | dots | stripes | check
        public var mode = "solid"
        public var c1 = "#f7f1e6"
        public var c2 = "#e8d9c4"
        public var angle = 180.0
        public var size = 28.0
        public var on: Bool?
        public init() {}
    }
    public struct SlotBorder: Codable, Equatable, Sendable {
        public var w: Double
        public var c: String
        public init(w: Double, c: String) { self.w = w; self.c = c }
    }
    public struct Logo: Codable, Equatable, Sendable {
        /// A data URL (png, jpeg or webp).
        public var src: String
        public var pos = "br"
        public var size = 0.7
        public var opacity = 1.0
        public init(src: String) { self.src = src }
    }
    /// Frame pictures by layout; the value is the id of a stored picture.
    public struct Overlay: Codable, Equatable, Sendable {
        public var pos = "over"
        public var pictures: [String: String] = [:]
        public init() {}
        struct Key: CodingKey { var stringValue: String; init(stringValue: String) { self.stringValue = stringValue }; var intValue: Int? { nil }; init?(intValue: Int) { nil } }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Key.self)
            for k in c.allKeys {
                guard let v = try? c.decode(String.self, forKey: k) else { continue }
                if k.stringValue == "pos" { pos = v } else { pictures[k.stringValue] = v }
            }
        }
        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: Key.self)
            try c.encode(pos, forKey: Key(stringValue: "pos"))
            for (k, v) in pictures { try c.encode(v, forKey: Key(stringValue: k)) }
        }
    }
    public struct FreeText: Codable, Equatable, Sendable, Identifiable {
        public var id: String
        public var t: String
        public var font = "jua"
        public var size = 24.0
        public var c = "#ffffff"
        public var o = "#000000"
        public var ow = 0.0
        public var x = 0.5
        public var y = 0.5
        public var r = 0.0
        public init(id: String, t: String) { self.id = id; self.t = t }
    }
    /// A sticker that belongs to the frame. Exactly one of: drawn sticker `a`, emoji `e`, text (`t == "text"`, `e`, `c`).
    public struct Pin: Codable, Equatable, Sendable, Identifiable {
        public var id: String
        public var x = 0.5
        public var y = 0.5
        public var s = 70.0
        public var r = 0.0
        public var k = 1.0
        public var t: String?
        public var a: String?
        public var e: String?
        public var c: String?
        public init(id: String) { self.id = id }
    }
    public struct Layers: Codable, Equatable, Sendable {
        public struct Name: Codable, Equatable, Sendable { public var k: String; public var n: String; public init(k: String, n: String) { self.k = k; self.n = n } }
        public struct Deco: Codable, Equatable, Sendable { public var top: [String]; public var corner: String; public var bottom: String; public init(top: [String], corner: String, bottom: String) { self.top = top; self.corner = corner; self.bottom = bottom } }
        public struct Stash: Codable, Equatable, Sendable { public var deco: Deco?; public var title: String?; public var msg: String?; public init() {} }
        public var order: [String]?
        public var hide: [String]?
        public var lock: [String]?
        public var names: [Name]?
        public var stash: Stash?
        public init() {}
    }

    // Lenient reading: a wrong type or a missing key keeps the default, as the web app does.
    private enum Keys: String, CodingKey {
        case layout, preset, bg, bgColor, top, corner, bottom, border, borderColor, titleText, titleFont, titleColor, textColor, message
        case dateOn, dateFmt, brandOn, brandText, filter, edition, mood, v, bdayName, bdayAge
        case bgFx, slotRadius, slotGap, slotMargin, slotShadow, slotBorder, logo, overlay, texts, frameStickers, layers
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        func get<T: Decodable>(_ k: Keys, _ into: inout T) { if let v = try? c.decode(T.self, forKey: k) { into = v } }
        func opt<T: Decodable>(_ k: Keys, _ into: inout T?) { if let v = try? c.decode(T.self, forKey: k) { into = v } }
        get(.layout, &layout); get(.preset, &preset); get(.bg, &bg); get(.bgColor, &bgColor); get(.top, &top); get(.corner, &corner)
        get(.bottom, &bottom); get(.border, &border); get(.borderColor, &borderColor); get(.titleText, &titleText); get(.titleFont, &titleFont)
        get(.titleColor, &titleColor); get(.textColor, &textColor); get(.message, &message); get(.dateOn, &dateOn); get(.dateFmt, &dateFmt)
        get(.brandOn, &brandOn); get(.brandText, &brandText); get(.filter, &filter); get(.edition, &edition); get(.mood, &mood)
        opt(.v, &v); opt(.bdayName, &bdayName); opt(.bdayAge, &bdayAge)
        opt(.bgFx, &bgFx); opt(.slotRadius, &slotRadius); opt(.slotGap, &slotGap); opt(.slotMargin, &slotMargin); opt(.slotShadow, &slotShadow)
        opt(.slotBorder, &slotBorder); opt(.logo, &logo); opt(.overlay, &overlay); opt(.texts, &texts); opt(.frameStickers, &frameStickers); opt(.layers, &layers)
    }
}

/// A sticker the person put on the finished strip. x and y are 0…1 of the strip, s is the size in layout units.
public struct Sticker: Codable, Equatable, Sendable, Identifiable {
    public var id = UUID()
    public var x: Double
    public var y: Double
    public var s: Double
    public var r = 0.0
    /// "text" for a text sticker
    public var t: String?
    /// name of a drawn sticker
    public var a: String?
    /// emoji or text
    public var e: String?
    /// colour of a text sticker
    public var c: String?
    public init(x: Double, y: Double, s: Double, r: Double = 0, t: String? = nil, a: String? = nil, e: String? = nil, c: String? = nil) {
        self.x = x; self.y = y; self.s = s; self.r = r; self.t = t; self.a = a; self.e = e; self.c = c
    }
    private enum CodingKeys: String, CodingKey { case x, y, s, r, t, a, e, c }
}

/// Where the photos and the footer are. Units: the strip's own pixels at scale 1.
public struct StripLayout: Equatable, Sendable {
    public struct Slot: Equatable, Sendable { public var x: Double; public var y: Double; public var w: Double; public var h: Double; public init(x: Double, y: Double, w: Double, h: Double) { self.x = x; self.y = y; self.w = w; self.h = h } }
    public struct Footer: Equatable, Sendable { public var y: Double; public var h: Double; public init(y: Double, h: Double) { self.y = y; self.h = h } }
    public var type: String
    /// drawing scale of texts and decorations for this layout
    public var k: Double
    /// heights of title, line and brand text inside the footer, 0…1
    public var ty: [Double]
    public var W: Double
    public var H: Double
    public var slots: [Slot]
    public var footer: Footer
    public var n: Int
    public var cols: Int
    public var rows: Int
    public init(type: String, k: Double, ty: [Double], W: Double, H: Double, slots: [Slot], footer: Footer, n: Int, cols: Int, rows: Int) {
        self.type = type; self.k = k; self.ty = ty; self.W = W; self.H = H; self.slots = slots; self.footer = footer; self.n = n; self.cols = cols; self.rows = rows
    }
}

/// Things the drawing code needs from outside. The app sets them once at start; the tests set a fixed date.
public enum Engine {
    nonisolated(unsafe) public static var now: () -> Date = { Date() }
    nonisolated(unsafe) public static var calendar: Calendar = .current
    /// "ko" or "en": language of the default texts printed into the picture
    nonisolated(unsafe) public static var language = "ko"
    /// Korean → current language, for default texts printed into the picture
    nonisolated(unsafe) public static var translate: (String) -> String = { $0 }
    /// Makes an off-screen canvas. The app sets a `CGCanvas`.
    nonisolated(unsafe) public static var makeCanvas: (_ width: Int, _ height: Int) -> Canvas2D = { Canvas2D(width: $0, height: $1) }
    /// A stored picture (frame overlay, by id) or a decoded data URL (logo). nil while it is not there.
    nonisolated(unsafe) public static var picture: (String) -> (any CanvasImage)? = { _ in nil }
    /// Only the comparison with the web app (Tools/engine-probe) sets this to true. In the web app's `drawMcBrand` the line
    /// `ctx.font=font(fs)` hangs behind a `//` comment, so the footer "Moment Cut" is drawn in the canvas default font, 10px sans-serif.
    /// The app draws it in the intended font and size; with `true` the engine repeats the mistake, so that the pictures can be compared.
    nonisolated(unsafe) public static var webFooterBug = false
}
