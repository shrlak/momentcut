import Foundation
import MomentEngine
import MomentServices
import Observation

/// The page of one relay: fill a place, see the others, and for the person who made it the tools. Free for everyone with the link.
@MainActor @Observable public final class RelayPageModel {
    /// One place of the strip.
    public struct Slot: Identifiable, Equatable, Sendable {
        /// 0-based
        public var id: Int
        public var isFilled: Bool
        public var isMine: Bool
        /// "2번 칸", "2번 · 지민"
        public var title: String
        /// 여기에 찍기 · 비어 있어요 · 내가 찍은 컷 · 채웠어요
        public var detail: String
        public var canShoot: Bool
        public var canRemove: Bool
    }
    public let id: String
    public private(set) var content: Loadable<RelayView> = .loading
    /// The relay was deleted or its time is over: trying again does not help.
    public private(set) var isGone = false
    /// Pictures by the id of the cut; one that could not be loaded is missing.
    public private(set) var pictures: [String: any CanvasImage] = [:]
    /// The card with QR code and link.
    public var showsShare: Bool
    /// The camera sheet, while it is open.
    public private(set) var cut: CutModel?
    /// My name, remembered on this system.
    public var name: String { didSet { if name.utf16.count > RelayService.nameLength { name = name.oneLine(RelayService.nameLength) } } }
    public private(set) var isWorking = false

    @ObservationIgnored private let service: RelayService
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let system: any SystemDevice
    @ObservationIgnored private let saver: PhotoSaver
    @ObservationIgnored private let outbox: Outbox
    @ObservationIgnored private let sound: any SoundDevice
    @ObservationIgnored private let images: any ImageTools
    @ObservationIgnored private let exits: any TogetherExits
    @ObservationIgnored private let camera: any CutCamera
    @ObservationIgnored private let store: any KeyValueStore
    @ObservationIgnored private let drawing: RelayDrawing
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let timers: TogetherTimers
    @ObservationIgnored private var isInGallery = false
    static let every = 20.0

    /// `isNew`: just made, so the share card is open.
    public init(id: String, isNew: Bool = false, service: RelayService, announcer: any Announcer, system: any SystemDevice, saver: PhotoSaver, outbox: Outbox, sound: any SoundDevice,
                images: any ImageTools, exits: any TogetherExits, camera: any CutCamera, store: any KeyValueStore, drawing: RelayDrawing, clock: TogetherClock = .real) {
        self.id = id; showsShare = isNew
        self.service = service; self.announcer = announcer; self.system = system; self.saver = saver; self.outbox = outbox; self.sound = sound; self.images = images; self.exits = exits; self.camera = camera
        self.store = store; self.drawing = drawing; self.clock = clock
        timers = TogetherTimers(clock)
        name = RelayMemory.load(store).name
    }

    // MARK: loading

    /// The page became visible: loads, and looks again every 20 seconds while it stays visible.
    public func appeared() async {
        await reload()
        timers.every(Self.every, "look") { [weak self] in Task { await self?.look() } }
    }
    public func disappeared() { timers.stop() }

    /// 새로고침
    public func reload() async {
        guard TogetherLink.isRelayID(id) else { content = .failed(L("링크 주소가 올바르지 않아요."), offline: false); return }
        do { await show(try await service.view(id)) } catch {
            if error is CancellationError { return }
            let code = (error as? APIError)?.code
            isGone = code == "not_found"
            if isGone { change { $0.forget(id) } }
            content = .failed(code == "not_configured" ? L("이 릴레이는 지금 열 수 없어요.") : RelayText.error(error), offline: (error as? APIError)?.isOffline == true)
        }
    }
    private func look() async {
        guard cut == nil, !isWorking, let old = content.value, !old.relay.finished, let new = try? await service.view(id), cut == nil else { return }
        guard new != old else { return }
        let more = new.relay.count > old.relay.count
        await show(new)
        if new.relay.finished { announcer.say(L("릴레이가 완성됐어요")) } else if more { announcer.say(L("새 컷이 들어왔어요")) }
    }
    private func show(_ view: RelayView) async {
        change { $0.remember(id, title: view.relay.title, host: view.host, at: clock.now()) }
        let missing = view.cuts.map(\.id).filter { pictures[$0] == nil }, service = service, relay = id
        let loaded = await withTaskGroup(of: (String, Data?).self) { group in
            for cut in missing { group.addTask { (cut, await service.picture(relay: relay, cut: cut)) } }
            return await group.reduce(into: [String: Data]()) { $0[$1.0] = $1.1 }
        }
        for (cut, data) in loaded { pictures[cut] = images.decode(data) }
        content = .ready(view)
    }
    private func change(_ work: (inout RelayMemory) -> Void) { var memory = RelayMemory.load(store); work(&memory); memory.save(store) }

