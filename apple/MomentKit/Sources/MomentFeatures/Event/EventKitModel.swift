import Foundation
import MomentEngine
import MomentServices
import Observation

/// What the host types for a new event frame. The view binds to the texts; too long ones are cut.
public struct EventForm: Equatable, Sendable {
    public private(set) var kind = EventKind.wedding
    /// Frame title, 22 long, required.
    public var name = "" { didSet { Self.cut(&name, 22) } }
    /// "2026-12-25" or ""
    public var date = ""
    /// 20 long, with or without #.
    public var hashtag = "" { didSet { Self.cut(&hashtag, hashtag.hasPrefix("#") ? 21 : 20) } }
    /// 28 long
    public var phrase = EventKind.wedding.phrases[0] { didSet { Self.cut(&phrase, 28) } }
    /// Weddings only, 7 long.
    public var monogram = "" { didSet { Self.cut(&monogram, 7) } }
    public var background = EventKind.wedding.colors.background
    public var accent = EventKind.wedding.colors.accent
    /// PNG or JPEG as a data URL.
    public internal(set) var logo: String?
    /// "행사 앨범에 모으기"
    public var collect = true
    /// "만든 뒤 행사 모드로 고정하기"
    public var lock = false
    public init() {}

    private static func cut(_ text: inout String, _ limit: Int) { if text.utf16.count > limit { text = EventText.cut(text, limit) } }
    public var hasMonogram: Bool { kind == .wedding }
    public var colors: EventKind.Colors {
        get { .init(background, accent) }
        set { background = newValue.background; accent = newValue.accent }
    }
    /// Another kind brings its own phrase and colours, unless the person made own ones.
    public mutating func choose(_ new: EventKind) {
        if phrase.isEmpty || kind.suggested(phrase) { phrase = new.phrases[0] }
        if kind.swatches.contains(colors) { colors = new.colors }
        kind = new
    }
    /// The date for a date picker.
    public var day: Date? {
        get {
            let parts = date.split(separator: "-").compactMap { Int($0) }
            return parts.count == 3 ? Calendar(identifier: .gregorian).date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) : nil
        }
        set { date = newValue.map(EventTexts.isoDay) ?? "" }
    }
    var spec: EventSpec {
        var spec = EventSpec(kind: kind, name: EventText.clean(name, 22))
        spec.date = EventText.date(date); spec.phrase = EventText.clean(phrase, 28); spec.hashtag = EventText.hashtag(hashtag)
        spec.monogram = hasMonogram ? EventText.clean(monogram, 7) : ""
        spec.background = EventText.hex(background, or: kind.colors.background); spec.accent = EventText.hex(accent, or: kind.colors.accent)
        spec.logo = logo
        return spec
    }
}

/// 행사 맞춤: the list of events and the form for a new event frame.
@MainActor @Observable public final class EventKitModel {
    /// The six layouts; every event frame has a picture for each.
    static let layouts = ["strip", "wide", "square", "grid6", "grid6w", "grid9"]

    /// The view binds to it.
    public var form = EventForm()
    public private(set) var nameError: String?
    public private(set) var logoError: String?
    /// A problem of 프레임 만들기.
    public private(set) var error: String?
    public private(set) var isMaking = false
    public private(set) var isDeleting = false

    private let store: EventStore, service: OnlineAlbumService, shelf: any EventFrameShelf, drawing: EventDrawing, tools: any ImageTools
    private let plans: any PlanGate, announcer: any Announcer, stage: any EventStage, mode: EventModeModel, isSignedIn: () -> Bool

    public init(store: EventStore, service: OnlineAlbumService, shelf: any EventFrameShelf, drawing: EventDrawing, tools: any ImageTools, plans: any PlanGate, announcer: any Announcer,
                stage: any EventStage, mode: EventModeModel, isSignedIn: @escaping () -> Bool) {
        self.store = store; self.service = service; self.shelf = shelf; self.drawing = drawing; self.tools = tools
        self.plans = plans; self.announcer = announcer; self.stage = stage; self.mode = mode; self.isSignedIn = isSignedIn
    }

    // MARK: the list

    /// 내 행사, newest first.
    public var events: [EventRecord] { store.events }
    /// "결혼식 · 2026.12.25 · 온라인 앨범 있음 · 사진 12장"
    public func line(_ event: EventRecord) -> String {
        EventTexts.line([event.type.name, EventText.dotted(event.date), event.album == nil ? "" : L("온라인 앨범 있음"), L("사진 {0}장", store.photos(event.id).count)])
    }

