import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A failed server call. `code` is the server's error word ("rate_limited", "entitlement_required" …) or one made here:
/// "network", "timeout", "not_configured", "auth", "server". The server's English message is for logs only, never for people.
public struct APIError: Error, Equatable, Sendable {
    public var code: String
    public var status = 0
    public var retryAfter: Double?
    public var fields: [String] = []
    public var need: Int?
    public var limit: Int?
    public var maxBytes: Int?
    public var message = ""
    public init(_ code: String, status: Int = 0, message: String = "") { self.code = code; self.status = status; self.message = message }
    public var isOffline: Bool { code == "network" || code == "timeout" }
}

/// Sends a request. The app uses URLSession, tests answer themselves.
public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionTransport: HTTPTransport {
    public init() {}
    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw APIError("network") }
            return (data, http)
        } catch let error as URLError {
            if error.code == .cancelled { throw CancellationError() }
            throw APIError(error.code == .timedOut ? "timeout" : "network", message: error.localizedDescription)
        }
    }
}

/// Calls of the Moment Cut server: `POST <base>/v1/<name>` with JSON in and out.
public final class APIClient: Sendable {
    /// Calls the server also accepts without a login.
    static let openCalls: Set<String> = ["turn-credentials", "room-join", "auth-redeem"]
    public let transport: any HTTPTransport
    public let session: AuthSession
    let base: URL

    public init(transport: any HTTPTransport, session: AuthSession, base: URL = AppConfig.apiBase) {
        self.transport = transport; self.session = session; self.base = base
    }

    public func call<Answer: Decodable>(_ name: String, _ body: some Encodable, as type: Answer.Type = Answer.self, timeout: TimeInterval = AppConfig.requestTimeout) async throws -> Answer {
        try decode(await send(name, JSONEncoder().encode(body), "application/json", timeout: timeout).0)
    }
    /// A call without a body.
    public func call<Answer: Decodable>(_ name: String, as type: Answer.Type = Answer.self) async throws -> Answer {
        try decode(await send(name, Data("{}".utf8), "application/json").0)
    }
    /// A call with loosely typed JSON on both sides.
    public func callJSON(_ name: String, _ body: [String: Any] = [:]) async throws -> [String: Any] {
        let (data, _) = try await send(name, JSONSerialization.data(withJSONObject: body), "application/json")
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }
    /// Sends raw bytes (a photo, a sound) and returns the raw answer. They get more time than the usual calls.
    public func upload(_ name: String, _ bytes: Data, type: String, headers: [String: String] = [:]) async throws -> Data {
        try await send(name, bytes, type, headers, timeout: AppConfig.uploadTimeout).0
    }

    private func decode<Answer: Decodable>(_ data: Data) throws -> Answer {
        do { return try JSONDecoder().decode(Answer.self, from: data) } catch { throw APIError("server", message: "\(error)") }
    }

    /// One call. When the login has expired it is renewed once and the call is repeated once.
    public func send(_ name: String, _ body: Data, _ type: String, _ headers: [String: String] = [:], timeout: TimeInterval = AppConfig.requestTimeout) async throws -> (Data, HTTPURLResponse) {
        var token: String?
        do { token = try await session.token() } catch { if !Self.openCalls.contains(name) { throw error } }
        do { return try await once(name, body, type, headers, token, timeout) } catch let error as APIError {
            guard error.code == "auth", token != nil, name != "auth-redeem" else { throw error }
            return try await once(name, body, type, headers, await session.renewedToken(), timeout)
        }
    }

    private func once(_ name: String, _ body: Data, _ type: String, _ headers: [String: String], _ token: String?, _ timeout: TimeInterval) async throws -> (Data, HTTPURLResponse) {
        // `name` may carry a query ("album-file?id=…"); it is not escaped again.
        guard let url = URL(string: base.absoluteString + "/v1/" + name) else { throw APIError("bad_request") }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue(type, forHTTPHeaderField: "Content-Type")
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }
        let (data, response) = try await transport.send(request)
        if (200..<300).contains(response.statusCode) { return (data, response) }
        throw Self.error(data, response)
    }

    static func error(_ data: Data, _ response: HTTPURLResponse) -> APIError {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:], status = response.statusCode
        let fallback = status == 401 ? "auth" : status == 429 ? "rate_limited" : status == 404 ? "not_found" : status >= 500 ? "server" : "bad_request"
        var error = APIError(json["error"] as? String ?? fallback, status: status, message: json["message"] as? String ?? "")
        error.retryAfter = (json["retryAfter"] as? NSNumber)?.doubleValue ?? response.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init)
        error.fields = json["fields"] as? [String] ?? []
        error.need = (json["need"] as? NSNumber)?.intValue
        error.limit = (json["limit"] as? NSNumber)?.intValue
        error.maxBytes = (json["maxBytes"] as? NSNumber)?.intValue
        return error
    }
}
