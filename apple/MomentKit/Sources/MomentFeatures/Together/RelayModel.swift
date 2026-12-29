import Foundation
import MomentEngine
import MomentServices
import Observation

/// Texts and small rules that all relay screens share.
enum RelayText {
    static let name = "릴레이 네컷"
    static func error(_ error: any Error) -> String {
        switch (error as? APIError)?.code {
        case "not_configured": L("릴레이 링크는 서버가 준비되면 쓸 수 있어요.")
        case "network": L("인터넷 연결을 확인하고 다시 해 주세요.")
        case "timeout": L("서버가 늦게 답해요. 잠시 뒤 다시 해 주세요.")
        case "rate_limited": L("잠시 뒤 다시 해 주세요.")
        case "daily_limit": L("오늘은 더 올릴 수 없어요. 내일 다시 해 주세요.")
        case "storage_full": L("저장 공간이 가득 찼어요. 나중에 다시 해 주세요.")
        case "slot_taken": L("방금 다른 친구가 그 칸을 채웠어요. 다른 칸을 골라 주세요.")
        case "already_in": L("이미 한 칸을 채웠어요. 내 컷을 빼면 다시 찍을 수 있어요.")
        case "relay_closed": L("릴레이가 마감됐어요.")
        case "relay_full": L("모든 칸이 다 찼어요.")
        case "not_found": L("릴레이를 찾지 못했어요. 링크가 맞는지, 기간이 지나지 않았는지 확인해 주세요.")
        case "too_large": L("사진이 너무 커요.")
        case "too_many": L("열려 있는 릴레이가 너무 많아요. 끝난 릴레이를 지워 주세요.")
        case "auth": L("로그인 확인이 안 돼요. 잠시 뒤 다시 해 주세요.")
        default: L("잠시 문제가 생겼어요. 다시 해 주세요.")
        }
    }
    static func day(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        return L("{0}월 {1}일", c.month!, c.day!)
    }
    static func fileName(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "momentcut-relay-%04d-%02d-%02d.jpg", c.year!, c.month!, c.day!)
    }
    static func title(_ title: String) -> String { title.isEmpty ? L(name) : title }
    static func names(_ names: [String]) -> String { names.filter { !$0.isEmpty }.joined(separator: " · ") }
}

/// 릴레이 네컷: the list of my relays and the form for a new one. Making relays needs the plan; filling one does not.
@MainActor @Observable public final class RelayModel {
    /// One relay in 내 릴레이.
    public struct Row: Identifiable, Equatable, Sendable {
        public var id: String
        public var title: String
        /// "4칸 중 2칸 채웠어요 · 12월 25일까지"
        public var detail: String
        public var isFinished: Bool
    }
    public struct FrameChoice: Identifiable, Equatable, Sendable {
        /// "now": the frame of the home screen
        public var id: String
        public var name: String
    }
    public struct ShapeChoice: Identifiable, Equatable, Sendable {
        public var id: String
        /// "세로 · 4명"
        public var name: String
    }

    public private(set) var rows: [Row] = []
    /// Why the list could not be renewed; the relays of this device stay visible.
    public private(set) var listProblem: String?
    public private(set) var isLoading = false

    // The form
    public private(set) var frameChoices: [FrameChoice] = []
    public let shapeChoices: [ShapeChoice]
    public var chosenFrame = "now"
    public var shape = "strip"
    /// At most 30 characters.
    public var title = "" { didSet { if title.utf16.count > RelayService.titleLength { title = RelayService.clean(title, RelayService.titleLength) } } }
    /// 한 사람이 여러 칸을 채워도 돼요
    public var allowsMany = false
    public private(set) var isCreating = false
    public private(set) var problem: String?

    @ObservationIgnored private let service: RelayService
    @ObservationIgnored private let plans: any PlanGate
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let exits: any TogetherExits
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let drawing: RelayDrawing
    @ObservationIgnored private let clock: TogetherClock

