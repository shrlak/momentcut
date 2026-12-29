import Foundation
import MomentEngine

// The three ways a frame travels between people and between this app and the website: a PNG with the frame data inside, a JSON file and
// a short text code. Formats: js/studio.js ("frame PNG", "share code"); nothing in here may change without the website.

/// The data of a frame file: `{kind: "momentcut-frame", v, id?, name, edition, created, cfg, images?}`.
public struct FrameFile: Sendable {
    public static let kind = "momentcut-frame"
    /// What the app writes into a PNG.
    public static let version = 3
    /// What the market accepts (server/src/market.js); such a file has no id.
    public static let marketVersion = 2
    /// Largest data of a file with pictures.
    public static let maxBytes = 24 * 1024 * 1024

    public var version = FrameFile.version
    public var id: String?
    public var name: String
    public var created = Date()
    public var cfg: FrameConfig
    /// Frame pictures as data URLs, by the id that `cfg.overlay` names.
    public var images: [String: String]
    /// The file named a logo or frame pictures; whether they could be read is seen later.
    public private(set) var hadLogo = false
    public private(set) var hadPictures = false

    public init(id: String? = nil, name: String, cfg: FrameConfig, images: [String: String] = [:]) {
        self.id = id; self.name = name; self.cfg = cfg; self.images = images
    }

    /// Reads a file. nil when it is not a Moment Cut frame.
    public init?(json text: String) {
        guard let raw = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any], raw["kind"] as? String == Self.kind,
              let cfg = raw["cfg"] as? [String: Any], let config = FrameConfig(json: cfg) else { return nil }
        id = raw["id"] as? String
        name = raw["name"] as? String ?? ""
        self.cfg = config
        images = (raw["images"] as? [String: Any] ?? [:]).compactMapValues { $0 as? String }
        version = raw["v"] as? Int ?? 1
        hadLogo = cfg["logo"] is [String: Any]
        hadPictures = cfg["overlay"] is [String: Any]
    }

    public func json() throws -> String {
        struct File: Encodable {
            let kind: String, v: Int, id: String?, name: String, edition: String, created: String, cfg: FrameConfig, images: [String: String]?
        }
        let file = File(kind: Self.kind, v: version, id: id, name: name, edition: cfg.edition,
                        created: created.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)), cfg: cfg, images: images.isEmpty ? nil : images)
        return try file.jsonText()
    }
}

extension FrameConfig {
    /// The shapes a frame can have a picture for.
    static let shapes = ["strip", "wide", "square", "grid6", "grid6w", "grid9"]
    init?(json: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: json), let read = try? JSONDecoder().decode(FrameConfig.self, from: data) else { return nil }
        self = read
    }
    /// Ids of the frame's pictures, one for each shape that has one.
    public var pictureIDs: [String] {
        Self.shapes.compactMap { overlay?.pictures[$0] }.filter { $0.wholeMatch(of: #/ov_[a-z0-9]{6,40}/#) != nil }
    }
    /// Takes out the pictures of shapes for which `keep` answers false; without any picture left the frame has no overlay.
    public mutating func keepPictures(_ keep: (_ shape: String, _ id: String) -> Bool) {
        guard var kept = overlay else { return }
        kept.pictures = kept.pictures.filter { Self.shapes.contains($0.key) && keep($0.key, $0.value) }
        overlay = kept.pictures.isEmpty ? nil : kept
    }

    /// True when both draw the same frame. The shape, the theme it came from and the music do not count (`sig` in js/studio.js).
    public func isSameDesign(as other: FrameConfig) -> Bool { design == other.design }
    private var design: FrameConfig {
        var c = self
        c.layout = ""; c.preset = ""; c.mood = ""; c.v = nil
        if let src = c.logo?.src { c.logo!.src = "\(src.utf8.count):\(src.suffix(48))" }
        if c.bg == "image" { c.bg = "custom" }
        c.bgFx?.on = nil
        if c.bg != "studio" { c.bgFx = nil }
        // Pins got ids together with layers; an older copy of the same frame has others.
        if c.layers == nil { c.frameStickers = c.frameStickers?.map { var p = $0; p.id = ""; return p } }
        return c
    }
}

extension Encodable {
    func jsonText() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
        return String(decoding: try encoder.encode(self), as: UTF8.self)
    }
}

