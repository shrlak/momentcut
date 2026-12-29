import Foundation
import Testing
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Answers requests from a list of rules and remembers what was asked.
final class FakeServer: HTTPTransport, @unchecked Sendable {
    typealias Rule = (URLRequest) -> (Int, String)?
    private let lock = NSLock()
    private var rules: [Rule] = []
    private(set) var requests: [URLRequest] = []
    func on(_ part: String, _ status: Int = 200, _ json: String) { rules.append { $0.url!.absoluteString.contains(part) ? (status, json) : nil } }
    func on(_ rule: @escaping Rule) { rules.append(rule) }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let hit = lock.withLock { requests.append(request); return rules.lazy.compactMap { $0(request) }.first }
        guard let hit else { throw APIError("network") }
        return (Data(hit.1.utf8), HTTPURLResponse(url: request.url!, statusCode: hit.0, httpVersion: nil, headerFields: nil)!)
    }
    func count(_ part: String) -> Int { lock.withLock { requests.filter { $0.url!.absoluteString.contains(part) }.count } }
}

@Suite struct CoreTests {
    @Test func startsAnonymouslyOnceAndSendsTheToken() async throws {
        let server = FakeServer(), secrets = MemoryStore()
        server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
        server.on("/v1/entitlements", 200, #"{"ok":true}"#)
        let api = APIClient(transport: server, session: AuthSession(transport: server, secrets: secrets))
        async let a = api.callJSON("entitlements"), b = api.callJSON("entitlements")
        _ = try await (a, b)
        #expect(server.count("accounts:signUp") == 1)
        #expect(server.requests.last?.value(forHTTPHeaderField: "Authorization") == "Bearer T1")
        // The account survives a restart.
        let again = AuthSession(transport: server, secrets: secrets)
        #expect(await again.user == User(id: "u1", isAnonymous: true))
    }

    @Test func renewsAnExpiredLoginOnce() async throws {
        let server = FakeServer()
        server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
        server.on("securetoken", 200, #"{"id_token":"T2","refresh_token":"R2","expires_in":"3600"}"#)
        server.on { $0.url!.path == "/v1/wallet-get" ? ($0.value(forHTTPHeaderField: "Authorization") == "Bearer T2" ? (200, #"{"balance":3}"#) : (401, #"{"error":"auth"}"#)) : nil }
        let api = APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))
        #expect(try await api.callJSON("wallet-get")["balance"] as? Int == 3)
    }

    @Test func readsServerErrors() async {
        let server = FakeServer()
        server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
        server.on("/v1/profile-update", 409, #"{"error":"locked","fields":["name"]}"#)
        let api = APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))
        await #expect { try await api.callJSON("profile-update") } throws: { ($0 as? APIError)?.code == "locked" && ($0 as? APIError)?.fields == ["name"] }
        await #expect { try await api.callJSON("market-list") } throws: { ($0 as? APIError)?.isOffline == true }
    }

    @Test func keepsPreferencesAndUnknownValuesFallBack() {
        let store = MemoryStore()
        let first = Preferences(store: store, deviceLanguage: "ko-KR")
        first.values.timer = 10
        first.values.shapes[4] = "wide"
        first.language = .en
        let second = Preferences(store: store, deviceLanguage: "ko-KR")
        #expect(second.values == first.values && second.language == .en)
        store.set(Data(#"{"timer":3,"pose":"dance"}"#.utf8), for: "momentcut:preferences")
        #expect(Preferences(store: store).values.timer == 3 && Preferences(store: store).values.pose == .off)
        #expect(L("사진 {0}장", 3) == "3 photos" || !Localizer.shared.hasEnglish("사진 {0}장"))
        first.language = .ko
        #expect(L("언어") == "언어")
    }
}
