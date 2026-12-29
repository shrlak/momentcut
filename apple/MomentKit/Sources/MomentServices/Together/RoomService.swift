import Foundation

public enum RoomKind: String, Codable, Sendable { case duo, gallery, remote }

/// An open room: the 6-digit code for people and the secret id for the devices.
public struct Room: Codable, Equatable, Sendable {
    public var roomId: String
    public var kind: RoomKind
    /// Six digits as text; it may start with 0.
    public var code: String
    /// The id this device registers at the connection server.
    public var peerId: String
    /// Milliseconds since 1970.
    public var expiresAt: Double
    public init(roomId: String, kind: RoomKind, code: String, peerId: String, expiresAt: Double) {
        self.roomId = roomId; self.kind = kind; self.code = code; self.peerId = peerId; self.expiresAt = expiresAt
    }
}

/// A server that helps two devices to find a way to each other (WebRTC `iceServers`).
public struct IceServer: Codable, Equatable, Sendable {
    public var urls: [String]
    public var username: String?
    public var credential: String?
    public init(urls: [String], username: String? = nil, credential: String? = nil) { self.urls = urls; self.username = username; self.credential = credential }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        urls = (try? c.decode([String].self, forKey: .urls)) ?? (try? c.decode(String.self, forKey: .urls)).map { [$0] } ?? []
        username = try? c.decode(String.self, forKey: .username)
        credential = try? c.decode(String.self, forKey: .credential)
    }
    /// Works in most networks without the server's help.
    public static let stunOnly = [IceServer(urls: ["stun:stun.cloudflare.com:3478", "stun:stun.l.google.com:19302"])]
}

/// Rooms of the Moment Cut server and the addresses that make a connection possible.
public actor RoomService {
    static let renewBefore = 15.0 * 60, freshIce = 10.0 * 60
    private struct IceAnswer: Decodable { var iceServers: [IceServer]?; var ttl: Double?; var expiresAt: Double? }
    private struct RoomAnswer: Decodable { var roomId: String?; var code: String?; var peerId: String?; var expiresAt: Double? }
    private struct RoomCall: Encodable { var action: String; var kind: RoomKind?; var roomId: String? }
    private struct JoinCall: Encodable { var code: String; var kind: RoomKind }

    private let api: APIClient
    private let clock: TogetherClock
    private var ice: (list: [IceServer], until: Date)?
    private var asking: Task<[IceServer], Never>?
    private var renewals: [String: Task<Void, Never>] = [:]

    public init(api: APIClient, clock: TogetherClock = .real) { self.api = api; self.clock = clock }

    /// Opens a room and keeps it open (a room ends after 2 hours) until `close`.
    public func create(_ kind: RoomKind) async throws -> Room {
        let answer = try await api.call("room-create", RoomCall(action: "create", kind: kind), as: RoomAnswer.self)
        guard let id = answer.roomId, let peer = answer.peerId, let code = answer.code, code.count == 6, code.allSatisfy(\.isASCIIDigit) else { throw APIError("server", message: "bad room answer") }
        let room = Room(roomId: id, kind: kind, code: code, peerId: peer, expiresAt: answer.expiresAt ?? (clock.now().timeIntervalSince1970 + 7200) * 1000)
        keepOpen(room)
        return room
    }

    /// Closing needs no answer: a room that is gone already is fine too.
    public func close(_ room: Room) async {
        renewals.removeValue(forKey: room.roomId)?.cancel()
        _ = try? await api.call("room-create", RoomCall(action: "close", roomId: room.roomId), as: RoomAnswer.self)
    }

    /// Trades a code for the secret id of the device that made the room.
    public func join(_ code: String, _ kind: RoomKind) async throws -> String {
        let digits = code.filter(\.isASCIIDigit)
        guard digits.count == 6 else { throw APIError("bad_request", message: "code must be 6 digits") }
        guard let peer = try await api.call("room-join", JoinCall(code: digits, kind: kind), as: RoomAnswer.self).peerId, !peer.isEmpty else { throw APIError("server", message: "bad join answer") }
        return peer
    }

    private func keepOpen(_ room: Room) {
        renewals[room.roomId] = Task { [clock, api] in
            var end = Date(timeIntervalSince1970: room.expiresAt / 1000)
            var wait = max(30, end.timeIntervalSince(clock.now()) - Self.renewBefore)
            while (try? await clock.sleep(wait)) != nil {
                if let answer = try? await api.call("room-create", RoomCall(action: "renew", roomId: room.roomId), as: RoomAnswer.self) {
                    if let until = answer.expiresAt { end = Date(timeIntervalSince1970: until / 1000) }
                    wait = max(30, end.timeIntervalSince(clock.now()) - Self.renewBefore)
                } else if end.timeIntervalSince(clock.now()) > 60 { wait = 60 } else { return }
            }
        }
    }

    /// The servers to use now. Never fails: without an answer the last list or the public ones are used.
    public func iceServers() async -> [IceServer] {
        if let ice, ice.until.timeIntervalSince(clock.now()) > Self.freshIce { return ice.list }
        if let asking { return await asking.value }
        let task = Task { await askForIce() }
        asking = task
        defer { asking = nil }
        return await task.value
    }
    private func askForIce() async -> [IceServer] {
        if let answer = try? await api.call("turn-credentials", as: IceAnswer.self) {
            let list = Self.usable(answer.iceServers ?? [])
            if !list.isEmpty {
                let until = answer.expiresAt.map { Date(timeIntervalSince1970: $0 / 1000) } ?? clock.now().addingTimeInterval(answer.ttl ?? 3600)
                ice = (list, until)
                return list
            }
        }
        if let ice, ice.until.timeIntervalSince(clock.now()) > 60 { return ice.list }
        return IceServer.stunOnly
    }
    /// Port 53 is blocked in many networks and only makes connecting slower.
    static func usable(_ list: [IceServer]) -> [IceServer] {
        list.compactMap { server in
            var server = server
            server.urls = server.urls.filter { url in
                ["stun:", "stuns:", "turn:", "turns:"].contains(where: url.hasPrefix) && !(url.split(separator: "?").first ?? "").hasSuffix(":53")
            }
            return server.urls.isEmpty ? nil : server
        }
    }
}

extension Character {
    /// 0…9 only: other scripts' digits are no room code.
    var isASCIIDigit: Bool { isASCII && isNumber }
}
