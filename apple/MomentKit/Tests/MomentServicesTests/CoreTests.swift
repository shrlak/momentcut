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

    /// The keychain outlives the app. After a new installation nobody is signed in; after a restart the login is still there.
    @Test func aNewInstallationForgetsTheLoginOfTheOldOne() {
        let secrets = MemoryStore(), store = MemoryStore()
        secrets.setSecret(Data("old".utf8), for: "login"); secrets.setSecret(Data("1234".utf8), for: "pin")
        secrets.forgetEarlierInstallation(store)
        #expect(secrets.secret("login") == nil && secrets.secret("pin") == nil)
        secrets.setSecret(Data("new".utf8), for: "login")
        secrets.forgetEarlierInstallation(store)
        #expect(secrets.secret("login") == Data("new".utf8))
    }

    @Test func renewsAnExpiredLoginOnce() async throws {
        let server = FakeServer()
        server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
        server.on("securetoken", 200, #"{"id_token":"T2","refresh_token":"R2","expires_in":"3600"}"#)
        server.on { $0.url!.path == "/v1/wallet-get" ? ($0.value(forHTTPHeaderField: "Authorization") == "Bearer T2" ? (200, #"{"balance":3}"#) : (401, #"{"error":"auth"}"#)) : nil }
        let api = APIClient(transport: server, session: AuthSession(transport: server, secrets: MemoryStore()))
        #expect(try await api.callJSON("wallet-get")["balance"] as? Int == 3)
    }

    /// A login that ran out: only when Firebase says that the account is gone does the app start over; a server that is down changes nothing.
    @Test func losesTheLoginOnlyWhenTheAccountIsGone() async throws {
        let person = User(id: "p1", isAnonymous: false, provider: .google, name: "민지")
        func session(_ status: Int, _ json: String) -> (APIClient, FakeServer) {
            let server = FakeServer(), secrets = MemoryStore()
            secrets.setSecret(try! JSONEncoder().encode(AuthSession.Tokens(id: "old", refresh: "R", expires: Date(timeIntervalSince1970: 0), user: person)), for: "momentcut:firebase")
            server.on("securetoken", status, json)
            server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
            server.on("/v1/wallet-get", 200, #"{"balance":3}"#)
            return (APIClient(transport: server, session: AuthSession(transport: server, secrets: secrets)), server)
        }
        let (down, downServer) = session(503, "")
        await #expect { try await down.callJSON("wallet-get") } throws: { ($0 as? APIError)?.code == "server" }
        #expect(await down.session.user == person && downServer.count("wallet-get") == 0)
        let (gone, _) = session(400, #"{"error":{"message":"USER_NOT_FOUND"}}"#)
        #expect(try await gone.callJSON("wallet-get")["balance"] as? Int == 3)
        #expect(await gone.session.user == User(id: "u1", isAnonymous: true))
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
        // A localizer of its own: other tests read the shared one at the same time.
        let store = MemoryStore(), texts = Localizer()
        let first = Preferences(store: store, deviceLanguages: ["ko-KR"], localizer: texts)
        first.values.timer = 10
        first.values.shapes[4] = "wide"
        first.language = .en
        let second = Preferences(store: store, deviceLanguages: ["ko-KR"], localizer: texts)
        #expect(second.values == first.values && second.language == .en)
        store.set(Data(#"{"timer":3,"pose":"dance"}"#.utf8), for: "momentcut:preferences")
        let third = Preferences(store: store, localizer: texts)
        #expect(third.values.timer == 3 && third.values.pose == .off)
        #expect(texts.text("언어", []) == "Language" && texts.text("{0}월 {1}일", ["1", "2"]).contains("1"))
        #expect(texts.locale.identifier == "en_US")
        first.language = .ko
        #expect(texts.locale.identifier == "ko_KR" && texts.text("언어", []) == "언어" && L("언어") == "언어")
    }
    @Test func theAppStartsInTheLanguageOfTheDevice() {
        for (wanted, language) in [(["ko-KR"], AppLanguage.ko), (["zh-Hant-TW"], .zhHant), (["zh-HK"], .zhHant), (["zh-Hans-HK"], .zhHans), (["zh"], .zhHans), (["pt-PT"], .ptBR), (["es-419"], .es),
                                   (["nl-NL", "de-DE"], .de), (["sv-SE"], .en), ([], .en)] {
            #expect(AppLanguage.best(for: wanted) == language, "\(wanted)")
        }
        #expect(Preferences(store: MemoryStore(), deviceLanguages: ["fr-CA", "en-CA"], localizer: Localizer()).language == .fr)
        // The value is stored and handed on: it must never change.
        #expect(AppLanguage.allCases.map(\.rawValue) == ["ko", "en", "ja", "zh-Hans", "zh-Hant", "vi", "th", "id", "hi", "es", "pt-BR", "fr", "de", "it", "tr", "ru"])
    }
    /// The Gregorian year everywhere, in Thailand too, and Western digits.
    @Test func writesDatesInEveryLanguage() {
        let date = Day.calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 15, minute: 5))!
        #expect(AppText.day(date, language: .ja) == "2026年12月29日" && AppText.day(date, language: .de).hasPrefix("29. Dez") && AppText.day(date, language: .fr) == "29 déc. 2026")
        #expect(AppText.day(date, language: .ru) == "29 дек. 2026")
        #expect(AppText.size(1_234_000_000, language: .ru) == "1,2\u{a0}ГБ" && AppText.size(7_100_000, language: .fr) == "7\u{a0}Mo" && AppText.size(3, language: .ja) == "1\u{a0}KB")
        // A date that ends in a dot does not leave two at the end of a sentence.
        let russian = Localizer(); russian.language = .ru
        #expect(russian.text("Test {0}.", ["29 дек."]) == "Test 29 дек." && russian.text("Test {0}, {1}.", ["29 дек.", "2"]) == "Test 29 дек., 2.")
        #expect(AppText.flowing("あ。 い。") == "あ。い。")
        for language in AppLanguage.allCases { #expect(AppText.day(date, language: language).contains("2026") && AppText.day(date, language: language).contains("29"), "\(language)") }
    }
    @Test func aMissingTextIsEnglish() {
        let texts = Localizer()
        texts.language = .ja
        #expect(texts.text("언어", []) == "言語" && texts.text("이런 글은 없어요", []) == "이런 글은 없어요")
        #expect(texts.text("이런 글은 없어요", english: "No such text") == "No such text")
    }
}
