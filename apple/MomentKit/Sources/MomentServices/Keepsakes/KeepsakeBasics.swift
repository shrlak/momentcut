import Foundation

/// Links to a message, a gift or a capsule. The first two are web pages, so any phone can open them; both apps make exactly the same ones.
public enum KeepsakeLink: Equatable, Sendable {
    case message(String), gift(String), capsule(String)

    public var url: URL {
        switch self {
        case .message(let id): URL(string: AppConfig.website.absoluteString + "?msg=" + id)!
        case .gift(let id): URL(string: AppConfig.website.absoluteString + "?gift=" + id)!
        // A capsule lives only on this device; the website could not open it.
        case .capsule(let id): URL(string: AppConfig.callbackScheme + "://capsule/" + id)!
        }
    }

    /// Reads a link of the website (`?msg=`, `?gift=`, `?capsule=`) or of the app (`momentcut://capsule/<id>`, `momentcut://open?msg=<id>`).
    /// A malformed id is kept: the screen then says that the address is wrong.
    public init?(_ url: URL) {
        let parts = url.pathComponents.filter { $0 != "/" }
        if url.scheme == AppConfig.callbackScheme, url.host == "capsule", let id = parts.first { self = .capsule(id); return }
        let isOurs = url.scheme == AppConfig.callbackScheme || (url.host == AppConfig.website.host && url.path.hasPrefix("/momentcut"))
        guard isOurs, let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if let id = value("msg") { self = .message(id) } else if let id = value("gift") { self = .gift(id) } else if let id = value("capsule") { self = .capsule(id) } else { return nil }
    }

    /// Server ids: 16 random bytes in base64url.
    public static func isServerID(_ id: String) -> Bool {
        id.utf8.count == 22 && id.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95 }
    }
}

/// A file on its way out of the app: to Photos, to the share sheet, to a folder.
public struct OutgoingFile: Equatable, Sendable, Identifiable {
    public var id: String { name }
    /// The name people see.
    public var name: String
    /// MIME type.
    public var type: String
    public var url: URL
    public init(name: String, type: String, url: URL) { self.name = name; self.type = type; self.url = url }
}

/// Keeps copies of outgoing files under the name people see. Other apps may still read a file after the share sheet has closed,
/// so files are removed when the next ones are made, not right away.
public final class Outbox: Sendable {
    private let files: FileStore
    public init(files: FileStore) { self.files = files }
    public func empty() { files.remove("outbox") }
    /// `name` may come from another device or from a title somebody typed: it never leaves the folder.
    public func put(_ data: Data, name: String, type: String) throws -> OutgoingFile {
        let name = Self.safe(name)
        try files.write(data, "outbox/" + name)
        return OutgoingFile(name: name, type: type, url: files.url("outbox/" + name))
    }
    /// The name without signs that mean a folder, short enough for a file system (255 bytes) and with its ending.
    static func safe(_ name: String) -> String {
        var text = String(name.map { "/\\:".contains($0) || $0.unicodeScalars.contains { $0.properties.generalCategory == .control } ? "_" : $0 }).trimmed
        while text.hasPrefix(".") { text.removeFirst() }
        let ending = text.lastIndex(of: ".").map { String(text[$0...]) }.flatMap { $0.utf8.count <= 12 ? $0 : nil } ?? ""
        var stem = text.dropLast(ending.count)
        while stem.utf8.count + ending.utf8.count > 200 { stem.removeLast() }
        return stem.isEmpty ? "momentcut" + ending : stem + ending
    }
    /// One file: the outbox then holds only this one.
    public func only(_ data: Data, name: String, type: String) throws -> OutgoingFile { empty(); return try put(data, name: name, type: type) }
}
