import Foundation
import MomentServices
import Observation

/// 갤러리 › 선물: everything made for others or for later, in one list: gift links, messages and time capsules.
@MainActor @Observable public final class GiftsModel {
    public enum Item: Identifiable, Equatable {
        case gift(Gift), message(UploadedMessage), capsule(Capsule)
        public var id: String { switch self { case .gift(let g): "gift " + g.id; case .message(let m): "message " + m.id; case .capsule(let c): "capsule " + c.id } }
        public var created: Millis { switch self { case .gift(let g): g.createdAt; case .message(let m): m.createdAt; case .capsule(let c): c.created } }
        /// The page others can open; a capsule has none.
        public var link: URL? {
            switch self { case .gift(let g): KeepsakeLink.gift(g.id).url; case .message(let m): KeepsakeLink.message(m.id).url; case .capsule: nil }
        }
    }
    /// The part of the list that comes from the server. Capsules are on this device and always shown.
    public enum Online: Equatable { case loading, ready, failed(String, offline: Bool) }

    public private(set) var online = Online.loading
    public private(set) var gifts: [Gift] = []
    public private(set) var messages: [UploadedMessage] = []
    /// Counts the people who signed in or out: a page that shows the list loads again when it changes.
    public private(set) var person = 0
    /// The item that is being deleted.
    public private(set) var deleting: String?
    public let capsules: CapsulesModel
    @ObservationIgnored private let giftService: GiftService
    @ObservationIgnored private let messageService: MessageService
    @ObservationIgnored private let maker: MessageMakerModel
    @ObservationIgnored private let sharing: any SharingDevice
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let talk: any Announcer
    @ObservationIgnored private var loaded: Date?
    @ObservationIgnored private var visit = 0

    public init(gifts: GiftService, messages: MessageService, capsules: CapsulesModel, maker: MessageMakerModel, sharing: any SharingDevice, system: any SystemDevice, announcer: any Announcer) {
        giftService = gifts; messageService = messages; self.capsules = capsules; self.maker = maker; self.sharing = sharing; self.system = system; talk = announcer
    }

    /// Newest first.
    public var items: [Item] { (gifts.map(Item.gift) + messages.map(Item.message) + capsules.store.capsules.map(Item.capsule)).sorted { $0.created > $1.created } }
    public var isEmpty: Bool { online == .ready && items.isEmpty }
    public var emptyText: String { L("아직 만든 선물이 없어요. 사진을 완성한 뒤 선물 링크, 메시지, 타임캡슐을 만들 수 있어요.") }

    public func title(_ item: Item) -> String {
        switch item {
        case .gift(let g): g.note.isEmpty ? L("메모 없는 선물") : g.note
        case .message(let m): maker.name(m.kind) + " · " + AppText.clock(m.durationMs ?? 0)
        case .capsule(let c): c.title
        }
    }
    /// Without the year: a link lives for three months at most, and the line stays one line.
    public func detail(_ item: Item) -> String {
        func day(_ ms: Millis) -> String { AppText.shortDay(Date(millis: ms)) }
        return switch item {
        case .gift(let g): day(g.createdAt) + " · " + (g.opened ? L("열어 봤어요") : L("아직 안 열었어요")) + " · " + L("{0}까지", day(g.expiresAt))
        case .message(let m): day(m.createdAt) + " · " + L("{0}까지", day(m.expiresAt))
        case .capsule(let c): capsules.line(c)
        }
    }

    /// Loads when the page opens; answers from the last minute are used again. Never makes an account just to look.
    public func load() async {
        capsules.refresh()
        if online == .ready, let loaded, Date().timeIntervalSince(loaded) < 60 { return }
        await reload()
    }
    public func reload() async {
        if gifts.isEmpty, messages.isEmpty { online = .loading }
        visit += 1
        let mine = visit
        // One list still shows when the other one fails.
        async let g = Self.result { try await self.giftService.mine() }
        async let m = Self.result { try await self.messageService.list() }
        let (gifts, list) = await (g, m)
        // Someone else signed in meanwhile, or a newer load is running.
        guard mine == visit else { return }
        var problem: (any Error)?
        switch gifts { case .success(let value): self.gifts = value; case .failure(let error): problem = error }
        switch list { case .success(let value): messages = value.messages; maker.update(value.limits); case .failure(let error): problem = error }
        if let problem {
            let offline = (problem as? APIError)?.isOffline == true
            online = .failed(offline ? L("서버에 연결하지 못했어요.") : L("불러오지 못했어요."), offline: offline)
        } else { online = .ready; loaded = Date() }
    }
    private static func result<Value>(_ body: () async throws -> Value) async -> Result<Value, any Error> { do { return .success(try await body()) } catch { return .failure(error) } }
    /// Another person signed in or out.
    public func userChanged() { person += 1; visit += 1; gifts = []; messages = []; loaded = nil; online = .loading }

    public func copyLink(_ item: Item) { if let link = item.link { talk.say(system.copy(link.absoluteString) ? L("링크를 복사했어요") : L("링크를 복사하지 못했어요")) } }
    public func share(_ item: Item) async {
        guard let link = item.link else { return }
        if await sharing.share(ShareContent(url: link)) == .failed { copyLink(item) }
    }
    /// 이 사진에 넣기: the QR of this message goes onto the photo that is decorated now or next.
    public func use(_ message: UploadedMessage) async { await maker.use(message) }

    public func delete(_ item: Item) async {
        guard deleting == nil else { return }
        let question: Question
        switch item {
        case .capsule(let c): await capsules.delete(c.id); return
        case .gift: question = Question(L("이 선물 링크를 지울까요?"), message: L("받은 사람도 더 이상 열 수 없어요."), action: L("지우기"))
        case .message: question = MessageMakerModel.deleteQuestion
        }
        guard await talk.ask(question) else { return }
        deleting = item.id
        defer { deleting = nil }
        do {
            switch item {
            case .gift(let g): try await giftService.delete(g.id)
            case .message(let m): try await messageService.delete(m.id)
            case .capsule: break
            }
        } catch let error as APIError where error.code == "not_found" { /* gone already, which is what was wanted */ } catch {
            if case .gift = item { talk.say(GiftService.text(for: error)) } else { talk.say(L("지우지 못했어요. 잠시 뒤 다시 해 주세요.")) }
            return
        }
        switch item {
        case .gift(let g): gifts.removeAll { $0.id == g.id }
        case .message(let m): messages.removeAll { $0.id == m.id }; maker.messageWasDeleted(m.id)
        case .capsule: break
        }
        talk.say(L("지웠어요"))
    }
}
