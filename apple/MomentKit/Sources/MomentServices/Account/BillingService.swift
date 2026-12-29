import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// 무료 < 베이직 < 행사 < 프로: a higher plan contains the lower ones.
public enum Plan: String, Codable, CaseIterable, Comparable, Sendable {
    case free, basic, event, pro
    public static func < (a: Plan, b: Plan) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
    /// Shown only; nothing counts devices.
    public var devices: Int { switch self { case .free, .basic: 1; case .event: 3; case .pro: 5 } }
}

/// The products in App Store Connect, the same ids as on the website and the server.
public enum ProductID: String, Codable, CaseIterable, Sendable {
    case basic = "basic_monthly", eventPass = "pass_event_7d", pro = "pro_monthly", frame = "custom_frame"
    public var isSubscription: Bool { self == .basic || self == .pro }
    public var plan: Plan { switch self { case .basic: .basic; case .eventPass: .event; case .pro: .pro; case .frame: .free } }

    static let passes: [String: Plan] = ["pass_event_7d": .event, "event_pass_7d": .event, "pass_basic_7d": .basic, "pass_pro_7d": .pro]
    static let subscriptions: [String: Plan] = ["basic_monthly": .basic, "pro_monthly": .pro, "pro_yearly": .pro]
    static let oldPlus = "plus_monthly"
}

/// One purchase in the App Store, as StoreKit verified it.
public struct StoreTransaction: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    /// The same for every renewal of one subscription.
    public var originalID: String
    public var productID: String
    public var purchasedAt: Date
    /// End of the paid month (or of the grace period); nil for the pass and for frames.
    public var expiresAt: Date?
    /// Refunded or taken away by Apple.
    public var revokedAt: Date?
    /// The subscription goes on after `expiresAt`.
    public var renews: Bool
    public var quantity: Int
    /// The signed transaction (JWS), the proof for the server. Emptied once it was handed over.
    public var proof: String
    public var price: Double?
    public var currency: String?
    public init(id: String, originalID: String? = nil, productID: String, purchasedAt: Date, expiresAt: Date? = nil, revokedAt: Date? = nil, renews: Bool = false,
                quantity: Int = 1, proof: String = "", price: Double? = nil, currency: String? = nil) {
        self.id = id; self.originalID = originalID ?? id; self.productID = productID; self.purchasedAt = purchasedAt; self.expiresAt = expiresAt; self.revokedAt = revokedAt
        self.renews = renews; self.quantity = quantity; self.proof = proof; self.price = price; self.currency = currency
    }
}

/// What the account has on the server: bought on the website, in the app on another device, or opened by a promo code.
public struct AccountPlans: Codable, Equatable, Sendable {
    public struct Subscription: Codable, Equatable, Sendable {
        public var productId: String
        public var active, renews: Bool
        public var until: Double
    }
    public struct Answer: Codable, Equatable, Sendable {
        /// End time for each plan in milliseconds, 0 = not running
        public var tiers: [String: Double]
        /// Own-frame places bought on the website
        public var frames: Int
        /// Website subscription only
        public var subscription: Subscription?
        /// The website can show the payment pages (Stripe)
        public var portal: Bool
        public init(tiers: [String: Double] = [:], frames: Int = 0, subscription: Subscription? = nil, portal: Bool = false) { self.tiers = tiers; self.frames = frames; self.subscription = subscription; self.portal = portal }
    }
    public var uid: String
    public var answer: Answer
    /// 프로 without an end, opened by a promo code on the website
    public var lifetime: Bool
}

/// Everything that is open now, from both sources. End times are compared with the clock at every question, because a plan can end while the app is open.
public struct PlanState: Equatable, Sendable {
    public struct Subscription: Equatable, Sendable { public var plan: Plan; public var until: Date; public var renews: Bool; public var onWebsite: Bool }
    public var ends: [Plan: Date] = [:]
    /// The old 플러스 subscription, no longer sold
    public var plusEnd: Date?
    public var lifetime = false
    public var subscriptions: [Subscription] = []
    /// Bought places for own frames
    public var frames = 0
    /// A website subscription, of whatever plan, goes on charging until it is cancelled there.
    public var websiteRenews = false
    /// The website has payment pages for this account.
    public var websitePayments = false
    public init() {}