/// "data:image/png;base64,…": how pictures are written into a frame file.
public struct PictureURL: Equatable, Sendable {
    /// png, jpeg or webp
    public let type: String
    public let bytes: Data
    /// nil for any other kind of address and for broken base64.
    public init?(_ text: String) {
        guard let match = text.prefixMatch(of: #/data:image/(png|jpeg|webp);base64,/#), let bytes = Data(base64Encoded: String(text[match.range.upperBound...])), !bytes.isEmpty else { return nil }
        type = String(match.1); self.bytes = bytes
    }
    /// A picture file; the type is read from its first bytes.
    public init?(bytes: Data) {
        let head = [UInt8](bytes.prefix(12))
        if head.starts(with: FramePNG.signature) { type = "png" }
        else if head.starts(with: [0xff, 0xd8, 0xff]) { type = "jpeg" }
        else if head.count == 12, head[0..<4].elementsEqual("RIFF".utf8), head[8..<12].elementsEqual("WEBP".utf8) { type = "webp" }
        else { return nil }
        self.bytes = bytes
    }
    public var text: String { "data:image/\(type);base64," + bytes.base64EncodedString() }
}

/// A picture that carries its frame in an `iTXt` chunk, so it can be opened and changed again.
public enum FramePNG {
    public static let maxBytes = 40 * 1024 * 1024
    static let maxData = 30 * 1024 * 1024, maxChunks = 50_000
    static let signature: [UInt8] = [137, 80, 78, 71, 13, 10, 26, 10]

    public enum Content: Equatable, Sendable {
        /// Not a PNG at all, or one that is cut off.
        case notPNG
        /// An ordinary picture.
        case plain
        /// Frame data is there but cannot be read.
        case damaged
        case frame(String)
    }

    private struct Chunk { var type: String; var body: Range<Int> }
    private static func chunks(_ b: [UInt8]) -> [Chunk]? {
        guard b.starts(with: signature) else { return nil }
        var list: [Chunk] = [], i = 8
        while i < b.count {
            guard i + 12 <= b.count, list.count < maxChunks else { return nil }
            let n = Int(number(b, i)), type = b[i + 4..<i + 8]
            guard n <= b.count - i - 12, type.allSatisfy({ (65...90).contains($0) || (97...122).contains($0) }) else { return nil }
            list.append(Chunk(type: String(decoding: type, as: UTF8.self), body: i + 8..<i + 8 + n))
            i += 12 + n
            if list.last!.type == "IEND" { break }
        }
        return list.first?.type == "IHDR" && list.last?.type == "IEND" ? list : nil
    }
    private static func number(_ b: [UInt8], _ i: Int) -> UInt32 { b[i..<i + 4].reduce(0) { $0 << 8 | UInt32($1) } }
    private static func isFrame(_ chunk: Chunk, _ b: [UInt8]) -> Bool {
        ["iTXt", "zTXt", "tEXt"].contains(chunk.type) && b[chunk.body].starts(with: Array(FrameFile.kind.utf8) + [0])
    }

    /// Puts the frame data in front of the last chunk of a finished PNG. Encoding the picture again afterwards would lose it.
    public static func embed(_ json: String, in png: Data) -> Data? {
        let b = [UInt8](png), text = Array(json.utf8)
        guard text.count <= maxData, let list = chunks(b) else { return nil }
        let body = Array(FrameFile.kind.utf8) + [0, 1, 0, 0, 0] + Deflate.zlib(text)
        var out = signature
        for chunk in list {
            if chunk.type == "IEND" {
                let named = Array("iTXt".utf8) + body
                out += Deflate.bigEndian(UInt32(body.count)) + named + Deflate.bigEndian(Deflate.crc32(named[...]))
            }
            if !isFrame(chunk, b) { out += b[chunk.body.lowerBound - 8..<chunk.body.upperBound + 4] }
        }
        return Data(out)
    }

