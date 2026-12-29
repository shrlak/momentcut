import Foundation
import MomentEngine

/// 손님 폰으로 찍기: the host's frame on its way to a guest.
public struct GuestFrame: Equatable, Sendable {
    public var edition: String
    public var frame: FrameConfig
    /// The frame's own background photo (`bg == "image"`) as a data URL.
    public var backgroundPhoto: String?
    public init(edition: String, frame: FrameConfig, backgroundPhoto: String? = nil) { self.edition = edition; self.frame = frame; self.backgroundPhoto = backgroundPhoto }

    /// A frame in one message has at most this many characters; a larger one goes as bytes.
    static let inline = 48_000
    /// The most bytes a guest accepts.
    public static let limit = 3_000_000

    private var object: [String: Any] {
        var cfg = Wire.object(frame)
        cfg["bgData"] = backgroundPhoto
        return cfg
    }
    /// The message, and the bytes that follow it (then `GalleryMessage.end`) when the frame is large.
    public var packed: (head: String, bytes: Data?) {
        let cfg = object, one = Wire.text(["t": "cfg", "edition": edition, "cfg": cfg])
        if one.utf16.count <= Self.inline { return (one, nil) }
        let bytes = Data(Wire.text(cfg).utf8)
        return (Wire.text(["t": "cfg", "edition": edition, "size": bytes.count]), bytes)
    }
    init?(edition: Any?, object: Any?) {
        guard let cfg = object as? [String: Any], let frame: FrameConfig = Wire.value(cfg) else { return nil }
        let photo = cfg["bgData"] as? String
        self.init(edition: TogetherLink.known(edition as? String ?? ""), frame: frame,
                  backgroundPhoto: photo.flatMap { p in ["jpeg", "png", "webp"].contains { p.hasPrefix("data:image/\($0);base64,") } ? p : nil })
    }
    /// A frame that came as bytes.
    public init?(edition: String, bytes: Data) { self.init(edition: edition, object: try? JSONSerialization.jsonObject(with: bytes)) }
}

/// Text messages between a guest's phone and the host screen.
public enum GalleryMessage: Equatable, Sendable {
    /// host → guest: the frame, complete
    case frame(GuestFrame)
    /// host → guest: the frame follows in this many bytes
    case largeFrame(edition: String, size: Int)
    /// guest → host: a picture follows
    case photo(name: String, size: Int, type: String)
    /// all bytes are sent
    case end
    /// host → guest: the picture has arrived
    case ok

    /// The largest picture a host accepts.
    public static let largestPhoto = 40_000_000

    public init?(_ text: String) {
        guard let m = Wire.read(text) else { return nil }
        switch m["t"] as? String {
        case "cfg":
            if m["cfg"] is [String: Any] {
                guard let frame = GuestFrame(edition: m["edition"], object: m["cfg"]) else { return nil }
                self = .frame(frame)
            } else { self = .largeFrame(edition: TogetherLink.known(Wire.string(m["edition"])), size: Wire.int(m["size"]) ?? 0) }
        case "photo":
            let type = Wire.string(m["type"])
            self = .photo(name: Wire.string(m["name"]), size: Wire.int(m["size"]) ?? 0, type: ["image/png", "image/jpeg", "image/webp"].contains(type) ? type : "image/png")
        case "end": self = .end
        case "ok": self = .ok
        default: return nil
        }
    }
    public var text: String {
        switch self {
        case .frame(let frame): frame.packed.head
        case .largeFrame(let edition, let size): Wire.text(["t": "cfg", "edition": edition, "size": size])
        case .photo(let name, let size, let type): Wire.text(["t": "photo", "name": name, "size": size, "type": type])
        case .end: Wire.text(["t": "end"])
        case .ok: Wire.text(["t": "ok"])
        }
    }
}
