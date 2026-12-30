import Foundation
import MomentEngine
@testable import MomentFeatures
@testable import MomentServices
import Testing

/// A clock that jumps to the next moment something waits for.
final class StepClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time = Date(), sleepers: [(until: Date, go: CheckedContinuation<Void, Never>)] = []
    var now: Date { lock.withLock { time } }
    var sleep: EventSleep { { s in await withCheckedContinuation { go in self.lock.withLock { self.sleepers.append((self.time.addingTimeInterval(s), go)) } } } }
    func move(_ seconds: Double) { lock.withLock { time += seconds } }
    /// Wakes the first sleeper.
    @MainActor func step() async {
        await eventSettle()
        let next = lock.withLock { () -> CheckedContinuation<Void, Never>? in
            guard let i = sleepers.indices.min(by: { sleepers[$0].until < sleepers[$1].until }) else { return nil }
            let one = sleepers.remove(at: i)
            time = max(time, one.until)
            return one.go
        }
        next?.resume()
        await eventSettle()
    }
}

/// All sounds and the vibration in one list.
@MainActor final class ShootSound: SoundDevice, SystemDevice {
    private(set) var log: [String] = [], settings = 0
    func beep(last: Bool) { log.append(last ? "beep high" : "beep") }
    func chime() {}
    func shutter() { log.append("shutter") }
    func call(_ sound: PetSound, volume: Double) -> Bool { log.append("\(sound.rawValue) \(volume)"); return true }
    func tap(_ kind: DeviceTap) { log.append("tap \(kind)") }
    func copy(_ text: String) -> Bool { true }
    func open(_ url: URL) {}
    func openAppSettings() { settings += 1 }
    private(set) var awake = false
    func keepAwake(_ on: Bool, reason: String) { awake = on }
}

@MainActor final class ShootWorld {
    let clock = StepClock(), store: MemoryStore, say = PreviewAnnouncer(), plans = PreviewPlanGate(), images = PreviewImageTools()
    let camera = PreviewCamera(), hand = PreviewHand(), voice = PreviewVoice(), sound = ShootSound()
    let files = FileStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("shoot-\(UUID())"))
    let preferences: Preferences, session: ShootSession, saved: FrameStore, recovery: RecoveryModel, events: EventStore, shoot: ShootModel, frames: FramesModel
    init(store old: MemoryStore? = nil, touch: Bool = true) {
        let store = old ?? MemoryStore()
        self.store = store
        Localizer.shared.language = .ko
        preferences = Preferences(store: store, deviceLanguages: ["ko"])
        session = ShootSession(memory: FrameMemory(store: store), preferences: preferences, images: images)
        saved = FrameStore(files: files, values: store)
        events = EventStore(store: store, secrets: MemoryStore(), files: files)
        recovery = RecoveryModel(files: files, events: events, tools: images, announcer: say)
        let drawing = FrameDrawing(sanitize: { $0 }, start: { EDDEF($0) }, mood: { $0.mood }, preview: { _, _ in nil }, full: { _, _ in nil })
        let frames = FramesModel(store: saved, memory: MarketMemory(values: store), values: store, drawing: drawing, images: images,
                                 live: LiveFrame(config: { [session] in session.frame }, use: { [session] in session.use($0) }),
                                 places: FramePlaces(bought: { nil }, buy: {}, price: { "" }), sharing: PreviewSharing(), system: PreviewSystem(), outbox: Outbox(files: files), plan: plans, talk: say)
        self.frames = frames
        shoot = ShootModel(session: session, preferences: preferences, store: store, saved: saved, frames: { frames }, plans: plans, announcer: say, images: images, recovery: recovery,
                           system: sound, sound: sound, camera: camera, hand: hand, voice: voice, usesTouch: touch, now: { [clock] in clock.now }, sleep: clock.sleep)
    }
    var cam: CameraModel { shoot.camera }
    var first: HomeModel { shoot.home }
    var pick: PickModel { shoot.pick }
    func quietOptions() { preferences.values.motion = false }
    /// Goes through the whole shoot in 수동.
    func shootAll() async {
        preferences.values.timer = 0
        await shoot.start()
        cam.press()
        while shoot.place == .camera { await eventSettle(); if cam.isWaiting { cam.tapPicture() }; await clock.step() }
    }
    /// What `AppModel.goHome` does after its question.
    func home() { recovery.clear(); shoot.startOver(nil) }
    func wait(until done: () -> Bool) async { for _ in 0..<200 where !done() { await clock.step() } }
}

@Suite(.serialized) @MainActor struct ShootTests {
    let w = ShootWorld()

    // MARK: home

