import Foundation
import MomentEngine
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The online event album: `/v1/album-…` and the pictures behind it. Guests on the website and in the app see the same album.
public struct OnlineAlbumService: Sendable {
    /// Largest picture the server takes.
    public static let maxBytes = 600 * 1024

    public struct Album: Equatable, Identifiable, Sendable {
        public var id: String
        public var title: String
        public var kind: EventKind
        /// "2026-12-25" or ""
        public var date: String
        public var phrase: String
        public var count: Int
        public var expiresAt: Date
        /// The link guests open.
        public var link: String
    }
    public struct Photo: Equatable, Identifiable, Sendable {
        public var id: String
        public var width: Int
        public var height: Int
        public var date: Date
        public init(id: String, width: Int, height: Int, date: Date) { self.id = id; self.width = width; self.height = height; self.date = date }
    }

    private let api: APIClient
    /// Pictures get more time than the usual calls.
    private let slow: APIClient
    public init(api: APIClient) {
        self.api = api
        slow = APIClient(transport: PatientTransport(inner: api.transport, seconds: 30), session: api.session, base: api.base)
    }
    private struct PatientTransport: HTTPTransport {
        let inner: any HTTPTransport, seconds: TimeInterval
        func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
            var request = request
            request.timeoutInterval = seconds
            return try await inner.send(request)
        }
    }

    // MARK: ids and links

    public static func isAlbumID(_ text: String) -> Bool { text.wholeMatch(of: #/[A-Za-z0-9_-]{22}/#) != nil }
    public static func isPhotoID(_ text: String) -> Bool { text.wholeMatch(of: #/[A-Za-z0-9_-]{16}/#) != nil }
    /// The guests' link. The server's own one is used when it sends one.
    public static func link(_ id: String, server: String? = nil) -> String {
        if let server, server.hasPrefix("https://") { return server }
        return AppConfig.website.absoluteString + "?album=" + id
    }
    /// The album in a scanned or pasted link. nil for every other link, also for ones that belong to QR transfer (`get`) or the guest camera (`join`).
    public static func albumID(in link: String) -> String? {
        let items = URLComponents(string: link.trimmingCharacters(in: .whitespacesAndNewlines))?.queryItems ?? []
        guard !items.contains(where: { $0.name == "get" || $0.name == "join" }), let id = items.first(where: { $0.name == "album" })?.value, isAlbumID(id) else { return nil }
        return id
    }

    // MARK: host

    /// Makes an album that stays 90 days.
    public func create(title: String, kind: EventKind, date: String, phrase: String) async throws -> EventRecord.OnlineAlbum {
        struct Body: Encodable { let title, eventType, date, phrase: String }
        struct Answer: Decodable { let albumId: String; let expiresAt: Double; let viewUrl: String? }
        let answer: Answer = try await api.call("album-create", Body(title: title, eventType: kind.rawValue, date: date, phrase: phrase))
        guard Self.isAlbumID(answer.albumId) else { throw APIError("server") }
        return .init(id: answer.albumId, expiresAt: answer.expiresAt, viewUrl: Self.link(answer.albumId, server: answer.viewUrl))
    }

    /// Sends one JPEG (at most `maxBytes`) and answers its id on the server.
    public func upload(_ jpeg: Data, to album: String) async throws -> String {
        struct Answer: Decodable { let photoId: String }
        let data = try await slow.upload("album-upload?album=" + album, jpeg, type: "image/jpeg")
        guard let id = (try? JSONDecoder().decode(Answer.self, from: data))?.photoId, Self.isPhotoID(id) else { throw APIError("server") }
        return id
    }

    /// The account's running albums, newest first, also those made on another device.
    public func mine() async throws -> [Album] {
        struct Answer: Decodable { let albums: [Record] }
        return try await api.call("album-mine", as: Answer.self).albums.map(\.album)
    }

    /// Deletes the album, or one photo of it. Something that is already gone counts as deleted. The server also answers "not_found" for the
    /// album of another account; when it can still be opened this throws "not_owner", so that nobody believes a public album is gone.
    public func delete(album: String, photo: String? = nil) async throws {
        do { _ = try await api.callJSON("album-delete", ["albumId": album].merging(photo.map { ["photoId": $0] } ?? [:]) { $1 }) } catch let error as APIError {
            guard error.code == "not_found" else { throw error }
            if let open = try? await view(album), photo == nil || open.photos.contains(where: { $0.id == photo }) { throw APIError("not_owner") }
        }
    }

    // MARK: guests

    /// Opens an album. Sent without a login, as the website does, so that a guest needs nothing.
    public func view(_ id: String) async throws -> (album: Album, photos: [Photo]) {
        struct Item: Decodable { let id: String; let w, h: Int?; let ts: Double? }
        struct Answer: Decodable { let album: Record; let photos: [Item]? }
        var request = URLRequest(url: URL(string: api.base.absoluteString + "/v1/album-view")!, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["albumId": id])
        let data = try await open(request)
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { throw APIError("server") }
        return (answer.album.album, (answer.photos ?? []).filter { Self.isPhotoID($0.id) }.map {
            Photo(id: $0.id, width: $0.w ?? 0, height: $0.h ?? 0, date: $0.ts.map { Date(timeIntervalSince1970: $0 / 1000) } ?? Date())
        })
    }
    /// One picture. The server allows 900 per 10 minutes for everyone behind the same Wi-Fi; then it answers "rate_limited" with `retryAfter`.
    public func picture(_ photo: String, of album: String) async throws -> Data {
        try await open(URLRequest(url: URL(string: api.base.absoluteString + "/album/\(album)/\(photo).jpg")!, timeoutInterval: 30))
    }
    private func open(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await api.transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw APIClient.error(data, response) }
        return data
    }

    private struct Record: Decodable {
        let id: String
        let title, eventType, date, phrase, viewUrl: String?
        let count: Int?
        let expiresAt: Double?
        var album: Album {
            Album(id: id, title: EventText.clean(title ?? "", 40), kind: EventKind(rawValue: eventType ?? "") ?? .other, date: EventText.date(date ?? ""),
                  phrase: EventText.clean(phrase ?? "", 60), count: count ?? 0, expiresAt: Date(timeIntervalSince1970: (expiresAt ?? 0) / 1000),
                  link: OnlineAlbumService.link(id, server: viewUrl))
        }
    }

    // MARK: pictures for the upload

    /// A photo as the server takes it. A small JPEG goes as it is; others are made smaller, first in quality and then in size.
    public static func jpeg(from data: Data, sides: (Double, Double), _ encode: (_ side: Int, _ quality: Double) -> Data?) throws -> Data {
        if data.count <= maxBytes, data.starts(with: [0xff, 0xd8, 0xff]) { return data }
        let long = max(sides.0, sides.1)
        var scale = min(1, 2400 / long), quality = 0.9
        for _ in 0..<8 {
            if let out = encode(max(1, Int((long * scale).rounded())), quality), out.count <= maxBytes { return out }
            if quality > 0.72 { quality -= 0.08 } else { scale *= 0.82 }
        }
        throw APIError("too_large")
    }
}
