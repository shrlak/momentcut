import Foundation
import MomentEngine
import MomentServices
import Observation

/// The time capsules of this device, for every screen that shows them: home, 갤러리, 갤러리 › 선물 and the finish screen.
@MainActor @Observable public final class CapsulesModel {
    /// What the app does with "다시 찍기": opens the home screen with this frame.
    public struct Frame { public let frame: FrameConfig; public let edition: String; public let pictures: [String: Data] }

    public let store: CapsuleStore
    /// The time all texts here are about; `refresh()` moves it on.
    public private(set) var now: Date
    @ObservationIgnored let library: Library
    @ObservationIgnored let keeper: GalleryKeeper
    @ObservationIgnored let images: any ImageTools
    @ObservationIgnored let drawing: any KeepsakeDrawing
    @ObservationIgnored let device: any ReminderDevice
    @ObservationIgnored let sharing: any SharingDevice
    @ObservationIgnored let system: any SystemDevice
    @ObservationIgnored let saver: PhotoSaver
    @ObservationIgnored let outbox: Outbox
    @ObservationIgnored let talk: any Announcer
    @ObservationIgnored let useFrame: (Frame) -> Void
    @ObservationIgnored let isEvent: () -> Bool
    @ObservationIgnored let clock: () -> Date

    /// `useFrame` makes this the current frame and opens 촬영.
    public init(store: CapsuleStore, library: Library, keeper: GalleryKeeper, images: any ImageTools, drawing: any KeepsakeDrawing, device: any ReminderDevice, sharing: any SharingDevice, system: any SystemDevice,
                saver: PhotoSaver, outbox: Outbox, announcer: any Announcer, isEvent: @escaping () -> Bool = { false }, clock: @escaping () -> Date = { Date() }, useFrame: @escaping (Frame) -> Void) {
        self.store = store; self.library = library; self.keeper = keeper; self.images = images; self.drawing = drawing; self.device = device; self.sharing = sharing; self.system = system
        self.saver = saver; self.outbox = outbox; talk = announcer; self.isEvent = isEvent; self.clock = clock; self.useFrame = useFrame; now = clock()
    }

    /// Call it at the start, when the app comes back to the front, and every 10 minutes while it is open: a capsule opens at midnight.
    public func refresh() { now = clock() }
    /// Sets the notifications again: at the start (a restored phone has none) and after every change.
    public func scheduleReminders() async {
        let waiting = store.capsules.filter { $0.state == .waiting && !$0.isOpen(clock()) }.sorted { $0.due < $1.due }
        // The system keeps at most 64 for the whole app.
        await device.schedule(waiting.prefix(40).map {
            Reminder(id: $0.id, title: L("타임캡슐이 열렸어요"), body: L("1년 전 오늘 찍은 “{0}”, 같은 프레임으로 다시 찍어 봐요", $0.title), url: KeepsakeLink.capsule($0.id).url, day: $0.due)
        })
    }

    /// Open capsules that wait to be taken again; none during an event.
    public var open: [Capsule] { isEvent() ? [] : store.due(now) }
    /// The note on the home screen and above the gallery; nil when nothing is open. A tap opens `open[0]`, or the list when there are several.
    public var note: (title: String, text: String)? {
        guard let first = open.first else { return nil }
        if open.count > 1 { return (L("타임캡슐 {0}개가 열렸어요", open.count), L("같은 프레임으로 다시 찍어 봐요")) }
        // Only on the day itself it is "one year ago today".
        return (L("타임캡슐이 열렸어요"), first.daysLeft(now) == 0 ? L("1년 전 오늘 찍은 “{0}”, 같은 프레임으로 다시 찍어 봐요", first.title) : L("{0}에 찍은 “{1}”, 같은 프레임으로 다시 찍어 봐요", AppText.day(first.created), first.title))
    }
    /// "D-120 · 2027년 12월 29일"
    public func line(_ capsule: Capsule) -> String {
        capsule.state == .done ? L("다시 찍었어요") : capsule.isOpen(now) ? L("열렸어요. 다시 찍어 봐요") : "D-\(capsule.daysLeft(now)) · \(AppText.day(capsule.due.start))"
    }
    /// The capsule that is being taken again; the finish screen then offers 작년과 나란히 보기 (12 hours).
    public var redoing: Capsule? { isEvent() ? nil : store.redoing(now) }