    // MARK: what a view shows

    private var relay: Relay? { content.value?.relay }
    private var cuts: [RelayCut] { content.value?.cuts ?? [] }
    public var isHost: Bool { content.value?.host == true }
    public var isFinished: Bool { relay?.finished == true }
    public var title: String { RelayText.title(relay?.title ?? "") }
    public var subtitle: String {
        guard let relay else { return "" }
        if relay.finished { return relay.done ? L("모든 칸이 채워져서 완성됐어요") : L("마감된 릴레이예요.") }
        return L("{0}칸 중 {1}칸 채웠어요 · {2}까지 열려 있어요", relay.slots, cuts.count, RelayText.day(relay.expires))
    }
    /// Filled part, 0…1.
    public var progress: Double { relay.map { $0.slots > 0 ? min(1, Double(cuts.count) / Double($0.slots)) : 0 } ?? 0 }
    public var openSlots: Int { max(0, (relay?.slots ?? 0) - cuts.count) }
    /// I may still take a cut.
    public var canTakePart: Bool { relay.map { !$0.finished && ($0.multi || !cuts.contains(where: \.mine)) } ?? false }
    public var slots: [Slot] {
        guard let relay else { return [] }
        return (0..<relay.slots).map { i in
            if let cut = cuts.first(where: { $0.slot == i }) {
                return Slot(id: i, isFilled: true, isMine: cut.mine, title: L("{0}번 · {1}", i + 1, cut.name.isEmpty ? L("이름 없음") : cut.name), detail: cut.mine ? L("내가 찍은 컷") : L("채웠어요"),
                            canShoot: false, canRemove: !relay.finished && (cut.mine || isHost))
            }
            return Slot(id: i, isFilled: false, isMine: false, title: L("{0}번 칸", i + 1), detail: canTakePart ? L("여기에 찍기") : L("비어 있어요"), canShoot: canTakePart, canRemove: false)
        }
    }
    /// The first place I can fill.
    public var nextSlot: Int? { slots.first(where: \.canShoot)?.id }
    public func picture(_ slot: Int) -> (any CanvasImage)? { cuts.first { $0.slot == slot }.flatMap { pictures[$0.id] } }
    /// The strip so far: small on the page, large when it is finished.
    public func strip(large: Bool = false) -> (any CanvasImage)? { frame.flatMap { drawing.compose($0, placed, large ? 0.5 : 0.26) } }
    private var frame: FrameConfig? { relay?.cfg }
    private var placed: [(any CanvasImage)?] { (0..<(relay?.slots ?? 0)).map(picture) }
    /// "지민 · 하늘 함께 만든 사진이에요 (1칸은 비어 있어요)"
    public var credits: String {
        let names = RelayText.names(cuts.map(\.name))
        let text = names.isEmpty ? L("{0}명이 함께 만든 사진이에요", cuts.count) : L("{0} 함께 만든 사진이에요", names)
        return openSlots > 0 ? text + " " + L("({0}칸은 비어 있어요)", openSlots) : text
    }
    public var hostText: String { isFinished ? L("완성된 사진은 링크를 가진 친구 모두가 볼 수 있어요.") : L("{0}칸이 남았어요. 다 안 채워져도 마감하면 지금까지의 컷으로 완성돼요.", openSlots) }
    /// Only a relay the host closed can be opened again; a full one stays finished.
    public var canReopen: Bool { isHost && relay?.closed == true && relay?.done == false }
    public var canClose: Bool { isHost && !isFinished && relay != nil }

    // MARK: sharing

    public var link: URL { TogetherLink.relay(id: id).url }
    public var shareTitle: String { L("Moment Cut 릴레이 네컷") }
    public var shareText: String { L("{0}, 링크를 열고 한 컷 채워 줘요", title) }
    /// 다시 알리기: only another share sheet; nobody gets a push message.
    public var reminder: String { L("아직 {0}칸 남았어요. 시간 날 때 한 컷 채워 줘요", openSlots) }
    /// 링크 복사
    public func copyLink() { announcer.say(system.copy(shareText + " " + link.absoluteString) ? L("링크를 복사했어요") : L("링크를 복사하지 못했어요")) }

    // MARK: taking a cut

