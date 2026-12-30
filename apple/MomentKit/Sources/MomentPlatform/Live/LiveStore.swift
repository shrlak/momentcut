#if canImport(StoreKit) && (os(iOS) || os(macOS))
import Foundation
import MomentFeatures
import MomentServices
import StoreKit
#if os(iOS)
import UIKit
#else
import AppKit
#endif

@MainActor public final class LiveStore: StoreDevice {
    private var known: [String: Product] = [:]
    /// What the app has seen and may finish.
    private var seen: [String: Transaction] = [:]
    public init() {}

    public func products(_ ids: [String]) async throws -> [StoreProduct] {
        let found = try await Product.products(for: ids)
        for product in found { known[product.id] = product }
        return ids.compactMap { id in found.first { $0.id == id }.map { StoreProduct(id: id, price: $0.displayPrice) } }
    }

    public func purchase(_ id: String) async throws -> StorePurchase {
        if known[id] == nil { _ = try await products([id]) }
        guard let product = known[id] else { throw APIError("no_product") }
        let result: Product.PurchaseResult
        do { result = try await buy(product) } catch StoreKitError.userCancelled { return .cancelled }
        switch result {
        case .success(let signed):
            guard let one = await made(signed) else { throw APIError("unverified") }
            return .bought(one)
        case .pending: return .pending
        case .userCancelled: return .cancelled
        @unknown default: return .cancelled
        }
    }
    private func buy(_ product: Product) async throws -> Product.PurchaseResult {
        #if os(iOS)
        guard let scene = Front.window?.windowScene else { throw APIError("no_window") }
        return try await product.purchase(confirmIn: scene)
        #else
        if #available(macOS 15.2, *), let window = Front.window { return try await product.purchase(confirmIn: window) }
        return try await product.purchase()
        #endif
    }

    public func transactions() async -> [StoreTransaction] {
        var all: [StoreTransaction] = []
        // One subscription has one status, however many renewals are listed.
        var states: [UInt64: Product.SubscriptionInfo.Status?] = [:]
        for await signed in Transaction.all {
            guard case .verified(let one) = signed else { continue }
            if states[one.originalID] == nil { states.updateValue(await Self.status(one), forKey: one.originalID) }
            all.append(keep(signed, one, states[one.originalID] ?? nil))
        }
        return all
    }

    public func updates() -> AsyncStream<StoreTransaction> {
        AsyncStream { stream in
            let task = Task { @MainActor [weak self] in
                for await signed in Transaction.unfinished { if let one = await self?.made(signed) { stream.yield(one) } }
                for await signed in Transaction.updates { if let one = await self?.made(signed) { stream.yield(one) } }
            }
            stream.onTermination = { _ in task.cancel() }
        }
    }

    public func finish(_ id: String) async {
        if let one = seen.removeValue(forKey: id) { return await one.finish() }
        for await signed in Transaction.unfinished {
            if case .verified(let one) = signed, String(one.id) == id { await one.finish() }
        }
    }

    public func sync() async throws {
        do { try await AppStore.sync() } catch StoreKitError.userCancelled { throw CancellationError() }
    }

    public func manageSubscriptions() async {
        #if os(iOS)
        if let scene = Front.window?.windowScene { try? await AppStore.showManageSubscriptions(in: scene) }
        #else
        if let url = URL(string: "https://apps.apple.com/account/subscriptions") { NSWorkspace.shared.open(url) }
        #endif
    }

    // MARK: StoreKit's transactions as the app keeps them

    private func made(_ signed: VerificationResult<Transaction>) async -> StoreTransaction? {
        guard case .verified(let one) = signed else { return nil }
        return keep(signed, one, await Self.status(one))
    }
    private static func status(_ one: Transaction) async -> Product.SubscriptionInfo.Status? {
        one.productType == .autoRenewable ? await one.subscriptionStatus : nil
    }
    private func keep(_ signed: VerificationResult<Transaction>, _ one: Transaction, _ status: Product.SubscriptionInfo.Status?) -> StoreTransaction {
        let id = String(one.id)
        seen[id] = one
        var renews = false, ends = one.expirationDate
        if let status, case .verified(let renewal) = status.renewalInfo {
            renews = renewal.willAutoRenew
            // The days of grace belong to the newest month only.
            if status.state == .inGracePeriod, case .verified(let newest) = status.transaction, newest.id == one.id, let grace = renewal.gracePeriodExpirationDate { ends = grace }
        }
        let price: Double? = one.price.map { NSDecimalNumber(decimal: $0).doubleValue }
        return StoreTransaction(id: id, originalID: String(one.originalID), productID: one.productID, purchasedAt: one.purchaseDate, expiresAt: ends,
                                revokedAt: one.revocationDate, renews: renews, quantity: one.purchasedQuantity, proof: signed.jwsRepresentation,
                                price: price, currency: one.currency?.identifier)
    }
}
#endif
