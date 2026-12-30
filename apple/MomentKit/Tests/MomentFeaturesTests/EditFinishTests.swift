import Foundation
@testable import MomentEngine
@testable import MomentFeatures
@testable import MomentServices
import Testing

/// The whole app around 꾸미기 and 완성.
@MainActor final class FinishWorld {
    let app: AppModel, shoot: ShootModel, parts: EditParts, edit: EditModel, finish: FinishModel
    let photos = PreviewPhotos(), sharing = PreviewSharing(), printer = PreviewPrinter(), network = PreviewNetwork(isAutomatic: true)
    let person = PreviewPerson(), video = PreviewVideo(), motion = PreviewMotion(), pasteboard = PreviewPasteboard()
    init(clips: Bool = false, prepare: (AppModel) -> Void = { _ in }) {
        Localizer.shared.language = .ko
        var devices = Devices.preview
        devices.store = MemoryStore(); devices.secrets = MemoryStore()
        devices.files = FileStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("finish-\(UUID())"))
        devices.photos = photos; devices.sharing = sharing; devices.printer = printer; devices.network = network
        var own = EditDevices.preview
        own.person = person; own.video = video; own.motion = motion; own.pasteboard = pasteboard
        let parts = EditParts(devices: own, now: { Date(timeIntervalSince1970: 1_798_513_200) }, sleep: { _ in })
        self.parts = parts
        var makers = Makers(shooting: { _ in PreviewShooting() }, edit: parts.edit, finish: parts.finish, studio: { _, _ in PreviewWork() })
        makers.shooting = ShootModel.maker(camera: PreviewCamera(), hand: PreviewHand(), voice: PreviewVoice(), usesTouch: false)
        app = AppModel(devices: devices, makers: makers)
        shoot = app.shooting as! ShootModel
        app.keeper.delay = .zero
        prepare(app)
        let session = shoot.session
        for i in 0..<8 {
            let shot = Shot(image: StubImage("shot\(i)", 1280, 960))
            session.add(shot)
            if clips {
                let frame = PixelData(width: Motion.FW, height: Motion.FH)
                session.motion.shutter(i, shot: shot.id, now: frame)
                for _ in 0..<Motion.POST { session.motion.tick(frame, isShooting: true) }
            }
        }
        session.choose([0, 1, 2, 3])
        shoot.openEditor()
        edit = app.editModel() as! EditModel
        edit.finish()
        finish = app.finishModel() as! FinishModel
        finish.motion.makeGif = { _, progress in progress(1, 1) ? Data("motion".utf8) : nil }
        finish.flipbook.makeGif = { pages, _, _, progress in progress(0.5, 0) ? Data("book\(pages.list.count)\(pages.isMotion)".utf8) : nil }
    }
    var said: String? { app.announcements.notice?.text }
    var kept: Int { app.library.all.count }
    func answer(_ yes: Bool, _ work: @escaping @MainActor () async -> Void) async {
        let task = Task { await work() }
        for _ in 0..<50 where app.announcements.question == nil { await eventSettle() }
        app.announcements.answer(yes)
        await task.value
    }
}
let stampOfTests = AppText.stamp(Date(timeIntervalSince1970: 1_798_513_200))

@Suite(.serialized) @MainActor struct EditFinishTests {
    // MARK: saving

