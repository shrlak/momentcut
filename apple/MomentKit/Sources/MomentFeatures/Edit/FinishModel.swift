import Foundation
import MomentEngine
import MomentServices
import Observation

/// 완성: saves, shares, sends and prints the finished strip, and opens what else can be made of it.
@MainActor @Observable public final class FinishModel: WorkModel {
    /// The windows of this screen. Each one brings its model.
    public enum Sheet: Identifiable {
        case save, qr(QRSendModel), motion(MotionModel), flipbook(FlipbookModel), card(CardMakerModel), message(MessageMakerModel), gift(GiftMakerModel), capsule(CapsuleMakerModel), tilt(TiltModel), outfit(OutfitModel), compare(CapsuleCompareModel)
        /// "저장하지 않은 사진이에요"
        case startOver
        public var id: String {
            switch self {
            case .save: "save"
            case .qr: "qr"
            case .motion: "motion"
            case .flipbook: "flipbook"
            case .card: "card"
            case .message: "message"
            case .gift: "gift"
            case .capsule: "capsule"
            case .tilt: "tilt"
            case .outfit: "outfit"
            case .compare: "compare"
            case .startOver: "startOver"
            }
        }
    }
    /// 더 만들기, in the order of the list
    public enum Extra: String, CaseIterable, Identifiable, Sendable {
        case motion, flipbook, card, message, gift, capsule, tilt, outfit
        public var id: String { rawValue }
        public var name: String {
            switch self {
            case .motion: L("움직이는 네컷")
            case .flipbook: L("플립북")
            case .card: L("카드")
            case .message: L("메시지")
            case .gift: L("선물 링크")
            case .capsule: L("타임캡슐")
            case .tilt: L("입체 사진")
            case .outfit: L("옷에 어울리는 색")
            }
        }
    }

    public let work: StripWork
    public var session: ShootSession { work.session }
    public let motion: MotionModel, flipbook: FlipbookModel
    /// Close it with `closeSheet()`; when a swipe has already closed it, setting nil does the same.
    public var sheet: Sheet? { didSet { if oldValue?.id != sheet?.id, let oldValue { closed(oldValue) } } }
    /// 저장, 공유, 복사 or 인쇄 is at work.
    public private(set) var isBusy = false
    /// 촬영 영상도 함께 in the window 저장
    public var includesFilm = false
    /// 움직임 줄이기 of the system; the view sets it.
    @ObservationIgnored public var reduceMotion = false

    private var keptSignature: String?
    @ObservationIgnored private var savedSignature: String?
    @ObservationIgnored private var qr: (shoot: UUID, model: QRSendModel)?
    @ObservationIgnored private var oldQR: QRSendModel?
    @ObservationIgnored private unowned let app: AppModel
    @ObservationIgnored private let shoot: ShootModel
    @ObservationIgnored private let devices: EditDevices
    @ObservationIgnored private let parts: MakingParts
    @ObservationIgnored private let clock: TogetherClock
    @ObservationIgnored private let now: () -> Date

    init(_ app: AppModel, shoot: ShootModel, work: StripWork, devices: EditDevices, clock: TogetherClock = .real, now: @escaping () -> Date = Date.init) {
        self.app = app; self.shoot = shoot; self.work = work; self.devices = devices; self.clock = clock; self.now = now
        weak var me: FinishModel?
        parts = MakingParts(work: work, video: devices.video, person: devices.person, store: app.devices.store, talk: app.announcements, preferences: app.preferences,
                            isGuest: { [unowned app] in app.duo.role == .guest }, save: { file in await me?.save(made: file) ?? false }, now: now)
        motion = MotionModel(parts); flipbook = FlipbookModel(parts)
        me = self
    }

    // MARK: the screen

    /// The screen appeared, for the first time or again.
    func opened() {
        work.settle(); work.endStep(); work.rest()
        if qr?.shoot != session.id { endQR() }
        if app.preferences.values.autoSave, !isEvent, savedSignature != work.signature { Task { await save() } }
    }
    /// The finished strip as it is saved.
    public func picture(scale: Double) -> any CanvasImage { work.strip(scale: scale) }
    /// 꾸미기로
    public func backToEditing() { sheet = nil; shoot.openEditor() }
    var isEvent: Bool { app.eventMode.isOn }
    /// Nobody has taken this picture out of the app yet.
    public var isKept: Bool { keptSignature == work.signature }

    // MARK: 저장

