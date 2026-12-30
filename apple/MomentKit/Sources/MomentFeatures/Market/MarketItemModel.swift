import Foundation
import MomentEngine
import MomentServices
import Observation

/// One frame of the market in full: previews, getting or buying it, like, reviews, report, and for the seller changing it and taking it down.
@MainActor @Observable public final class MarketItemModel: Identifiable {
    public enum Action: Equatable, Sendable {
        /// Free: `get()` takes it without a question.
        case free
        /// `get()` asks and pays with Moments.
        case buy
        /// The person has it or made it: `get()` puts another copy into 내 프레임.
        case addAgain
        /// Not in the market any more.
        case none
    }

    public nonisolated let id: String
    public private(set) var state: Loadable<MarketService.Detail> = .loading
    /// Shape of the preview; nil shows the picture of the seller ("대표 이미지").
    public var shape: FrameShape?
    /// What is going on, or what went wrong. Empty when there is nothing to say.
    public private(set) var message = ""
    public private(set) var isBusy = false
    /// The review form
    public var stars = 5
    public var reviewText = "" { didSet { if reviewText.utf16.count > 300 { reviewText = reviewText.limited(300) } } }

    @ObservationIgnored private let market: MarketModel
    /// Names this purchase for the server. It stays the same for every try, so that a frame is never paid twice.
    @ObservationIgnored private let attempt = "b" + FrameStore.newID() + FrameStore.newID()
    private var service: MarketService { market.service }

    init(id: String, market: MarketModel) { self.id = id; self.market = market }

    /// Also for "다시 시도".
    public func load() async {
        do {
            let detail = try await service.item(id)
            let first = state.value == nil
            state = .ready(detail)
            market.changed(detail.item)
            if first, let mine = myReview { stars = mine.rating; reviewText = mine.body }
        } catch {
            if state.value == nil { state = MarketTexts.failed(error) } else { message = MarketTexts.error(error) }
        }
    }

    // MARK: what is shown

    public var item: MarketItem? { state.value?.item }
    public var pictureURL: URL? { item.flatMap(service.pictureURL) }
    /// "판매자 · 생일 · 세로 · 12명이 받았어요"
    public var byText: String {
        guard let item else { return "" }
        return MarketTexts.line([item.sellerName, FrameEdition.name(item.edition), MarketTexts.shape(item.layout), item.sales > 0 ? L("{0}명이 받았어요", item.sales) : ""])
    }
    public var statusText: String? {
        switch item?.status {
        case .hidden: L("지금은 마켓에 보이지 않는 프레임이에요(검토 중).")
        case .blocked: L("운영 정책에 따라 내려간 프레임이에요.")
        case .deleted: L("내려감")
        case .live, nil: nil
        }
    }
    /// Said below the previews when they leave something out.
    public var picturesNote: String? { (item?.pictures ?? 0) > 0 ? L("모양별 미리보기에는 프레임 그림·로고가 빠져 있어요. 받으면 모두 들어가요.") : nil }
    /// 세로, 가로, 사각형
    public let shapes = FrameShape.all.filter { $0.count == 4 }
    /// The frame with sample photos in `shape`, or in its own when the picture could not be loaded.
    public func preview(scale: Double) -> (any CanvasImage)? {
        guard let detail = state.value, let raw = detail.previewCfg else { return nil }
        var cfg = market.frames.drawing.sanitize(raw)
        cfg.layout = shape?.id ?? detail.item.layout
        return market.frames.drawing.preview(cfg, scale)
    }

    // MARK: getting it

    public var action: Action {
        guard let item else { return .none }
        if item.mine || item.isOwned { return .addAgain }
        return item.status != .live ? .none : item.price > 0 ? .buy : .free
    }
    public var actionTitle: String {
        switch action {
        case .free: L("무료로 받기")
        case .buy: L("{0}로 받기", item?.priceText ?? "")
        case .addAgain: L("내 프레임에 넣기")
        case .none: ""
        }
    }
    /// Stands below the button that buys.
    public var buyNote: String? {
        action == .buy ? L("디지털 콘텐츠라 받은 뒤에는 청약철회가 제한될 수 있어요. 미리보기로 먼저 확인해 주세요.") : nil
    }

    public func get() async {
        guard !isBusy, action != .none, await signedIn(), let item else { return }
        if action == .addAgain { return await work(L("내 프레임에 넣는 중이에요…")) { await self.addToMine() } }
        guard action != .none else { return }
        if item.price > 0 { guard await wantsToPay(item) else { return } }
        await work(L("받는 중이에요…")) {
            do { try await self.service.buy(item.id, price: item.price, attempt: self.attempt) } catch {
                // The new price is on the button when the person reads this.
                if (error as? APIError)?.code == "price_changed" { await self.load() }
                return MarketTexts.error(error)
            }
            self.change { $0.isOwned = true }
            if item.price > 0 { Task { await self.market.account.refreshBalance() } }
            self.message = L("내 프레임에 넣는 중이에요…")
            return await self.addToMine()
        }
    }
    private func wantsToPay(_ item: MarketItem) async -> Bool {
        await market.account.refreshBalance()
        let have = market.account.balance()
        if let have, have < item.price { message = MarketTexts.shortage(item.price - have); return false }
        var lines = [have.map { L("지금 {0}가 있어요. 받은 뒤에는 {1}가 남아요.", MarketTexts.moments($0), MarketTexts.moments($0 - item.price)) } ?? L("{0}가 빠져요.", item.priceText),
                     L("받은 프레임은 내 프레임에 바로 저장돼요. 디지털 콘텐츠라 받은 뒤에는 환불이 어려울 수 있어요.")]
        if market.isTest { lines.append(L("테스트 모드: 테스트 Moments만 쓰여요.")) }
        return await market.talk.ask(Question(L("{0}로 받을까요?", item.priceText), message: lines.joined(separator: "\n"), action: L("{0} 쓰고 받기", item.priceText), destructive: false))
    }
    private func addToMine() async -> String? {
        guard let item else { return nil }
        return await market.addToMine(item.id, price: item.mine ? nil : item.price)
    }