    public func maker(for photo: FinishedPhoto, title: String = "") -> CapsuleMakerModel { CapsuleMakerModel(self, photo: photo, title: title) }
    /// nil when the capsule is not on this device; the person is told so.
    public func model(_ id: String) -> CapsuleModel? {
        guard store.capsule(id) != nil else { talk.say(L("이 기기에는 그 타임캡슐이 없어요. 타임캡슐을 만든 기기에서 열어 주세요")); return nil }
        refresh()
        return CapsuleModel(self, id: id)
    }
    public func comparison(with photo: FinishedPhoto) -> CapsuleCompareModel? { redoing.map { CapsuleCompareModel(self, id: $0.id, today: photo) } }

    /// Answers whether it was deleted.
    @discardableResult public func delete(_ id: String) async -> Bool {
        guard let capsule = store.capsule(id), await talk.ask(Question(L("타임캡슐을 지울까요?"), message: L("갤러리의 사진은 그대로 남아요."), action: L("타임캡슐 지우기"))) else { return false }
        do { try store.remove(id) } catch { talk.say(L("지우지 못했어요. 다시 해 주세요")); return false }
        if let photo = capsule.libId { try? library.mark(photo, capsule: nil) }
        await scheduleReminders()
        talk.say(L("지웠어요"))
        return true
    }
    func addToCalendar(_ capsule: Capsule) async {
        let event = CalendarEvent(capsule: capsule)
        switch await device.addToCalendar(event) {
        case .added: talk.say(L("캘린더에 넣었어요"))
        case .cancelled: break
        case .denied: if await talk.ask(Question(L("캘린더 접근이 꺼져 있어요"), message: L("설정 › Moment Cut에서 캘린더 권한을 켜 주세요."), action: L("설정 열기"), destructive: false)) { system.openAppSettings() }
        case .failed: talk.say(L("캘린더에 넣지 못했어요. 다시 해 주세요"))
        }
    }
    /// 캘린더 파일: for a calendar that is not on this device.
    func shareCalendarFile(_ capsule: Capsule) async {
        guard let file = try? outbox.only(CalendarEvent(capsule: capsule).ics(now: clock()), name: "momentcut-타임캡슐.ics", type: "text/calendar"), await sharing.deliver([file], title: capsule.title) != .failed else { talk.say(L("저장하지 못했어요")); return }
    }
}

/// 타임캡슐 담기: keeps the finished photo with its frame until the same day next year.
@MainActor @Observable public final class CapsuleMakerModel: Identifiable {
    public enum State: Equatable { case editing, saving, done(Capsule), failed(String) }
    public let photo: FinishedPhoto
    public var title: String { didSet { let cut = title.limited(Capsule.titleLength); if cut != title { title = cut } } }
    public var note = "" { didSet { let cut = note.limited(Capsule.noteLength); if cut != note { note = cut } } }
    public private(set) var state = State.editing
    /// After `create()`: a notification will come on the day. When false, offer the calendar.
    public private(set) var willRemind = false
    @ObservationIgnored private let capsules: CapsulesModel
    init(_ capsules: CapsulesModel, photo: FinishedPhoto, title: String) { self.capsules = capsules; self.photo = photo; self.title = title }