    @Test func homeOpensWithWhatWasUsedLast() async {
        #expect(w.first.edition == "basic" && w.first.count == 4 && w.first.shape.id == "strip")
        #expect(HomeModel.editions == ["basic", "bday"] && HomeModel.counts == [4, 6, 9])
        w.first.choose(edition: "bday")
        w.first.choose(count: 6)
        w.first.choose(shape: w.first.shapes[1])
        #expect(w.first.shapes.map(\.id) == ["grid6", "grid6w"])
        let again = ShootWorld(store: w.store)
        #expect(again.first.edition == "bday" && again.first.shape.id == "grid6w")
        // Each edition has its own frame.
        again.first.choose(edition: "basic")
        #expect(again.first.shape.id == "strip" && again.session.frame.edition == "basic")
        again.first.choose(count: 6)
        #expect(again.first.shape.id == "grid6w")
        again.first.choose(count: 9)
        #expect(again.first.shapes.count == 1 && HomeModel.note(count: 9) == "12장을 찍고 마음에 드는 9장을 골라요")
        #expect(HomeModel.name(shape: LAYOUTS[0], spoken: true) == "세로 (1×4)" && HomeModel.name(count: 4) == "4컷")
    }
    @Test func aThemeKeepsTextsShapeAndFilter() async {
        w.session.frame.titleText = "우리"; w.session.frame.filter = "mono"; w.session.frame.corner = "stars"
        w.first.choose(count: 9)
        let old = w.session.frame, other = w.first.themes.first { $0.id != old.preset && !$0.isLocked }!
        await w.first.show(other)
        let new = w.session.frame
        #expect(new.preset == other.id && new.titleText == "우리" && new.filter == "mono" && new.layout == "grid9" && new.corner == PRESETS.first { $0.id == other.id }!.corner)
        #expect(w.first.shown.id == other.id && w.first.shownFrame == new)
    }
    @Test func halfOfTheThemesNeedAPlan() async {
        w.plans.open = []
        w.first.choose(edition: "bday")
        let themes = w.first.themes, own = themes.filter { theme in !PRESETS.first { $0.id == theme.id }!.basic }
        #expect(own.count == 12 && own.filter(\.isLocked).count == 6 && own.prefix(6).allSatisfy { !$0.isLocked })
        #expect(themes.filter { t in PRESETS.first { $0.id == t.id }!.basic }.allSatisfy { !$0.isLocked })
        #expect(PRESETS.filter { HomeModel.isLocked($0, w.plans) }.allSatisfy { p in edition(p.edition!).first != p.id })
        // Looking does not use it; starting asks for the plan.
        let before = w.session.frame
        await w.first.show(own[11])
        #expect(w.first.shown.id == own[11].id && w.session.frame == before && w.plans.required.isEmpty)
        await w.shoot.start()
        #expect(w.shoot.place == .start && w.plans.required == [.frames] && w.session.frame == before)
        w.plans.open = [.frames]
        #expect(w.first.themes.filter(\.isLocked).isEmpty)
        await w.shoot.start()
        #expect(w.shoot.place == .camera && w.session.frame.preset == own[11].id)
    }
    @Test func swipingGoesRoundAndKeepsTheOwnDesign() async {
        let first = w.first.shown.id, count = w.first.choices.count
        await w.first.move(-1)
        #expect(w.first.shown.id == w.first.choices[count - 1].id)
        await w.first.move(1)
        #expect(w.first.shown.id == first)
        w.session.frame.preset = ""; w.session.frame.bg = "custom"; w.session.frame.bgColor = "#123456"
        let mine = w.session.frame
        #expect(w.first.shown.kind == .own && w.first.choices.count == count + 1)
        await w.first.move(2)
        #expect(w.session.frame.preset != "" && w.first.choices[0].kind == .own)
        await w.first.choose(w.first.choices[0])
        #expect(w.session.frame == mine)
    }
    @Test func myFramesAreThereToo() async throws {
        var cfg = cfgFromPreset("mc_ivory", "basic")
        cfg.bg = "custom"; cfg.bgColor = "#abcdef"; cfg.preset = ""
        try w.saved.add(SavedFrame(name: "여름", cfg: cfg))
        cfg.logo = .init(src: "data:x"); cfg.bgColor = "#000000"
        try w.saved.add(SavedFrame(name: "로고", cfg: cfg))
        w.plans.open = []
        #expect(w.first.mine.map(\.name) == ["로고", "여름"] && w.first.mine.map(\.isLocked) == [true, false])
        w.first.choose(count: 6)
        #expect(await w.first.choose(w.first.mine[1]))
        #expect(w.session.frame.bgColor == "#abcdef" && w.session.frame.layout == "grid6" && w.first.shown.name == "여름")
        #expect(await w.first.choose(w.first.mine[0]) == false)
        #expect(w.plans.required == [.studio])
        _ = w.first.picture(); _ = w.first.tile(w.first.choices[0])
    }

    @Test func defaultTextsFollowTheLanguage() {
        // Without a pause while it is English: other tests read the same language.
        w.first.choose(edition: "bday")
        let korean = w.session.frame.message
        w.session.frame.titleText = "엄마 생일"
        w.preferences.language = .en
        w.session.languageChanged()
        #expect(w.session.frame.message != korean && w.session.frame.titleText == "엄마 생일")
        w.preferences.language = .ko
        w.session.languageChanged()
        #expect(w.session.frame.message == korean)
    }

    // MARK: camera

