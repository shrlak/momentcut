import Foundation

/// How files travel over a data channel. The website does the same (index.html `sendTo`, js/duo.js, js/gallery.js).
public enum PeerFiles {
    /// Bytes in one binary message. Not 65536: the website counts on small messages.
    public static let slice = 64_000
    /// Wait while more than this is not sent yet.
    public static let ceiling = 4_000_000
    /// How often to look again while waiting.
    public static let pause = 0.025

    public static func slices(_ data: Data) -> [Data] {
        stride(from: 0, to: data.count, by: slice).map { data.subdata(in: data.startIndex + $0 ..< data.startIndex + min($0 + slice, data.count)) }
    }
}

/// Puts the bytes of several files together again. The sizes come first, then the bytes of all files in that order without marks.
public struct FileIntake: Sendable {
    public let sizes: [Int]
    /// Files that are complete.
    public private(set) var files: [Data] = []
    public private(set) var received = 0
    private var open = Data()

    /// nil when the sizes make no sense.
    public init?(sizes: [Int], limit: Int = 2_000_000_000) {
        guard sizes.allSatisfy({ $0 >= 0 && $0 <= limit }), sizes.count <= 200 else { return nil }
        self.sizes = sizes
        finish()
    }
    public var total: Int { sizes.reduce(0, +) }
    public var isComplete: Bool { files.count == sizes.count }
    public var progress: Double { total == 0 ? 1 : min(1, Double(received) / Double(total)) }

    /// Adds one binary message; returns how many files became complete.
    @discardableResult public mutating func add(_ bytes: Data) -> Int {
        guard !isComplete else { return 0 }
        received += bytes.count
        open.append(bytes)
        return finish()
    }
    @discardableResult private mutating func finish() -> Int {
        let before = files.count
        while files.count < sizes.count, open.count >= sizes[files.count] {
            let size = sizes[files.count]
            files.append(open.subdata(in: open.startIndex ..< open.startIndex + size))
            open = open.count == size ? Data() : open.subdata(in: open.startIndex + size ..< open.endIndex)
        }
        return files.count - before
    }
}

/// One file with an end mark (guest gallery): head, bytes, `{"t":"end"}`.
public struct FileInbox: Sendable {
    private var size = 0, bytes = Data(), isOpen = false, ended = false
    public init() {}
    /// Starts a file; a size of 0 or above the limit is refused and its bytes are ignored.
    @discardableResult public mutating func start(size: Int, limit: Int) -> Bool {
        isOpen = size > 0 && size <= limit
        self.size = size; bytes = Data(); ended = false
        return isOpen
    }
    /// The finished file, once all bytes and the end mark are there.
    public mutating func add(_ data: Data) -> Data? {
        guard isOpen else { return nil }
        bytes.append(data)
        // Far more than announced is garbage.
        if bytes.count > size + PeerFiles.slice { isOpen = false; bytes = Data(); return nil }
        return finish()
    }
    public mutating func end() -> Data? { ended = isOpen; return finish() }
    private mutating func finish() -> Data? {
        guard isOpen, ended, bytes.count >= size else { return nil }
        isOpen = false; ended = false
        defer { bytes = Data() }
        return bytes
    }
}

/// QR transfer: the sender's list of files, and the end.
public enum TransferMessage: Equatable, Sendable {
    public struct File: Equatable, Sendable {
        public var name: String, type: String, size: Int
        public init(name: String, type: String, size: Int) { self.name = name; self.type = type; self.size = size }
    }
    case files([File])
    case done

    public init?(_ text: String) {
        guard let m = Wire.read(text) else { return nil }
        switch m["t"] as? String {
        case "meta": self = .files((m["files"] as? [[String: Any]] ?? []).map { File(name: Wire.string($0["name"]), type: Wire.string($0["type"]), size: Wire.int($0["size"]) ?? -1) })
        case "done": self = .done
        default: return nil
        }
    }
    public var text: String {
        switch self {
        case .files(let files): Wire.text(["t": "meta", "files": files.map { ["name": $0.name, "type": $0.type, "size": $0.size] as [String: Any] }])
        case .done: Wire.text(["t": "done"])
        }
    }
}
