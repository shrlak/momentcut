import Foundation
import MomentEngine
import Observation

/// One frame in the market as everyone sees it.
public struct MarketItem: Decodable, Equatable, Identifiable, Sendable {
    public enum Status: String, Decodable, Sendable { case live, hidden, blocked, deleted }
    public let id: String
    public let title: String
    public let description: String
    public let tags: [String]
    public let edition: String
    /// strip, wide or square
    public let layout: String
    /// Moments; 0 is free.
    public let price: Int
    public let sellerName: String
    /// Names the seller without telling who it is.
    public let sellerKey: String
    public let sales: Int
    public var likes: Int
    public let rating: Double?
    public let ratingN: Int
    /// Number of pictures (frame pictures and logo) that are not in the previews.
    public let pictures: Int
    public var status: Status
    public let version: Int
    public let mine: Bool
    let thumb: String
    var owned: Bool?
    var liked: Bool?
    public var isOwned: Bool { get { owned ?? false } set { owned = newValue } }
    public var isLiked: Bool { get { liked ?? false } set { liked = newValue } }
}

public struct MarketReview: Decodable, Equatable, Sendable {
    public let rating: Int
    public let body: String
    public let author: String
    /// Milliseconds since 1970
    public let at: Double
    public let mine: Bool
}

public enum MarketSort: String, CaseIterable, Sendable {
    case new, popular, free, owned
    public var title: String {
        switch self { case .new: L("새로 올라온"); case .popular: L("인기순"); case .free: L("무료 나눔"); case .owned: L("받은 프레임") }
    }
}

public enum MarketReportReason: String, CaseIterable, Sendable {
    case copyright, offensive, personal, spam, other
    public var title: String {
        switch self {
        case .copyright: L("저작권·상표 침해 (남의 캐릭터·로고·사진)")
        case .offensive: L("불쾌하거나 해로운 내용")
        case .personal: L("개인정보가 들어 있어요")
        case .spam: L("광고·스팸")
        case .other: L("기타")
        }
    }
}