    @Test func everyReasonForNoPictureHasAWayOut() async {
        w.camera.problem = .denied
        await w.shoot.start()
        #expect(w.cam.state == .failed(.denied) && w.cam.problemText == "설정에서 카메라 사용을 허용해 주세요." && w.cam.problemAction == "설정 열기" && w.cam.shutter == .disabled)
        #expect(w.cam.problemTitle == "카메라를 켤 수 없어요")
        await w.cam.solveProblem()
        #expect(w.sound.settings == 1)
        w.camera.problem = .missing
        w.shoot.returned(); await eventSettle()
        #expect(w.cam.problemText == "연결된 카메라를 찾지 못했어요." && w.cam.problemAction == "다시 시도")
        w.camera.problem = .busy
        await w.cam.solveProblem()
        #expect(w.cam.problemText.hasPrefix("다른 앱이"))
        w.camera.problem = .failed
        await w.cam.solveProblem()
        #expect(w.cam.problemText == "잠시 뒤 다시 시도해 주세요.")
        await w.cam.openDemo()
        #expect(w.cam.state == .ready && w.cam.isDemo && w.camera.started.last == .demo(edition: "basic") && !w.cam.canFlip)
    }
    @Test func camerasAndMirror() async {
        await w.shoot.start()
        #expect(w.cam.canFlip && !w.cam.showsCameras && w.camera.look.mirror)
        await w.cam.flip()
        #expect(w.camera.started == [.front, .back] && !w.preferences.values.frontCamera && !w.cam.mirrors && !w.camera.look.mirror && w.preferences.values.mirror)
        await w.cam.flip()
        #expect(w.cam.mirrors)
        w.camera.cameras.append(CameraInfo(id: "x", name: "웹캠", side: .other))
        w.camera.onEvent?(.cameras(w.camera.cameras))
        #expect(w.cam.showsCameras && w.cam.name(w.cam.cameras[2]) == "웹캠" && w.cam.name(w.cam.cameras[1]) == "카메라 2")
        await w.cam.choose(w.cam.cameras[2])
        #expect(w.camera.started.last == .camera("x") && w.cam.mirrors)
        w.preferences.values.mirror = false
        await eventSettle()
        #expect(!w.camera.look.mirror)
    }
    @Test func theLiveFilterIsTheStripsFilter() async {
        await w.shoot.start()
        w.cam.moveFilter(1)
        await eventSettle()
        #expect(w.session.frame.filter == FILTERS[1].id && w.camera.look.filter == filterParams(FILTERS[1].id))
        w.cam.moveFilter(-2)
        #expect(w.cam.filter.id == FILTERS.last!.id && w.cam.filters.count == 10)
    }
    @Test func countsAndTakesEveryShot() async {
        w.quietOptions()
        w.preferences.values.timer = 3
        await w.shoot.start()
        #expect(w.cam.shutter == .start && w.cam.places.count == 8 && w.cam.label == "준비되면 촬영 버튼을 눌러요" && w.cam.hint == "8장을 이어서 찍고 마음에 드는 4장을 골라요.")
        w.cam.press()
        await eventSettle()
        #expect(w.cam.count == 3 && w.cam.label == "1 / 8" && w.cam.shutter == .stop && w.sound.log == ["beep"] && w.camera.log == ["video"])
        #expect(w.camera.overlay == VideoOverlay(count: "3", label: "1 / 8", mark: false))
        w.shoot.perform(.shoot); w.cam.tapPicture(); w.cam.choose(timer: 10)
        #expect(w.preferences.values.timer == 3)
        await w.clock.step(); await w.clock.step()
        #expect(w.cam.count == 1 && w.sound.log == ["beep", "beep", "beep high"])
        await w.clock.step()
        #expect(w.cam.count == nil && w.cam.taken == 1 && w.cam.flashes == 1 && w.sound.log.suffix(2) == ["shutter", "tap shot"])
        #expect(w.cam.places[0].shot != nil && w.cam.places[1].isNext)
        await w.wait { w.shoot.place == .choose }
        #expect(w.session.shots.count == 8 && w.session.video != nil && w.camera.log.suffix(2) == ["film", "off"] && w.cam.state == .off)
        #expect(Set(w.camera.overlays.map(\.label)).isSuperset(of: ["8 / 8", "다 찍었어요"]))
    }
    @Test(arguments: [(6, 10), (9, 12)]) func largerStripsNeedMoreShots(_ count: Int, _ shots: Int) async {
        w.quietOptions()
        w.first.choose(count: count)
        await w.shootAll()
        #expect(w.session.shots.count == shots && w.shoot.place == .choose)
    }
    @Test func manualWaitsAndSwitchesAreObeyed() async {
        w.quietOptions()
        w.preferences.values.timer = 0; w.preferences.values.countdownSound = false; w.preferences.values.haptics = false
        await w.shoot.start()
        w.cam.tapPicture()
        await eventSettle()
        #expect(w.cam.isWaiting && w.cam.prompt == "화면을 눌러 찍어요" && w.cam.shutter == .take && w.cam.count == nil)
        w.cam.press()
        await eventSettle()
        #expect(w.cam.taken == 1 && w.sound.log.isEmpty)
    }
    @Test func aMouseClickDoesNotStart() async {
        let mac = ShootWorld(touch: false)
        mac.quietOptions()
        mac.preferences.values.timer = 0
        await mac.shoot.start()
        mac.cam.tapPicture()
        #expect(!mac.cam.isShooting)
        mac.cam.space()
        await eventSettle()
        #expect(mac.cam.prompt == "화면을 누르거나 Space")
        mac.cam.tapPicture()
        await eventSettle()
        #expect(mac.cam.taken == 1)
    }
    @Test func stoppingKeepsThePhotosAndGoesOnLater() async {
        w.quietOptions()
        w.preferences.values.timer = 0
        await w.shoot.start()
        w.cam.press()
        for _ in 0..<4 { await eventSettle(); w.cam.press(); await eventSettle(); await w.clock.step() }
        #expect(w.cam.taken == 4 && w.cam.isWaiting)
        w.shoot.perform(.stop)
        #expect(!w.cam.isShooting && w.say.said == ["촬영을 멈췄어요"] && w.cam.taken == 4 && w.camera.log.last == "no film")
        #expect(w.cam.canChoose && w.cam.label == "5 / 8 · 이어서 찍어요" && w.cam.shutterName == "이어서 찍기")
        w.cam.press()
        while w.shoot.place == .camera { await eventSettle(); if w.cam.isWaiting { w.cam.press() }; await w.clock.step() }
        #expect(w.session.shots.count == 8 && w.session.video == nil)
        #expect(w.session.shots.compactMap { ($0.image as? StubImage)?.name }.first == "photo 1")
    }
    @Test func interruptionsStopTheShoot() async {
        w.quietOptions()
        await w.shoot.start()
        w.cam.press()
        await eventSettle()
        w.camera.onEvent?(.interrupted(.busy))
        #expect(!w.cam.isShooting && w.cam.state == .failed(.busy) && w.say.said.last?.contains("그대로") == true)
        w.camera.onEvent?(.resumed)
        #expect(w.cam.state == .ready)
        w.cam.press()
        w.shoot.left(keepsCamera: false)
        #expect(w.cam.state == .off && !w.cam.isShooting)
        w.shoot.returned(); await eventSettle()
        #expect(w.cam.state == .ready)
        w.camera.takeFails = true
        w.cam.press()
        await w.wait { !w.cam.isShooting }
        #expect(w.say.said.last == "사진을 찍지 못했어요. 다시 눌러 주세요." && w.cam.shutter == .start)
    }

