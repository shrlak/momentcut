import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A small Moment Cut server: answers can be replaced during a test.
private final class AccountServer: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var answers: [String: (Int, String)] = [:]
    private(set) var requests: [(name: String, body: Data)] = []
    var offline = false
    /// Answers that wait until the test lets them go.
    private var held: Set<String> = []
    func hold(_ name: String) { lock.withLock { _ = held.insert(name) } }
    func release(_ name: String) { lock.withLock { _ = held.remove(name) } }
    subscript(_ name: String) -> String {
        get { lock.withLock { answers[name]?.1 ?? "" } }
        set { lock.withLock { answers[name] = (200, newValue) } }
    }
    func fail(_ name: String, _ status: Int, _ code: String, _ more: String = "") { lock.withLock { answers[name] = (status, #"{"error":"\#(code)"\#(more)}"#) } }
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let name = request.url!.lastPathComponent
        let hit = lock.withLock { requests.append((name, request.httpBody ?? Data())); return offline ? nil : answers[name] }
        while lock.withLock({ held.contains(name) }) { try await Task.sleep(for: .milliseconds(5)) }
        guard let hit else { throw APIError("network") }
        return (Data(hit.1.utf8), HTTPURLResponse(url: request.url!, statusCode: hit.0, httpVersion: nil, headerFields: nil)!)
    }
    func count(_ name: String) -> Int { lock.withLock { requests.filter { $0.name == name }.count } }
    func body(_ name: String) -> NSDictionary? { lock.withLock { requests.last { $0.name == name }?.body }.flatMap { try? JSONSerialization.jsonObject(with: $0) as? NSDictionary } }
    var order: [String] { lock.withLock { requests.map(\.name) } }
}
private final class TestClock: @unchecked Sendable { var now = Date(timeIntervalSince1970: 1_798_500_000) }

private func profile(name: String = "", phone: String = "", email: String = "", birthday: String = "", photo: String = "", seller: String = "") -> String {
    #"{"name":"\#(name)","photo":"\#(photo)","phone":"\#(phone)","contactEmail":"\#(email)","birthday":"\#(birthday)","sellerName":"\#(seller)","sellerAgreedAt":null,"locked":{"name":\#(!name.isEmpty),"birthday":\#(!birthday.isEmpty),"contactEmail":\#(!email.isEmpty)}}"#
}
private func profilePage(_ profile: String) -> String { #"{"profile":\#(profile),"login":{"provider":"google","email":"m@example.com"},"wallet":{"balance":0,"earned":0}}"# }
private func wallet(_ balance: Int, _ history: String = "", next: String = "null") -> String { #"{"balance":\#(balance),"earned":2,"history":[\#(history)],"next":\#(next),"mode":"test"}"# }
private let noConsent = #"{"sms":{"on":false,"at":null},"email":{"on":false,"at":null},"asked":false}"#
private let noPlans = #"{"tiers":{"basic":0,"event":0,"pro":0,"plus":0},"frames":0,"subscription":null,"portal":false}"#

@MainActor private final class World {
    let server = AccountServer(), store: MemoryStore, clock = TestClock(), login = PreviewLogin(), system = PreviewSystem(), shop = PreviewStoreDevice(), talk = PreviewAnnouncer()
    let parts: AccountParts
    /// `store` of another world: the same device after a new start of the app.
    init(images: any ImageTools = PreviewImageTools(), store: MemoryStore = MemoryStore()) {
        Localizer.shared.language = .ko
        self.store = store
        let clock = clock
        parts = AccountParts(api: APIClient(transport: server, session: AuthSession(transport: server, secrets: store)), store: store, secrets: store, appStore: shop, loginPage: login, system: system, images: images,
                             announcer: talk, language: .ko, closeDelay: .zero, now: { clock.now })
        server["accounts:signUp"] = #"{"idToken":"T0","refreshToken":"R0","expiresIn":"3600","localId":"guest"}"#
        server["auth-redeem"] = #"{"provider":"google","idToken":"G"}"#
        login("u1")
        server["accounts:delete"] = "{}"
        server["entitlements"] = noPlans
        server["promo-status"] = #"{"signedIn":true,"lifetimePro":false}"#
        server["profile-get"] = profilePage(profile())
        server["wallet-get"] = wallet(3)
        server["consent-get"] = noConsent
        server["birthday-check"] = #"{"birthday":{"credits":5,"granted":null,"justGranted":false}}"#
        login.onLogin = { _ in URL(string: "momentcut://auth/callback?ticket=" + Self.ticket())! }
    }
    static func ticket() -> String { String((UUID().uuidString + UUID().uuidString).replacingOccurrences(of: "-", with: "").prefix(43)) }
    func login(_ uid: String) {
        server["accounts:signInWithIdp"] = #"{"idToken":"T-\#(uid)","refreshToken":"R","expiresIn":"3600","localId":"\#(uid)"}"#
        server["accounts:lookup"] = #"{"users":[{"localId":"\#(uid)","displayName":"Minji","email":"minji@example.com"}]}"#
    }
    func signIn() async { await parts.account.signIn(.google); await parts.greeting?.value }
}

private extension Date { static let start = Date(timeIntervalSince1970: 1_798_500_000) }
@MainActor private func until(_ done: () -> Bool) async { for _ in 0..<400 where !done() { try? await Task.sleep(for: .milliseconds(5)) } }

@MainActor @Suite(.serialized) struct AccountModelsTests {

    // MARK: Login

    @Test func signsInAndGreetsInTheRightOrder() async {
        let w = World()
        w.server["invite-claim"] = #"{"ok":true,"credited":5}"#
        #expect(await w.parts.open(URL(string: "https://shrlak.github.io/momentcut/?invite=ABCD2345")!))
        #expect(w.talk.said == ["친구가 초대했어요. 로그인하면 5 Moments를 받아요."] && w.parts.invites.isWaiting)
        var people: [String?] = []
        w.parts.onPersonChange = { people.append($0?.id) }
        async let answer = w.parts.account.requireLogin(reason: "이유")
        await until { w.parts.account.showsLogin }
        #expect(w.parts.account.loginReason == "이유" && w.parts.cardNote == "구독과 이용권을 다른 기기에서도 써요" && w.parts.displayName == "로그인")
        await w.signIn()
        #expect(await answer)
        #expect(!w.parts.account.showsLogin && w.parts.account.isSignedIn && w.parts.account.signingIn == nil && w.parts.account.signedInText == "Google로 로그인했어요")
        #expect(w.talk.said.contains("Minji님, 로그인했어요") && w.talk.said.contains("친구 초대 선물로 5 Moments를 받았어요") && people == ["u1"])
        let order = w.server.order
        #expect(order.firstIndex(of: "invite-claim")! < order.firstIndex(of: "birthday-check")!)
        #expect(w.parts.news.isAsking && w.parts.cardNote == "무료 · 3 Moments" && w.parts.initial == "M")
    }
    /// Someone who is signed in and taps at once is not asked to log in while the app still starts.
    @Test func knowsTheSavedLoginFromTheFirstMoment() async {
        let first = World()
        await first.signIn()
        func start(_ secrets: MemoryStore) -> AccountModel {
            let api = APIClient(transport: first.server, session: AuthSession(transport: first.server, secrets: secrets))
            return AccountModel(service: AccountService(api: api, store: secrets, secrets: secrets), loginPage: PreviewLogin(), system: PreviewSystem(), announcer: PreviewAnnouncer())
        }
        let again = start(first.store)
        #expect(again.isSignedIn)
        #expect(await again.requireLogin() && !again.showsLogin)
        // What belongs to the account is still loaded, once.
        var told: [String?] = []
        again.onChange = { told.append($0?.id) }
        await again.sync(); await again.sync()
        #expect(told == ["u1"])
        #expect(!start(MemoryStore()).isSignedIn)
    }
    @Test func loginErrors() async {
        let w = World(), account = w.parts.account
        account.openLogin()
        #expect(account.loginReason == "로그인하면 구독과 이용권을 다른 기기에서도 쓸 수 있어요.")
        w.login.onLogin = { _ in throw CancellationError() }
        await account.signIn(.kakao)
        #expect(account.loginError == nil && account.signingIn == nil && account.showsLogin)
        w.login.onLogin = { _ in URL(string: "momentcut://auth/callback?error=cancelled")! }
        await account.signIn(.google)
        #expect(account.loginError == "로그인을 취소했어요.")
        w.login.onLogin = { _ in URL(string: "momentcut://auth/callback?ticket=" + World.ticket())! }
        for (status, code, text) in [(429, "rate_limited", "요청이 너무 많아요. 잠시 뒤 다시 해 주세요."), (503, "provider_disabled", "이 로그인 방법은 아직 준비 중이에요."), (404, "not_found", "로그인하지 못했어요. 잠시 뒤 다시 시도해 주세요.")] {
            w.server.fail("auth-redeem", status, code)
            await account.signIn(.google)
            #expect(account.loginError == text)
        }
        w.server.offline = true
        await account.signIn(.google)
        #expect(account.loginError == "인터넷 연결을 확인해 주세요." && !account.isSignedIn)
        account.closeLogin()
        // A ticket without a login that waits for it (cold start, too late)
        #expect(await w.parts.open(URL(string: "momentcut://auth/callback?ticket=" + World.ticket())!))
        #expect(account.showsLogin && account.loginError == "로그인하지 못했어요. 잠시 뒤 다시 시도해 주세요.")
        #expect(await w.parts.open(URL(string: "momentcut://gift")!) == false)
    }
    @Test func closingTheSheetAnswersNo() async {
        let w = World()
        async let answer = w.parts.account.requireLogin()
        await until { w.parts.account.showsLogin }
        w.parts.account.closeLogin()
        #expect(await answer == false)
    }
    @Test func signOutForgetsThePerson() async {
        let w = World()
        await w.signIn()
        w.parts.profile.name = "typed"
        await w.parts.account.signOut()
        await w.parts.greeting?.value
        #expect(!w.parts.account.isSignedIn && w.parts.profile.name == "" && w.parts.profile.state.isLoading && !w.parts.moments.isSignedIn && !w.parts.news.isAsking && w.talk.said.last == "로그아웃했어요")
    }

    // MARK: Deletion

    @Test func deletesTheAccount() async {
        let w = World(), account = w.parts.account
        account.startDeletion()
        #expect(account.showsLogin && account.deletion == nil)
        await w.signIn()
        w.server["delete-account"] = #"{"ok":true,"authDeleted":false}"#
        var kept: [String] = []
        account.keepPhotos = { kept.append($0) }
        account.startDeletion()
        guard case .warning(let points) = account.deletion else { Issue.record("no warning"); return }
        #expect(points.count == 4 && points[1].hasPrefix("남은 3 Moments와 판매 수익 2 Moments는"))
        await account.confirmDeletion()
        #expect(account.deletion == .done(complete: true) && kept == ["u1"] && !account.isSignedIn && w.server.count("accounts:delete") == 1 && w.talk.said.last == "계정을 삭제했어요")
        account.closeDeletion()
        #expect(account.deletion == nil)
    }
    @Test func asksForOneMoreLoginBeforeDeleting() async {
        let w = World(), account = w.parts.account
        await w.signIn()
        w.server["delete-account"] = #"{"ok":true,"authDeleted":true}"#
        w.clock.now += 300
        account.startDeletion()
        await account.confirmDeletion()
        #expect(account.deletion == .confirmIdentity(.google) && w.server.count("delete-account") == 0)
        let login = w.login.onLogin
        w.login.onLogin = { _ in throw CancellationError() }
        await account.confirmIdentity()
        #expect(account.deletionError == "확인을 취소했어요. 아무것도 지우지 않았어요." && account.deletion == .confirmIdentity(.google))
        w.login.onLogin = login
        await account.confirmIdentity()
        #expect(account.deletion == .done(complete: true) && w.server.count("accounts:delete") == 0)
    }
    @Test func anotherAccountDeletesNothing() async {
        let w = World(), account = w.parts.account
        await w.signIn()
        w.clock.now += 300
        account.startDeletion()
        await account.confirmDeletion()
        w.login("u2")
        await account.confirmIdentity()
        #expect(account.deletion == nil && account.user?.id == "u2" && w.server.count("delete-account") == 0 && w.talk.said.last!.hasPrefix("다른 계정으로 로그인했어요."))
    }
    @Test func aWebsiteSubscriptionComesFirst() async {
        let w = World(), account = w.parts.account
        let until = Int((Date.start.timeIntervalSince1970 + 86_400) * 1000)
        w.server["entitlements"] = #"{"tiers":{"pro":\#(until)},"frames":0,"subscription":{"productId":"pro_monthly","active":true,"until":\#(until),"renews":true},"portal":true}"#
        await w.signIn()
        w.server.fail("delete-account", 503, "not_configured")
        account.startDeletion()
        await account.confirmDeletion()
        #expect(account.deletion == .endSubscriptionFirst && account.isSignedIn)
        // The old 플러스 counts as well; one that is already cancelled is no reason to wait.
        w.server["entitlements"] = #"{"tiers":{"plus":\#(until)},"frames":0,"subscription":{"productId":"plus_monthly","active":true,"until":\#(until),"renews":true},"portal":true}"#
        await w.parts.plans.refresh(force: true)
        #expect(w.parts.plans.state.websiteRenews)
        w.server["entitlements"] = #"{"tiers":{"pro":\#(until)},"frames":0,"subscription":{"productId":"pro_monthly","active":true,"until":\#(until),"renews":false},"portal":true}"#
        await w.parts.plans.refresh(force: true)
        #expect(!w.parts.plans.state.websiteRenews && w.parts.plans.plan == .pro)
        // Without a subscription the login can go; the text says what is left.
        w.server["entitlements"] = noPlans
        await w.parts.plans.refresh(force: true)
        await account.confirmDeletion()
        #expect(account.deletion == .done(complete: false))
    }
    @Test func aRetryDoesNotAskTheServerTwice() async {
        let w = World(), account = w.parts.account
        await w.signIn()
        w.server["delete-account"] = #"{"ok":true,"authDeleted":false}"#
        w.server.fail("accounts:delete", 500, "x")
        account.startDeletion()
        await account.confirmDeletion()
        #expect(account.deletionError == "계정을 삭제하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요." && account.isSignedIn)
        w.server["accounts:delete"] = "{}"
        await account.confirmDeletion()
        #expect(account.deletion == .done(complete: true) && w.server.count("delete-account") == 1)
    }

    // MARK: Profile

    @Test func asksBeforeLockingAndSendsOnlyChanges() async {
        let w = World(), page = w.parts.profile
        await w.signIn()
        await page.save()
        #expect(page.message == "바뀐 내용이 없어요." && !page.hasChanges)
        page.name = "  김   민지 "
        page.birthday = ProfileModel.day("2001-03-04")
        page.phone = PhoneNumber(country: "KR", number: "010-1234-5678")
        w.talk.answer = false
        await page.save()
        let asked = w.talk.asked.last!
        #expect(asked.title == "이대로 저장할까요?" && asked.action == "저장하기" && !asked.destructive && asked.message.hasSuffix("이름: 김 민지\n생일: 2001년 3월 4일"))
        #expect(w.server.count("profile-update") == 0 && page.name == "  김   민지 " && page.hasChanges && page.message == "바뀐 내용이 없어요.")
        w.talk.answer = true
        w.server["profile-update"] = #"{"profile":\#(profile(name: "김 민지", phone: "+821012345678", birthday: "2001-03-04"))}"#
        await page.save()
        #expect(w.server.body("profile-update") == ["name": "김 민지", "birthday": "2001-03-04", "phone": "+821012345678"])
        #expect(page.message == "저장했어요." && page.name == "김 민지" && page.phone.number == "1012345678" && !page.hasChanges && page.state.value!.hasLocked && w.parts.displayName == "김 민지")
        // The phone number can be emptied without a question.
        let questions = w.talk.asked.count
        page.phone.number = ""
        w.server["profile-update"] = #"{"profile":\#(profile(name: "김 민지", birthday: "2001-03-04"))}"#
        await page.save()
        #expect(w.server.body("profile-update") == ["phone": ""] && w.talk.asked.count == questions)
    }
    @Test func aValueLockedElsewhereIsShown() async {
        let w = World(), page = w.parts.profile
        await w.signIn()
        page.name = "A"; page.phone.number = "010-1111-2222"
        w.server.fail("profile-update", 409, "locked", #","fields":["name"]"#)
        w.server["profile-get"] = profilePage(profile(name: "B"))
        await page.save()
        #expect(page.name == "B" && page.phone.number == "010-1111-2222" && page.message == "한 번 저장한 이름·생일·이메일은 바꿀 수 없어요. 바꾸려면 고객센터에 문의해 주세요.")
    }
    @Test(arguments: [("bad_email", "이메일 주소를 확인해 주세요."), ("bad_phone", "전화번호를 확인해 주세요."), ("bad_birthday", "생일을 확인해 주세요."), ("rate_limited", "요청이 많아요. 잠시 뒤 다시 해 주세요."), ("strange", "잠시 뒤 다시 해 주세요.")])
    func profileErrorsKeepWhatWasTyped(_ code: String, _ text: String) async {
        let w = World(), page = w.parts.profile
        await w.signIn()
        page.phone.number = "12"
        w.server.fail("profile-update", 400, code)
        await page.save()
        #expect(page.message == text && page.phone.number == "12" && !page.isSaving)
    }
    @Test func oldNumbersAreOnlySentWhenChanged() async {
        let w = World(), page = w.parts.profile
        w.server["profile-get"] = profilePage(profile(phone: "01012345678"))
        await w.signIn()
        #expect(page.phone.number == "01012345678" && !page.hasChanges)
        page.name = String(repeating: "가", count: 40)
        #expect(page.name.count == 30)
        // The server counts an emoji as two or more; a longer name would be cut there and then locked.
        page.name = String(repeating: "👑", count: 40)
        #expect(page.name.count == 15 && page.hasChanges)
        page.name = " 민지\n <3  "; await page.save()
        #expect(w.server.body("profile-update") == ["name": "민지 <3"])
    }
    @Test func sellerNameAndTerms() async {
        let w = World(), page = w.parts.profile
        await w.signIn()
        page.sellerName = "겨울빛 스튜디오"; page.agreesToSellerTerms = true
        w.server.fail("profile-update", 400, "bad_seller_name")
        await page.saveSeller()
        #expect(page.sellerMessage == "판매자 이름은 2글자 이상이에요." && w.server.body("profile-update") == ["sellerName": "겨울빛 스튜디오", "sellerAgree": true])
        page.openSellerTerms(); page.askForChange(); page.openPrivacy()
        #expect(w.system.opened.map(\.absoluteString) == ["terms.html#market", "support.html", "privacy.html#profile"].map { "https://shrlak.github.io/momentcut/" + $0 })
    }
    @Test func offlineProfileCanBeRetried() async {
        let w = World(), page = w.parts.profile
        await w.signIn()
        page.change(to: nil); page.change(to: "u1")
        w.server.offline = true
        await page.load()
        guard case .failed(let text, let offline) = page.state else { Issue.record("not failed"); return }
        #expect(text == "인터넷 연결을 확인해 주세요." && offline)
        w.server.offline = false
        await page.load()
        #expect(page.state.value != nil)
    }
    @Test func photo() async {
        let w = World(), page = w.parts.profile
        await w.signIn()
        w.server["profile-photo"] = #"{"ok":true,"photo":"data:image/jpeg;base64,/9j/"}"#
        await page.setPhoto(Data("x".utf8))
        #expect(page.photoMessage == "프로필 사진을 바꿨어요." && w.parts.photo == Data([0xff, 0xd8, 0xff]) && w.server.requests.last!.body == Data("jpeg:pixels".utf8))
        await page.setPhoto(Data())
        #expect(page.photoMessage == "사진을 줄이지 못했어요. 다른 사진으로 해 주세요." && w.server.count("profile-photo") == 1)
        w.server.fail("profile-photo", 413, "too_large")
        await page.setPhoto(Data("x".utf8))
        #expect(page.photoMessage == "사진이 너무 커요.")
        w.server["profile-photo"] = #"{"ok":true,"photo":""}"#
        await page.removePhoto()
        #expect(w.server.requests.last!.body.isEmpty && w.parts.photo == nil && page.photoMessage == "사진을 지웠어요.")
    }
    /// Counts sizes and answers each quality with a number of bytes.
    private struct Tools: ImageTools {
        var sizes: [Double: Int]
        func decode(_ data: Data) -> (any CanvasImage)? { StubImage("p", 4000, 3000) }
        func jpeg(_ image: any CanvasImage, quality: Double) -> Data? { image.pixelWidth == 256 && image.pixelHeight == 256 ? Data(count: sizes[quality] ?? 0) : nil }
        func png(_ image: any CanvasImage) -> Data? { nil }
        func fitted(_ image: any CanvasImage, side: Int) -> any CanvasImage {
            let scale = min(1, Double(side) / max(image.pixelWidth, image.pixelHeight))
            return StubImage("p", (image.pixelWidth * scale).rounded(), (image.pixelHeight * scale).rounded())
        }
        func pixels(_ image: any CanvasImage) -> PixelData { PixelData(width: Int(image.pixelWidth), height: Int(image.pixelHeight)) }
        func image(_ pixels: PixelData) -> any CanvasImage { StubImage("p", Double(pixels.width), Double(pixels.height)) }
    }
    @Test func photoIsASmallSquare() {
        #expect(profileJPEG(Data([1]), Tools(sizes: [0.86: 70_000, 0.75: 61_441, 0.6: 61_440, 0.45: 1]))?.count == 61_440)
        #expect(profileJPEG(Data([1]), Tools(sizes: [0.86: 70_000, 0.75: 70_000, 0.6: 70_000, 0.45: 70_000])) == nil)
        let wide = PixelData(width: 4, height: 2, data: (0..<8).flatMap { [UInt8](repeating: UInt8($0), count: 4) })
        #expect(centreSquare(wide).data == [1, 2, 5, 6].flatMap { [UInt8](repeating: $0, count: 4) })
    }

    // MARK: 소식 받기

    @Test func consentSwitches() async {
        let w = World(), news = w.parts.news
        w.server["consent-get"] = noConsent.replacingOccurrences(of: #""asked":false"#, with: #""asked":true"#)
        await w.signIn()
        #expect(!news.isAsking && !news.isOn(.sms) && news.note(.sms) == "")
        w.server["consent-set"] = #"{"sms":{"on":true,"at":1798500000000},"email":{"on":false,"at":null},"asked":true}"#
        await news.set(.sms, true)
        let day = AppText.numbers(.start)
        #expect(w.server.body("consent-set") == ["sms": true] && news.message == "\(day) 문자 수신 동의 · 이메일 수신 거부로 저장했어요." && news.note(.sms) == "동의 · \(day)")
        w.server.offline = true
        await news.set(.email, true)
        #expect(!news.isOn(.email) && news.message == "인터넷 연결을 확인해 주세요." && news.saving == nil)
    }
    @Test func consentSheetOnlyOnce() async {
        let w = World(), news = w.parts.news
        var busy = true
        w.parts.isBusy = { busy }
        let greeting = Task { await w.parts.account.signIn(.google) }
        await greeting.value
        await until { w.server.count("consent-get") > 0 }
        #expect(!news.isAsking)
        busy = false
        // The sheet waits 8 seconds between two looks; asked directly it opens at once.
        await news.askOnce { false }
        #expect(news.isAsking && !news.wantsSMS && !news.wantsEmail)
        w.server["consent-set"] = #"{"sms":{"on":false,"at":1798500000000},"email":{"on":false,"at":1798500000000},"asked":true}"#
        w.server.offline = true
        await news.saveSheet()
        #expect(news.isAsking && news.sheetError == "인터넷 연결을 확인해 주세요.")
        w.server.offline = false
        await news.saveSheet()
        #expect(!news.isAsking && w.server.body("consent-set") == ["sms": false, "email": false] && w.talk.said.last!.contains("문자 수신 거부 · 이메일 수신 거부"))
        await news.askOnce { false }
        #expect(!news.isAsking)
        w.parts.greeting?.cancel()
    }
    @Test func skippingSendsNothing() async {
        let w = World()
        await w.signIn()
        #expect(w.parts.news.isAsking)
        w.parts.news.skipSheet()
        await w.parts.news.askOnce { false }
        #expect(!w.parts.news.isAsking && w.server.count("consent-set") == 0)
    }

    // MARK: Moments and invites

    @Test func momentsHistoryAndPages() async {
        let w = World(), moments = w.parts.moments
        let row = { (id: String, kind: String, amount: Int, memo: String, bucket: String) in
            #"{"id":"\#(id)","kind":"\#(kind)","bucket":"\#(bucket)","amount":\#(amount),"balanceAfter":1234,"ref":null,"test":true,"memo":"\#(memo)","at":1798500000000}"#
        }
        w.server["wallet-get"] = wallet(1234, [row("1", "adjust", 5, "invite", "balance"), row("2", "purchase", -1, "눈꽃", "balance"), row("3", "sale", 1, "눈꽃", "earned")].joined(separator: ","), next: "99")
        await w.signIn()
        let day = AppText.numbers(.start)
        #expect(moments.balanceText == "1,234 Moments" && moments.earnedText == "2 Moments" && moments.isTest && moments.hasMore)
        #expect(moments.lines.map(\.title) == ["친구 초대", "프레임 구매", "판매 수익"] && moments.lines.map(\.amount) == ["+5", "-1", "+1"])
        #expect(moments.lines[0].note == day && moments.lines[1].note == day + " · 눈꽃" && moments.lines[1].balance == "잔액 1,234" && moments.lines[2].isEarning && !moments.lines[1].isIncome)
        w.server.offline = true
        await moments.loadMore()
        #expect(moments.moreError == "인터넷 연결을 확인해 주세요." && moments.lines.count == 3)
        w.server.offline = false
        w.server["wallet-get"] = wallet(1234, [row("3", "sale", 1, "눈꽃", "earned"), row("4", "topup", 10, "x", "balance")].joined(separator: ","))
        await moments.loadMore()
        #expect(moments.lines.map(\.id) == ["1", "2", "3", "4"] && moments.lines[3].note == day && !moments.hasMore && w.server.body("wallet-get")!["before"] as? Int == 99)
    }
    @Test func birthdayIsGreetedOnce() async {
        let w = World()
        w.server["birthday-check"] = #"{"birthday":{"credits":5,"granted":{"year":2026,"credits":5,"at":1,"seen":false},"justGranted":true}}"#
        await w.signIn()
        #expect(w.talk.said.filter { $0 == "생일 축하해요. 5 Moments를 선물로 드렸어요" }.count == 1 && w.server.body("birthday-check") == ["seen": 2026])
        await w.parts.moments.checkBirthday()
        #expect(w.talk.said.filter { $0.hasPrefix("생일") }.count == 1)
    }
    @Test func inviteLink() async {
        let w = World(), invites = w.parts.invites
        await w.signIn()
        w.server["invite-get"] = #"{"enabled":true,"max":5,"perInvite":5,"code":"ABCD2345","invited":2,"earned":10}"#
        await invites.load()
        #expect(invites.progress == "2/5명 초대함" && invites.received == "받은 10 Moments" && invites.link != nil && invites.explanation.contains("5 Moments"))
        invites.copyLink()
        #expect(w.system.copied == ["https://shrlak.github.io/momentcut/?invite=ABCD2345"] && invites.message == "링크를 복사했어요.")
        w.system.copies = false
        invites.copyLink()
        #expect(invites.message == "복사하지 못했어요. 링크를 길게 눌러 복사해 주세요.")
        w.server["invite-get"] = #"{"enabled":true,"max":5,"perInvite":5,"code":"ABCD2345","invited":5,"earned":25}"#
        await invites.load()
        #expect(invites.isFull && invites.link == nil)
        w.server["invite-get"] = #"{"enabled":false,"max":5,"perInvite":5,"code":null,"invited":0,"earned":0}"#
        await invites.load()
        #expect(invites.isOff && invites.link == nil)
    }
    @Test func friendsCode() async {
        let w = World(), invites = w.parts.invites
        #expect(await invites.accept("https://example.com") == false && invites.message == "초대 링크를 확인해 주세요.")
        await w.signIn()
        for (status, code, text) in [(409, "self_invite", "내 초대 링크예요. 친구에게 보내 주세요."), (409, "already_claimed", "초대 선물은 이미 받았어요."), (404, "invalid_invite", "초대 링크를 확인해 주세요.")] {
            w.server.fail("invite-claim", status, code)
            await invites.accept("ABCD2345")
            #expect(invites.message == text && !invites.isWaiting)
        }
        w.server.fail("invite-claim", 409, "not_new")
        await invites.accept("ABCD2345")
        #expect(w.talk.said.last == "초대 선물은 새로 가입한 계정에만 드려요.")
        w.server.fail("invite-claim", 409, "invite_full")
        await invites.accept("ABCD2345")
        #expect(w.talk.said.last == "이 초대 링크는 이미 다 썼어요.")
        w.server.offline = true
        await invites.accept("ABCD2345")
        #expect(invites.isWaiting)
    }

    // MARK: Plans

    @Test func paywallAnswersTheFunction() async {
        let w = World(), offers = w.parts.offers, plans = w.parts.plans
        await offers.load()
        async let open = plans.require(.duo)
        await until { plans.asking != nil }
        #expect(offers.lead == "‘친구와 같이 찍기’은(는) 프로 월 구독으로 쓸 수 있어요" && offers.offers.map(\.status) == [.tooSmall, .tooSmall, .available])
        #expect(offers.offers[0].note == "‘친구와 같이 찍기’ 없음" && offers.offers[2].isSuggested && offers.offers[2].price == "월 ₩15,000" && offers.offers[1].isRecommended)
        #expect(offers.features.filter(\.wanted).map(\.feature) == [.duo] && offers.legal.contains("Apple ID"))
        await offers.buy(.pro)
        #expect(await open)
        #expect(plans.asking == nil && plans.plan == .pro && !plans.showsWatermark && w.shop.finished.count == 1 && w.talk.said.last == "구독이 시작됐어요")
        #expect(offers.offers.map(\.status) == [.included, .included, .current] && offers.currentName == "프로 월 구독" && offers.status.hasPrefix("프로 월 구독 이용 중 · ") && offers.status.hasSuffix("에 갱신"))
        #expect(offers.canManage)
        await offers.manage()
        #expect(w.shop.managed == 1)
        // Open at once from now on.
        #expect(await plans.require(.album))
    }
    @Test func purchaseThatDoesNotHappen() async {
        let w = World(), offers = w.parts.offers, plans = w.parts.plans
        await offers.buy(.basic)
        #expect(offers.message == "이 상품은 아직 준비 중이에요.")
        await offers.load()
        async let open = plans.require(.nomark)
        await until { plans.asking != nil }
        w.shop.onPurchase = { _ in .cancelled }
        await offers.buy(.basic)
        #expect(offers.message == "" && offers.work == nil && plans.asking != nil)
        w.shop.onPurchase = { _ in throw APIError("server") }
        await offers.buy(.basic)
        #expect(offers.message == "결제를 마치지 못했어요. 잠시 뒤 다시 시도해 주세요.")
        w.shop.onPurchase = { _ in .pending }
        await offers.buy(.basic)
        #expect(offers.isWaitingForApproval && offers.message == "승인을 기다리고 있어요. 승인되면 바로 열려요.")
        offers.close()
        #expect(await open == false)
        // The parent says yes later.
        await plans.take(StoreTransaction(id: "9", productID: "basic_monthly", purchasedAt: .start, expiresAt: .start + 86_400, renews: true))
        #expect(plans.isOpen(.nomark) && w.shop.finished == ["9"])
        w.clock.now += 86_401
        #expect(!plans.isOpen(.nomark) && plans.showsWatermark)
    }
    @Test func storeWithoutProductsOrNetwork() async {
        let w = World(), offers = w.parts.offers
        #expect(offers.offers[0].price == nil)
        w.shop.productsError = APIError("network")
        await offers.load()
        #expect(offers.prices == .failed("상품 정보를 불러오지 못했어요. 인터넷 연결을 확인해 주세요."))
        w.shop.productsError = nil; w.shop.prices = [:]
        await offers.load()
        #expect(offers.prices == .failed("결제는 준비 중이에요.") && offers.offers[0].price == "준비 중" && offers.offers[0].status == .notForSale)
    }
    @Test func passRunsSevenDaysAndFramesNeedPlaces() async {
        let w = World(), offers = w.parts.offers, plans = w.parts.plans
        await offers.load()
        w.shop.onPurchase = { .bought(StoreTransaction(id: $0, productID: $0, purchasedAt: .start)) }
        await offers.buy(.eventPass)
        #expect(w.talk.said.last == "이용권이 열렸어요" && plans.plan == .event && !plans.isOpen(.duo) && offers.status.hasSuffix("까지"))
        w.clock.now += 7 * 86_400
        #expect(plans.plan == .free)
        var used = 0
        plans.usedFramePlaces = { used }
        async let place = plans.requireFramePlace()
        await until { plans.asking == .frame }
        #expect(offers.isFrameSale && offers.title == "내 프레임 만들기" && offers.lead.contains("₩4,900") && offers.status == "구매한 프레임 0개 · 남은 자리 0개" && offers.offers.map(\.id) == [.frame])
        await offers.buy(.frame)
        #expect(await place)
        #expect(plans.framesLeft == 1 && plans.framePrice == "₩4,900")
        used = 1
        #expect(plans.framesLeft == 0 && offers.framesLeftText == "저장할 수 있는 새 프레임 0개")
    }
    @Test func restores() async {
        let w = World(), offers = w.parts.offers
        await offers.restore()
        #expect(offers.message == "복원할 구매 내역이 없어요.")
        w.shop.onSync = { throw CancellationError() }
        await offers.restore()
        #expect(offers.message == "" && offers.work == nil)
        w.shop.onSync = { [StoreTransaction(id: "f", productID: "custom_frame", purchasedAt: .start)] }
        await offers.restore()
        #expect(offers.message == "구매를 복원했어요." && w.parts.plans.framesBought == 1)
    }
    @Test func accountPlansNeedTheLogin() async {
        let w = World(), plans = w.parts.plans
        w.server["entitlements"] = #"{"tiers":{"pro":\#(Int((Date.start.timeIntervalSince1970 + 86_400) * 1000))},"frames":1,"subscription":null,"portal":false}"#
        w.server["promo-status"] = #"{"signedIn":true,"lifetimePro":true}"#
        await plans.refresh(force: true)
        #expect(plans.plan == .free && w.server.count("entitlements") == 0)
        await w.signIn()
        #expect(plans.plan == .pro && w.parts.offers.currentName == "프로 평생 이용" && w.parts.offers.currentNote == "끝나는 날이 없어요." && plans.framesBought == 1)
        // Offline the kept answer counts, and coming to the front asks at most every 30 seconds.
        w.server.offline = true
        await plans.refresh(force: true)
        #expect(plans.plan == .pro)
        let asked = w.server.count("entitlements")
        await w.parts.returned()
        #expect(w.server.count("entitlements") == asked)
        w.server.offline = false
        await w.parts.account.signOut()
        await w.parts.greeting?.value
        #expect(plans.plan == .free)
    }
    private var pro: String { #"{"tiers":{"pro":\#(Int((Date.start.timeIntervalSince1970 + 86_400) * 1000))},"frames":0,"subscription":null,"portal":false}"# }
    @Test func theKeptPlanCountsFromTheFirstMoment() async {
        let w = World()
        w.server["entitlements"] = pro
        await w.signIn()
        #expect(w.parts.plans.plan == .pro)
        let again = World(store: w.store)
        again.server.offline = true
        #expect(again.parts.plans.plan == .pro && !again.parts.plans.showsWatermark)
        await again.parts.account.sync()
        await again.parts.account.signOut()
        await again.parts.greeting?.value
        #expect(again.parts.plans.plan == .free && World(store: w.store).parts.plans.plan == .free)
    }
    /// The plan was bought on the website; the app is opened and the person taps a paid function before the server has answered.
    @Test func nobodyWhoPaidSeesThePaywallWhileTheAppStarts() async {
        let w = World()
        await w.signIn()
        let again = World(store: w.store), plans = again.parts.plans
        again.server["entitlements"] = pro
        again.server.hold("entitlements")
        plans.patience = .seconds(600)
        #expect(plans.plan == .free)
        // Even before the app has begun to ask the server.
        let answer = Task { await plans.require(.duo) }
        try? await Task.sleep(for: .milliseconds(50))
        #expect(plans.asking == nil && again.server.count("entitlements") == 0)
        let first = Task { await plans.refresh() }
        await until { again.server.count("entitlements") == 1 }
        // Another reading in between changes nothing.
        await plans.refresh()
        try? await Task.sleep(for: .milliseconds(50))
        #expect(plans.asking == nil)
        again.server.release("entitlements")
        #expect(await answer.value && plans.asking == nil)
        await first.value
    }
    /// Slower than anyone waits: the question comes, and goes by itself when the plan is there after all.
    @Test func aPlanThatComesLateClosesThePaywall() async {
        let w = World()
        await w.signIn()
        let again = World(store: w.store), plans = again.parts.plans
        again.server["entitlements"] = pro
        again.server.hold("entitlements")
        plans.patience = .zero
        async let first: Void = plans.refresh()
        async let answer = plans.require(.duo)
        await until { plans.asking != nil }
        #expect(plans.asking == .feature(.duo))
        again.server.release("entitlements")
        #expect(await answer && plans.asking == nil)
        await first
    }
    @Test func websiteSubscriptionIsManagedOnTheWebsite() async {
        let w = World(), offers = w.parts.offers, end = Int((Date.start.timeIntervalSince1970 + 86_400) * 1000)
        w.server["entitlements"] = #"{"tiers":{"basic":\#(end)},"frames":0,"subscription":{"productId":"basic_monthly","active":true,"until":\#(end),"renews":false},"portal":true}"#
        await offers.load()
        await w.signIn()
        #expect(offers.offers.map(\.status) == [.current, .available, .otherSubscription] && offers.currentNote.hasSuffix("까지 쓸 수 있어요.") && offers.canManage)
        await offers.manage()
        #expect(w.shop.managed == 0 && w.talk.asked.last?.title == "웹사이트에서 시작한 구독이에요")
    }
    /// Half of each list is free, rounded up, as in js/billing.js.
    @Test func lockedFramesAndPlans() {
        let plans = World().parts.plans
        #expect((0..<5).map { plans.isLocked(.frames, index: $0, of: 5) } == [false, false, false, true, true])
        #expect((0..<4).map { plans.isLocked(.stickers, index: $0, of: 4) } == [false, false, true, true])
        #expect(Feature.allCases.map(\.plan) == [.basic, .basic, .basic, .event, .event, .event, .pro, .pro, .pro, .pro])
        #expect(Plan.allCases.map(\.devices) == [1, 1, 3, 5])
        #expect(World().parts.offers.table.count == 13)
    }

    // MARK: 설정

    private final class Shelf { var photos = 128, frames = 2, bought = ["눈꽃"], fails = false }
    private func settings(_ w: World, _ shelf: Shelf, canVibrate: Bool = true) -> SettingsModel {
        struct Broken: Error {}
        return SettingsModel(preferences: Preferences(store: w.store, deviceLanguages: ["ko-KR"]), account: w.parts,
                             storage: LocalStorage(photoCount: { shelf.photos }, bytes: { shelf.photos * 1_000_000 }, frameCount: { shelf.frames }, boughtFrames: { shelf.bought },
                                                   clearGallery: { if shelf.fails { throw Broken() }; shelf.photos = 0 }, clearFrames: { shelf.frames = 0; shelf.bought = [] }),
                             system: w.system, announcer: w.talk, version: "1.0.0 (1)", canVibrate: canVibrate)
    }
    @Test func settingsRows() {
        let w = World(), model = settings(w, Shelf())
        #expect(SettingsPage.allCases.map(\.title) == ["계정", "요금제", "촬영", "사진과 저장", "소리와 진동", "언어", "저장 공간", "정보"])
        #expect(SettingsPage.allCases.map(model.value) == ["", "무료", "5초", "PNG", "", "한국어", "128장", "1.0.0 (1)"])
        model.preferences.values.timer = 0; model.preferences.values.saveFormat = .jpg
        #expect(model.value(.shooting) == "수동" && model.value(.saving) == "JPG")
        #expect(model.switches(.sound) == [.countdownSound, .music, .haptics] && settings(w, Shelf(), canVibrate: false).switches(.sound) == [.countdownSound, .music])
        #expect(OptionSwitch.allCases.filter(model.isOn) == [.mirror, .motion, .countdownSound, .music, .haptics])
        for option in OptionSwitch.allCases { let was = model.isOn(option); model.set(option, !was); #expect(model.isOn(option) == !was) }
        model.preferences.language = .en
        #expect(SettingsPage.language.title == "Language")
        model.preferences.language = .ko
    }
    @Test func clearsWithTheNumberInTheQuestion() async {
        let w = World(), shelf = Shelf(), model = settings(w, shelf)
        #expect(model.usedSpace == "128MB")
        w.talk.answer = false
        await model.clearGallery()
        #expect(shelf.photos == 128 && w.talk.asked.last!.title == "갤러리 사진 128장을 모두 지울까요?" && w.talk.asked.last!.destructive)
        w.talk.answer = true; shelf.fails = true
        await model.clearGallery()
        #expect(w.talk.said.last == "지우지 못했어요. 잠시 뒤 다시 해 주세요." && model.photoCount == 128)
        shelf.fails = false
        await model.clearGallery()
        #expect(w.talk.said.last == "갤러리를 비웠어요" && model.photoCount == 0 && model.usedSpace == "0KB")
        let questions = w.talk.asked.count
        await model.clearGallery()
        #expect(w.talk.asked.count == questions)
        await model.clearFrames()
        #expect(w.talk.asked.last!.title == "저장한 프레임 2개를 지울까요?" && w.talk.asked.last!.message.contains("눈꽃") && model.frameCount == 0 && w.talk.said.last == "저장한 프레임을 지웠어요")
    }
    @Test func sizesAndLinks() {
        #expect([0, 1, 1_499, 999_499, 1_600_000, 1_250_000_000].map(AppText.size) == ["0KB", "1KB", "1KB", "999KB", "2MB", "1.3GB"])
        let w = World(), model = settings(w, Shelf())
        SettingsModel.InfoLink.allCases.forEach(model.open)
        #expect(w.system.opened.map(\.lastPathComponent) == ["support.html", "about.html", "privacy.html", "terms.html"] && w.system.settingsOpened == 1)
    }
    @Test func startFollowsTheStore() async {
        let w = World()
        let run = Task { await w.parts.start() }
        w.shop.deliver(StoreTransaction(id: "7", productID: "pro_monthly", purchasedAt: .start, expiresAt: .start + 86_400))
        await until { w.parts.plans.plan == .pro && w.shop.finished == ["7"] }
        #expect(w.parts.plans.plan == .pro)
        await w.signIn()
        run.cancel()
        #expect(w.parts.account.isSignedIn)
    }
}