    @Test func savesWithTheNamesOfTheWebsite() async {
        let f = FinishWorld(), m = f.finish
        #expect(f.shoot.place == .finish && f.shoot.work === m && f.app.editModel() === f.edit && !m.isKept)
        #expect(await m.save())
        #expect(f.photos.added.map { $0.files.map(\.name) } == [["momentcut-\(stampOfTests).png"]] && f.photos.added[0].album == "Moment Cut" && f.photos.added[0].files[0].type == "image/png")
        m.format = .jpg
        #expect(await m.save() && f.app.preferences.values.saveFormat == .jpg)
        #expect(f.photos.added[1].files[0].name == "momentcut-\(stampOfTests).jpg" && f.photos.added[1].files[0].type == "image/jpeg")
        await eventSettle()
        // Two formats of one picture are one photo in the gallery.
        #expect(m.isKept && f.kept == 1)
        f.edit.choose(filter: "mono")
        #expect(!m.isKept)
    }
    @Test func savingFails() async {
        let f = FinishWorld(), m = f.finish
        f.photos.fails = true
        #expect(await !m.save() && !m.isKept && !m.isBusy && f.said == "사진첩에 저장하지 못했어요. 다시 시도해 주세요")
        f.photos.fails = false; f.photos.access = .denied
        await f.answer(false) { _ = await m.save() }
        #expect(!m.isKept && f.kept == 0)
    }
    @Test func theFilmGoesAlongWhenWanted() async throws {
        let f = FinishWorld(), m = f.finish
        #expect(m.filmReason == "8장을 한 번에 찍으면 촬영 영상이 생겨요")
        await m.saveFilm()
        #expect(f.said == m.filmReason && f.photos.added.isEmpty)
        f.shoot.session.setVideo(URL(fileURLWithPath: "/film.mp4"))
        m.includesFilm = true
        await m.save()
        #expect(f.photos.added[0].files.map(\.name) == ["momentcut-\(stampOfTests).png", "momentcut-\(stampOfTests).mp4"])
        await m.saveFilm()
        #expect(f.photos.added[1].files.map(\.type) == ["video/mp4"] && m.filmReason == nil)
    }
    @Test func savesTheOriginals() async {
        let f = FinishWorld(), m = f.finish
        #expect(m.originalsName == "원본 8장 저장")
        await m.saveOriginals()
        #expect(f.photos.added[0].files.count == 8 && f.photos.added[0].files[0].name == "momentcut-raw-1-\(stampOfTests).jpg")
        // They are not the finished picture.
        #expect(!m.isKept)
    }
    @Test func savesByItselfOnlyWhenAsked() async {
        let off = FinishWorld(); await eventSettle()
        #expect(off.photos.added.isEmpty)
        let on = FinishWorld { $0.preferences.values.autoSave = true }; await eventSettle()
        #expect(on.photos.added.count == 1)
        _ = on.app.finishModel(); await eventSettle()
        #expect(on.photos.added.count == 1)
        on.edit.choose(filter: "mono"); _ = on.app.finishModel(); await eventSettle()
        #expect(on.photos.added.count == 2)
    }

    // MARK: sharing, copying, printing

    @Test func sharesCopiesAndPrints() async {
        let f = FinishWorld(), m = f.finish
        f.sharing.shareResult = .cancelled
        await m.share()
        #expect(!m.isKept && f.sharing.shared[0].files[0].name == "momentcut-\(stampOfTests).png")
        f.sharing.shareResult = .failed
        await m.share(); #expect(f.said == "공유하지 못했어요. 다시 해 주세요")
        f.printer.prints = false
        await m.print(); #expect(!m.isKept)
        f.pasteboard.works = false
        await m.copy(); #expect(!m.isKept && f.said == "복사하지 못했어요. 저장해 주세요")
        f.pasteboard.works = true
        await m.copy()
        #expect(m.isKept && f.pasteboard.copied == [Data("png:picture".utf8)] && f.said == "사진을 복사했어요. 카톡이나 메시지에 붙여 넣어 보세요")
        f.printer.prints = true
        await m.print()
        #expect(f.printer.strips.count == 1 && f.printer.strips[0].job == StripPrintJob(layout: "strip", pictureWidth: 1200, pictureHeight: 3600))
        f.sharing.shareResult = .shared
        await m.share(); await eventSettle()
        #expect(f.kept == 1)
    }
    @Test func keysWorkInBothScreens() async {
        let f = FinishWorld()
        f.edit.perform(.save); await eventSettle()
        f.finish.perform(.print); await eventSettle()
        #expect(f.photos.added.count == 1 && f.printer.strips.count == 1)
        f.edit.choose(filter: "mono")
        f.finish.perform(.undo); #expect(f.finish.canRedo)
        f.finish.perform(.redo); #expect(f.edit.frame.filter == "mono")
    }

    // MARK: QR