    /// 이 프레임으로 찍기. True when the home screen shows it now. Without the plan nothing changes.
    public func use(_ event: EventRecord) async -> Bool {
        guard var cfg = shelf.frame(event.frameId) else {
            announcer.say(L("이 행사 프레임을 찾지 못했어요. 내 프레임에서 지웠다면 새로 만들어 주세요"))
            return false
        }
        guard await plans.require(.studio) else { return false }
        cfg.layout = stage.frame.cfg?.layout ?? cfg.layout
        stage.choose(EventStageFrame(edition: cfg.edition, cfg: cfg))
        announcer.say(L("\"{0}\" 프레임을 적용했어요", event.name))
        return true
    }
    /// 행사 모드로 고정: the frame, then the setup of 행사 모드 with the lock ticked.
    public func lock(_ event: EventRecord) async {
        if store.mode.on { announcer.say(L("행사 모드가 이미 켜져 있어요")); return }
        if await use(event) { await mode.open(lock: true) }
    }
    /// "이 행사 앨범에 모으기" ↔ "앨범에 모으는 중 · 멈추기"
    public func toggleCollecting(_ event: EventRecord) {
        let on = !event.collect
        store.setCollecting(event.id, on)
        announcer.say(on ? L("\"{0}\" 앨범에 모아요", event.name) : L("앨범에 모으기를 멈췄어요"))
    }
    /// 행사 지우기, with its photos and, when the person is logged in, its online album. If that one cannot be deleted now, nothing is: a public album
    /// nobody can reach any more would stay.
    public func delete(_ event: EventRecord) async {
        guard !isDeleting else { return }
        let count = store.photos(event.id).count, online = event.album.flatMap { $0.isOver(at: Date()) ? nil : $0 }
        let parts = [count > 0 ? L("이 기기의 행사 앨범 사진 {0}장도 함께 지워져요.", count) : "",
                     online == nil ? "" : isSignedIn() ? L("온라인 앨범도 지워지고 링크로 볼 수 없게 돼요.") : L("온라인 앨범은 그대로 있어요. 로그인하면 앨범 목록에서 지울 수 있어요."),
                     L("프레임은 내 프레임에 남아요.")]
        guard await announcer.ask(Question(L("\"{0}\" 행사를 지울까요?", event.name), message: parts.filter { !$0.isEmpty }.joined(separator: " "), action: L("지우기"))) else { return }
        isDeleting = true
        defer { isDeleting = false }
        if let online, isSignedIn() {
            do { try await service.delete(album: online.id) } catch { announcer.say(EventTexts.online(error)); return }
        }
        store.remove(event.id)
        announcer.say(L("행사를 지웠어요"))
    }

    // MARK: the form

    public var formTitle: String { store.events.isEmpty ? L("행사 프레임 만들기") : L("새 행사 만들기") }
    /// Three phrases for the chosen kind.
    public var phrases: [String] { form.kind.phrases }
    public var swatches: [EventKind.Colors] { form.kind.swatches }
    /// 세로, 가로, 사각형, and the 6 or 9 photo shape that is chosen on the home screen.
    public var previewLayouts: [String] {
        let now = stage.frame.cfg?.layout ?? "strip"
        return ["strip", "wide", "square"] + (now.hasPrefix("grid") ? [now] : [])
    }
    /// The strip with sample people, at `scale` times the layout units. Empty fields show an example. Draw it again 60 ms after the last change of `form`.
    public func preview(_ layout: String, scale: Double) -> (any CanvasImage)? {
        var spec = form.spec
        if spec.name.isEmpty { spec.name = spec.kind.placeholder }
        return drawing.preview(spec, EventFrame.config(spec, edition: stage.frame.edition, layout: layout), scale)
    }

    /// 로고 넣기: a PNG or JPEG file of up to 20 MB, made small enough to travel inside the frame.
    public func setLogo(_ file: Data) {
        let png = file.starts(with: [0x89, 0x50, 0x4e, 0x47]), jpeg = file.starts(with: [0xff, 0xd8, 0xff])
        logoError = nil
        guard png || jpeg else { logoError = L("PNG나 JPG 파일만 쓸 수 있어요"); return }
        guard file.count <= 20 * 1024 * 1024 else { logoError = L("파일이 너무 커요 (20MB까지)"); return }
        guard let image = tools.decode(file) else { logoError = L("이미지를 읽지 못했어요"); return }
        for side in [512, 384, 256] {
            let small = tools.fitted(image, side: side)
            guard let data = png ? tools.png(small) : tools.jpeg(small, quality: 0.9) else { break }
            let url = "data:image/\(png ? "png" : "jpeg");base64," + data.base64EncodedString()
            if url.count < 900_000 { form.logo = url; return }
        }
        logoError = L("이미지를 읽지 못했어요")
    }
    /// 로고 빼기
    public func removeLogo() { form.logo = nil; logoError = nil }

