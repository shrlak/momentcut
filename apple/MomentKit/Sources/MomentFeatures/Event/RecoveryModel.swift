import Foundation
import MomentEngine
import MomentServices
import Observation

/// 이어서 하기: keeps an unfinished shoot on disk and offers it again when the app was closed in the middle.
@MainActor @Observable public final class RecoveryModel {
    /// "찍던 사진이 남아 있어요"
    public struct Offer: Equatable {
        public var count: Int
        public var minutes: Int
        public var title: String { L("찍던 사진이 남아 있어요") }
        public var message: String { L("이어서 할까요?") }
        /// "3장 · 12분 전"
        public var detail: String {
            minutes < 60 ? L("{0}장 · {1}분 전", count, minutes) : L("{0}장 · {1}시간 전", count, Int((Double(minutes) / 60).rounded()))
        }
    }
    /// The shoot as it was. `missing` shots are still to be taken before the person can choose: open the camera then, 고르기 otherwise.
    public struct Resumed {
        public var session: RecoveryStore.Session
        public var shots: [Shot]
        public var background: Data?
        /// The own picture behind the people
        public var backdrop: Data?
        public var missing: Int
        public init(session: RecoveryStore.Session, shots: [Shot], background: Data? = nil, backdrop: Data? = nil, missing: Int = 0) { self.session = session; self.shots = shots; self.background = background; self.backdrop = backdrop; self.missing = missing }
    }
    /// 남은 컷 이어서 찍기: one tap is one shot.
    public struct Continuing: Equatable {
        public var taken: Int
        /// Shots of the whole plan (8, 10 or 12) and photos of the frame (4, 6 or 9).
        public var plan: Int
        public var needed: Int
        public var label: String { L("{0} / {1} · 이어서 찍어요", taken + 1, plan) }
        public var button: String { L("{0}번째 컷 찍기", taken + 1) }
    }

    public private(set) var offer: Offer?
    public private(set) var continuing: Continuing?

    private let store: RecoveryStore, events: EventStore, tools: any ImageTools, announcer: any Announcer, now: () -> Date, sleep: EventSleep
    /// Writes one after the other and off the main thread. `clear` waits in the same line, so a late shot never comes back.
    private var writing: Task<Void, Never>?
    private var last: RecoveryStore.Session?
    private var hasShots = false
    private var closing: Task<Void, Never>?

    public init(files: FileStore, events: EventStore, tools: any ImageTools, announcer: any Announcer, now: @escaping () -> Date = Date.init, sleep: @escaping EventSleep = eventSleep) {
        store = RecoveryStore(files: files); self.events = events; self.tools = tools; self.announcer = announcer; self.now = now; self.sleep = sleep
    }

    // MARK: keeping

    /// After every shot, also after a single one was taken again.
    public func shotTaken(_ index: Int, _ image: any CanvasImage, session: RecoveryStore.Session, background: Data? = nil) {
        hasShots = true
        let session = stamped(session), tools = tools, picture = Box(image)
        last = session
        write { store in
            // Shot first: a list that names a missing shot could not be read.
            guard let jpeg = tools.jpeg(picture.image, quality: 0.9) else { return }
            try store.save(shot: index, jpeg); try store.save(background: background); try store.save(session)
        }
    }
    /// When 고르기 or 꾸미기 opens, every 10 seconds in 꾸미기, and when the app goes to the background. Writes only when something changed.
    public func save(_ session: RecoveryStore.Session) {
        guard hasShots else { return }
        var same = session
        same.ts = last?.ts ?? 0
        guard same != last else { return }
        let session = stamped(session)
        last = session
        write { try $0.save(session) }
    }
    /// The own picture behind the people was chosen or taken away.
    public func save(backdrop image: (any CanvasImage)?) {
        guard hasShots else { return }
        let tools = tools, picture = image.map(Box.init)
        write { try $0.save(backdrop: picture.flatMap { tools.jpeg($0.image, quality: 0.9) }) }
    }
    /// When a new shoot starts, at "전부 다시 찍기", when the person goes home, and before the next guest.
    public func clear() {
        hasShots = false; last = nil; continuing = nil; offer = nil; closing?.cancel()
        write { $0.clear() }
    }
    private func stamped(_ session: RecoveryStore.Session) -> RecoveryStore.Session { var s = session; s.ts = (now().timeIntervalSince1970 * 1000).rounded(); return s }
    /// Pictures are never changed after they were made, so another thread may read them.
    private struct Box: @unchecked Sendable { let image: any CanvasImage; init(_ image: any CanvasImage) { self.image = image } }
    private func write(_ work: @escaping @Sendable (RecoveryStore) throws -> Void) {
        let before = writing, store = store
        writing = Task.detached { await before?.value; try? work(store) }
    }
    /// Waits until everything is on disk. Call it from the background task when the app leaves the screen.
    public func written() async { await writing?.value }