    /// Joins the store account of this device and the server's answer; for each plan the later end counts.
    public init(store: [StoreTransaction], account: AccountPlans?) {
        func extend(_ plan: Plan, _ end: Date) { ends[plan] = max(ends[plan] ?? end, end) }
        for one in store where one.revokedAt == nil {
            if one.productID == ProductID.frame.rawValue { frames += one.quantity }
            // The store knows no end for the pass, so it is counted here and an entitlement without an end is never trusted.
            else if let plan = ProductID.passes[one.productID] { extend(plan, one.purchasedAt.addingTimeInterval(Double(AppConfig.passDays) * 86_400)) }
            else if let end = one.expiresAt {
                if one.productID == ProductID.oldPlus { plusEnd = max(plusEnd ?? end, end) }
                if let plan = ProductID.subscriptions[one.productID] { extend(plan, end); subscriptions.append(.init(plan: plan, until: end, renews: one.renews, onWebsite: false)) }
            }
        }
        guard let account else { return }
        lifetime = account.lifetime
        frames += account.answer.frames
        websiteRenews = account.answer.subscription.map { $0.active && $0.renews } ?? false
        websitePayments = account.answer.portal || account.answer.subscription != nil
        for (word, end) in account.answer.tiers where end > 0 {
            let date = Date(millis: Millis(end))
            if word == "plus" { plusEnd = max(plusEnd ?? date, date) } else if let plan = Plan(rawValue: word), !(lifetime && plan == .pro) { extend(plan, date) }
        }
        if let web = account.answer.subscription, web.active, let plan = ProductID.subscriptions[web.productId] {
            subscriptions.append(.init(plan: plan, until: Date(millis: Millis(web.until)), renews: web.renews, onWebsite: true))
        }
    }

    public func plan(at now: Date) -> Plan { lifetime ? .pro : ends.filter { $0.value > now }.keys.max() ?? .free }
    public func hasPlus(at now: Date) -> Bool { plusEnd.map { $0 > now } ?? false }
    /// The subscription behind the current plan, when that plan is one (the one that runs longest).
    public func subscription(at now: Date) -> Subscription? {
        let plan = plan(at: now)
        return lifetime ? nil : subscriptions.filter { $0.plan == plan && $0.until > now }.max { $0.until < $1.until }
    }
    /// A running subscription that was bought on the website; it can only be changed there.
    public func websiteSubscription(at now: Date) -> Subscription? { subscriptions.first { $0.onWebsite && $0.until > now } }
    public func storeSubscription(at now: Date) -> Subscription? { subscriptions.first { !$0.onWebsite && $0.until > now } }
}

/// Plans and purchases: asks the server, keeps the last answers for offline use, and tells the server about App Store purchases.
public final class BillingService: @unchecked Sendable {
    private struct Report: Codable { var uid: String; var anonymous: Bool }
    private static let plansKey = "momentcut:plans", storeKey = "momentcut:store", reportsKey = "momentcut:store-reports"
    /// RevenueCat's public app key ("appl_…"). Empty until the owner has made the app there; purchases work without it, but only on devices with the same Apple ID.
    public static let revenueCatKey = ""
    private let api: APIClient
    private let store: any KeyValueStore
    private let key: String
    private let platform: String
    private let lock = NSLock()
    private var refused: Set<String> = []

    /// `platform`: "ios" or "macos"
    public init(api: APIClient, store: any KeyValueStore, platform: String = "ios", revenueCatKey: String = BillingService.revenueCatKey) {
        self.api = api; self.store = store; self.platform = platform; key = revenueCatKey
    }

    // MARK: The account's plans

    /// The last answer for this account. Without a network a paid plan goes on until its stored end.
    public func keptPlans(uid: String?) -> AccountPlans? { store.value(AccountPlans.self, Self.plansKey).flatMap { $0.uid == uid ? $0 : nil } }