    /// The format of the big button; 설정 › 사진과 저장 changes it too.
    public var format: Preferences.SaveFormat { get { app.preferences.values.saveFormat } set { app.preferences.values.saveFormat = newValue } }
    public func openSaving() { sheet = .save }
    /// 사진 저장: twice the size of the layout, into the album. True when it is there.
    @discardableResult public func save(_ format: Preferences.SaveFormat? = nil) async -> Bool {
        guard let photo = await photo() else { return false }
        isBusy = true
        defer { isBusy = false }
        app.outbox.empty()
        guard let file = file(photo, format ?? self.format) else { say(L("저장에 실패했어요")); return false }
        let saved = await app.saver.save([file] + (includesFilm ? film.map { [$0] } ?? [] : []))
        if case .saved = saved { savedSignature = photo.signature; left(photo, .save) } else { done() }
        if case .saved = saved { if case .save = sheet { sheet = nil }; return true }
        return false
    }
    /// Exactly the picture of the website: PNG, or JPEG with quality .93 on white.
    private func file(_ photo: FinishedPhoto, _ format: Preferences.SaveFormat) -> OutgoingFile? {
        let name = "momentcut-\(AppText.stamp(now()))", images = app.devices.images
        switch format {
        case .png: return images.png(photo.image).flatMap { try? app.outbox.put($0, name: name + ".png", type: "image/png") }
        case .jpg: return images.jpeg(onWhite(photo.image, Int(photo.image.pixelWidth), Int(photo.image.pixelHeight)), quality: 0.93).flatMap { try? app.outbox.put($0, name: name + ".jpg", type: "image/jpeg") }
        }
    }
    /// The finished photo. A message whose code is still on its way is waited for; without the code it is only used after a question.
    private func photo() async -> FinishedPhoto? {
        guard !isBusy, session.isComplete else { return nil }
        isBusy = true
        let ready = await app.maker.waitForUpload()
        isBusy = false
        if !ready, app.maker.isAvailable {
            guard await app.announcements.ask(Question(L("메시지 QR이 아직 없어요"), message: app.maker.statusText, action: L("QR 없이 계속"), destructive: false)) else { return nil }
        }
        guard let photo = work.finished() else { say(L("저장에 실패했어요")); return nil }
        return photo
    }
    /// The picture left the app: a copy goes into 갤러리, the event album takes it, and nobody has to be warned any more.
    private func left(_ photo: FinishedPhoto, _ reason: KeepReason) {
        keptSignature = photo.signature
        app.keeper.used(photo, reason)
        Task { await app.maker.photoWasSaved(photo) }
        done()
    }
    private func done() { app.collector.sent(); app.eventMode.finished() }
    private func say(_ text: String) { app.announcements.say(text) }

    /// 원본 8장 저장: every shot without frame, filter and mark. Not in 행사 모드, where they are the guests' own.
    public var canSaveOriginals: Bool { !isEvent && !session.shots.isEmpty }
    public var originalsName: String { L("원본 {0}장 저장", session.shots.count) }
    public func saveOriginals() async {
        guard canSaveOriginals, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        app.outbox.empty()
        let stamp = AppText.stamp(now())
        let files = session.shots.enumerated().compactMap { i, shot in
            app.devices.images.jpeg(shot.image, quality: 0.92).flatMap { try? app.outbox.put($0, name: "momentcut-raw-\(i + 1)-\(stamp).jpg", type: "image/jpeg") }
        }
        guard files.count == session.shots.count else { return say(L("저장에 실패했어요")) }
        await app.saver.save(files)
    }

    /// 촬영 영상: the film that was made while shooting
    public var filmReason: String? { session.video == nil ? L("{0}장을 한 번에 찍으면 촬영 영상이 생겨요", session.total) : nil }
    private var film: OutgoingFile? { session.video.map { OutgoingFile(name: "momentcut-\(AppText.stamp(now())).mp4", type: "video/mp4", url: $0) } }
    public func saveFilm() async {
        guard let film, !isBusy else { if let filmReason { say(filmReason) }; return }
        isBusy = true
        defer { isBusy = false }
        await app.saver.save([film])
        done()
    }
    /// A film or GIF from 더 만들기
    private func save(made: FileMaker.File) async -> Bool {
        app.outbox.empty()
        guard let file = try? app.outbox.put(made.data, name: made.name, type: made.type) else { say(L("저장에 실패했어요")); return false }
        let saved = await app.saver.save([file])
        done()
        if case .saved = saved { return true }
        return false
    }