    /// True when signed in. After a login the server knows more (owned, liked, own item), so the frame is loaded again.
    private func signedIn() async -> Bool {
        if market.account.isSignedIn() { return true }
        guard await market.account.require() else { return false }
        await load()
        return true
    }
    /// Shows `text` while `job` runs, then the text it returns.
    private func work(_ text: String, _ job: () async -> String?) async {
        guard !isBusy else { return }
        isBusy = true; message = text
        message = await job() ?? ""
        isBusy = false
    }
    private func change(_ edit: (inout MarketItem) -> Void) {
        guard var detail = state.value else { return }
        edit(&detail.item)
        state = .ready(detail)
        market.changed(detail.item)
    }

    // MARK: like and reviews

    public func like() async {
        guard !isBusy, await signedIn(), let item else { return }
        await work("") {
            do {
                let answer = try await self.service.like(item.id, !item.isLiked)
                self.change { $0.isLiked = answer.liked; $0.likes = answer.likes }
                return nil
            } catch { return MarketTexts.error(error) }
        }
    }

    /// "후기 3개 · ★ 4.5"
    public var reviewsTitle: String {
        guard let item, let rating = item.rating, item.ratingN > 0 else { return L("후기") }
        return L("후기 {0}개 · ★ {1}", item.ratingN, MarketTexts.rating(rating))
    }
    public var reviews: [MarketReview] { state.value?.reviews ?? [] }
    public var reviewsEmptyText: String? { reviews.isEmpty ? L("아직 후기가 없어요.") : nil }
    public var myReview: MarketReview? { reviews.first(where: \.mine) }
    /// Only people who got the frame can write one, and not its seller.
    public var canReview: Bool { item.map { $0.isOwned && !$0.mine } ?? false }
    public var reviewTitle: String { myReview == nil ? L("후기 남기기") : L("후기 고치기") }
    public func sendReview() async {
        guard canReview else { return }
        await work("") {
            do {
                try await self.service.review(self.id, rating: min(5, max(1, self.stars)), text: self.reviewText)
                await self.load()
                return L("후기를 남겼어요.")
            } catch { return MarketTexts.error(error) }
        }
    }
    public func deleteReview() async {
        guard myReview != nil, await market.talk.ask(Question(L("후기를 지울까요?"), action: L("지우기"))) else { return }
        await work("") {
            do {
                try await self.service.removeReview(self.id)
                self.stars = 5; self.reviewText = ""
                await self.load()
                return L("후기를 지웠어요")
            } catch { return MarketTexts.error(error) }
        }
    }

    // MARK: report and hide

    /// Call before the report form opens; false when the person did not sign in.
    public func startReport() async -> Bool { await signedIn() }
    /// Returns true when it was sent and the form can close.
    public func report(_ reason: MarketReportReason, note: String) async -> Bool {
        var sent = false
        await work("") {
            do { try await self.service.report(self.id, reason, note: note.trimmed); sent = true; return nil } catch { return MarketTexts.error(error) }
        }
        if sent { market.talk.say(L("신고를 받았어요. 확인할게요.")) }
        return sent
    }
    /// Hides every frame of this seller, only on this device.
    public func hideSeller() {
        guard let item, !item.mine else { return }
        market.memory.hide(seller: item.sellerKey)
        market.closeItem()
        market.talk.say(L("이 기기에서 이 판매자의 프레임을 숨겼어요"))
    }

    // MARK: own frame

    public var isMine: Bool { item?.mine ?? false }
    public func edit() async { if let item, item.mine { await market.edit(item) } }
    public func takeDown() async {
        guard let item, item.mine, !isBusy,
              await market.talk.ask(Question(L("이 프레임을 마켓에서 내릴까요?"), message: L("이미 받은 사람은 계속 쓸 수 있어요."), action: L("내리기"))) else { return }
        var done = false
        await work("") { do { try await self.service.delete(item.id); done = true; return nil } catch { return MarketTexts.error(error) } }
        guard done else { return }
        market.closeItem()
        market.talk.say(L("마켓에서 내렸어요"))
        await market.load()
    }

    // MARK: running the market

    public var isAdmin: Bool { state.value?.admin ?? false }
    public func admin(_ action: MarketService.AdminAction) async {
        guard isAdmin else { return }
        await work("") {
            do {
                try await self.service.admin(action, self.id)
                await self.load()
                await self.market.refresh()
                return L("{0} 완료", action.title)
            } catch { return MarketTexts.error(error) }
        }
    }
}
