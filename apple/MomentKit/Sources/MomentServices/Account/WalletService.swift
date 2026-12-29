import Foundation

/// One line of the Moments history.
public struct WalletEntry: Decodable, Identifiable, Equatable, Sendable {
    public var id, kind, bucket: String
    /// Positive: received, negative: spent
    public var amount: Int
    public var balanceAfter: Int?
    public var test: Bool
    public var memo: String?
    public var at: Double
    public var date: Date { Date(millis: Millis(at)) }
}

/// Answer of `wallet-get`. Top-up orders are left out: buying Moments is hidden.
public struct Wallet: Decodable, Equatable, Sendable {
    public var balance, earned: Int
    public var history: [WalletEntry]
    /// Pass as `before` for older entries; nil at the end.
    public var next: Double?
    /// "test" or "live"
    public var mode: String
}

public final class WalletService: Sendable {
    private let api: APIClient
    public init(api: APIClient) { self.api = api }
    /// The newest 30 entries, or the 30 before a time.
    public func load(before: Double? = nil) async throws -> Wallet {
        struct Body: Encodable { var limit = 30; var before: Double? }
        return try await api.call("wallet-get", Body(before: before))
    }
}
