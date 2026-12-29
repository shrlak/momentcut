import Foundation
import MomentEngine
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// 릴레이 네컷 as the server knows it. Times are milliseconds since 1970.
public struct Relay: Decodable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    /// The frame; the list of my relays comes without it.
    public var cfg: FrameConfig?
    public var slots: Int
    public var multi: Bool
    public var count: Int
    public var expiresAt: Double
    /// Closed by the person who made it.
    public var closed: Bool
    /// Every slot is filled.
    public var done: Bool
    public var finished: Bool
    /// Only in the list of my relays.
    public var host: Bool?
    public var expires: Date { Date(timeIntervalSince1970: expiresAt / 1000) }
}

public struct RelayCut: Decodable, Equatable, Sendable, Identifiable {
    public var slot: Int
    public var id: String
    public var name: String
    public var mine: Bool
}

public struct RelayView: Decodable, Equatable, Sendable {
    public var relay: Relay
    public var cuts: [RelayCut]
    /// I made this relay.
    public var host: Bool
}

public struct RelayUpload: Decodable, Equatable, Sendable {
    public var slot: Int
    public var cutId: String
    public var count: Int
    public var done: Bool
}

/// The server's side of 릴레이 네컷.
public struct RelayService: Sendable {
    public static let nameLength = 12, titleLength = 30, largestCut = 400 * 1024
    /// The server refuses a larger JSON body.
    public static let largestBody = 16 * 1024
    public static let slots = ["strip": 4, "wide": 4, "square": 4, "grid6": 6, "grid6w": 6, "grid9": 9]

    public enum Action: Equatable, Sendable { case close, reopen, delete, removeCut(slot: Int), multi(Bool) }
    private struct Created: Decodable { var relayId: String }
    private struct Mine: Decodable { var relays: [Relay] }
    private let api: APIClient
    public init(api: APIClient) { self.api = api }

    private static func createBody(_ title: String, _ frame: FrameConfig, _ multi: Bool) -> [String: Any] { ["title": title, "cfg": Wire.object(portable(frame)), "multi": multi] }
    /// Size of the call that would create this relay, in bytes.
    public static func createSize(title: String, frame: FrameConfig) -> Int { Wire.text(createBody(title, frame, false)).utf8.count + 1 }

    /// Makes a relay and returns its id.
    public func create(title: String, frame: FrameConfig, multi: Bool) async throws -> String {
        let body = Data(Wire.text(Self.createBody(Self.clean(title, Self.titleLength), frame, multi)).utf8)
        let (data, _) = try await api.send("relay-create", body, "application/json")
        guard let id = (try? JSONDecoder().decode(Created.self, from: data))?.relayId, TogetherLink.isRelayID(id) else { throw APIError("server", message: "bad relay id") }
        return id
    }
    public func view(_ id: String) async throws -> RelayView { try await api.call("relay-view", ["relayId": id]) }
    /// Relays I made or joined, newest first.
    public func mine() async throws -> [Relay] { try await api.call("relay-mine", as: Mine.self).relays }
    public func manage(_ id: String, _ action: Action) async throws {
        var body: [String: Any] = ["relayId": id]
        switch action {
        case .close: body["action"] = "close"
        case .reopen: body["action"] = "reopen"
        case .delete: body["action"] = "delete"
        case .removeCut(let slot): body["action"] = "remove-cut"; body["slot"] = slot
        case .multi(let on): body["action"] = "multi"; body["on"] = on
        }
        _ = try await api.callJSON("relay-manage", body)
    }
    /// Puts a JPEG of at most 400 KB into a slot (0-based).
    public func upload(_ jpeg: Data, relay: String, slot: Int, name: String) async throws -> RelayUpload {
        let name = Self.clean(name, Self.nameLength)
        let data = try await api.upload("relay-cut?relay=\(TogetherLink.escaped(relay))&slot=\(slot)" + (name.isEmpty ? "" : "&name=" + TogetherLink.escaped(name)), jpeg, type: "image/jpeg")
        do { return try JSONDecoder().decode(RelayUpload.self, from: data) } catch { throw APIError("server", message: "\(error)") }
    }
    /// The JPEG of a cut, or nil. The address is public and its picture never changes.
    public func picture(relay: String, cut: String) async -> Data? {
        guard TogetherLink.isRelayID(relay), cut.count == 16, let url = URL(string: AppConfig.apiBase.absoluteString + "/relay/\(relay)/\(cut).jpg"),
              let (data, response) = try? await api.transport.send(URLRequest(url: url, timeoutInterval: 30)), response.statusCode == 200 else { return nil }
        return data
    }

    /// A frame without the parts that only this device has. The server keeps the same rules.
    public static func portable(_ frame: FrameConfig) -> FrameConfig {
        var frame = frame
        frame.overlay = nil
        if let logo = frame.logo, !(logo.src.utf16.count <= 40_000 && ["png", "jpeg", "webp"].contains { logo.src.hasPrefix("data:image/\($0);base64,") }) { frame.logo = nil }
        if slots[frame.layout] == nil { frame.layout = "strip" }
        if frame.edition.isEmpty { frame.edition = "xmas" }
        return frame
    }
    /// Names and titles as the server stores them: one line, no angle brackets, at most `length` UTF-16 characters.
    public static func clean(_ text: String, _ length: Int) -> String {
        let plain = String(String.UnicodeScalarView(text.unicodeScalars.map { $0.value < 0x20 || $0.value == 0x7f || $0 == "<" || $0 == ">" ? " " : $0 }))
        var result = plain.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        while result.utf16.count > length { result.removeLast() }
        return result
    }
}
