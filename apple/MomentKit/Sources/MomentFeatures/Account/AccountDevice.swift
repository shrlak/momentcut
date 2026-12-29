import Foundation
import MomentServices

/// What the account area needs from the system. Implement it once in MomentPlatform.
@MainActor public protocol AccountDevice: AnyObject {
    /// Shows a login page and returns the address it ends on.
    ///
    /// iPhone, iPad, Mac: `ASWebAuthenticationSession(url:callback: .customScheme(callbackScheme))`, `prefersEphemeralWebBrowserSession = false`
    /// (people are usually signed in to Google or Kakao already). Throw `CancellationError` for `ASWebAuthenticationSessionError.canceledLogin`
    /// (the person closed the page); pass on every other error.
    func login(at url: URL, callbackScheme: String) async throws -> URL
    /// Puts text on the clipboard (`UIPasteboard.general.string`, `NSPasteboard.general`). false when it did not work.
    func copy(_ text: String) -> Bool
    /// Opens a web page: `SFSafariViewController` on iPhone and iPad, the browser on the Mac.
    func open(_ url: URL)
    /// The app's page in the system settings (`UIApplication.openSettingsURLString`); on the Mac "x-apple.systempreferences:com.apple.preference.security".
    func openAppSettings()
}

/// A product as the App Store sells it here.
public struct StoreProduct: Equatable, Sendable {
    public var id: String
    /// StoreKit's `Product.displayPrice`, in the person's own currency. Never a price of our own.
    public var price: String
    public init(id: String, price: String) { self.id = id; self.price = price }
}
public enum StorePurchase: Equatable, Sendable {
    case bought(StoreTransaction)
    /// "Ask to Buy", or the bank has to confirm. The purchase arrives later through `updates()`.
    case pending
    case cancelled
}

/// The App Store (StoreKit 2). Implement it once in MomentPlatform.
///
/// In every `StoreTransaction`: only verified transactions (`VerificationResult.verified`; drop the others); `id` and `originalID` as decimal text;
/// `proof` = `VerificationResult.jwsRepresentation`; `price` and `currency` from the transaction; `purchasedAt` = `purchaseDate`, `revokedAt` = `revocationDate`,
/// `quantity` = `purchasedQuantity`; `expiresAt` = `expirationDate`, or `renewalInfo.gracePeriodExpirationDate` while Apple still tries to charge;
/// `renews` = `renewalInfo.willAutoRenew` of the subscription's status.
///
/// Info.plist needs `SKIncludeConsumableInAppPurchaseHistory` = YES, otherwise bought frame places are missing on a second device.
/// Do not set `appAccountToken`: it must be a UUID and our account id is not one.
@MainActor public protocol StoreDevice: AnyObject {
    /// `Product.products(for:)`. Products that App Store Connect does not have yet are left out of the answer. Throws when there is no network.
    func products(_ ids: [String]) async throws -> [StoreProduct]
    /// `product.purchase(confirmIn:)`. Throws `APIError("no_product")` when the store does not have the product. Does NOT finish the transaction.
    func purchase(_ id: String) async throws -> StorePurchase
    /// Everything in `Transaction.all`, refunded ones included. Works without a network and never asks for a password.
    func transactions() async -> [StoreTransaction]
    /// `Transaction.updates`: renewals, refunds, approved "Ask to Buy", purchases on another device. Unfinished ones from an earlier start come first (`Transaction.unfinished`).
    func updates() -> AsyncStream<StoreTransaction>
    /// `transaction.finish()`. Called after the purchase is stored.
    func finish(_ id: String) async
    /// `AppStore.sync()`. May ask for the Apple ID password, so it is called only for 구매 복원. Throw `CancellationError` for `StoreKitError.userCancelled`.
    func sync() async throws
    /// `AppStore.showManageSubscriptions(in:)` on iPhone and iPad; on the Mac open https://apps.apple.com/account/subscriptions.
    func manageSubscriptions() async
}

// MARK: Stand-ins

@MainActor public final class PreviewAccountDevice: AccountDevice {
    /// Answers the login page; the default closes it.
    public var onLogin: (URL) throws -> URL = { _ in throw CancellationError() }
    public var copyWorks = true
    public private(set) var copied: [String] = [], opened: [URL] = [], openedSettings = 0
    public init() {}
    public func login(at url: URL, callbackScheme: String) async throws -> URL { try onLogin(url) }
    public func copy(_ text: String) -> Bool { if copyWorks { copied.append(text) }; return copyWorks }
    public func open(_ url: URL) { opened.append(url) }
    public func openAppSettings() { openedSettings += 1 }
}

@MainActor public final class PreviewStoreDevice: StoreDevice {
    public var prices = ["basic_monthly": "₩9,900", "pass_event_7d": "₩12,900", "pro_monthly": "₩15,000", "custom_frame": "₩4,900"]
    public var productsError: (any Error)?
    public var onPurchase: (String) throws -> StorePurchase = { .bought(StoreTransaction(id: UUID().uuidString, productID: $0, purchasedAt: Date(), expiresAt: $0.hasSuffix("monthly") ? Date().addingTimeInterval(30 * 86_400) : nil, renews: $0.hasSuffix("monthly"), proof: "proof")) }
    public var listed: [StoreTransaction] = []
    /// What `sync()` finds in addition.
    public var onSync: () throws -> [StoreTransaction] = { [] }
    public private(set) var finished: [String] = [], managed = 0
    private let stream = AsyncStream<StoreTransaction>.makeStream()
    public init() {}
    public func products(_ ids: [String]) async throws -> [StoreProduct] {
        if let productsError { throw productsError }
        return ids.compactMap { id in prices[id].map { StoreProduct(id: id, price: $0) } }
    }
    public func purchase(_ id: String) async throws -> StorePurchase {
        let answer = try onPurchase(id)
        if case .bought(let one) = answer { listed.append(one) }
        return answer
    }
    public func transactions() async -> [StoreTransaction] { listed }
    public func updates() -> AsyncStream<StoreTransaction> { stream.stream }
    public func deliver(_ one: StoreTransaction) { listed.append(one); stream.continuation.yield(one) }
    public func finish(_ id: String) async { finished.append(id) }
    public func sync() async throws { listed += try onSync() }
    public func manageSubscriptions() async { managed += 1 }
}
