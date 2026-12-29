import Foundation
import MomentServices
import Observation

/// Knows what is open now. Every part of the app asks here; the paywall sheet is shown while `asking` is not nil.
///
/// Purchases of this device's Apple ID open their plan on this device with or without a login. Plans of the account (website, other devices, promo code) are added while it is signed in.
@MainActor @Observable public final class Plans: PlanGate {
    /// Why the paywall is open.
    public enum Wish: Equatable, Sendable { case plans, feature(Feature), frame }

    public private(set) var state = PlanState()
    public private(set) var asking: Wish?
    /// How many saved frames use a bought place. The frame area keeps that list (its key is the website's `momentcut:frames:paid:v1`); the app connects it here.
    @ObservationIgnored public var usedFramePlaces: () -> Int = { 0 }

    @ObservationIgnored let service: BillingService
    @ObservationIgnored let store: any StoreDevice
    @ObservationIgnored private let session: AuthSession
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored private var user: User?
    @ObservationIgnored private var lastLoad: Date?
    /// The server has answered once since the start (or could not be reached). Until then a plan from another device is not known.
    @ObservationIgnored public private(set) var isKnown = false
    /// How long a paid function waits for that answer.
    @ObservationIgnored var patience: Duration = .seconds(3)
    @ObservationIgnored private var waiting: CheckedContinuation<Void, Never>?

    public init(service: BillingService, store: any StoreDevice, session: AuthSession, now: @escaping () -> Date = { Date() }) {
        self.service = service; self.store = store; self.session = session; self.now = now
        // The plans the server named last, so that a paid plan also counts in the first moments and without internet.
        user = session.savedUser
        rebuild()
    }

    /// Listens to the App Store. Runs until the task ends; call it once, right at the start of the app.
    public func start() async {
        for await one in store.updates() { await take(one) }
    }
    /// Stores a purchase first, then tells the App Store that it arrived.
    func take(_ one: StoreTransaction) async {
        service.keep(one)
        rebuild()
        await store.finish(one.id)
        if let user = await session.user { await service.report([one], for: user) }
    }
    private func rebuild() { state = PlanState(store: service.purchases, account: service.keptPlans(uid: user?.id)) }

    /// Reads both sources again. Call it at the start and when the app comes to the front (then at most every 30 seconds), and with `force` after a change.
    public func refresh(force: Bool = false) async {
        if !force, let lastLoad, now().timeIntervalSince(lastLoad) < 30 { return }
        lastLoad = now()
        let listed = await store.transactions()
        service.keep(listed: listed)
        // A purchase belongs to an account from the start, so one is made here silently. Offline this happens later.
        _ = try? await session.token()
        user = await session.user
        rebuild()
        if let user, !user.isAnonymous, (try? await service.loadPlans(uid: user.id)) != nil { rebuild() }
        if !isKnown {
            isKnown = true
            // Someone was faster than the server, and the plan is there after all.
            if asking != nil, asking != .plans, isFulfilled { close() }
        }
        if let user { await service.report(listed, for: user) }
    }
    /// 구매 복원: asks the App Store for all purchases of this Apple ID and gives them to the account that is signed in.
    func restore() async throws {
        try await store.sync()
        await refresh(force: true)
        if let user { await service.report(await store.transactions(), for: user, moving: true) }
    }

    // MARK: Questions

    public var plan: Plan { state.plan(at: now()) }
    /// Anything paid runs, the old 플러스 included.
    public var isActive: Bool { plan != .free || state.hasPlus(at: now()) }
    public func isOpen(_ feature: Feature) -> Bool { plan >= feature.plan || feature.inPlus && state.hasPlus(at: now()) }
    /// "Moment Cut" is drawn on photos and videos.
    public var showsWatermark: Bool { AppConfig.freeWatermark && !isOpen(.nomark) }
    /// Frames and stickers: the first half of each edition's list (rounded up) is free. `index` and `count` belong to the list without plain colour frames.
    /// Plain frames and the start frame of an edition are always free; the frame area leaves them out before it asks.
    public func isLocked(_ feature: Feature, index: Int, of count: Int) -> Bool { !isOpen(feature) && index >= Int((Double(count) * AppConfig.freeShare).rounded(.up)) }

    public func require(_ feature: Feature) async -> Bool {
        if isOpen(feature) { return true }
        await started()
        if isOpen(feature) { return true }
        await show(.feature(feature))
        return isOpen(feature)
    }
    /// Nobody who has paid sees the paywall because the app has just been opened. Without internet the question comes after three seconds.
    private func started() async {
        let latest = ContinuousClock.now + patience
        while !isKnown, user != nil || lastLoad != nil, ContinuousClock.now < latest { try? await Task.sleep(for: .milliseconds(30)) }
    }
    /// Opens the plans without a certain wish.
    public func showPlans() async { await show(.plans) }
    private func show(_ wish: Wish) async {
        close()
        asking = wish
        await withCheckedContinuation { waiting = $0 }
    }
    /// Closes the paywall. The function that asked goes on if its feature is open now.
    public func close() {
        asking = nil
        waiting?.resume()
        waiting = nil
    }
    /// The wish of the open paywall is fulfilled.
    var isFulfilled: Bool {
        switch asking { case .feature(let feature): isOpen(feature); case .frame: framesLeft > 0; case .plans: isActive; case nil: false }
    }

    // MARK: Own frames, one place each

    public var framesBought: Int { state.frames }
    public var framesLeft: Int { max(0, state.frames - usedFramePlaces()) }
    /// The App Store's price of one place, for texts outside the paywall; nil until it answered.
    public internal(set) var framePrice: String?
    /// Before a new own frame is saved: true when a place is free, else offers one. Changing a saved frame, imported and market frames never need one.
    public func requireFramePlace() async -> Bool {
        if framesLeft > 0 { return true }
        await started()
        if framesLeft > 0 { return true }
        await show(.frame)
        return framesLeft > 0
    }
}