    /// Something would be lost by leaving the form.
    public var hasInput: Bool { !form.name.isEmpty || !form.monogram.isEmpty || !form.hashtag.isEmpty || !form.date.isEmpty || form.logo != nil }
    /// Leaving the form: asks when something was typed. True when the screen may close; the form is empty then.
    public func leave() async -> Bool {
        if hasInput { guard await announcer.ask(Question(L("작성하던 행사를 지울까요?"), action: L("지우기"))) else { return false } }
        clearForm()
        return true
    }
    private func clearForm() { form = EventForm(); nameError = nil; logoError = nil; error = nil }

    /// 프레임 만들기: a frame in 내 프레임 with a picture for all six layouts, and the event. Answers the event, nil when nothing was made.
    @discardableResult public func create() async -> EventRecord? {
        guard !isMaking else { return nil }
        nameError = nil; error = nil
        let form = form, spec = form.spec
        guard !spec.name.isEmpty else { nameError = L("행사 이름을 넣어 주세요"); return nil }
        guard store.events.count < EventStore.maxEvents else { error = L("행사는 {0}개까지 만들 수 있어요. 안 쓰는 행사를 지워 주세요", EventStore.maxEvents); return nil }
        isMaking = true
        defer { isMaking = false }
        let full = shelf.oldestWhenFull
        if let full {
            guard await announcer.ask(Question(L("내 프레임은 {0}개까지 저장돼요", AppConfig.maxSavedFrames), message: L("가장 오래된 \"{0}\" 프레임을 지우고 저장할까요?", full.name), action: L("지우고 저장"))) else { return nil }
        }
        var pictures: [String: String] = [:]
        do {
            for layout in Self.layouts {
                guard let png = drawing.overlay(spec, layout).flatMap(tools.png) else { shelf.dropPictures(Array(pictures.values)); error = L("프레임을 만들지 못했어요"); return nil }
                pictures[layout] = try shelf.addPicture(png)
                await Task.yield()
            }
            var cfg = EventFrame.config(spec, edition: stage.frame.edition, layout: stage.frame.cfg?.layout ?? "strip"), overlay = FrameConfig.Overlay()
            overlay.pictures = pictures
            cfg.overlay = overlay
            let event = EventRecord(spec, frameID: try shelf.add(cfg, name: spec.name, replacing: full?.id))
            store.add(event)
            if form.collect { store.setCollecting(event.id, true) }
            announcer.say(L("\"{0}\" 프레임을 만들었어요. 내 프레임에도 있어요", event.name))
            clearForm()
            if form.lock { await lock(event) }
            return store.event(event.id)
        } catch {
            shelf.dropPictures(Array(pictures.values))
            self.error = L("저장 공간이 부족해서 행사 정보를 저장하지 못했어요")
            return nil
        }
    }
}

/// The event entries of 함께 › 행사.
@MainActor @Observable public final class EventHubModel {
    private let store: EventStore
    public init(store: EventStore) { self.store = store }
    /// Line under 행사 맞춤.
    public var kitLine: String { store.collecting.map { L("\"{0}\" 앨범에 모으는 중이에요", $0.name) } ?? L("행사 종류에 맞춘 로고·문구 프레임을 만들어요") }
    /// The event 행사 앨범 opens: the collecting one, else the newest. nil: the entry is not there.
    public var album: EventRecord? { store.collecting ?? store.events.first }
    public var isCollecting: Bool { store.collecting != nil }
    public var albumLine: String {
        guard let album else { return "" }
        return isCollecting ? L("\"{0}\" 사진을 모으고 있어요", album.name) : L("\"{0}\" 사진을 모아 보고 내려받아요", album.name)
    }
    /// Line under 행사 모드.
    public var modeLine: String { store.mode.on ? L("켜져 있어요") : L("PIN으로 잠그고 손님을 차례로 맞아요") }
}