    // MARK: choosing

    @Test func choosing() async {
        w.quietOptions()
        await w.shootAll()
        #expect(w.pick.title == "네 장을 골라 주세요" && !w.pick.canGoOn && w.pick.photos.count == 8)
        for i in [1, 3, 6] { w.pick.toggle(w.pick.photos[i]) }
        #expect(w.pick.title == "한 장 더 골라 주세요" && w.pick.photos[3].place == 2)
        w.pick.toggle(w.pick.photos[3])
        #expect(w.session.chosen == [1, 6] && w.pick.photos[6].place == 2)
        w.pick.toggle(w.pick.photos[4]); w.pick.toggle(w.pick.photos[0])
        w.pick.toggle(w.pick.photos[7])
        #expect(w.session.chosen == [1, 6, 4, 0] && w.say.said.last == "4장까지 고를 수 있어요" && w.pick.canGoOn)
        w.pick.chooseFirst()
        #expect(w.session.chosen == [0, 1, 2, 3] && w.pick.firstName == "앞의 4장")
        w.pick.chooseRandom()
        #expect(Set(w.session.chosen).count == 4)
        w.pick.clear()
        #expect(w.session.chosen.isEmpty)
        w.shoot.perform(.next)
        #expect(w.shoot.place == .choose)
        w.pick.chooseFirst(); w.pick.goOn()
        #expect(w.shoot.place == .edit)
        // Another number in the editor.
        w.session.use(count: 9)
        w.pick.chooseFirst()
        #expect(w.pick.isShort && w.pick.title == "사진이 1장 더 필요해요" && !w.pick.canGoOn)
        w.shoot.returned(); await eventSettle()
        #expect(w.shoot.place == .choose)
        await w.pick.shootMore()
        #expect(w.shoot.place == .camera && w.cam.label == "9 / 12 · 이어서 찍어요")
        w.session.use(count: 4)
        #expect(w.session.chosen == [0, 1, 2, 3])
        _ = w.pick.strip(); _ = w.cam.strip()
    }
    @Test func oneShotAgain() async {
        w.quietOptions()
        await w.shootAll()
        w.pick.chooseFirst()
        let old = w.session.shots.map(\.id), film = w.session.video
        await w.pick.retake(w.pick.photos[2])
        #expect(w.shoot.place == .camera && w.cam.state == .ready && w.cam.label == "3번 컷을 다시 찍어요" && w.cam.shutterName == "3번 컷 다시 찍기" && w.cam.places[2].isRetaken)
        w.cam.cancelRetake()
        #expect(w.shoot.place == .choose && w.session.shots.map(\.id) == old)
        await w.pick.retake(w.pick.photos[2])
        w.cam.press()
        await eventSettle()
        #expect(w.cam.label == "3번 컷")
        w.shoot.perform(.stop)
        #expect(w.cam.retaking == 2 && w.shoot.place == .camera)
        w.cam.press()
        await eventSettle()
        w.cam.press()
        await w.wait { w.shoot.place == .choose }
        #expect(w.session.shots[2].id != old[2] && w.session.shots[1].id == old[1] && w.session.chosen == [0, 1, 2, 3] && w.session.video == film && film != nil)
    }
    @Test func nothingIsLostWithoutAQuestion() async {
        w.quietOptions()
        await w.shootAll()
        w.say.answer = false
        await w.pick.retakeAll()
        #expect(w.say.asked.map(\.title) == ["전부 다시 찍을까요?"] && w.session.shots.count == 8 && w.shoot.place == .choose)
        // The shutter with all photos taken asks as well.
        await w.shoot.backToCamera()
        w.cam.press()
        await eventSettle()
        #expect(w.say.asked.count == 2 && w.session.shots.count == 8)
        w.say.answer = true
        w.session.stickers = [Sticker(x: 0.5, y: 0.5, s: 90, e: "a")]
        await w.pick.retakeAll()
        #expect(w.shoot.place == .camera && w.session.shots.isEmpty && w.session.stickers.count == 1 && w.cam.state == .ready && !w.cam.isShooting)
        w.home()
        #expect(w.shoot.place == .start && w.cam.state == .off && w.session.stickers.isEmpty)
    }
    @Test func goesOnAfterARestart() async {
        w.quietOptions()
        w.first.choose(edition: "bday")
        await w.shootAll()
        w.pick.chooseFirst(); w.pick.goOn()
        w.shoot.left(keepsCamera: false); w.shoot.keepForLater(); await w.recovery.written()
        w.session.reset()
        w.first.choose(edition: "basic")
        let next = RecoveryModel(files: w.files, events: w.events, tools: w.images, announcer: w.say)
        next.check(openedByLink: false, isBusy: false)
        #expect(next.offer?.count == 8)
        w.shoot.resume(w.recovery.resume(plan: { (plan: shotCount($0), needed: photoCount($0)) })!); await eventSettle()
        #expect(w.shoot.place == .choose && w.session.shots.count == 8 && w.session.chosen == [0, 1, 2, 3] && w.session.edition == "bday")
    }
    @Test func goesOnWithTheMissingShots() async {
        w.quietOptions()
        w.preferences.values.timer = 0
        await w.shoot.start()
        w.cam.press(); await eventSettle(); w.cam.press(); await eventSettle()
        w.cam.stop()
        w.shoot.left(keepsCamera: false); w.shoot.keepForLater(); await w.recovery.written()
        w.session.reset()
        w.shoot.resume(w.recovery.resume(plan: { (plan: shotCount($0), needed: photoCount($0)) })!); await eventSettle()
        #expect(w.shoot.place == .camera && w.cam.state == .ready && w.cam.label == "2 / 8 · 이어서 찍어요" && w.recovery.continuing == nil)
    }
    @Test func otherTabs() async {
        await w.shoot.start()
        #expect(w.sound.awake)
        w.shoot.left(keepsCamera: false)
        #expect(w.cam.state == .off && w.shoot.place == .camera && !w.sound.awake)
        w.shoot.returned(); await eventSettle()
        #expect(w.cam.state == .ready)
    }