    // MARK: 공유, 복사, 인쇄

    /// 공유: the picture in the chosen format, with the system's sheet
    public func share() async {
        guard let photo = await photo() else { return }
        isBusy = true
        defer { isBusy = false }
        app.outbox.empty()
        guard let file = file(photo, format) else { return say(L("저장에 실패했어요")) }
        switch await app.devices.sharing.share(ShareContent(files: [file])) {
        case .shared: left(photo, .share)
        case .cancelled: done()
        case .failed: say(L("공유하지 못했어요. 다시 해 주세요")); done()
        }
    }
    /// 복사하기
    public func copy() async {
        guard let photo = await photo() else { return }
        guard let png = app.devices.images.png(photo.image), devices.pasteboard.copy(png: png) else { return say(L("복사하지 못했어요. 저장해 주세요")) }
        say(L("사진을 복사했어요. 카톡이나 메시지에 붙여 넣어 보세요"))
        left(photo, .copy)
    }
    /// 인쇄. Paper and pairs of strips are decided by `StripPrintModel`.
    public func print() async {
        guard let photo = await photo() else { return }
        isBusy = true
        defer { isBusy = false }
        if await app.stripPrint.print(layout: photo.layout, picture: { photo.image }) { left(photo, .print) } else { done() }
    }

    // MARK: 손님 폰으로 찍기

    /// This phone is a guest of an event: the big button sends the strip to the host's screen.
    public var guest: GuestModel? { app.guest.isGuest ? app.guest : nil }
    /// 행사 갤러리로 보내기
    public func sendToHost() async {
        guard let guest, !guest.isBusy, let photo = await photo() else { return }
        await guest.send { app.devices.images.png(photo.image) }
        if guest.sending == .sent { left(photo, .share) }
    }

    // MARK: QR로 보내기

    /// One code for the whole time these photos are worked on: it also works after the window was closed, and always sends the strip as it is then.
    public func openQR() async {
        guard session.isComplete else { return }
        if qr?.shoot != session.id { endQR() }
        if qr == nil {
            let id = session.id
            let model = QRSendModel(rooms: app.rooms, network: app.devices.network, system: app.devices.system, edition: { [weak self] in self?.session.edition ?? "" }, files: { [weak self] in await self?.filesToSend(id) ?? [] }, clock: clock)
            qr = (id, model)
            watch(model)
        }
        sheet = .qr(qr!.model)
        app.eventMode.qrOpened()
        await qr?.model.open()
    }
    /// Photo, film, moving photos, flipbook: the order of the website. Files that show an older version stay here.
    func filesToSend(_ shoot: UUID) async -> [SendFile] {
        // The next person's photos must not go out through an old code.
        guard session.id == shoot else { return [] }
        _ = await app.maker.waitForUpload()
        guard session.id == shoot, let photo = work.finished(), let png = app.devices.images.png(photo.image) else { return [] }
        let stamp = AppText.stamp(now()), signature = photo.signature
        var files = [SendFile(name: "momentcut-\(stamp).png", type: "image/png", data: png)]
        if let url = session.video, let data = try? Data(contentsOf: url) { files.append(SendFile(name: "momentcut-\(stamp).mp4", type: "video/mp4", data: data)) }
        for made in [motion.gif.current(signature), motion.film.current(signature), flipbook.current] { if let made { files.append(SendFile(name: made.name, type: made.type, data: made.data)) } }
        return files
    }
    private func watch(_ model: QRSendModel) {
        withObservationTracking { _ = model.state } onChange: { [weak self, weak model] in
            Task { @MainActor [weak self, weak model] in
                guard let self, let model, qr?.model === model else { return }
                watch(model)
                if model.state == .sent, let photo = work.finished() { left(photo, .qr) }
                if case .qr = sheet { app.eventMode.qrSending(model.state == .sending) }
            }
        }
    }
    /// The code stops working; a phone that is receiving right now gets the rest first.
    private func endQR() {
        oldQR?.end(); oldQR = nil
        if qr?.model.state == .sending { oldQR = qr?.model } else { qr?.model.end() }
        qr = nil
    }

    // MARK: 워터마크

    /// The free plan's small "Moment Cut" on photos and films
    public var hasMark: Bool { work.hasMark }
    /// 워터마크 없애기: shows the plans. The picture has none as soon as the plan is there.
    public func removeMark() async { if await app.account.plans.require(.nomark) { work.rest() } }

    // MARK: 더 만들기

