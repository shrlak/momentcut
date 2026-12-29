import Foundation
import MomentServices
import Observation

/// 설정 › 계정 › 구매와 판매 › 판매: what the own frames in the market brought.
@MainActor @Observable public final class SalesModel {
    public private(set) var state: Loadable<MarketService.Sales> = .loading
    /// Nobody is signed in; offer `signIn()`.
    public private(set) var isLocked = false
    @ObservationIgnored private let market: MarketModel
    public init(market: MarketModel) { self.market = market }

    public func load() async {
        isLocked = !market.account.isSignedIn()
        guard !isLocked else { return }
        do { state = .ready(try await market.service.sales()) } catch { state = MarketTexts.failed(error) }
    }
    public func signIn() async { if await market.account.require() { await load() } }

    /// 판매 수익
    public var earnedText: String { MarketTexts.number(state.value?.earned ?? 0) }
    /// 판매 건수: paid sales. The server tells the newest 50.
    public var countText: String { state.value.map { $0.sales.count < 50 ? "\($0.sales.count)" : "50+" } ?? "0" }
    /// 수수료: "0%"
    public var feeText: String { "\(Int((Double(state.value?.commissionBps ?? 0) / 100).rounded()))%" }
    public var note: String { L("판매 금액의 {0}는 Moment Cut 수수료, 나머지가 판매 수익이에요. 출금은 준비 중이에요.", feeText) }
    public var listings: [MarketService.Listing] { state.value?.items ?? [] }
    public var emptyText: String? { state.value?.items.isEmpty == true ? L("아직 올린 프레임이 없어요. 프레임 › 마켓에서 올릴 수 있어요.") : nil }
    public func pictureURL(_ listing: MarketService.Listing) -> URL? { market.service.pictureURL(listing) }
    /// "무료 · 숨김(검토 중)"
    public func priceText(_ listing: MarketService.Listing) -> String {
        MarketTexts.line([listing.price > 0 ? MarketTexts.moments(listing.price) : L("무료"), MarketTexts.status(listing.status)])
    }
    /// "12회 · 수익 3"
    public func resultText(_ listing: MarketService.Listing) -> String { L("{0}회 · 수익 {1}", listing.sales, MarketTexts.number(listing.earned)) }
    /// 최근 판매
    public var recent: [MarketService.Sale] { Array((state.value?.sales ?? []).prefix(10)) }
    /// "1 Moments − 수수료 0"
    public func detailText(_ sale: MarketService.Sale) -> String { L("{0} − 수수료 {1}", MarketTexts.moments(sale.price), MarketTexts.number(sale.fee)) }
    public func date(_ sale: MarketService.Sale) -> Date { Date(timeIntervalSince1970: sale.at / 1000) }
    /// "+1"
    public func shareText(_ sale: MarketService.Sale) -> String { "+" + MarketTexts.number(sale.share) }
    /// Opens one of the own frames in the market.
    public func open(_ listing: MarketService.Listing) async { await market.open(listing.id) }
}

/// 설정 › 계정 › 구매와 판매 › 구매: all frames the account got in the market, to put them into 내 프레임 again.
@MainActor @Observable public final class OwnedFramesModel {
    public private(set) var state: Loadable<[MarketItem]> = .loading
    public private(set) var isLocked = false
    /// The item that is being added now.
    public private(set) var adding: String?
    public private(set) var message = ""
    @ObservationIgnored private let market: MarketModel
    public init(market: MarketModel) { self.market = market }

    public var note: String { L("마켓에서 받거나 산 프레임이에요. 내 프레임에서 지웠다면 다시 넣을 수 있어요.") }
    public var emptyText: String? { state.value?.isEmpty == true ? L("아직 받은 프레임이 없어요.") : nil }
    public func pictureURL(_ item: MarketItem) -> URL? { market.service.pictureURL(item) }
    /// "판매자 · 무료 · 내려감"
    public func lineText(_ item: MarketItem) -> String {
        MarketTexts.line([item.sellerName, item.price > 0 ? MarketTexts.moments(item.price) : L("무료"), MarketTexts.status(item.status)])
    }

    /// Loads the whole list, page by page.
    public func load() async {
        isLocked = !market.account.isSignedIn()
        guard !isLocked else { return }
        do {
            var all: [MarketItem] = [], offset: Int? = 0
            while let start = offset, start <= MarketService.lastOffset {
                let page = try await market.service.list(.owned, offset: start)
                all += page.items.filter { new in !all.contains { $0.id == new.id } }
                offset = page.next
            }
            state = .ready(all)
        } catch { state = MarketTexts.failed(error) }
    }
    public func signIn() async { if await market.account.require() { await load() } }
    public func addToMine(_ item: MarketItem) async {
        guard adding == nil else { return }
        adding = item.id; message = L("내 프레임에 넣는 중이에요…")
        message = await market.addToMine(item.id, price: item.price) ?? ""
        adding = nil
    }
}