    @Test func theCodeSendsWhatIsOnTheScreen() async throws {
        let f = FinishWorld(clips: true), m = f.finish
        await m.motion.open(reduceMotion: false); await m.motion.saveFilm(); await m.flipbook.saveGif()
        let film = FileManager.default.temporaryDirectory.appendingPathComponent("film-\(UUID()).mp4")
        try Data("film".utf8).write(to: film); f.shoot.session.setVideo(film)
        let id = f.shoot.session.id, s = stampOfTests
        #expect(await m.filesToSend(id).map(\.name) == ["momentcut-\(s).png", "momentcut-\(s).mp4", "momentcut-motion-\(s).gif", "momentcut-live-\(s).mp4", "momentcut-flipbook-\(s).gif"])
        await m.flipbook.saveFilm()
        #expect(await m.filesToSend(id).last?.name == "momentcut-flipbook-\(s).mp4")
        // Older versions stay here.
        f.edit.choose(filter: "mono")
        #expect(await m.filesToSend(id).map(\.type) == ["image/png", "video/mp4"])
        // The code of another shoot sends nothing.
        #expect(await m.filesToSend(UUID()).isEmpty)
    }
    @Test func oneCodePerShoot() async throws {
        let f = FinishWorld(), m = f.finish
        await m.openQR(); await eventSettle()
        guard case .qr(let qr) = m.sheet else { Issue.record("no sheet"); return }
        #expect(qr.state == .ready && f.network.hosts.count == 1)
        m.closeSheet()
        await m.openQR()
        #expect(f.network.hosts.count == 1)
        _ = f.network.join(f.network.hosts[0].id, servers: []); await eventSettle(); await eventSettle()
        #expect(qr.state != .ready)
        m.startOverWithoutSaving()
        await eventSettle()
        #expect(f.shoot.place == .start && m.sheet == nil)
    }

    // MARK: more