    public static func read(_ file: Data) -> Content {
        let b = [UInt8](file)
        guard let list = chunks(b) else { return .notPNG }
        guard let chunk = list.first(where: { isFrame($0, b) }) else { return .plain }
        guard Deflate.crc32(b[chunk.body.lowerBound - 4..<chunk.body.upperBound]) == number(b, chunk.body.upperBound) else { return .damaged }
        var rest = b[chunk.body].dropFirst(FrameFile.kind.utf8.count + 1), zipped = chunk.type == "zTXt"
        if chunk.type == "iTXt" {
            guard rest.count > 2, let flag = rest.popFirst(), let method = rest.popFirst(), flag == 0 || (flag == 1 && method == 0) else { return .damaged }
            zipped = flag == 1
            // The language and the translated keyword, each ended by a zero.
            for _ in 0..<2 {
                guard let end = rest.firstIndex(of: 0) else { return .damaged }
                rest = rest[(end + 1)...]
            }
        } else if zipped {
            guard rest.popFirst() == 0 else { return .damaged }
        }
        var bytes = Array(rest)
        if zipped {
            guard let plain = try? Deflate.unzlib(bytes, limit: maxData) else { return .damaged }
            bytes = plain
        }
        guard bytes.count <= maxData, let text = String(validating: bytes, as: UTF8.self) else { return .damaged }
        return .frame(text)
    }

    /// "이름.momentcut.png"
    public static func fileName(_ name: String, preview: Bool = false) -> String {
        let clean = String(name.unicodeScalars.filter { $0.value > 31 && !"\\/:*?\"<>|".unicodeScalars.contains($0) }).replacing(#/\s+/#, with: "_").limited(40)
        return (clean.isEmpty ? "frame" : clean) + (preview ? ".momentcut-preview.png" : ".momentcut.png")
    }
}

/// A frame as text: `MC2.` + base64url(raw deflate(JSON)) or `MC1.` + base64url(JSON), with JSON = `{"n": name, "c": cfg}`.
public enum ShareCode {
    public static let maxLength = 40_000
    private struct Content: Encodable { let n: String, c: FrameConfig }

    /// The code of a frame. The logo and the pictures do not fit into it.
    public static func make(name: String, cfg: FrameConfig) -> String? {
        var cfg = cfg
        cfg.logo = nil; cfg.overlay = nil
        guard let json = try? Content(n: name.limited(30), c: cfg).jsonText() else { return nil }
        let text = Data(Deflate.compress(Array(json.utf8))).base64EncodedString()
        return "MC2." + text.replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    }

    /// Reads a code, also one with line breaks from a chat. nil when it is none.
    public static func read(_ code: String) -> (name: String, cfg: FrameConfig)? {
        let clean = code.filter { !$0.isWhitespace && $0 != "\u{feff}" }
        guard let match = clean.wholeMatch(of: #/MC([12])\.([A-Za-z0-9_\-]+)/#), (8...maxLength).contains(match.2.count) else { return nil }
        var base64 = String(match.2).replacing("-", with: "+").replacing("_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard var bytes = Data(base64Encoded: base64).map(Array.init) else { return nil }
        if match.1 == "2" {
            guard let (plain, end) = try? Deflate.expand(bytes, limit: 200_000), end == bytes.count else { return nil }
            bytes = plain
        }
        guard bytes.count <= 200_000, let raw = (try? JSONSerialization.jsonObject(with: Data(bytes))) as? [String: Any],
              let cfg = (raw["c"] as? [String: Any]).flatMap(FrameConfig.init(json:)) else { return nil }
        return (raw["n"] as? String ?? "", cfg)
    }
}

extension String {
    /// At most `n` JavaScript characters, so that a length is the same limit here, on the website and on the server.
    public func limited(_ n: Int) -> String {
        guard utf16.count > n else { return self }
        var cut = self
        while cut.utf16.count > n { cut.removeLast() }
        return cut
    }
    public var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