/// The market calls of the server (server/src/market.js), and the seller part of the profile (server/src/account.js).
public final class MarketService: Sendable {
    public struct Page: Decodable, Sendable {
        public let items: [MarketItem]
        /// Where the next page starts, nil on the last one.
        public let next: Int?
        /// The server runs with test money.
        let test: Bool?
        public var isTest: Bool { test ?? false }
    }
    public struct Detail: Decodable, Sendable {
        public var item: MarketItem
        /// The frame without logo and pictures.
        public let previewCfg: FrameConfig?
        public let reviews: [MarketReview]
        public let admin: Bool
    }
    public struct Download: Decodable, Sendable { public let file: String; public let version: Int }
    public struct Like: Decodable, Sendable { public let liked: Bool; public let likes: Int }
    public struct Listing: Decodable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let price: Int
        public let status: MarketItem.Status
        public let sales: Int
        public let earned: Int
    }
    public struct Sale: Decodable, Identifiable, Sendable {
        public let id: String
        public let title: String
        public let price: Int
        public let fee: Int
        public let share: Int
        /// Milliseconds since 1970
        public let at: Double
    }
    public struct Sales: Decodable, Sendable {
        public let items: [Listing]
        /// The newest 50.
        public let sales: [Sale]
        public let earned: Int
        public let commissionBps: Int
    }
    public struct Seller: Decodable, Equatable, Sendable {
        public let sellerName: String?
        public let sellerAgreedAt: Double?
        public var isReady: Bool { !(sellerName ?? "").isEmpty && sellerAgreedAt != nil }
    }
    public struct Upload: Encodable, Sendable {
        /// The own item to change, nil for a new one.
        public var id: String?
        public var title: String
        public var description: String
        /// As typed: "#겨울 #가족". The server splits it.
        public var tags: String
        public var price: Int
        /// The frame file; nil keeps the file of an item that is changed.
        public var file: String?
        /// JPEG as base64
        public var thumb: String?
        public init(id: String? = nil, title: String, description: String, tags: String, price: Int, file: String? = nil, thumb: String? = nil) {
            self.id = id; self.title = title; self.description = description; self.tags = tags; self.price = price; self.file = file; self.thumb = thumb
        }
    }
    public enum AdminAction: String, CaseIterable, Sendable {
        case hide, unhide, block
        public var title: String { switch self { case .hide: L("숨기기"); case .unhide: L("다시 보이기"); case .block: L("차단") } }
    }

    private let api: APIClient
    public init(api: APIClient) { self.api = api }

    /// The server starts no page behind this offset; asking for more would repeat the last one.
    public static let lastOffset = 480

    private struct ID: Encodable { let id: String }
    private struct Nothing: Decodable {}

    public func list(_ sort: MarketSort, edition: String? = nil, search: String = "", offset: Int = 0) async throws -> Page {
        struct Body: Encodable { let sort: String, edition: String?, q: String?, offset: Int }
        return try await api.call("market-list", Body(sort: sort.rawValue, edition: edition, q: search.isEmpty ? nil : search.limited(40), offset: offset))
    }
    public func item(_ id: String) async throws -> Detail { try await api.call("market-item", ID(id: id)) }

    /// Gets a frame for this account. `price` is what the person saw: the server refuses when it has changed. Send the same `attempt` again when the
    /// answer got lost, so that the frame is paid only once.
    public func buy(_ id: String, price: Int, attempt: String) async throws {
        struct Body: Encodable { let id: String, price: Int, idem: String }
        let _: Nothing = try await api.call("market-buy", Body(id: id, price: price, idem: attempt))
    }
    public func download(_ id: String) async throws -> Download { try await api.call("market-download", ID(id: id)) }
    public func like(_ id: String, _ on: Bool) async throws -> Like {
        struct Body: Encodable { let id: String, on: Bool }
        return try await api.call("market-like", Body(id: id, on: on))
    }
    public func review(_ id: String, rating: Int, text: String) async throws {
        struct Body: Encodable { let id: String, rating: Int, body: String }
        let _: Nothing = try await api.call("market-review", Body(id: id, rating: rating, body: text.limited(300)))
    }
    public func removeReview(_ id: String) async throws {
        struct Body: Encodable { let id: String, remove = true }
        let _: Nothing = try await api.call("market-review", Body(id: id))
    }
    public func report(_ id: String, _ reason: MarketReportReason, note: String) async throws {
        struct Body: Encodable { let id: String, reason: String, note: String }
        let _: Nothing = try await api.call("market-report", Body(id: id, reason: reason.rawValue, note: note.limited(300)))
    }

    public func upload(_ upload: Upload) async throws -> MarketItem {
        struct Answer: Decodable { let item: MarketItem }
        return try await api.call("market-upload", upload, as: Answer.self, timeout: AppConfig.uploadTimeout).item
    }
    public func delete(_ id: String) async throws { let _: Nothing = try await api.call("market-delete", ID(id: id)) }
    public func sales() async throws -> Sales { try await api.call("market-sales") }
    /// Only for the accounts that run the market.
    public func admin(_ action: AdminAction, _ id: String) async throws {
        struct Body: Encodable { let action: String, id: String }
        let _: Nothing = try await api.call("market-admin", Body(action: action.rawValue, id: id))
    }

    public func seller() async throws -> Seller {
        struct Answer: Decodable { let profile: Seller }
        return try await api.call("profile-get", as: Answer.self).profile
    }
    /// Sends only what is new; nil leaves a value as it is.
    public func becomeSeller(name: String?, agree: Bool) async throws {
        struct Body: Encodable { let sellerName: String?, sellerAgree: Bool? }
        let _: Nothing = try await api.call("profile-update", Body(sellerName: name, sellerAgree: agree ? true : nil))
    }

    /// The picture of an item, public and without login.
    public func pictureURL(_ item: MarketItem) -> URL? { URL(string: api.base.absoluteString + item.thumb) }
    public func pictureURL(_ listing: Listing) -> URL? { URL(string: api.base.absoluteString + "/market/\(listing.id)/thumb.jpg") }
}

/// What this device remembers of the market: which frames were put into 내 프레임, and sellers the person does not want to see.
@MainActor @Observable public final class MarketMemory {
    public struct Got: Codable, Equatable, Sendable {
        /// Id in 내 프레임
        public var frame: String
        public var v: Int?
        public var at: Double
        /// Moments paid
        public var price: Int?
    }
    /// By item id, "off:" + id for official frames.
    public private(set) var got: [String: Got]
    public private(set) var hiddenSellers: [String]
    @ObservationIgnored private let values: any KeyValueStore
    private static let gotKey = "momentcut:market:got", hiddenKey = "momentcut:market:hidden-sellers"

    public init(values: any KeyValueStore) {
        self.values = values
        got = values.value([String: Got].self, Self.gotKey) ?? [:]
        hiddenSellers = values.value([String].self, Self.hiddenKey) ?? []
    }
    public func remember(_ key: String, frame: String, version: Int? = nil, price: Int? = nil) {
        got[key] = Got(frame: frame, v: version, at: (Date().timeIntervalSince1970 * 1000).rounded(), price: price)
        values.store(got, Self.gotKey)
    }
    public func hide(seller key: String) {
        if !hiddenSellers.contains(key) { hiddenSellers.append(key) }
        values.store(hiddenSellers, Self.hiddenKey)
    }
    public func showAllSellers() {
        hiddenSellers = []
        values.store(hiddenSellers, Self.hiddenKey)
    }
}