    public var introText: String { L("이 네컷을 담아 두고, 1년 뒤 같은 날 같은 프레임으로 다시 찍어요. 그날 작년 사진과 나란히 볼 수 있어요.") }
    /// "2027년 12월 29일에 열려요"
    public var dateText: String { L("{0}에 열려요", AppText.day(Day.nextYear(after: capsules.clock()).start)) }
    /// "2027년 12월 29일"
    public var dayText: String { AppText.day(Day.nextYear(after: capsules.clock()).start) }
    public var placeText: String { L("사진과 타임캡슐은 이 기기에만 보관돼요.") }
    public var doneText: String { willRemind ? L("타임캡슐에 담았어요. 그날 알림이 와요.") : L("타임캡슐에 담았어요. 캘린더에 넣어 두면 그날 알림이 와요.") }

    public func create() async {
        switch state { case .saving, .done: return; default: state = .saving }
        await Task.yield()
        guard let copy = capsules.images.galleryCopy(photo.image) else { state = .failed(L("담지 못했어요. 다시 해 주세요.")); return }
        // The gallery gets the photo too, but a full gallery does not stop a capsule: it has its own copy.
        let kept = capsules.keeper.keep(photo, .capsule)
        do {
            let capsule = try capsules.store.create(photo: copy.photo, thumbnail: copy.thumbnail, width: photo.width, height: photo.height, title: title, note: note, frame: photo.frame,
                                                    edition: photo.edition, pictures: photo.pictures, galleryPhoto: kept?.id, now: capsules.clock())
            if let kept { try? capsules.library.mark(kept.id, capsule: .init(id: capsule.id, due: capsule.due)) }
            willRemind = await capsules.device.allowNotifications()
            await capsules.scheduleReminders()
            state = .done(capsule)
        } catch { state = .failed(error as? LibraryError == .noSpace ? L("기기 저장 공간이 부족해서 타임캡슐을 담지 못했어요") : L("담지 못했어요. 다시 해 주세요.")) }
    }
    public func addToCalendar() async { if case .done(let capsule) = state { await capsules.addToCalendar(capsule) } }
    public func shareCalendarFile() async { if case .done(let capsule) = state { await capsules.shareCalendarFile(capsule) } }
}

/// One capsule: closed, open, or taken again already.
@MainActor @Observable public final class CapsuleModel: Identifiable {
    public enum State: Equatable {
        /// Show the picture blurred.
        case closed, open, done
        /// It was deleted.
        case gone
    }
    public let id: String
    @ObservationIgnored private let capsules: CapsulesModel
    init(_ capsules: CapsulesModel, id: String) { self.capsules = capsules; self.id = id }

    public var capsule: Capsule? { capsules.store.capsule(id) }
    public var state: State { capsule.map { $0.state == .done ? .done : $0.isOpen(capsules.now) ? .open : .closed } ?? .gone }
    public var title: String { capsule?.title ?? "" }
    public var stateText: String {
        guard let capsule else { return "" }
        switch state {
        case .closed: return L("D-{0} · {1}에 열려요", capsule.daysLeft(capsules.now), AppText.day(capsule.due.start))
        case .open: return L("열렸어요")
        case .done: return L("다시 찍었어요")
        case .gone: return ""
        }
    }
    public var keptText: String { guard let capsule else { return "" }; return state == .closed ? L("{0}에 담았어요. 그날까지는 흐리게 보여요.", AppText.day(capsule.created)) : L("{0}에 담았어요.", AppText.day(capsule.created)) }
    /// Secret until the day.
    public var note: String { state == .closed ? "" : capsule?.note ?? "" }
    /// A closed capsule only gives its small picture; the view blurs it.
    public var pictureURL: URL? { capsule.map { state == .closed ? capsules.store.thumbnailURL($0) : capsules.store.photoURL($0) } }
    public var pictureLabel: String { state == .closed ? L("아직 열리지 않은 타임캡슐") : capsule.map { L("{0}에 찍은 네컷", AppText.day($0.created)) } ?? "" }
    public var redoText: String { state == .done ? L("한 번 더 찍기") : L("같은 프레임으로 다시 찍기") }

