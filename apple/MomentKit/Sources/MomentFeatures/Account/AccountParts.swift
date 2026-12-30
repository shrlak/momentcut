import Foundation
import MomentServices
import Observation

/// Everything around the account, made once by the app: 설정 › 계정 and 요금제, the login sheet and the paywall read their models from here.
@MainActor @Observable public final class AccountParts {
    public let account: AccountModel
    public let profile: ProfileModel
    public let news: NewsModel
    public let moments: MomentsModel
    public let invites: InviteModel
    public let plans: Plans
    /// The page 요금제 and the paywall
    public let offers: PlansModel

    /// Set by the app: true while shooting, in 행사 모드 or on a guest's screen. Then nobody is asked anything.
    @ObservationIgnored public var isBusy: () -> Bool = { false }
    /// Set by the app: the person changed (nil after 로그아웃); at the start it is called only when someone is signed in. The gallery shows this account's photos from now on.
    @ObservationIgnored public var onPersonChange: (User?) -> Void = { _ in }
    @ObservationIgnored private(set) var greeting: Task<Void, Never>?

    public init(api: APIClient, store: any KeyValueStore, secrets: any SecretStore, appStore: any StoreDevice, loginPage: any LoginDevice, system: any SystemDevice, images: any ImageTools, announcer: any Announcer,
                language: AppLanguage, platform: String = "ios", closeDelay: Duration = .milliseconds(700), now: @escaping @Sendable () -> Date = { Date() }) {
        let service = AccountService(api: api, store: store, secrets: secrets, now: now)
        account = AccountModel(service: service, loginPage: loginPage, system: system, announcer: announcer)
        profile = ProfileModel(service: service, images: images, system: system, announcer: announcer, home: PhoneNumber.homeCountry(language: language), now: now)
        news = NewsModel(service: service, announcer: announcer)
        moments = MomentsModel(wallet: WalletService(api: api), account: service, announcer: announcer)
        invites = InviteModel(service: InviteService(api: api, store: store, now: now), system: system, announcer: announcer)
        plans = Plans(service: BillingService(api: api, store: store, platform: platform), store: appStore, session: api.session, now: now)
        offers = PlansModel(plans: plans, system: system, announcer: announcer, closeDelay: closeDelay)

        account.wealth = { [moments] in moments.state.value.map { ($0.balance, $0.earned) } }
        account.hasWebsiteSubscription = { [plans] in plans.state.websiteRenews }
        account.onChange = { [weak self] user in self?.change(to: user) }
        invites.onReceived = { [moments] in await moments.load() }
    }

    /// Follows logins and purchases. Runs until the task ends; call it once, right at the start of the app.
    public func start() async {
        async let logins: Void = account.start()
        async let purchases: Void = plans.start()
        async let first: Void = plans.refresh()
        _ = await (logins, purchases, first)
    }
    /// The app came to the front.
    public func returned() async { await plans.refresh() }
    /// An address that opened the app: the end of a login, or a friend's invite. false when it belongs to another part.
    public func open(_ url: URL) async -> Bool {
        if await account.open(url) { return true }
        guard URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(where: { $0.name == "invite" }) == true else { return false }
        return await invites.accept(url.absoluteString)
    }

    /// What the account card shows: the profile's name, else the login's.
    public var displayName: String { profile.state.value.flatMap { account.isSignedIn && !$0.name.isEmpty ? $0.name : nil } ?? account.name }
    /// The profile photo. Without one: `account.user?.photo` (address of the login's picture), else `initial`, else a person symbol.
    public var photo: Data? { profile.state.value?.photoData }
    public var initial: String { account.isSignedIn ? displayName.first.map { String($0).uppercased() } ?? "" : "" }
    /// "프로 월 구독 · 12 Moments"; signed out: what a login is good for.
    public var cardNote: String {
        guard account.isSignedIn else { return L("갤러리와 이용권을 다른 기기에서도 써요") }
        return [offers.currentName, moments.balanceText].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    /// Reads what the card and the page 계정 show.
    public func load() async {
        async let one: Void = profile.load()
        async let two: Void = moments.load()
        _ = await (one, two)
    }

    private func change(to user: User?) {
        greeting?.cancel()
        profile.change(to: user?.id); news.change(to: user?.id); moments.change(to: user?.id); invites.change(to: user?.id)
        onPersonChange(user)
        greeting = Task { [weak self] in
            guard let self else { return }
            async let plans: Void = self.plans.refresh(force: true)
            if user != nil {
                // The invite comes first: it counts only for an account that has nothing recorded yet.
                await self.invites.claim()
                await self.moments.checkBirthday()
                await self.load()
                await self.news.askOnce { [weak self] in
                    guard let self else { return false }
                    return self.isBusy() || self.account.showsLogin || self.account.deletion != nil || self.plans.asking != nil
                }
            }
            await plans
        }
    }
}
