import Foundation
import MomentServices
import Observation

/// Login, logout and deleting the account. The login sheet is shown while `showsLogin` is true, the deletion sheet while `deletion` is not nil.
@MainActor @Observable public final class AccountModel {
    /// The steps of 계정 삭제.
    public enum Deletion: Equatable {
        /// "계정을 삭제할까요?" with the points to know first
        case warning([String])
        /// One more login with this provider, so that nobody else can delete the account
        case confirmIdentity(LoginProvider)
        /// The server cannot delete now and a website subscription would go on
        case endSubscriptionFirst
        /// `complete` is false when only the login could be deleted, not the data on the server.
        case done(complete: Bool)
    }

    /// The signed-in person; nil while the app is used without a login.
    public private(set) var user: User?
    public var isSignedIn: Bool { user != nil }
    public private(set) var showsLogin = false
    /// The first line of the login sheet: what the login is for.
    public private(set) var loginReason = ""
    /// The login that is running; its button shows progress, the other ones are off.
    public private(set) var signingIn: LoginProvider?
    public private(set) var loginError: String?
    public let providers = AppConfig.loginProviders

    public private(set) var deletion: Deletion?
    public private(set) var isDeleting = false
    public private(set) var deletionError: String?

    /// Called after every change of the person, with the new one. Set by `AccountParts`.
    @ObservationIgnored var onChange: (User?) async -> Void = { _ in }
    /// Moments that would be lost with the account, when they are known.
    @ObservationIgnored var wealth: () -> (balance: Int, earned: Int)? = { nil }
    @ObservationIgnored var hasWebsiteSubscription: () -> Bool = { false }
    /// Moves the account's photos on this device to the gallery without an account (a promise of the deletion sheet).
    @ObservationIgnored public var keepPhotos: (_ uid: String) async -> Void = { _ in }

    @ObservationIgnored private let service: AccountService
    @ObservationIgnored private let loginPage: any LoginDevice
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private var waiting: [CheckedContinuation<Bool, Never>] = []
    /// The account `onChange` was last called with.
    @ObservationIgnored private var told: String?

    public init(service: AccountService, loginPage: any LoginDevice, system: any SystemDevice, announcer: any Announcer) {
        self.service = service; self.loginPage = loginPage; self.system = system; self.announcer = announcer
        // From the first moment, so that nobody who is signed in is asked to log in while the app still starts.
        user = service.api.session.savedUser.flatMap { $0.isAnonymous ? nil : $0 }
    }

    /// Reads who is signed in and follows every later change. Runs until the task ends; call it once from the app.
    public func start() async {
        for await _ in await service.api.session.users() { await sync() }
    }
    func sync() async {
        let now = await service.api.session.user
        let real = now.flatMap { $0.isAnonymous ? nil : $0 }
        user = real
        guard real?.id != told else { return }
        told = real?.id
        await onChange(real)
    }

    /// The login name: name, else the part of the e-mail before @, else "내 계정".
    public var name: String {
        guard let user else { return L("로그인") }
        let name = user.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { return String(name.prefix(40)) }
        let mail = user.email.split(separator: "@")
        // Apple's hidden addresses are random letters, not a name.
        if mail.count == 2, mail[1].lowercased() != "privaterelay.appleid.com" { return String(mail[0].prefix(40)) }
        return L("내 계정")
    }
    /// "Google로 로그인했어요"
    public var signedInText: String { user?.provider.map { L("{0}로 로그인했어요", Self.name($0)) } ?? L("로그인했어요") }
    public static func name(_ provider: LoginProvider) -> String { switch provider { case .google: "Google"; case .kakao: L("카카오"); case .apple: "Apple" } }
    public static func buttonText(_ provider: LoginProvider) -> String {
        switch provider { case .google: L("Google 계정으로 로그인"); case .kakao: L("카카오 로그인"); case .apple: L("Apple로 로그인") }
    }

    // MARK: Login

    public func openLogin(reason: String? = nil) {
        loginReason = reason ?? L("로그인하면 구독과 이용권을 다른 기기에서도 쓸 수 있어요.")
        loginError = nil; showsLogin = true
    }
    /// Closing does not stop a login that is already running.
    public func closeLogin() { endLogin(user != nil) }
    private func endLogin(_ ok: Bool) {
        showsLogin = false
        let all = waiting; waiting = []
        all.forEach { $0.resume(returning: ok) }
    }
    /// For functions that need an account: true at once when signed in, else shows the login sheet and answers when it closes.
    public func requireLogin(reason: String? = nil) async -> Bool {
        if user != nil { return true }
        openLogin(reason: reason)
        return await withCheckedContinuation { waiting.append($0) }
    }

    public func signIn(_ provider: LoginProvider) async {
        guard signingIn == nil else { return }
        signingIn = provider; loginError = nil
        defer { signingIn = nil }
        do {
            let back = try await loginPage.login(at: service.startLogin(provider), callbackScheme: AppConfig.callbackScheme)
            await finish(back)
        } catch {
            service.forgetLogin()
            // Closed by the person: the buttons simply come back.
            if !(error is CancellationError) { loginError = Self.loginText(error) }
        }
    }
    /// For addresses that open the app (`onOpenURL`), also after a cold start. false when the address is not a login.
    public func open(_ url: URL) async -> Bool {
        guard AccountService.loginReturn(url) != nil else { return false }
        await finish(url)
        return true
    }
    private func finish(_ url: URL) async {
        do {
            switch AccountService.loginReturn(url) {
            case .ticket(let ticket):
                guard try await service.finishLogin(ticket: ticket) != nil else { return }
                await sync()
                endLogin(true)
                announcer.say(L("{0}님, 로그인했어요", name))
            case .failed(let word): service.forgetLogin(); throw APIError(word)
            case nil: throw APIError("bad_request")
            }
        } catch {
            if !showsLogin { openLogin() }
            loginError = Self.loginText(error)
        }
    }
    static func loginText(_ error: any Error) -> String {
        let error = error as? APIError
        switch error?.code {
        case "provider_disabled", "not_configured": return L("이 로그인 방법은 아직 준비 중이에요.")
        case "cancelled": return L("로그인을 취소했어요.")
        case "rate_limited": return L("요청이 너무 많아요. 잠시 뒤 다시 해 주세요.")
        case "network", "timeout": return L("인터넷 연결을 확인해 주세요.")
        default:
            if error?.message.hasPrefix("EMAIL_EXISTS") == true { return L("같은 이메일로 다른 방법으로 가입한 계정이 있어요. 처음 가입한 방법으로 로그인해 주세요.") }
            return L("로그인하지 못했어요. 잠시 뒤 다시 시도해 주세요.")
        }
    }
    public func openTerms() { system.open(AppConfig.page("terms.html")) }
    public func openPrivacy() { system.open(AppConfig.page("privacy.html")) }

