import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The painted cover of a scratch card.
public enum GiftCover: String, Codable, CaseIterable, Sendable {
    case gold, snow, hanji, rose
    public var name: String {
        switch self { case .gold: L("금박"); case .snow: L("눈꽃"); case .hanji: L("한지"); case .rose: L("꽃잎") }
    }
}

/// A photo behind a scratch card, on the server for 30 days.
public struct Gift: Codable, Identifiable, Equatable, Sendable {
    public static let fromLength = 16, noteLength = 80, days = 30
    public var id: String
    public var note = ""
    public var from = ""
    public var cover = GiftCover.gold
    public var w = 600
    public var h = 1800
    public var createdAt: Millis = 0
    public var expiresAt: Millis = 0
    public var opened = false
    public init(id: String) { self.id = id }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        note = KeepsakeText.clean((try? c.decode(String.self, forKey: .note)) ?? "", max: Self.noteLength)
        from = KeepsakeText.clean((try? c.decode(String.self, forKey: .from)) ?? "", max: Self.fromLength)
        cover = (try? c.decode(GiftCover.self, forKey: .cover)) ?? .gold
        w = max(1, (try? c.decode(Int.self, forKey: .w)) ?? 600); h = max(1, (try? c.decode(Int.self, forKey: .h)) ?? 1800)
        createdAt = (try? c.decode(Millis.self, forKey: .createdAt)) ?? 0; expiresAt = (try? c.decode(Millis.self, forKey: .expiresAt)) ?? 0
        opened = (try? c.decode(Bool.self, forKey: .opened)) ?? false
    }
}

/// 선물 링크.
public struct GiftService: Sendable {
    /// The largest photo the server takes.
    public static let maxBytes = 400 * 1024
    let api: APIClient
    public init(api: APIClient) { self.api = api }

    /// Uploads the photo and answers the link's id and how long it can be opened. Each call makes a new link.
    public func create(jpeg: Data, cover: GiftCover, note: String, from: String) async throws -> (id: String, expiresAt: Millis) {
        struct Answer: Decodable { var giftId: String; var expiresAt: Millis }
        let note = KeepsakeText.clean(note, max: Gift.noteLength), from = KeepsakeText.clean(from, max: Gift.fromLength)
        let query = "cover=" + cover.rawValue + (note.isEmpty ? "" : "&note=" + KeepsakeText.encoded(note)) + (from.isEmpty ? "" : "&from=" + KeepsakeText.encoded(from))
        let data = try await api.upload("gift-create?" + query, jpeg, type: "image/jpeg")
        guard let made = try? JSONDecoder().decode(Answer.self, from: data), KeepsakeLink.isServerID(made.giftId) else { throw APIError("server") }
        return (made.giftId, made.expiresAt)
    }

    /// Reads a gift. `opened` tells the server that the card was scratched open; the server leaves out the sender's own visit, so a
    /// login is sent along when there is one. Nobody gets an account just for opening a gift.
    public func view(_ id: String, opened: Bool = false) async throws -> Gift {
        struct Body: Encodable { var giftId: String; var opened: Bool? }
        struct Answer: Decodable { var gift: Gift }
        let body = Body(giftId: id, opened: opened ? true : nil)
        if await api.session.user != nil {
            do { return try await api.call("gift-view", body, as: Answer.self).gift } catch let error as APIError where error.code == "auth" { /* open it without the login */ }
        }
        var request = URLRequest(url: api.address("v1/gift-view"), timeoutInterval: AppConfig.requestTimeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await api.transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw APIClient.error(data, response) }
        do { return try JSONDecoder().decode(Answer.self, from: data).gift } catch { throw APIError("server", message: "\(error)") }
    }
    public func picture(_ id: String) async throws -> Data { try await api.download("gift/\(id).jpg") }

    /// The gifts of this person that can still be opened, newest first, at most 50.
    public func mine() async throws -> [Gift] {
        struct Answer: Decodable { var gifts: [Lenient<Gift>] }
        guard await api.session.user != nil else { return [] }
        return try await api.call("gift-mine", as: Answer.self).gifts.compactMap(\.value)
    }
    public func delete(_ id: String) async throws { _ = try await api.callJSON("gift-delete", ["giftId": id]) }

    public static func text(for error: any Error) -> String {
        switch (error as? APIError)?.code ?? "" {
        case "not_configured": L("선물 링크는 서버가 준비되면 만들 수 있어요. 지금은 파일로 보낼 수 있어요.")
        case "network": L("인터넷 연결을 확인하고 다시 해 주세요.")
        case "timeout": L("서버가 늦게 답해요. 잠시 뒤 다시 해 주세요.")
        case "rate_limited": L("잠시 뒤 다시 해 주세요.")
        case "daily_limit": L("오늘은 더 올릴 수 없어요. 내일 다시 해 주세요. 파일로는 보낼 수 있어요.")
        case "storage_full": L("저장 공간이 가득 찼어요. 파일로 보내 주세요.")
        case "too_large": L("사진이 너무 커요.")
        case "too_many": L("선물 링크가 너무 많아요. 갤러리 › 선물에서 지난 링크를 지워 주세요.")
        case "not_found": L("선물을 찾지 못했어요.")
        case "auth": L("로그인 확인이 안 돼요. 잠시 뒤 다시 해 주세요.")
        default: L("잠시 문제가 생겼어요. 다시 해 주세요.")
        }
    }
}