    /// Puts last year's frame on the home screen. For 12 hours the finish screen then offers the comparison.
    public func redo() {
        guard let capsule, state == .open || state == .done else { return }
        do { try capsules.store.startRedo(id, now: capsules.clock()) } catch { capsules.talk.say(L("프레임을 열지 못했어요")); return }
        capsules.refresh()
        capsules.useFrame(.init(frame: capsule.cfg, edition: capsule.edition, pictures: capsules.store.pictures(capsule)))
        capsules.talk.say(L("작년 프레임을 골라 뒀어요. 촬영을 시작해 주세요"))
    }
    public func addToCalendar() async { if let capsule { await capsules.addToCalendar(capsule) } }
    public func shareCalendarFile() async { if let capsule { await capsules.shareCalendarFile(capsule) } }
    public func delete() async -> Bool { await capsules.delete(id) }
}

/// 작년과 나란히 보기: last year's photo and today's in one picture.
@MainActor @Observable public final class CapsuleCompareModel: Identifiable {
    public enum State: Equatable { case drawing, ready, failed(String) }
    public let id: String
    public let today: FinishedPhoto
    public private(set) var state = State.drawing
    public private(set) var picture: (any CanvasImage)?
    public private(set) var isSaving = false
    public private(set) var isSaved = false
    @ObservationIgnored private let capsules: CapsulesModel
    @ObservationIgnored private var kept = false
    init(_ capsules: CapsulesModel, id: String, today: FinishedPhoto) { self.capsules = capsules; self.id = id; self.today = today }

    public var capsule: Capsule? { capsules.store.capsule(id) }
    public var title: String { L("{0} · 1년 전과 오늘", capsule?.title ?? "") }
    public var noteText: String { capsule.map { $0.note.isEmpty ? "" : L("작년의 메모: “{0}”", $0.note) } ?? "" }

    public func draw() async {
        guard let capsule else { state = .failed(L("타임캡슐을 찾지 못했어요")); return }
        state = .drawing
        await Task.yield()
        guard let before = capsules.store.photo(capsule).flatMap(capsules.images.decode) else { state = .failed(L("작년 사진을 이 기기에서 찾지 못했어요")); return }
        picture = capsules.drawing.sideBySide(before, today.image, title: capsule.title, taken: capsule.createdDate, now: capsules.clock())
        state = .ready
    }
    /// Saves the picture to Photos. The gallery keeps it and today's photo once; the capsule is finished only when saving worked.
    public func save() async { await out { if case .saved = await self.capsules.saver.save([$0]) { true } else { false } } }
    public func share() async {
        await out { file in
            let result = await self.capsules.sharing.share(ShareContent(files: [file], title: self.title))
            if result == .failed { self.capsules.talk.say(L("공유하지 못했어요")) }
            return result == .shared
        }
    }
    private func out(_ send: @MainActor (OutgoingFile) async -> Bool) async {
        guard state == .ready, !isSaving, let picture, let capsule else { return }
        isSaving = true
        defer { isSaving = false }
        guard let copy = capsules.images.galleryCopy(picture), let file = try? capsules.outbox.only(copy.photo, name: "momentcut-1년전과오늘.jpg", type: "image/jpeg") else { capsules.talk.say(L("저장하지 못했어요")); return }
        guard await send(file) else { return }
        isSaved = true
        capsules.keeper.keep(today, .save)
        var comparison: String?
        if !kept, !capsules.isEvent() {
            comparison = try? capsules.library.add(copy.photo, thumbnail: copy.thumbnail, width: Int(picture.pixelWidth), height: Int(picture.pixelHeight), layout: "compare", edition: capsule.edition, via: KeepReason.compare.rawValue).id
            kept = comparison != nil
        }
        do { try capsules.store.finish(id, comparison: comparison, now: capsules.clock()) } catch { capsules.talk.say(L("기기 저장 공간이 부족해요")) }
        capsules.refresh()
    }
    /// 또 1년 뒤에 담기: today's photo in a new capsule with the same name.
    public func again() -> CapsuleMakerModel { capsules.maker(for: today, title: capsule?.title ?? "") }
}