    // MARK: offering

    /// Once at start. `openedByLink`: the app was opened by any link; `isBusy`: a shoot has already begun. Then nothing is asked.
    /// During an event the next guest must not see these photos: when nobody was here for longer than the idle time they are deleted.
    public func check(openedByLink: Bool, isBusy: Bool) {
        guard !openedByLink, !isBusy, !hasShots else { return }
        guard let (session, count) = store.load() else { return }
        let age = now().timeIntervalSince1970 - session.ts / 1000
        guard count > 0, age < RecoveryStore.maxAge, !events.mode.on || age <= Double(events.mode.idle) else { return clear() }
        offer = Offer(count: count, minutes: max(1, Int((age / 60).rounded())))
        if events.mode.on {
            closing = Task { [weak self, sleep] in
                await sleep(60)
                if !Task.isCancelled { self?.offer = nil }
            }
        }
    }

    /// 이어서 하기. `plan` and `needed` belong to the kept frame's layout. nil when no photo could be read.
    public func resume(plan: (_ layout: String) -> (plan: Int, needed: Int)) -> Resumed? {
        closing?.cancel(); offer = nil
        guard let (session, count) = store.load() else { announcer.say(L("사진을 불러오지 못했어요")); return nil }
        var shots: [Shot] = []
        for i in 0..<count {
            guard let image = store.shot(i).flatMap(tools.decode) else { break }
            shots.append(Shot(image: image, takenAt: Date(timeIntervalSince1970: session.ts / 1000)))
        }
        guard !shots.isEmpty else { announcer.say(L("사진을 불러오지 못했어요")); clear(); return nil }
        let (total, needed) = plan(session.cfg.layout)
        var kept = session, seen = Set<Int>()
        kept.selected = Array(session.selected.filter { shots.indices.contains($0) && seen.insert($0).inserted }.prefix(needed))
        hasShots = true; last = kept
        if shots.count < needed {
            continuing = Continuing(taken: shots.count, plan: total, needed: needed)
            announcer.say(L("{0}장을 불러왔어요. 이어서 찍어요", shots.count))
        } else {
            announcer.say(shots.count < total ? L("{0}장을 불러왔어요. {1}장을 골라요", shots.count, needed) : L("찍던 사진을 불러왔어요"))
        }
        return Resumed(session: kept, shots: shots, background: store.background, backdrop: store.backdrop, missing: max(0, needed - shots.count))
    }
    /// After each continued shot. True when that was the last one: open 고르기.
    public func continued() -> Bool {
        guard var state = continuing else { return false }
        state.taken += 1
        continuing = state.taken < state.plan ? state : nil
        if continuing == nil { announcer.say(L("{0}장을 다 찍었어요. {1}장을 골라요", state.plan, state.needed)) }
        return continuing == nil
    }
    /// The person left the camera: the next shoot is a normal one.
    public func stopContinuing() { continuing = nil }
    /// 지우기
    public func discard() { clear(); announcer.say(L("남은 사진을 지웠어요")) }
}
