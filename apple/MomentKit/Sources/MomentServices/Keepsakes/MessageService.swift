import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum MessageKind: String, Codable, CaseIterable, Sendable { case voice, video }

/// A voice or video message on the server.
public struct UploadedMessage: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var kind: MessageKind
    public var mime: String
    public var size: Int?
    public var durationMs: Double?
    public var createdAt: Millis
    public var expiresAt: Millis
    /// The page that plays it also shows a small copy of the photo.
    public var photo: Bool?
    /// True when Apple's players can play it. Android phones and some browsers send WebM or Ogg, which they cannot.
    public var isPlayableHere: Bool { mime.hasSuffix("mp4") }
    /// "m4a", "mp4", "ogg" or "webm"
    public var fileExtension: String { MessageService.fileExtension(mime) }
}

/// What the server allows. The values here are replaced by the ones that come with the list.
public struct MessageLimits: Codable, Equatable, Sendable {
    public var ttlDays = 365
    public var perUser = 30
    public var voiceSec = 60
    public var videoSec = 15
    public var voiceKB = 1024
    public var videoKB = 3072
    public var photoKB = 160
    public init() {}
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get(_ k: CodingKeys, _ into: inout Int) { if let v = try? c.decode(Int.self, forKey: k) { into = v } }
        get(.ttlDays, &ttlDays); get(.perUser, &perUser); get(.voiceSec, &voiceSec); get(.videoSec, &videoSec)
        get(.voiceKB, &voiceKB); get(.videoKB, &videoKB); get(.photoKB, &photoKB)
    }
    public func seconds(_ kind: MessageKind) -> Int { kind == .video ? videoSec : voiceSec }
    public func bytes(_ kind: MessageKind) -> Int { (kind == .video ? videoKB : voiceKB) * 1024 }
}

/// 사진 속 메시지: a short recording on the server that a QR on the photo opens.
public struct MessageService: Sendable {
    let api: APIClient
    public init(api: APIClient) { self.api = api }

    /// Uploads a recording. Only "audio/mp4" and "video/mp4" are made here; the server checks the type against the first bytes.
    public func create(_ kind: MessageKind, durationMs: Int, data: Data, mime: String) async throws -> UploadedMessage {
        let answer = try await api.upload("message-create?kind=\(kind.rawValue)&dur=\(durationMs)", data, type: mime)
        guard let made = try? JSONDecoder().decode(UploadedMessage.self, from: answer), KeepsakeLink.isServerID(made.id) else { throw APIError("server") }
        return made
    }
    /// Puts a small JPEG of the finished photo on the page that plays the message; nil takes it away.
    public func setPhoto(_ jpeg: Data?, for id: String) async throws { _ = try await api.upload("message-photo?id=" + id, jpeg ?? Data(), type: "image/jpeg") }

    public func delete(_ id: String) async throws { _ = try await api.callJSON("message-delete", ["id": id]) }

    /// The messages of this person, newest first. Someone who never used the server has none; no account is made just to look.
    public func list() async throws -> (messages: [UploadedMessage], limits: MessageLimits) {
        struct Answer: Decodable { var messages: [Lenient<UploadedMessage>]; var limits: MessageLimits? }
        guard await api.session.user != nil else { return ([], MessageLimits()) }
        let answer: Answer = try await api.call("message-list")
        return (answer.messages.compactMap(\.value).filter { KeepsakeLink.isServerID($0.id) }, answer.limits ?? MessageLimits())
    }

    // Reading a message needs no login: whoever has the link may open it.
    public func open(_ id: String) async throws -> UploadedMessage {
        do { return try JSONDecoder().decode(UploadedMessage.self, from: await api.download("m/\(id)/info")) } catch let error as DecodingError { throw APIError("server", message: "\(error)") }
    }
    public func recording(_ id: String) async throws -> Data { try await api.download("m/" + id) }
    public func photo(_ id: String) async throws -> Data { try await api.download("m/\(id)/photo") }
    /// The address of the recording itself, for a player that streams.
    public func recordingURL(_ id: String) -> URL { api.address("m/" + id) }

    /// Whose messages these are; only this person can change or delete them.
    public func userID() async -> String? { await api.session.user?.id }

    public static func fileExtension(_ mime: String) -> String {
        mime.hasSuffix("mp4") ? (mime.hasPrefix("video") ? "mp4" : "m4a") : mime.hasSuffix("ogg") ? "ogg" : "webm"
    }

    /// What went wrong with an upload, in words for people.
    public static func text(for error: any Error) -> String {
        switch (error as? APIError)?.code ?? "" {
        case "not_configured": L("QR 링크는 서버가 준비되면 만들 수 있어요. 지금은 이 기기에만 있어요.")
        case "daily_cap": L("오늘 올릴 수 있는 메시지가 다 찼어요. 내일 다시 올려 주세요.")
        case "rate_limited": L("오늘은 메시지를 더 올릴 수 없어요. 내일 다시 해 주세요.")
        case "storage_full": L("저장 공간이 가득 찼어요. 나중에 다시 올려 주세요.")
        case "too_many": L("올린 메시지가 너무 많아요. 갤러리 › 선물에서 예전 것을 지워 주세요.")
        case "too_large": L("파일이 너무 커요. 조금 더 짧게 녹음해 주세요.")
        case "bad_type": L("이 녹음은 올릴 수 없어요. 다시 녹음해 주세요.")
        case "timeout", "network": L("서버에 연결하지 못했어요. 인터넷 연결을 확인해 주세요.")
        case "auth": L("로그인 확인이 안 됐어요. 잠시 뒤 다시 해 주세요.")
        default: L("올리지 못했어요. 잠시 뒤 다시 해 주세요.")
        }
    }
}

/// One broken entry must not empty a whole list.
struct Lenient<Value: Decodable>: Decodable {
    var value: Value?
    init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
}

extension APIClient {
    func address(_ path: String) -> URL { URL(string: base.absoluteString + "/" + path)! }
    /// A public file of the server; sent without the login.
    func download(_ path: String) async throws -> Data {
        let (data, response) = try await transport.send(URLRequest(url: address(path), timeoutInterval: AppConfig.requestTimeout))
        guard (200..<300).contains(response.statusCode) else { throw Self.error(data, response) }
        return data
    }
}
