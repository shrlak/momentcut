import Foundation
import MomentEngine
import MomentServices
import Observation

/// 프레임 › 마켓: the official frames and the list of frames other people made. Opens the sheets of the market; each has its own model.
@MainActor @Observable public final class MarketModel {
    /// Where official frames come from.
    public enum Country: String, CaseIterable, Sendable {
        case kr, us
        public var title: String { self == .kr ? L("한국 명절") : L("미국 기념일") }
    }

    public private(set) var state: Loadable<[MarketItem]> = .loading
    public private(set) var sort = MarketSort.new
    /// nil shows all editions.
    public private(set) var edition: FrameEdition?
    public private(set) var search = ""
    /// nil shows both countries. Not remembered.
    public private(set) var country: Country?
    public private(set) var isLoadingMore = false
    /// Why the next page did not come; `loadMore()` tries again.
    public private(set) var moreError: String?
    public private(set) var isTest = false

    /// The sheets that are open now.
    public private(set) var item: MarketItemModel?
    public private(set) var officialItem: OfficialItemModel?
    public private(set) var upload: MarketUploadModel?

    @ObservationIgnored let service: MarketService
    @ObservationIgnored let memory: MarketMemory
    @ObservationIgnored let frames: FramesModel
    @ObservationIgnored let account: MarketAccount
    @ObservationIgnored let talk: any Announcer
    @ObservationIgnored private let pause: Duration
    private var next: Int?
    @ObservationIgnored private var round = 0
    @ObservationIgnored private var typing: Task<Void, Never>?
    @ObservationIgnored private var previews: [String: any CanvasImage] = [:]

    /// `pause` is how long the search waits after the last letter.
    public init(service: MarketService, memory: MarketMemory, frames: FramesModel, account: MarketAccount, talk: any Announcer, pause: Duration = .milliseconds(350)) {
        self.service = service; self.memory = memory; self.frames = frames; self.account = account; self.talk = talk; self.pause = pause
    }

    // MARK: the list

    /// The loaded frames without those of hidden sellers and without official frames, which have their own row.
    public var cards: [MarketItem] {
        let hidden = Set(memory.hiddenSellers), official = sort == .owned ? [] : Set(officialFrames.map(\.id))
        return (state.value ?? []).filter { ($0.mine || !hidden.contains($0.sellerKey)) && !official.contains($0.id) }
    }
    /// The text in place of an empty list.
    public var emptyText: String? {
        guard case .ready = state, cards.isEmpty, next == nil else { return nil }
        return sort == .owned ? L("아직 받은 프레임이 없어요.") : search.isEmpty ? L("아직 올라온 프레임이 없어요. 첫 프레임을 올려 보세요.") : L("찾는 프레임이 없어요. 다른 말로 찾아보세요.")
    }
    public var hasMore: Bool { next != nil }
    public func pictureURL(_ item: MarketItem) -> URL? { service.pictureURL(item) }

    /// Loads the first page. Call it when the market appears and for "다시 시도".
    public func load() async { state = .loading; await loadFirst() }
    /// Pull to refresh: the old list stays until the new one is there.
    public func refresh() async { await loadFirst() }
    /// Someone signed in or out: "받음", likes and own frames are different now.
    public func accountChanged() async {
        if sort == .owned, !account.isSignedIn() { sort = .new }
        await load()
    }

    private func loadFirst() async {
        round += 1
        let mine = round
        isLoadingMore = false; moreError = nil
        do {
            let page = try await service.list(sort, edition: edition?.rawValue, search: search)
            guard mine == round else { return }
            isTest = page.isTest
            state = .ready(page.items); next = Self.next(page)
            await fillUp()
        } catch {
            guard mine == round, !(error is CancellationError) else { return }
            if state.value != nil { return talk.say(MarketTexts.error(error)) }
            state = (error as? APIError)?.code == "not_configured"
                ? .failed(L("다른 사람이 만든 프레임을 나누는 마켓은 준비 중이에요. 열리면 내 프레임도 올릴 수 있어요."), offline: false) : MarketTexts.failed(error)
        }
    }
    /// The next 24, when the end of the list comes into view.
    public func loadMore() async {
        guard let offset = next, !isLoadingMore, let have = state.value else { return }
        let mine = round
        isLoadingMore = true; moreError = nil
        do {
            let page = try await service.list(sort, edition: edition?.rawValue, search: search, offset: offset)
            guard mine == round else { return }
            // A frame that was added meanwhile moves the others back; they would come twice.
            let known = Set(have.map(\.id))
            state = .ready(have + page.items.filter { !known.contains($0.id) }); next = Self.next(page)
        } catch {
            guard mine == round else { return }
            if !(error is CancellationError) { moreError = MarketTexts.error(error) }
        }
        isLoadingMore = false
    }
    /// Goes on while everything loaded so far is hidden.
    private func fillUp() async { while cards.isEmpty, next != nil, moreError == nil, !isLoadingMore { await loadMore() } }
    private static func next(_ page: MarketService.Page) -> Int? { page.next.flatMap { $0 > MarketService.lastOffset ? nil : $0 } }

    /// The text of the search field after every change. Asks the server when the person stops typing.
    public func search(_ text: String) {
        typing?.cancel()
        typing = Task {
            try? await Task.sleep(for: pause)
            let new = text.trimmed.limited(40)
            guard !Task.isCancelled, new != search else { return }
            search = new
            await load()
        }
    }
    public func show(_ sort: MarketSort) async {
        if sort == .owned { guard await account.require() else { return } }
        self.sort = sort
        await load()
    }
    public func show(_ edition: FrameEdition?) async { self.edition = edition; await load() }