    public init(service: RelayService, plans: any PlanGate, images: any ImageTools, exits: any TogetherExits, store: any KeyValueStore, drawing: RelayDrawing, clock: TogetherClock = .real) {
        self.service = service; self.plans = plans; self.images = images; self.exits = exits; self.store = store; self.drawing = drawing; self.clock = clock
        shapeChoices = LAYOUTS.filter { RelayService.slots[$0.id] != nil }.map { ShapeChoice(id: $0.id, name: L("{0} · {1}명", $0.n == 4 ? L($0.name) : L("{0}컷 {1}", $0.n, L($0.name)), $0.n)) }
    }

    /// The card in 함께. False: no plan, the page does not open.
    public func open() async -> Bool {
        guard await plans.require(.relay) else { return false }
        let base = exits.frame
        chosenFrame = "now"
        shape = RelayService.slots[base.layout] == nil ? "strip" : base.layout
        frameChoices = [FrameChoice(id: "now", name: L("지금 프레임"))] + PRESETS.filter { $0.edition == base.edition }.prefix(8).map { FrameChoice(id: $0.id, name: L($0.name)) }
        problem = nil
        await reload()
        return true
    }

    // MARK: my relays

    public func reload() async {
        show([])
        isLoading = true
        defer { isLoading = false }
        do { show(try await service.mine()); listProblem = nil } catch { if !(error is CancellationError) { listProblem = RelayText.error(error) } }
    }
    private func show(_ server: [Relay]) {
        let known = RelayMemory.load(store).known
        var list = known.map { k in Row(id: k.id, title: RelayText.title(k.title), detail: k.host ? L("내가 만든 릴레이") : L("참여한 릴레이"), isFinished: false) }
        for relay in server {
            let state = relay.finished ? L("완성됐어요") : L("{0}칸 중 {1}칸 채웠어요", relay.slots, relay.count)
            let row = Row(id: relay.id, title: RelayText.title(relay.title), detail: L("{0} · {1}까지", state, RelayText.day(relay.expires)), isFinished: relay.finished)
            if let i = list.firstIndex(where: { $0.id == row.id }) { list[i] = row } else { list.append(row) }
        }
        rows = list
    }

    // MARK: a new one

    /// The frame the friends will get.
    public var frame: FrameConfig {
        let base = exits.frame
        var frame = base
        if chosenFrame != "now" {
            frame = cfgFromPreset(chosenFrame, edition: base.edition)
            frame.titleText = base.titleText; frame.message = base.message; frame.dateOn = base.dateOn; frame.brandOn = base.brandOn
        }
        frame.layout = shape
        if frame.edition.isEmpty { frame.edition = base.edition }
        // The server takes 16 KB in all. The logo becomes smaller until the frame fits.
        let light = FrameTravel.light(frame, limit: RelayService.largestBody - 512, logoLimit: 40_000, images: images) { RelayService.createSize(title: String(repeating: "가", count: RelayService.titleLength), frame: $0) }
        return RelayService.portable(light)
    }
    /// An own frame picture stays on this device; the friends get the frame without it.
    public var losesPicture: Bool { chosenFrame == "now" && (exits.frame.overlay != nil || (exits.frame.logo != nil && frame.logo == nil)) }
    /// The empty strip in the form.
    public func preview() -> (any CanvasImage)? { drawing.compose(frame, [], 0.22) }

    /// 링크 만들기. The id of the new relay: its page opens with the share card.
    public func create() async -> String? {
        guard !isCreating else { return nil }
        isCreating = true; problem = nil
        defer { isCreating = false }
        let name = RelayService.clean(title, RelayService.titleLength)
        do {
            let id = try await service.create(title: name, frame: frame, multi: allowsMany)
            var memory = RelayMemory.load(store)
            memory.remember(id, title: name, host: true, at: clock.now())
            memory.save(store)
            title = ""; allowsMany = false
            return id
        } catch {
            if (error as? APIError)?.code == "entitlement_required" { _ = await plans.require(.relay) } else { problem = RelayText.error(error) }
            return nil
        }
    }
}
