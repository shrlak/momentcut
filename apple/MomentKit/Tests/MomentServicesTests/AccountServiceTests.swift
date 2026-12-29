import Foundation
import Testing
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let profileJSON = #"{"name":"민지","photo":"","phone":"+821012345678","contactEmail":"","birthday":"","marketing":false,"marketingAt":null,"sellerName":"","sellerAgreedAt":null,"updatedAt":null,"locked":{"name":true,"birthday":false,"contactEmail":false}}"#
private let lookup = #"{"users":[{"localId":"u1","displayName":"Minji","email":"minji@example.com","photoUrl":"https://p/x.jpg"}]}"#

/// Services over a server that knows an anonymous account.
private final class Setup {
    let server = FakeServer(), store = MemoryStore(), secrets = MemoryStore()
    let clock = Clock()
    let api: APIClient
    let account: AccountService
    let billing: BillingService
    init(key: String = "appl_test") {
        server.on("accounts:signUp", 200, #"{"idToken":"T1","refreshToken":"R1","expiresIn":"3600","localId":"u1"}"#)
        api = APIClient(transport: server, session: AuthSession(transport: server, secrets: secrets))
        account = AccountService(api: api, store: store, secrets: secrets, now: { [clock] in clock.now })
        billing = BillingService(api: api, store: store, revenueCatKey: key)
    }
    func body(_ part: String) -> NSDictionary? {
        server.requests.last { $0.url!.absoluteString.contains(part) }?.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? NSDictionary }
    }
    func fails(_ code: String, _ work: () async throws -> Void) async {
        do { try await work(); Issue.record("expected \(code)") } catch { #expect((error as? APIError)?.code == code) }
    }
}
private final class Clock: @unchecked Sendable { var now = Date(timeIntervalSince1970: 1_798_500_000) }
private let ticket = String(repeating: "t", count: 43)

@Suite struct AccountLoginTests {
    /// Same values as Node's crypto for the website's code; the first pair is the example of RFC 7636.
    @Test func challengeIsTheWebsites() {
        #expect(PKCE(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk").challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        #expect(PKCE(verifier: "momentcut-0123456789-0123456789-0123456789-0123456789-0123456789").challenge == "v9XTaZNAIp-75S65y5RX62hlDah3HU76fnFqqt_ymUQ")
        let one = PKCE(), two = PKCE()
        #expect(one.verifier.count == 43 && one.challenge.count == 43 && one.verifier != two.verifier)
    }
    @Test func readsOnlyLoginAddresses() {
        #expect(AccountService.loginReturn(URL(string: "momentcut://auth/callback?ticket=\(ticket)")!) == .ticket(ticket))
        #expect(AccountService.loginReturn(URL(string: "momentcut://auth/callback?error=cancelled")!) == .failed("cancelled"))
        #expect(AccountService.loginReturn(URL(string: "momentcut://auth/callback?ticket=short")!) == .failed("bad_request"))
        #expect(AccountService.loginReturn(URL(string: "momentcut://gift?ticket=\(ticket)")!) == nil)
    }
    @Test func googleLoginLinksTheAnonymousAccount() async throws {
        let s = Setup()
        s.server.on("/v1/auth-redeem", 200, #"{"provider":"google","idToken":"G1"}"#)
        s.server.on("accounts:signInWithIdp", 200, #"{"idToken":"T2","refreshToken":"R2","expiresIn":"3600","localId":"u1"}"#)
        s.server.on("accounts:lookup", 200, lookup)
        _ = try await s.api.session.token()
        let page = URLComponents(url: s.account.startLogin(.google), resolvingAgainstBaseURL: false)!
        let query = Dictionary(uniqueKeysWithValues: page.queryItems!.map { ($0.name, $0.value!) })
        #expect(page.path == "/auth/start" && query["provider"] == "google" && query["return"] == "native" && query.count == 3)
        let user = try await s.account.finishLogin(ticket: ticket)
        #expect(user == User(id: "u1", isAnonymous: false, provider: .google, name: "Minji", email: "minji@example.com", photo: "https://p/x.jpg"))
        let redeem = s.body("auth-redeem")!
        #expect(redeem["ticket"] as? String == ticket && PKCE(verifier: redeem["verifier"] as! String).challenge == query["challenge"])
        #expect(s.server.requests.first { $0.url!.path == "/v1/auth-redeem" }?.value(forHTTPHeaderField: "Authorization") == "Bearer T1")
        #expect(s.body("signInWithIdp")!["idToken"] as? String == "T1")
        // The same address once more does nothing.
        let again = try await s.account.finishLogin(ticket: ticket)
        #expect(again == nil && s.server.count("auth-redeem") == 1)
        #expect(s.account.signedInRecently("u1") && !s.account.signedInRecently("u2"))
        s.clock.now += 271
        #expect(!s.account.signedInRecently("u1"))
    }
    @Test func kakaoLoginUsesTheCustomToken() async throws {
        let s = Setup()
        s.server.on("/v1/auth-redeem", 200, #"{"provider":"kakao","customToken":"C1","displayName":"민지","photoURL":"https://k/x.jpg","linked":true}"#)
        s.server.on("accounts:signInWithCustomToken", 200, #"{"idToken":"T3","refreshToken":"R3","expiresIn":"3600"}"#)
        s.server.on("accounts:lookup", 200, #"{"users":[{"localId":"u1"}]}"#)
        _ = s.account.startLogin(.kakao)
        let user = try await s.account.finishLogin(ticket: ticket)
        #expect(user == User(id: "u1", isAnonymous: false, provider: .kakao, name: "민지", photo: "https://k/x.jpg"))
        #expect(s.body("signInWithCustomToken")!["token"] as? String == "C1")
    }
    @Test func loginIsGoodForFifteenMinutesAndOnce() async {
        let s = Setup()
        await s.fails("login_expired") { _ = try await s.account.finishLogin(ticket: ticket) }
        _ = s.account.startLogin(.google)
        s.clock.now += 901
        await s.fails("login_expired") { _ = try await s.account.finishLogin(ticket: String(repeating: "u", count: 43)) }
        #expect(s.server.count("auth-redeem") == 0)
    }
    /// A wrong verifier answers "auth" too; the ticket is used up, so it is not sent again.
    @Test(arguments: [(404, "not_found"), (403, "auth"), (400, "bad_request"), (429, "rate_limited")]) func redeemErrorsAreNotRepeated(_ status: Int, _ code: String) async {
        let s = Setup()
        s.server.on("/v1/auth-redeem", status, #"{"error":"\#(code)"}"#)
        _ = s.account.startLogin(.google)
        await s.fails(code) { _ = try await s.account.finishLogin(ticket: ticket) }
        #expect(s.server.count("auth-redeem") == 1)
    }
}

@Suite struct AccountDataTests {
    @Test func readsAndChangesTheProfile() async throws {
        let s = Setup()
        s.server.on("/v1/profile-get", 200, #"{"profile":\#(profileJSON),"login":{"provider":"google","email":"m@example.com"},"wallet":{"balance":3,"earned":1},"seller":{"items":0,"payouts":false},"birthday":{"credits":5,"on":true,"eligible":false,"eligibleFrom":null,"granted":null,"justGranted":false}}"#)
        s.server.on("/v1/profile-update", 200, #"{"profile":\#(profileJSON)}"#)
        let answer = try await s.account.profile()
        #expect(answer.profile.name == "민지" && answer.profile.locked.name && answer.profile.hasLocked && answer.wallet.balance == 3 && answer.birthday?.credits == 5)
        var changes = ProfileChanges()
        #expect(changes.isEmpty)
        changes.phone = ""; changes.sellerAgree = true
        _ = try await s.account.update(changes)
        #expect(s.body("profile-update") == ["phone": "", "sellerAgree": true])
    }
    @Test(arguments: ["bad_email", "bad_phone", "bad_birthday", "bad_seller_name", "locked", "rate_limited", "login_required"]) func profileErrors(_ code: String) async {
        let s = Setup()
        s.server.on("/v1/profile-update", 400, #"{"error":"\#(code)","message":"english"}"#)
        await s.fails(code) { _ = try await s.account.update(ProfileChanges()) }
    }
    @Test func photoGoesAsRawJPEG() async throws {
        let s = Setup()
        s.server.on("/v1/profile-photo", 200, #"{"ok":true,"photo":"data:image/jpeg;base64,/9j/"}"#)
        #expect(try await s.account.setPhoto(Data([0xff, 0xd8])) == "data:image/jpeg;base64,/9j/")
        let sent = s.server.requests.last!
        #expect(sent.httpBody == Data([0xff, 0xd8]) && sent.value(forHTTPHeaderField: "Content-Type") == "image/jpeg")
    }
    @Test func consentsAndBirthday() async throws {
        let s = Setup()
        s.server.on("/v1/consent-", 200, #"{"sms":{"on":true,"at":1798500000000},"email":{"on":false,"at":null},"asked":true}"#)
        s.server.on("/v1/birthday-check", 200, #"{"birthday":{"credits":5,"on":true,"eligible":true,"eligibleFrom":1,"granted":{"year":2026,"credits":5,"at":1,"seen":false},"justGranted":true}}"#)
        let all = try await s.account.consents()
        #expect(all.sms.on && all.sms.date == Date(timeIntervalSince1970: 1_798_500_000) && !all.email.on && all.asked && s.body("consent-get") == [:])
        _ = try await s.account.setConsents(email: true)
        #expect(s.body("consent-set") == ["email": true])
        _ = try await s.account.setConsents(sms: false, email: false)
        #expect(s.body("consent-set") == ["sms": false, "email": false])
        #expect(try await s.account.birthday().granted?.year == 2026)
        #expect(s.body("birthday-check") == [:])
        _ = try await s.account.birthday(seen: 2026)
        #expect(s.body("birthday-check") == ["seen": 2026])
        s.account.rememberAskedForConsent("u1")
        #expect(s.account.wasAskedForConsent("u1") && !s.account.wasAskedForConsent("u2") && s.store.data("momentcut:consent-asked:u1") == Data("1".utf8))
    }
    @Test func deletesDataThenLogin() async throws {
        let s = Setup()
        s.server.on("/v1/delete-account", 200, #"{"ok":true,"authDeleted":false}"#)
        s.server.on("accounts:delete", 200, "{}")
        _ = try await s.api.session.token()
        #expect(try await s.account.deleteData(of: "u1") == false)
        #expect(s.body("delete-account") == ["confirm": "DELETE", "clientDeletesAuth": true] && s.account.isCleaned("u1") && !s.account.isCleaned("u2"))
        try await s.account.deleteLogin()
        #expect(s.body("accounts:delete") == ["idToken": "T1"])
        #expect(await s.api.session.user == nil)
    }
    @Test func loginDeletionErrors() async throws {
        let s = Setup(), answer = Answer("CREDENTIAL_TOO_OLD_LOGIN_AGAIN")
        s.server.on { $0.url!.absoluteString.contains("accounts:delete") ? (400, #"{"error":{"message":"\#(answer.word)"}}"#) : nil }
        _ = try await s.api.session.token()
        await s.fails("login_too_old") { try await s.account.deleteLogin() }
        #expect(await s.api.session.user != nil)
        answer.word = "USER_NOT_FOUND"
        try await s.account.deleteLogin()
        #expect(await s.api.session.user == nil)
    }
    private final class Answer: @unchecked Sendable { var word: String; init(_ word: String) { self.word = word } }
}

@Suite struct AccountWalletInviteTests {
    @Test func walletPages() async throws {
        let s = Setup()
        s.server.on("/v1/wallet-get", 200, #"{"balance":7,"earned":2,"history":[{"id":"l_1","kind":"adjust","bucket":"balance","amount":5,"balanceAfter":7,"ref":null,"test":true,"memo":"invite","at":1798500000000}],"next":1798400000000,"orders":[],"mode":"test","refundDays":7}"#)
        let wallet = WalletService(api: s.api), page = try await wallet.load()
        #expect(page.balance == 7 && page.earned == 2 && page.next == 1_798_400_000_000 && page.history[0].memo == "invite" && s.body("wallet-get") == ["limit": 30])
        _ = try await wallet.load(before: page.next)
        #expect(s.body("wallet-get") == ["limit": 30, "before": 1_798_400_000_000])
    }
    @Test func findsInviteCodes() {
        #expect(InviteService.code(in: "https://shrlak.github.io/momentcut/?invite=abcd2345") == "ABCD2345")
        #expect(InviteService.code(in: " abcd2345\n") == "ABCD2345")
        #expect(InviteService.code(in: "https://shrlak.github.io/momentcut/?invite=ab") == nil)
        #expect(InviteService.code(in: "https://shrlak.github.io/momentcut/") == nil && InviteService.code(in: "안녕하세요친구") == nil)
    }
    @Test func claimsAWaitingCode() async throws {
        let s = Setup(), clock = s.clock
        s.server.on("/v1/invite-claim", 200, #"{"ok":true,"credited":5,"inviterCredited":5,"mode":"test"}"#)
        s.server.on("/v1/invite-get", 200, #"{"enabled":true,"max":5,"perInvite":5,"mode":"test","code":"ABCD2345","welcomed":false,"invited":2,"earned":10}"#)
        let invites = InviteService(api: s.api, store: s.store, now: { clock.now })
        #expect(try await invites.info().link?.absoluteString == "https://shrlak.github.io/momentcut/?invite=ABCD2345")
        #expect(try await invites.claim() == nil)
        invites.keep("WXYZ2345")
        #expect(try await invites.claim() == 5)
        #expect(s.body("invite-claim") == ["code": "WXYZ2345"] && invites.waiting == nil)
        invites.keep("WXYZ2345")
        s.clock.now += 30 * 86_400
        #expect(invites.waiting == nil)
    }
    @Test(arguments: [(409, "self_invite", false), (409, "already_claimed", false), (409, "not_new", false), (409, "invite_full", false), (404, "invalid_invite", false), (403, "invites_off", false),
                      (403, "login_required", false), (429, "rate_limited", true), (502, "server", true)]) func finalAnswersForgetTheCode(_ status: Int, _ code: String, _ kept: Bool) async {
        let s = Setup(), invites = InviteService(api: s.api, store: s.store)
        s.server.on("/v1/invite-claim", status, #"{"error":"\#(code)"}"#)
        invites.keep("WXYZ2345")
        await s.fails(code) { _ = try await invites.claim() }
        #expect((invites.waiting != nil) == kept)
    }
}

@Suite struct AccountPhoneTests {
    /// Expected values printed by js/account.js composePhone and splitPhone in Node; the server's cleanPhone keeps each of them.
    @Test func numbersAreTheWebsites() {
        for (country, typed, stored) in [("KR", "010-1234-5678", "+821012345678"), ("IT", "06 1234 5678", "+390612345678"), ("US", "412-555-0123", "+14125550123"), ("KR", "+44 20 7946 0958", "+442079460958"),
                                         ("KR", "", ""), ("AI", "0497 2712", "+12644972712"), ("KR", "abc", "")] { #expect(PhoneNumber(country: country, number: typed).stored == stored) }
        for (stored, home, country, number) in [("+821012345678", "US", "KR", "1012345678"), ("+14125550123", "KR", "US", "4125550123"), ("+14165550123", "CA", "CA", "4165550123"), ("+12644972712", "KR", "AI", "4972712"),
                                                ("+447911123456", "KR", "GB", "7911123456"), ("+441534123456", "JE", "JE", "1534123456"), ("01012345678", "KR", "KR", "01012345678"), ("+7700", "KR", "RU", "700"),
                                                ("+99999", "KR", "KR", "+99999")] { #expect(PhoneNumber(stored: stored, home: home) == PhoneNumber(country: country, number: number)) }
        #expect(PhoneNumber(country: "KR", number: String(repeating: "1", count: 30)).number.count == 24)
    }
    @Test func countries() {
        #expect(DialCode.all.count == 246 && Set(DialCode.all.map(\.id)).count == 246 && DialCode.of("KR").flag == "🇰🇷" && DialCode.of("US").example == "412-555-0123")
        #expect(DialCode.sorted(.en).count == 246)
        let home = { (zone: String, tags: [String], language: AppLanguage) in PhoneNumber.homeCountry(timeZone: zone, languages: tags, language: language) }
        #expect(home("Asia/Seoul", ["en-US"], .en) == "KR" && home("America/Indiana/Knox", ["ko-KR"], .ko) == "US")
        #expect(home("Europe/Paris", ["fr-FR"], .en) == "FR" && home("Asia/Taipei", ["zh-Hant-TW"], .en) == "TW")
        #expect(home("UTC", ["ko-KR"], .en) == "KR" && home("Asia/Tokyo", ["ja"], .ko) == "KR" && home("Asia/Tokyo", ["en"], .en) == "US")
    }
}

@Suite struct AccountBillingTests {
    private let day: TimeInterval = 86_400
    private let start = Date(timeIntervalSince1970: 1_798_500_000)

    @Test func joinsStoreAndAccount() {
        let store = [
            StoreTransaction(id: "1", productID: "basic_monthly", purchasedAt: start, expiresAt: start + 30 * day, renews: true),
            StoreTransaction(id: "2", productID: "pass_event_7d", purchasedAt: start),
            StoreTransaction(id: "3", productID: "custom_frame", purchasedAt: start, quantity: 2),
            StoreTransaction(id: "4", productID: "custom_frame", purchasedAt: start, revokedAt: start),
            StoreTransaction(id: "5", productID: "pro_monthly", purchasedAt: start),
        ]
        let account = AccountPlans(uid: "u1", answer: .init(tiers: ["basic": Double((start + 40 * day).millis), "pro": 0], frames: 1), lifetime: false)
        let state = PlanState(store: store, account: account)
        #expect(state.plan(at: start) == .event && state.plan(at: start + 7 * day) == .basic && state.plan(at: start + 41 * day) == .free)
        #expect(state.ends[.basic] == start + 40 * day && state.frames == 3 && state.subscription(at: start) == nil && state.subscription(at: start + 8 * day)?.renews == true)
        #expect(!state.websitePayments)
    }
    @Test func lifetimeAndPlus() {
        let plus = PlanState(store: [StoreTransaction(id: "1", productID: "plus_monthly", purchasedAt: start, expiresAt: start + day)], account: nil)
        #expect(plus.hasPlus(at: start) && !plus.hasPlus(at: start + 2 * day) && plus.plan(at: start) == .free)
        let life = PlanState(store: [], account: AccountPlans(uid: "u", answer: .init(tiers: ["pro": Double((start + day).millis)]), lifetime: true))
        #expect(life.plan(at: start + 400 * day) == .pro && life.ends[.pro] == nil)
    }
    @Test func loadsAndKeepsThePlans() async throws {
        let s = Setup()
        s.server.on("/v1/entitlements", 200, #"{"tiers":{"basic":0,"event":0,"pro":1798600000000,"plus":0},"frames":1,"subscription":{"productId":"pro_monthly","tier":"pro","status":"active","active":true,"until":1798600000000,"cancelAtPeriodEnd":false,"renews":true},"portal":true,"mode":"test","stripe":true,"passDays":7,"checkedAt":1,"signedIn":true}"#)
        s.server.on("/v1/promo-status", 200, #"{"signedIn":true,"lifetimePro":false}"#)
        _ = try await s.api.session.token()
        let plans = try await s.billing.loadPlans(uid: "u1")
        #expect(plans.answer.subscription?.renews == true && plans.answer.portal && !plans.lifetime)
        #expect(s.billing.keptPlans(uid: "u1") == plans && s.billing.keptPlans(uid: "u2") == nil && s.billing.keptPlans(uid: nil) == nil)
    }
    @Test func boughtFramesStayWhenTheStoreForgetsThem() {
        let s = Setup()
        s.billing.keep(StoreTransaction(id: "1", productID: "custom_frame", purchasedAt: start))
        s.billing.keep(StoreTransaction(id: "2", productID: "basic_monthly", purchasedAt: start))
        s.billing.keep(listed: [])
        #expect(s.billing.purchases.map(\.id) == ["1"])
        s.billing.keep(listed: [StoreTransaction(id: "1", productID: "custom_frame", purchasedAt: start, revokedAt: start)])
        #expect(s.billing.purchases.count == 1 && s.billing.purchases[0].revokedAt == start)
    }
    @Test func tellsRevenueCatOnce() async {
        let s = Setup(), one = StoreTransaction(id: "2", originalID: "1", productID: "pro_monthly", purchasedAt: start, proof: "JWS", price: 15_000, currency: "KRW")
        s.server.on("api.revenuecat.com", 200, "{}")
        let guest = User(id: "g", isAnonymous: true), me = User(id: "u1", isAnonymous: false), other = User(id: "u2", isAnonymous: false)
        s.billing.keep(one)
        await s.billing.report([one], for: guest)
        await s.billing.report([one], for: guest)
        #expect(s.server.count("revenuecat") == 1 && s.billing.purchases[0].proof == "")
        let sent = s.server.requests.last!
        #expect(sent.url!.absoluteString == "https://api.revenuecat.com/v1/receipts" && sent.value(forHTTPHeaderField: "Authorization") == "Bearer appl_test" && sent.value(forHTTPHeaderField: "X-Platform") == "ios")
        #expect(s.body("revenuecat") == ["app_user_id": "g", "fetch_token": "JWS", "product_id": "pro_monthly", "price": 15_000, "currency": "KRW"])
        // Bought before the login: moves to the account once. Never from one account to another, except with 구매 복원.
        await s.billing.report([one], for: me)
        await s.billing.report([one], for: other)
        #expect(s.server.count("revenuecat") == 2 && s.body("revenuecat")!["app_user_id"] as? String == "u1")
        await s.billing.report([one], for: other, moving: true)
        #expect(s.server.count("revenuecat") == 3)
    }
    @Test func aFailedReportIsTriedAgainButARefusedOneIsNot() async {
        let one = StoreTransaction(id: "1", productID: "pass_event_7d", purchasedAt: start, proof: "JWS"), me = User(id: "u1", isAnonymous: false)
        let offline = Setup()
        await offline.billing.report([one], for: me); await offline.billing.report([one], for: me)
        #expect(offline.server.count("revenuecat") == 2)
        let refusing = Setup()
        refusing.server.on("api.revenuecat.com", 400, "{}")
        await refusing.billing.report([one], for: me); await refusing.billing.report([one], for: me)
        #expect(refusing.server.count("revenuecat") == 1)
        let noKey = Setup(key: "")
        await noKey.billing.report([one], for: me)
        #expect(noKey.server.count("revenuecat") == 0)
    }
}