    /// The next server call starts a new account without a name; purchases of this Apple ID stay open on the device.
    public func signOut() async {
        await service.api.session.signOut()
        await sync()
        announcer.say(L("로그아웃했어요"))
    }

    // MARK: Deletion

    public func startDeletion() {
        guard user != nil else { return openLogin() }
        var points = [L("로그인 정보, 프로필과 서버에 있는 구독·이용권 기록이 모두 지워지고, 프레임 마켓에 올린 프레임은 내려가요.")]
        if let wealth = wealth(), wealth.balance > 0 || wealth.earned > 0 {
            points.append(L("남은 {0}와 판매 수익 {1}는 계정과 함께 사라지고 되돌릴 수 없어요. 결제·구매 기록은 법에 따라 이름 없이 5년 보관돼요.", momentsText(wealth.balance), momentsText(wealth.earned)))
        }
        points.append(L("App Store에서 시작한 구독은 계정을 지워도 자동으로 해지되지 않아요. 구독 관리에서 따로 해지해 주세요."))
        points.append(L("찍은 사진은 서버에 저장되지 않아서, 기기에 저장한 사진은 그대로 남아요."))
        deletionError = nil
        deletion = .warning(points)
    }
    /// Closes the deletion sheet at any step.
    public func closeDeletion() { if !isDeleting { deletion = nil; deletionError = nil } }

    /// The red button. Asks for one more login when the last one is too long ago.
    public func confirmDeletion() async {
        guard let user, !isDeleting else { return }
        guard service.signedInRecently(user.id) else { deletionError = nil; deletion = .confirmIdentity(user.provider ?? .google); return }
        await delete(user)
    }
    /// The login of the step `confirmIdentity`. When it is the same account, the deletion goes on by itself.
    public func confirmIdentity() async {
        guard let user, case .confirmIdentity(let provider) = deletion, !isDeleting else { return }
        isDeleting = true; deletionError = nil
        do {
            let back = try await loginPage.login(at: service.startLogin(provider), callbackScheme: AppConfig.callbackScheme)
            switch AccountService.loginReturn(back) {
            case .ticket(let ticket): _ = try await service.finishLogin(ticket: ticket)
            case .failed("cancelled"): throw CancellationError()
            default: throw APIError("auth")
            }
        } catch {
            service.forgetLogin()
            isDeleting = false
            deletionError = error is CancellationError ? L("확인을 취소했어요. 아무것도 지우지 않았어요.") : Self.loginText(error)
            return
        }
        isDeleting = false
        guard await service.api.session.user?.id == user.id else {
            await sync()
            deletion = nil
            announcer.say(L("다른 계정으로 로그인했어요. 아무것도 지우지 않았어요. 지우려던 계정으로 다시 해 주세요."))
            return
        }
        await delete(user)
    }
    private func delete(_ user: User) async {
        isDeleting = true; deletionError = nil
        defer { isDeleting = false }
        do {
            var complete = service.isCleaned(user.id), loginGone = false
            if !complete {
                do { loginGone = try await service.deleteData(of: user.id); complete = true } catch let error as APIError {
                    guard error.code == "not_configured" || error.status == 503 else { throw error }
                    // A subscription must never go on for an account that no longer exists.
                    if hasWebsiteSubscription() { deletion = .endSubscriptionFirst; return }
                }
            }
            if loginGone { await service.api.session.signOut() } else { try await service.deleteLogin() }
            service.forgetLogin()
            await keepPhotos(user.id)
            deletion = .done(complete: complete)
            announcer.say(L("계정을 삭제했어요"))
            await sync()
        } catch {
            switch (error as? APIError)?.code {
            case "login_too_old": deletion = .confirmIdentity(user.provider ?? .google); deletionError = L("보안을 위해 한 번 더 로그인해 주세요.")
            case "rate_limited": deletionError = L("잠시 뒤 다시 시도해 주세요.")
            default: deletionError = L("계정을 삭제하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요.")
            }
        }
    }
    /// Text of the last step.
    public static func doneText(complete: Bool) -> String {
        complete ? L("로그인 정보와 서버에 있던 프로필·구독·이용권·Moments 기록을 지웠어요. 기기에 저장한 사진은 그대로 남아요.")
            : L("로그인 계정과 이 기기의 로그인 정보를 지웠어요. 기기에 저장한 사진은 그대로 남아요.") + "\n" + L("서버에 있던 프로필·Moments·마켓 기록은 아직 자동으로 지우지 못했어요. 더는 이 계정으로 열 수 없고, 지우기를 원하면 고객지원으로 알려 주세요. 바로 정리해 드려요.")
    }
    public func openSupport() { system.open(AppConfig.page("support.html")) }
}