    /// After something changed one item: the card shows it without loading the list again.
    func changed(_ item: MarketItem) {
        guard var list = state.value, let i = list.firstIndex(where: { $0.id == item.id }) else { return }
        list[i] = item
        state = .ready(list)
    }

    // MARK: official frames

    public func show(_ country: Country?) { self.country = country }
    /// The official frames that fit the search, the edition and the country.
    public var official: [OfficialFrame] {
        officialFrames.filter { (country == nil || $0.country == country!.rawValue) && (edition == nil || $0.edition == edition!.rawValue) && $0.matches(search) }
    }
    /// The whole row goes away when a search or an edition leaves nothing in it.
    public var showsOfficial: Bool { !official.isEmpty || (search.isEmpty && edition == nil) }
    public var officialEmptyText: String? { official.isEmpty ? L("이 조건에 맞는 공식 프레임이 없어요.") : nil }
    public func officialTag(_ frame: OfficialFrame) -> String { memory.got[Self.key(frame)] == nil ? L("무료") : L("받음") }
    static func key(_ frame: OfficialFrame) -> String { "off:" + frame.id }
    /// The picture of a card, with sample photos. Drawn once.
    public func preview(of frame: OfficialFrame, scale: Double = 0.2) -> (any CanvasImage)? {
        let key = "\(frame.id)|\(scale)"
        if previews[key] == nil { previews[key] = frames.drawing.preview(frames.drawing.sanitize(frame.config), scale) }
        return previews[key]
    }

    // MARK: Moments

    /// "3 Moments", or "Moments" while signed out.
    public var balanceText: String { account.isSignedIn() ? account.balance().map(MarketTexts.moments) ?? AppConfig.moneyName : AppConfig.moneyName }
    public func openWallet() async { if await account.require() { account.openWallet() } }

    // MARK: hidden sellers

    /// "숨긴 판매자 2명 다시 보기", nil when none is hidden.
    public var hiddenSellersText: String? { memory.hiddenSellers.isEmpty ? nil : L("숨긴 판매자 {0}명 다시 보기", memory.hiddenSellers.count) }
    public func showHiddenSellers() { memory.showAllSellers() }

    // MARK: sheets

    public func open(_ id: String) async {
        let model = MarketItemModel(id: id, market: self)
        item = model
        await model.load()
    }
    public func closeItem() { item = nil }
    public func open(_ frame: OfficialFrame) { officialItem = OfficialItemModel(frame, market: self) }
    public func closeOfficial() { officialItem = nil }

    /// Opens "내 프레임 올리기".
    public func startUpload() async { await openUpload(nil) }
    /// Opens "마켓 프레임 고치기" for an own item.
    func edit(_ own: MarketItem) async { item = nil; await openUpload(own) }
    private func openUpload(_ own: MarketItem?) async {
        guard await account.require() else { return }
        let model = MarketUploadModel(editing: own, market: self)
        upload = model
        await model.load()
    }
    public func closeUpload() { upload = nil }
    func uploaded(new: Bool) async {
        upload = nil
        if new { sort = .new; frames.show(.market) }
        await load()
    }

    // MARK: getting a frame

    /// Puts a frame of the market into 내 프레임. Also for frames the seller took down, as long as the account has them.
    /// Returns nil when it is done, else the text that says why not.
    func addToMine(_ id: String, price: Int?) async -> String? {
        do {
            let answer = try await service.download(id)
            guard let file = FrameFile(json: answer.file) else { return L("내 프레임에 넣지 못했어요.") }
            return await add(file, key: id, version: answer.version, price: price)
        } catch { return MarketTexts.error(error) }
    }
    func add(_ file: FrameFile, key: String, version: Int?, price: Int?) async -> String? {
        guard let (frame, lost) = await frames.add(file) else { return L("내 프레임에 넣지 못했어요.") }
        memory.remember(key, frame: frame.id, version: version, price: price)
        item = nil; officialItem = nil
        frames.show(.mine)
        talk.say(lost ?? L("\"{0}\"을 내 프레임에 넣었어요", frame.name))
        return nil
    }
}

/// One official frame in full: free, without login, from the app itself.
@MainActor @Observable public final class OfficialItemModel: Identifiable {
    public let frame: OfficialFrame
    /// Shape of the preview.
    public var shape = FrameShape.all[0]
    /// "내 프레임에 넣는 중이에요…" while it works, or what went wrong.
    public private(set) var message = ""
    public private(set) var isBusy = false
    @ObservationIgnored private let market: MarketModel

    init(_ frame: OfficialFrame, market: MarketModel) { self.frame = frame; self.market = market }

    /// "Moment Cut 공식 · 음력 1월 1일 · 설날 에디션"
    public var byText: String { MarketTexts.line([L("Moment Cut 공식"), frame.day, L("{0} 에디션", FrameEdition.name(frame.edition))]) }
    public var note: String { L("무료예요. 로그인하지 않아도 받을 수 있어요. 받으면 이 프레임의 에디션 음악과 스티커로 바뀌고, 4·6·9컷 모든 모양에 맞춰져요.") }
    public var hasIt: Bool { market.memory.got[MarketModel.key(frame)] != nil }
    public var getTitle: String { hasIt ? L("내 프레임에 한 번 더 넣기") : L("무료로 받기") }
    public func preview(scale: Double) -> (any CanvasImage)? {
        var cfg = market.frames.drawing.sanitize(frame.config)
        cfg.layout = shape.id
        return market.frames.drawing.preview(cfg, scale)
    }
    public func get() async {
        guard !isBusy else { return }
        isBusy = true; message = L("내 프레임에 넣는 중이에요…")
        message = await market.add(FrameFile(name: frame.title, cfg: frame.config), key: MarketModel.key(frame), version: nil, price: nil) ?? ""
        isBusy = false
    }
}