    @Test func listsWhatElseCanBeMade() async {
        let f = FinishWorld(), m = f.finish
        #expect(m.extras.map(\.name) == ["움직이는 네컷", "플립북", "카드", "메시지", "선물 링크", "타임캡슐", "입체 사진", "옷에 어울리는 색"])
        #expect(m.reason(.motion) != nil && m.reason(.flipbook) == nil && m.reason(.card) == nil)
        for extra in m.extras { await m.open(extra); #expect(m.sheet?.id == extra.rawValue) }
        m.closeSheet()
        f.shoot.session.choose([0])
        await m.open(.card)
        #expect(m.sheet == nil && f.said == "먼저 사진을 4장 골라 주세요")
    }
    @Test func theMarkIsForTheFreePlan() async {
        let f = FinishWorld()
        #expect(f.finish.hasMark == !f.app.account.plans.isOpen(.nomark))
    }

    // MARK: starting over

    @Test func asksOnlyWhenNothingWasSaved() async {
        let f = FinishWorld(), m = f.finish
        m.startOver()
        #expect(m.sheet?.id == "startOver" && f.shoot.session.shots.count == 8)
        f.photos.fails = true
        await m.saveAndStartOver()
        #expect(f.shoot.session.shots.count == 8 && f.shoot.place == .finish)
        f.photos.fails = false
        await m.saveAndStartOver(); await eventSettle()
        #expect(f.shoot.session.shots.isEmpty && f.shoot.place == .start && f.kept == 1)
        let g = FinishWorld()
        await g.finish.save()
        g.finish.startOver()
        #expect(g.finish.sheet == nil && g.shoot.place == .start)
    }
    @Test func theGuestsOfAnEvent() async {
        let f = FinishWorld(), m = f.finish
        f.app.events.turnOn(pin: "1234", idle: 60, edition: "basic", cfg: nil, background: nil)
        #expect(!m.canSaveOriginals && !m.extras.contains(.gift) && !m.extras.contains(.capsule) && !m.extras.contains(.message))
        f.app.preferences.values.autoSave = true
        _ = f.app.finishModel(); await eventSettle()
        #expect(f.photos.added.isEmpty)
        m.startOver()
        #expect(f.shoot.session.shots.isEmpty && m.sheet == nil)
    }
}

@Suite(.serialized) @MainActor struct EditMakerTests {
    @Test func movingStrip() async {
        let f = FinishWorld(clips: true), m = f.finish.motion
        #expect(m.reason == nil && MotionModel.steps == 38 && MotionModel.firstStep == 12)
        await m.open(reduceMotion: true)
        #expect(!m.isPlaying && m.gif.state == .ready(size: "1KB") && m.statusText == "GIF 준비됐어요 · 1KB")
        #expect(m.picture(step: 40, scale: 0.5)?.pixelWidth == 300)
        await m.saveGif()
        #expect(f.photos.added[0].files.map(\.name) == ["momentcut-motion-\(stampOfTests).gif"])
        await m.saveFilm()
        #expect(f.photos.added[1].files.map(\.name) == ["momentcut-live-\(stampOfTests).mp4"])
        let film = f.video.written[0], plan = Motion.videoPlan()
        #expect(film.width % 2 == 0 && film.height == 960 && film.count == plan.frames.count && film.duration == plan.duration && film.bitRate == 3_000_000)
        // No masks without another background.
        #expect(f.person.asked.isEmpty)
    }
    @Test func movingStripWithAnotherBackground() async {
        let f = FinishWorld(clips: true), m = f.finish.motion
        await f.edit.choose(photoBackground: "blur")
        let looked = f.person.asked.count
        await m.prepareGif()
        #expect(f.person.asked.count == looked + Motion.LEN && f.person.asked.last == true)
        await m.saveFilm()
        #expect(f.person.asked.count == looked + Motion.LEN)
    }
    @Test func whyNothingMoves() async {
        let f = FinishWorld(), m = f.finish.motion
        #expect(m.reason == "이번 사진에는 움직임이 없어요. 다시 찍으면 만들 수 있어요." && !m.canSwitchOn && m.picture(step: 0, scale: 1) == nil)
        f.app.preferences.values.motion = false
        #expect(m.canSwitchOn && m.reason?.hasPrefix("움직이는 네컷이 꺼져 있어요.") == true)
        m.switchOn(); #expect(f.app.preferences.values.motion)
        f.shoot.session.choose([0]); #expect(m.reason == "먼저 사진을 찍어 주세요.")
        await m.saveGif(); await m.saveFilm()
        #expect(f.photos.added.isEmpty)
    }
    @Test func failingAndCancelling() async {
        let f = FinishWorld(clips: true), m = f.finish.motion
        m.makeGif = { _, _ in nil }
        await m.prepareGif()
        #expect(m.statusText == "GIF를 만들지 못했어요. 다시 눌러 주세요")
        f.video.fails = true
        await m.saveFilm()
        #expect(m.statusText == "영상을 만들지 못했어요. GIF로 저장해 주세요" && f.photos.added.isEmpty)
        // Closing stops the work; the maker sees it at its next step.
        m.makeGif = { _, progress in while progress(0.3, 1) { usleep(1000) }; return Data("late".utf8) }
        let task = Task { await m.prepareGif() }
        for _ in 0..<50 where m.gif.state != .making(percent: 30, smaller: true) { await eventSettle() }
        #expect(m.gif.state == .making(percent: 30, smaller: true))
        m.close(); await task.value
        #expect(m.gif.state == .idle && m.gif.file == nil)
    }
    @Test func flipbook() async {
        let f = FinishWorld(), m = f.finish.flipbook
        await m.open(reduceMotion: false)
        #expect(m.isPlaying && m.scene != nil && m.length > 0 && m.introText.hasPrefix("찍은 8장을") && m.statusText?.contains("초쯤 돼요") == true)
        await m.saveGif()
        #expect(f.photos.added[0].files.map(\.name) == ["momentcut-flipbook-\(stampOfTests).gif"] && m.current?.data == Data("book8false".utf8))
        await m.saveFilm()
        let film = f.video.written[0]
        #expect(film.width == 720 && film.height == 720 && film.bitRate == 3_500_000 && film.count == Int((film.duration * 30).rounded(.up)) && m.current?.type == "video/mp4")
        // A shot that is not on the strip is a page too.
        f.shoot.session.replace(7, Shot(image: StubImage("new", 1280, 960)))
        #expect(m.current == nil)
        let moving = FinishWorld(clips: true).finish.flipbook
        await moving.open(reduceMotion: true)
        #expect(!moving.isPlaying && moving.introText.hasPrefix("움직이는 네컷 64장을"))
    }
    @Test func tiltFollowsSensorAndFinger() async {
        let f = FinishWorld()
        await f.finish.open(.tilt)
        guard case .tilt(let m) = f.finish.sheet else { Issue.record("no sheet"); return }
        // `open` waited 1.5 seconds without a reading; now one with readings.
        #expect(m.sensor == .off && m.hint == "기울기를 읽지 못했어요. 손가락으로 끌어서 움직여 보세요.")
        m.point(at: 1, 0); for _ in 0..<100 { m.step(1 / 60) }
        #expect(abs(m.tilt.x - 1) < 0.01 && abs(m.tilt.y + 1) < 0.01 && abs(m.angles.aroundY - 7) < 0.1)
        m.pointLeft(); for _ in 0..<40 { m.step(1 / 60) }
        #expect(abs(m.tilt.x) < 0.05)
        // Alone it sways.
        for _ in 0..<200 { m.step(1 / 60) }
        #expect(abs(m.tilt.x) + abs(m.tilt.y) > 0.05)
        let canvas = Engine.makeCanvas(1, 1)
        m.draw(on: canvas, scale: 0.5)
        #expect(canvas.width == 300 && canvas.height == 900)
        await m.saveFilm()
        let film = f.video.written[0]
        #expect(film.count == 180 && film.duration == 6 && film.height == 1280 && film.width % 2 == 0 && f.photos.added[0].files[0].name == "momentcut-3d-\(stampOfTests).mp4")
        f.finish.closeSheet()
        #expect(f.motion.report == nil)
    }
    @Test func tiltSensorHasItsMiddle() async {
        let f = FinishWorld(), motion = f.motion
        let parts = MakingParts(work: f.finish.work, video: f.video, person: f.person, store: MemoryStore(), talk: PreviewAnnouncer(), preferences: f.app.preferences, isGuest: { false }, save: { _ in true }, now: Date.init)
        let m = TiltModel(parts, sensor: motion, sleep: { _ in await MainActor.run { motion.report?(10, 40) } })
        await m.open()
        #expect(m.sensor == .on)
        motion.report?(28, 31); for _ in 0..<100 { m.step(1 / 60) }
        #expect(abs(m.tilt.x - 1) < 0.01 && abs(m.tilt.y + 0.5) < 0.01)
        m.point(at: 0, 0); m.recenter(); motion.report?(28, 31); for _ in 0..<100 { m.step(1 / 60) }
        #expect(abs(m.tilt.x) < 0.01)
        m.reduceMotion = true
        motion.report?(90, 31); for _ in 0..<300 { m.step(1 / 60) }
        #expect(abs(m.tilt.x - 0.5) < 0.01)
        motion.isAvailable = false
        #expect(TiltModel(parts, sensor: motion).sensor == .none)
    }
    @Test func coloursOfTheClothes() async {
        let f = FinishWorld()
        await f.finish.open(.outfit)
        guard case .outfit(let m) = f.finish.sheet else { Issue.record("no sheet"); return }
        #expect(f.person.asked == [false, false, false, false])
        // Canvases without pixels show no clothes.
        if case .failed(let text, _) = m.state { #expect(text.hasPrefix("옷 색을 찾지 못했어요.")) }
        let old = f.edit.frame
        var color = Outfit.Color(hex: "#204080", share: 0.5, h: 220, s: 0.6, l: 0.3); color.share = 0.5
        let schemes = Outfit.schemes(Outfit.Result(colors: [color], neutral: false, main: color, accent: nil, masked: true))
        #expect(!m.canRestore && schemes.count == 3)
        m.apply(schemes[0]); f.edit.title = "그대로"; f.edit.endStep(); m.apply(schemes[1])
        #expect(f.edit.frame.bg == "studio" && m.chosen == schemes[1].id && f.said == "보색 포인트 색을 적용했어요")
        m.restore()
        #expect(f.edit.frame.bg == old.bg && f.edit.frame.titleColor == old.titleColor && f.edit.title == "그대로" && !m.canRestore)
        f.edit.undo(); #expect(f.edit.frame.bg == "studio")
        _ = m.preview(schemes[2])
        f.shoot.session.choose([0]); await m.open()
        if case .failed(let text, _) = m.state { #expect(text == "먼저 사진을 골라 주세요") } else { Issue.record("must fail") }
    }
}