    // MARK: clips

    @Test func everyChosenShotHasItsClip() async {
        w.preferences.values.timer = 0
        await w.shoot.start()
        #expect(!w.camera.sendsFrames)
        w.cam.press()
        var number = 0
        func frame() { number += 1; w.camera.onEvent?(.frame(PixelData(width: 1, height: 1, data: [UInt8(number), 0, 0, 255]))) }
        while w.shoot.place == .camera {
            await eventSettle()
            #expect(w.camera.sendsFrames)
            frame()
            if w.cam.isWaiting { w.cam.press() }
            await w.clock.step()
            frame()
        }
        #expect(!w.camera.sendsFrames)
        w.pick.chooseFirst()
        let clips = w.session.clips
        #expect(clips?.count == 4 && clips?.allSatisfy { $0.frames.count == Motion.LEN } == true && clips?.map(\.shot) == w.session.shots.prefix(4).map(\.id))
        // Taken again without 움직이는 네컷: the old clip does not belong to the new photo.
        w.preferences.values.motion = false
        await eventSettle()
        await w.pick.retake(w.pick.photos[0])
        w.cam.press(); await eventSettle(); w.cam.press()
        await w.wait { w.shoot.place == .choose }
        #expect(w.session.clips == nil && !w.camera.sendsFrames)
        w.pick.clear(); w.pick.toggle(w.pick.photos[1])
        #expect(w.session.clips?.count == 1)
        w.session.reset()
        #expect(w.session.clips == nil)
    }

    // MARK: poses, pets, signs, words, music