    public func loadPlans(uid: String) async throws -> AccountPlans {
        struct Status: Decodable { var lifetimePro: Bool }
        let answer: AccountPlans.Answer = try await api.call("entitlements")
        // A lifetime plan comes from the server as "now + 1 day"; only this second call says that it has no end.
        let lifetime = (try? await api.call("promo-status", as: Status.self).lifetimePro) ?? keptPlans(uid: uid)?.lifetime ?? false
        guard await api.session.user?.id == uid else { throw APIError("auth") }
        let plans = AccountPlans(uid: uid, answer: answer, lifetime: lifetime)
        store.store(plans, Self.plansKey)
        return plans
    }

    // MARK: App Store purchases

    /// Purchases as last seen on this device.
    public var purchases: [StoreTransaction] { store.value([StoreTransaction].self, Self.storeKey) ?? [] }

    /// Takes what the store lists now. Frame purchases stay even when the store no longer lists them: finished consumables can be missing there.
    @discardableResult public func keep(listed: [StoreTransaction]) -> [StoreTransaction] {
        let ids = Set(listed.map(\.id))
        return save(listed + purchases.filter { !ids.contains($0.id) && $0.productID == ProductID.frame.rawValue })
    }
    /// Adds or replaces one purchase. Call it before the store is told that the purchase is finished, so none is ever lost.
    @discardableResult public func keep(_ one: StoreTransaction) -> [StoreTransaction] { save(purchases.filter { $0.id != one.id } + [one]) }
    private func save(_ all: [StoreTransaction]) -> [StoreTransaction] {
        let reports = self.reports
        let slim = all.map { one in var one = one; if reports[one.originalID] != nil { one.proof = "" }; return one }
        store.store(slim, Self.storeKey)
        return slim
    }
    private var reports: [String: Report] { store.value([String: Report].self, Self.reportsKey) ?? [:] }

    /// Hands purchases to RevenueCat, which tells our server (webhook), so the plan also opens on the website and other devices.
    ///
    /// Each purchase is handed over once, for the account that is signed in then. A purchase made before login moves to the account at login.
    /// It never moves from one account to another by itself, because RevenueCat then takes it away from the first; only `moving` (구매 복원) does that.
    /// Failures are silent: the purchase is open on this device anyway, and the next refresh tries again.
    public func report(_ all: [StoreTransaction], for user: User, moving: Bool = false) async {
        guard !key.isEmpty else { return }
        for one in all where !one.proof.isEmpty && one.revokedAt == nil && needsReport(one, user, moving) && !lock.withLock({ refused.contains(one.id) }) {
            do {
                try await send(one, user.id)
                var known = reports
                known[one.originalID] = Report(uid: user.id, anonymous: user.isAnonymous)
                store.store(known, Self.reportsKey)
                _ = save(purchases)
            } catch {
                // RevenueCat does not accept this one: not again before the next start.
                if let code = (error as? APIError)?.status, (400..<500).contains(code), code != 429 { lock.withLock { _ = refused.insert(one.id) } }
                if (error as? APIError)?.isOffline == true { return }
            }
        }
    }
    private func needsReport(_ one: StoreTransaction, _ user: User, _ moving: Bool) -> Bool {
        guard let known = reports[one.originalID] else { return true }
        return known.uid != user.id && !user.isAnonymous && (known.anonymous || moving)
    }
    /// https://www.revenuecat.com/docs/api-v1/transactions
    private func send(_ one: StoreTransaction, _ uid: String) async throws {
        struct Body: Encodable { var app_user_id, fetch_token, product_id: String; var price: Double?; var currency: String? }
        var request = URLRequest(url: URL(string: "https://api.revenuecat.com/v1/receipts")!, timeoutInterval: AppConfig.requestTimeout)
        request.httpMethod = "POST"
        request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        request.setValue(platform, forHTTPHeaderField: "X-Platform")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let priced = one.price != nil && one.currency != nil
        request.httpBody = try JSONEncoder().encode(Body(app_user_id: uid, fetch_token: one.proof, product_id: one.productID, price: priced ? one.price : nil, currency: priced ? one.currency : nil))
        let (_, response) = try await api.transport.send(request)
        guard (200..<300).contains(response.statusCode) else { throw APIError("payment_provider", status: response.statusCode) }
    }
}