    /// The time capsule and the gift are for the person's own photos: not in 행사 모드 and not on the friend's side of 같이 찍기.
    public var extras: [Extra] {
        Extra.allCases.filter {
            switch $0 {
            case .gift, .capsule: !isEvent && app.duo.role != .guest
            case .message: app.maker.isAvailable
            default: true
            }
        }
    }
    /// Why it does not work now, for the line under its name; nil when it does. 움직이는 네컷 opens all the same and explains it.
    public func reason(_ extra: Extra) -> String? {
        switch extra {
        case .motion: motion.reason
        case .flipbook: flipbook.reason
        default: session.isComplete ? nil : L("먼저 사진을 {0}장 골라 주세요", session.needed)
        }
    }
    public func open(_ extra: Extra) async {
        if extra != .motion, let reason = reason(extra) { return say(reason) }
        switch extra {
        case .motion: sheet = .motion(motion); await motion.open(reduceMotion: reduceMotion)
        case .flipbook: sheet = .flipbook(flipbook); await flipbook.open(reduceMotion: reduceMotion, side: 720)
        case .card:
            guard let photo = await photo() else { return }
            sheet = .card(CardMakerModel(photo: photo, drawing: app.devices.keepsakeDrawing, images: app.devices.images, sharing: app.devices.sharing, printer: app.devices.printer, store: app.devices.store, outbox: app.outbox,
                                         announcer: app.announcements))
        case .message: sheet = .message(app.maker); await app.maker.open()
        case .gift:
            guard let photo = await photo() else { return }
            sheet = .gift(GiftMakerModel(photo: photo, gifts: app.giftService, store: app.devices.store, images: app.devices.images, sharing: app.devices.sharing, system: app.devices.system, outbox: app.outbox,
                                         announcer: app.announcements))
        case .capsule:
            guard let photo = await photo() else { return }
            sheet = .capsule(app.capsules.maker(for: photo, title: session.frame.titleText))
        case .tilt:
            let tilt = TiltModel(parts, sensor: devices.motion)
            tilt.reduceMotion = reduceMotion
            sheet = .tilt(tilt)
            await tilt.open()
        case .outfit: let outfit = OutfitModel(parts); sheet = .outfit(outfit); await outfit.open()
        }
    }
    /// 작년과 나란히 보기: only while a time capsule is being taken again
    public var canCompare: Bool { app.capsules.redoing != nil }
    public func openComparison() async {
        guard let photo = await photo(), let comparison = app.capsules.comparison(with: photo) else { return }
        sheet = .compare(comparison)
    }
    public func closeSheet() { sheet = nil }
    private func closed(_ sheet: Sheet) {
        switch sheet {
        case .qr(let model): model.close(); app.eventMode.qrClosed()
        case .motion: motion.close()
        case .flipbook: flipbook.close()
        case .tilt(let tilt): tilt.close()
        case .message(let maker): Task { await maker.close() }; work.rest()
        default: break
        }
    }

    // MARK: 새로 찍기

    /// 새로 찍기. Asks only when the photo was neither saved nor sent (`sheet == .startOver`). In 행사 모드 it makes room for the next guest.
    public func startOver() {
        if isEvent { return app.eventMode.nextGuest() }
        if isKept { startNew() } else { sheet = .startOver }
    }
    /// 저장하고 새로 찍기. When saving does not work, everything stays.
    public func saveAndStartOver() async { sheet = nil; if await save() { startNew() } }
    /// 저장하지 않고 새로 찍기
    public func startOverWithoutSaving() { sheet = nil; startNew() }
    private func startNew() {
        endQR(); motion.forget(); flipbook.forget()
        app.collector.finish()
        app.keeper.startSession(); app.maker.startSession(); app.recovery.clear()
        shoot.startOver(nil)
        app.showHome()
        keptSignature = nil; savedSignature = nil
    }

    // MARK: keys and window

    /// Nothing is lost by closing: 이어서 하기 keeps the photos.
    public func mayClose() async -> Bool { true }
    public func closed() { sheet = nil }
    public func perform(_ command: KeyCommand) {
        switch command {
        case .save: Task { await save() }
        case .print: Task { await print() }
        case .undo: _ = work.undo()
        case .redo: _ = work.redo()
        case .cancel: sheet = nil
        default: break
        }
    }
    public var hasSelection: Bool { false }
    public var canUndo: Bool { work.canUndo }
    public var canRedo: Bool { work.canRedo }
}