    @Test func poseForEveryShot() async {
        let poses = w.shoot.poses
        #expect(poses.card(0) == nil)
        poses.help = .guide
        #expect(w.cam.summary == "움직이는 네컷 · 포즈 가이드")
        #expect((0..<9).map { poses.card($0)!.item.id } == ["v", "heart", "cheek", "wave", "flower", "jump", "surprise", "think", "v"])
        #expect(poses.card(2)!.title == "3번 컷 포즈" && poses.card(0)!.spoken == "1번 컷 포즈: 브이 손가락 두 개를 얼굴 옆에 대요")
        w.first.choose(edition: "bday")
        #expect(!poses.poses.contains { $0.edition != nil })
        #expect(poses.missions.map(\.id) == MomentEngine.missions("bday").map(\.id) && poses.missions.contains { $0.edition == "bday" })
        poses.order = .random
        let mixed = (0..<8).map { poses.card($0)!.item.id }
        #expect(Set(mixed).count == 8 && mixed == (0..<8).map { poses.card($0)!.item.id })
        #expect(String(decoding: w.store.data("momentcut:pose:v1")!, as: UTF8.self).contains(#""order":"random""#))
        // Shown during the countdown only.
        await w.shoot.start()
        w.cam.press(); await eventSettle()
        #expect(w.cam.pose?.shot == 1)
        w.cam.stop()
        #expect(w.cam.pose == nil)
    }
    @Test func missions() async {
        w.quietOptions()
        w.first.choose(edition: "bday")
        w.shoot.startMissions()
        await w.shootAll()
        let poses = w.shoot.poses, dealt = w.session.missions
        #expect(dealt.count == 8 && Set(dealt.values).count == 8 && dealt.values.filter { ["candle", "party"].contains($0) }.count == 2)
        w.pick.chooseFirst()
        #expect(poses.score == "미션 성공 0/8" && poses.cheer == "성공한 컷을 눌러 표시해요" && poses.layer == nil)
        for i in 0..<4 { poses.toggle(poses.results[i]) }
        #expect(poses.score == "미션 성공 4/8" && poses.cheer == "좋아요, 절반쯤 왔어요" && poses.results[0].spoken.hasSuffix("사진에 들어간 컷: 성공"))
        for i in 4..<8 { poses.toggle(poses.results[i]) }
        #expect(poses.cheer == "모두 성공했어요")
        poses.showsNames = true
        #expect((poses.layer as? MissionLabels)?.labels.count == 4 && (poses.layer as? MissionLabels)?.labels[0]?.done == true)
        await w.pick.retake(w.pick.photos[1])
        w.cam.press(); await eventSettle(); w.cam.press(); await eventSettle()
        #expect(w.session.missions == dealt && !w.session.doneMissions.contains(1))
    }
    @Test func petSounds() async throws {
        w.quietOptions()
        let pets = w.shoot.pets
        w.preferences.values.countdownSound = false; w.preferences.values.haptics = false
        pets.isOn = true
        pets.volume = 63
        #expect(pets.volume == 65 && pets.sound == .mix)
        await w.shoot.start()
        w.preferences.values.timer = 0
        #expect(pets.timing == "수동 촬영이면 찍을 차례마다 소리가 나요." && pets.note.hasPrefix("찍기 직전에"))
        w.preferences.values.timer = 3
        #expect(pets.timing == "찍기 1초 전에 소리가 나요.")
        w.cam.press(); await eventSettle()
        #expect(w.sound.log.isEmpty)
        await w.clock.step(); await w.clock.step()
        #expect(w.sound.log == ["squeak 0.65"])
        w.cam.stop()
        pets.test(); pets.test()
        #expect(w.sound.log.suffix(2) == ["chime 0.65", "whistle 0.65"])
        pets.choose(.bell)
        #expect(w.sound.log.last == "bell 0.65" && String(decoding: w.store.data("momentcut:pet:v1")!, as: UTF8.self).contains(#""sound":"bell""#))
        #expect(pets.showsStickers)
        await pets.addFrames()
        #expect(w.saved.frames.map(\.name) == ["멍멍 발자국", "냥냥 생선", "산책 가자"] && w.say.said.last == "내 프레임에 반려동물 프레임 3개를 넣었어요")
        #expect(w.saved.frames[0].cfg.frameStickers?.count == 4 && w.saved.frames[0].cfg.bgFx?.mode == "dots" && w.saved.frames[0].cfg.border == cfgFromPreset("mc_ivory", "basic").border)
        await pets.addFrames()
        #expect(w.saved.frames.count == 3 && w.say.said.last == "반려동물 프레임은 이미 내 프레임에 있어요")
        try w.saved.delete(Set(w.saved.frames.map(\.id)))
        for i in 0..<20 { try w.saved.add(SavedFrame(name: "\(i)", cfg: FrameConfig())) }
        w.say.answer = false
        await pets.addFrames()
        #expect(w.saved.frames.count == 20 && w.say.asked.last?.message.contains("“2”, “1”, “0”") == true && w.saved.frames[0].name == "19")
    }
    @Test func handSigns() async {
        w.quietOptions()
        w.preferences.values.handShutter = true; w.preferences.values.timer = 0
        await w.shoot.start()
        let signs = w.cam.handsFree
        #expect(signs.hasHand && signs.hasVoice && signs.hint == .waiting("브이나 손바닥을 보이면 찍어요"))
        w.preferences.values.faceGuide = true; #expect(w.cam.showsFaceGuide)
        w.hand.report?(.victory)
        w.clock.move(0.3); w.hand.report?(.victory)
        if case .holding(let text, let progress) = signs.hint { #expect(text == "브이 그대로…" && abs(progress - 0.6) < 0.01) } else { Issue.record("no hold") }
        // Another sign begins anew, one miss does not matter.
        w.hand.report?(.openPalm); w.hand.report?(nil)
        w.clock.move(0.4); w.hand.report?(.openPalm)
        #expect(!w.cam.isShooting)
        w.clock.move(0.2); w.hand.report?(.openPalm)
        #expect(w.cam.isShooting && signs.hint == .done("알아봤어요. 곧 찍어요"))
        await eventSettle()
        // The hand is still up: not another shot.
        w.clock.move(3); w.hand.report?(.openPalm); w.clock.move(1); w.hand.report?(.openPalm)
        #expect(w.cam.isWaiting)
        w.clock.move(0.5); w.hand.report?(nil); w.hand.report?(nil)
        w.hand.report?(.victory); w.clock.move(0.5); w.hand.report?(.victory)
        await eventSettle()
        #expect(w.cam.taken == 1 && signs.hint == .done("찰칵"))
        w.cam.stop()
        w.cam.isCovered = true
        #expect(w.hand.report == nil)
    }
    @Test func words() async {
        w.quietOptions()
        w.preferences.values.voiceShutter = true
        await w.shoot.start()
        #expect(w.voice.language == "ko-KR" && w.cam.handsFree.hint == .waiting("“김치”라고 말하면 찍어요"))
        w.voice.report?(.heard(phrase: 0, alternatives: ["안녕"]))
        #expect(!w.cam.isShooting)
        w.voice.report?(.heard(phrase: 0, alternatives: ["안녕", "자 김 치"]))
        #expect(w.cam.isShooting)
        w.clock.move(5)
        w.voice.report?(.heard(phrase: 1, alternatives: ["Cheese"]))
        #expect(w.cam.taken == 0 && w.voice.report != nil)
        w.cam.stop()
        w.voice.report?(.heard(phrase: 1, alternatives: ["cheese"]))
        #expect(!w.cam.isShooting)
        w.voice.report?(.denied)
        #expect(!w.preferences.values.voiceShutter && w.voice.report == nil && w.say.said.last?.hasPrefix("마이크를") == true)
        w.preferences.values.voiceShutter = true
        await eventSettle()
        w.voice.report?(.failed)
        await eventSettle()
        #expect(w.voice.report == nil && w.preferences.values.voiceShutter)
    }

    // MARK: other parts of the app

    @Test func remoteControl() async {
        w.quietOptions()
        w.preferences.values.timer = 0
        #expect(w.shoot.status.screen == .other && !w.shoot.status.canStart)
        await w.shoot.start()
        #expect(w.shoot.status.screen == .cam && w.shoot.status.canStart && w.shoot.status.label == "준비되면 촬영 버튼을 눌러요")
        w.shoot.setTimer(0); w.shoot.press(); await eventSettle()
        Localizer.shared.language = .en
        #expect(w.shoot.status.isWaiting && w.shoot.status.label == "1 / 8" && !w.shoot.status.canRetake)
        Localizer.shared.language = .ko
        w.shoot.press(); await eventSettle()
        w.shoot.stop()
        #expect(w.shoot.status.canRetake && w.shoot.status.taken == 1 && w.say.said.isEmpty)
        w.shoot.retakeLast(); await eventSettle()
        #expect(w.shoot.status.retake == 0 && w.shoot.status.isWaiting && w.shoot.status.label == "1번 컷")
    }
    @Test func friendsSide() async {
        w.quietOptions()
        let booth = w.shoot.duoBooth
        w.session.use(count: 6)
        let own = w.session.frame
        #expect(await booth.openCamera() != nil && w.shoot.place == .camera && booth.settings.timer == 5 && booth.settings.mirror)
        var frame = cfgFromPreset("b_pink", "bday")
        frame.titleText = "친구"
        booth.follow(DuoSettings(edition: "bday", frame: frame, timer: 10, mirror: false))
        #expect(w.session.frame.titleText == "친구" && w.cam.timer == 10 && !w.cam.mirrors && w.preferences.values.timer == 5)
        booth.beginFriendsSession()
        #expect(w.camera.log.last == "video")
        booth.receive(Dictionary(uniqueKeysWithValues: (0..<8).map { ($0, StubImage("d\($0)", 1600, 1200)) }), all: true)
        await eventSettle()
        #expect(w.shoot.place == .choose && w.session.shots.count == 8 && w.session.video != nil)
        w.pick.chooseFirst()
        booth.receive([1: StubImage("new", 1600, 1200)], all: false)
        #expect((w.session.shots[1].image as? StubImage)?.name == "new" && w.session.chosen.count == 4)
        w.session.frame.message = "고쳤어요"
        // The host leaves: photos and their frame stay until this shoot is over; nothing of it is the person's own.
        booth.stopFollowing()
        #expect(w.session.frame.message == "고쳤어요" && w.cam.timer == 5)
        w.home()
        #expect(w.session.frame == own && w.session.memory.frame("basic").layout == own.layout)
    }
    @Test func hostTakesPhotosOfBoth() async {
        w.quietOptions()
        let bench = TogetherBench()
        bench.server.on("room-create", 200, #"{"roomId":"r","code":"000001","peerId":"mc\#(String(repeating: "1", count: 32))","expiresAt":4000000000000}"#)
        let duo = DuoModel(rooms: bench.rooms, network: bench.network, plans: bench.plans, announcer: bench.announcer, images: bench.images, system: PreviewSystem(), sound: PreviewSound(), booth: w.shoot.duoBooth,
                           painter: bench.painter, store: bench.store, clock: bench.time.clock)
        w.shoot.friend = { duo }
        await duo.create()
        #expect(w.shoot.place == .camera && duo.myCamera != nil && w.cam.shutter == .disabled)
        w.cam.press()
        #expect(!w.cam.isShooting && bench.announcer.said.last == "친구 카메라가 들어오면 찍을 수 있어요")
        // The friend goes on seeing this camera.
        w.shoot.left(keepsCamera: true)
        #expect(w.cam.state == .ready)
    }
    @Test func eventStage() async {
        w.quietOptions()
        await w.shootAll()
        var frame = cfgFromPreset("b_pink", "bday")
        frame.bg = "image"
        w.shoot.startOver(EventStageFrame(edition: "bday", cfg: frame, background: Data("bg".utf8)))
        #expect(w.shoot.place == .start && w.session.shots.isEmpty && w.session.edition == "bday" && w.session.background != nil)
        #expect(w.shoot.framePhotoData == Data("jpeg:bg".utf8) && w.say.asked.isEmpty)
        w.shoot.startOver(EventStageFrame(edition: "basic", cfg: nil))
        #expect(w.session.frame.preset == "mc_ivory" && w.shoot.framePhotoData == nil)
    }
    /// The real app around it.
    @Test func worksInTheApp() async {
        let camera = PreviewCamera(), sound = PreviewSound()
        var makers = Makers.preview
        makers.shooting = ShootModel.maker(camera: camera, hand: PreviewHand(), voice: PreviewVoice(), usesTouch: false)
        var devices = Devices.preview
        devices.store = MemoryStore(); devices.sound = sound
        let app = AppModel(devices: devices, makers: makers)
        let shoot = app.shooting as! ShootModel
        app.preferences.values.timer = 0
        #expect(app.showsTabs && app.press(.right) && app.press(.enter))
        for _ in 0..<20 where shoot.camera.state != .ready { await eventSettle() }
        #expect(shoot.place == .camera && !app.showsTabs)
        #expect(app.press(.space)); await eventSettle()
        #expect(app.press(.space)); await eventSettle()
        #expect(app.shooting.shotCount == 1 && shoot.camera.isShooting && sound.played == ["shutter"])
        #expect(app.press(.escape))
        #expect(!shoot.camera.isShooting && app.shooting.shotCount == 1)
        let home = Task { await app.goHome() }
        await eventSettle()
        #expect(app.announcements.question != nil)
        app.announcements.answer(true)
        await home.value
        #expect(shoot.place == .start && camera.log.last == "off" && app.shooting.shotCount == 0)
    }
    @Test func decoratesFinishedCuts() async {
        var frame = cfgFromPreset("mc_ivory", "basic")
        frame.layout = "square"
        let cuts = (0..<4).map { StubImage("\($0)", 1200, 900) }
        #expect(!w.shoot.decorate(Array(cuts.prefix(3)), frame: frame))
        #expect(w.shoot.decorate(cuts, frame: frame) && w.shoot.place == .edit && w.session.chosen == [0, 1, 2, 3] && w.session.frame.layout == "square")
        // Photos that are not finished are not replaced without a question.
        #expect(!w.shoot.decorate(cuts, frame: frame))
        let work = PreviewWork()
        w.shoot.work = work; w.shoot.finishedStrip = cuts[0]
        w.shoot.openFinish(); w.shoot.perform(.save)
        #expect(w.shoot.place == .finish && work.commands == [.save] && w.shoot.finishedStrip != nil)
        #expect(w.shoot.decorate(cuts, frame: frame))
        w.shoot.startOver(nil)
        #expect(w.shoot.work == nil && w.shoot.finishedStrip == nil && w.shoot.frame.layout == "square")
    }
    /// Pose, mission and pet texts are looked up from tables, so no tool finds them in the code.
    @Test func textsOfTablesHaveEnglish() {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../tools/strings").standardized
        var new: Set<String> = []
        for file in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            new.formUnion(((try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))) ?? [:]).keys)
        }
        guard !new.isEmpty else { return }
        let texts = POSES.flatMap { [$0.name, $0.cap] } + MISSIONS.flatMap { [$0.name, $0.cap] } + petFrames().flatMap { [$0.name, $0.cfg.titleText, $0.cfg.message] } + PetSound.allCases.map(\.name)
            + FILTERS.map(\.name) + LAYOUTS.map(\.name) + PRESETS.map(\.name) + EDS.map(edName)
        for text in texts { #expect(Localizer.shared.hasEnglish(text) || new.contains(text), "\(text)") }
    }
}