    /// 여기에 찍기: opens the camera sheet for this place.
    public func shoot(_ slot: Int) {
        guard cut == nil, slots.first(where: { $0.id == slot })?.canShoot == true else { return }
        name = name.oneLine(RelayService.nameLength)
        cut = CutModel(title: L("{0}번 칸 찍기", slot + 1), useText: L("이 컷으로 올리기"), busyText: L("올리는 중이에요…"), camera: camera, sound: sound, images: images, drawing: drawing, clock: clock) { [weak self] picture in
            await self?.upload(picture, slot)
        }
    }
    private func upload(_ picture: any CanvasImage, _ slot: Int) async -> (text: String, closes: Bool)? {
        guard let jpeg = CutPicture.jpeg(picture, under: RelayService.largestCut, images) else { return (L("사진을 줄이지 못했어요."), false) }
        change { $0.name = name.isEmpty ? $0.name : name }
        do {
            let answer = try await service.upload(jpeg, relay: id, slot: slot, name: name)
            announcer.say(answer.done ? L("마지막 칸이 채워져서 완성됐어요") : L("내 컷을 올렸어요"))
            return nil
        } catch {
            let code = (error as? APIError)?.code ?? ""
            return (RelayText.error(error), ["slot_taken", "relay_full", "relay_closed", "already_in"].contains(code))
        }
    }
    /// The camera sheet is gone (closed by a button, by Esc or by itself).
    public func cutClosed() async {
        guard let old = cut else { return }
        if !old.isDone { old.close() }
        cut = nil
        await reload()
    }

    // MARK: removing and host tools

    /// 내 컷 빼기, 이 컷 빼기
    public func remove(_ slot: Int) async {
        guard let target = slots.first(where: { $0.id == slot }), target.canRemove,
              await announcer.ask(Question(target.isMine ? L("내 컷을 뺄까요?") : L("{0}번 컷을 뺄까요?", slot + 1), message: target.isMine ? L("다시 찍을 수 있어요.") : "", action: L("컷 빼기"))) else { return }
        await manage(.removeCut(slot: slot)) { L("컷을 뺐어요") }
    }
    /// 마감하기
    public func close() async {
        guard canClose, await announcer.ask(Question(cuts.isEmpty ? L("아직 아무도 안 찍었어요. 마감할까요?") : L("지금 {0}칸으로 마감할까요?", cuts.count),
                                                     message: cuts.isEmpty ? "" : L("빈 칸은 비워 둔 채로 완성돼요."), action: L("마감하기"), destructive: false)) else { return }
        await manage(.close)
    }
    /// 다시 열기
    public func reopen() async { if canReopen { await manage(.reopen) } }
    /// Changes 한 사람이 여러 칸을 채워도 돼요 afterwards.
    public func allowMany(_ on: Bool) async { if isHost { await manage(.multi(on)) } }
    public var allowsMany: Bool { relay?.multi == true }
    /// 릴레이 지우기. True: gone, the page closes.
    public func delete() async -> Bool {
        guard isHost, !isWorking, await announcer.ask(Question(L("릴레이와 모든 컷을 지울까요?"), message: L("링크로 더 이상 볼 수 없어요."), action: L("릴레이 지우기"))) else { return false }
        isWorking = true
        defer { isWorking = false }
        do { try await service.manage(id, .delete) } catch {
            // Gone already is what was wanted.
            guard (error as? APIError)?.code == "not_found" else { announcer.say(RelayText.error(error)); return false }
        }
        timers.stop()
        change { $0.forget(id) }
        announcer.say(L("릴레이를 지웠어요"))
        return true
    }
    private func manage(_ action: RelayService.Action, done: (() -> String)? = nil) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do { try await service.manage(id, action); if let done { announcer.say(done()) } } catch { announcer.say(RelayText.error(error)); return }
        await reload()
    }

    // MARK: finished

    /// 사진 저장
    public func save() async {
        guard let frame, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        guard let picture = drawing.compose(frame, placed, 2), let jpeg = images.jpeg(picture, quality: 0.92) else { announcer.say(L("사진을 만들지 못했어요")); return }
        if let file = try? outbox.only(jpeg, name: RelayText.fileName(clock.now()), type: "image/jpeg") { await saver.save([file]) } else { announcer.say(L("저장하지 못했어요")) }
        if !isInGallery { isInGallery = true; await exits.addToGallery(jpeg, frame: frame, via: "relay") }
    }
    /// 꾸미기: the cuts become shots of the editor. True: the editor is open.
    public func decorate() -> Bool {
        guard let frame, !cuts.isEmpty else { return false }
        if exits.decorate(placed.map(drawing.shot), frame: frame) { return true }
        announcer.say(L("편집기를 열지 못했어요"))
        return false
    }
}
