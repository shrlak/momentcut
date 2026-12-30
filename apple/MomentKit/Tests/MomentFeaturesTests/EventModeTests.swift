import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices

@MainActor @Suite struct EventModeTests {
    let world = EventWorld()
    var mode: EventModeModel { world.mode }

    @Test func asksForLoginAndPlanFirst() async {
        world.signedIn = false; world.loginWorks = false
        #expect(mode.entry == .needsLogin)
        await mode.open()
        #expect(mode.setup == nil && world.plans.required.isEmpty)
        world.loginWorks = true; world.plans.open = []
        await mode.open()
        #expect(mode.setup == nil && world.plans.required == [.event] && mode.entry == .off)
    }
    @Test func checksThePinsInOrder() async {
        await mode.open(lock: true)
        #expect(mode.setup?.idle == 60 && mode.setup?.lock == true)
        mode.setup?.pin = "12"; mode.setup?.again = "13"
        mode.turnOn()
        #expect(mode.setup?.error == "PIN 4자리를 숫자로 넣어 주세요")
        mode.setup?.pin = "1234"; mode.setup?.again = "1235"
        mode.turnOn()
        #expect(mode.setup?.error == "두 PIN이 달라요" && mode.setup?.again == "" && !mode.isOn)
        mode.setup?.again = "1234"
        world.stage.frame = EventStageFrame(edition: "bday", cfg: FrameConfig(), background: Data([1]))
        mode.turnOn()
        #expect(mode.isOn && mode.isFrameLocked && mode.setup == nil && world.kiosk.isKiosk && world.say.said == ["행사 모드를 켰어요. 시작하면 바로 촬영해요"])
        #expect(world.stage.startedOver == [EventStageFrame(edition: "bday", cfg: FrameConfig(), background: Data([1]))])
        #expect(mode.statusText == "켜져 있어요" && mode.frameText == "고정해요" && mode.idleText == "60초")
        await mode.open()
        #expect(world.say.said.last == "행사 모드가 이미 켜져 있어요")
    }
    @Test func turnsOffOnlyWithThePin() async {
        await world.turnOn()
        #expect(world.say.said == ["행사 모드를 켰어요"] && world.stage.startedOver.last?.cfg == nil)
        let asking = Task { await mode.askToTurnOff() }
        await eventSettle()
        #expect(mode.pinPrompt?.title == "행사 모드를 끌까요?")
        mode.pinPrompt?.pin = "12"; mode.confirmPin()
        #expect(mode.pinPrompt?.error == "PIN 4자리를 넣어 주세요")
        for i in 1...5 {
            mode.pinPrompt?.pin = "0000"; mode.confirmPin()
            #expect(mode.pinPrompt?.error == (i < 5 ? "PIN이 맞지 않아요" : "여러 번 틀렸어요. 30초 뒤에 다시 해 주세요") && mode.pinPrompt?.pin == "")
        }
        await world.clock.pass(31)
        mode.pinPrompt?.pin = "1234"; mode.confirmPin()
        await asking.value
        #expect(!mode.isOn && mode.pinPrompt == nil && !world.kiosk.isKiosk && world.say.said.last == "행사 모드를 껐어요")
    }
    @Test func forgottenPinAndQuitting() async {
        #expect(await mode.askToQuit())
        await world.turnOn()
        let first = Task { await mode.askToQuit() }
        await eventSettle()
        #expect(mode.pinPrompt?.title == "앱을 닫을까요?")
        await mode.unlockAsOwner()
        #expect(mode.pinPrompt != nil)
        mode.cancelPin()
        #expect(await first.value == false)
        let second = Task { await mode.askToQuit() }
        await eventSettle()
        world.kiosk.isOwner = true
        await mode.unlockAsOwner()
        #expect(await second.value)
    }
    @Test func goesHomeWithThePin() async {
        await world.turnOn()
        await mode.askToGoHome()
        #expect(mode.pinPrompt == nil)
        mode.moved(to: .edit)
        let asking = Task { await mode.askToGoHome() }
        await eventSettle()
        #expect(mode.pinPrompt?.message == "찍은 사진이 사라져요. 관리자 PIN을 넣어 주세요.")
        mode.pinPrompt?.pin = "1234"; mode.confirmPin()
        await asking.value
        #expect(mode.place == .start && world.stage.startedOver.count == 2)
    }
    @Test(arguments: [EventModeModel.Place.camera, .choose, .edit, .finish]) func returnsWhenNobodyIsThere(place: EventModeModel.Place) async {
        await world.turnOn()
        mode.moved(to: place)
        await world.clock.pass(29); mode.tick()
        #expect(mode.countdown == nil)
        await world.clock.pass(1); mode.tick()
        #expect(mode.countdown == 10)
        await world.clock.pass(4); mode.touched(); mode.tick()
        #expect(mode.countdown == 6)
        mode.moreTime()
        await world.clock.pass(29); mode.tick()
        #expect(mode.countdown == nil)
        await world.clock.pass(1); mode.tick()
        await world.clock.pass(10); mode.tick()
        #expect(mode.countdown == nil && mode.place == .start && world.stage.startedOver.count == 2)
        await world.clock.pass(500); mode.tick()
        #expect(mode.countdown == nil)
    }
    @Test func returnsFasterWhenDone() async {
        await world.turnOn(idle: 120)
        mode.moved(to: .finish); mode.finished()
        await world.clock.pass(10); mode.touched()
        await world.clock.pass(19); mode.tick()
        #expect(mode.countdown == nil)
        await world.clock.pass(1); mode.tick()
        #expect(mode.countdown == 10)
        mode.moreTime()
        await world.clock.pass(20); mode.tick()
        #expect(mode.countdown == nil)
    }
    @Test func anOpenQRHasItsOwnLimit() async {
        await world.turnOn()
        mode.moved(to: .finish); mode.qrOpened(); mode.qrSending(true)
        await world.clock.pass(500); mode.tick()
        #expect(mode.countdown == nil)
        mode.qrSending(false)
        await world.clock.pass(119); mode.tick()
        #expect(mode.countdown == nil)
        await world.clock.pass(1); mode.tick()
        #expect(mode.countdown == 10)
        mode.moreTime(); mode.qrClosed()
        await world.clock.pass(20); mode.tick()
        #expect(mode.countdown == 10)
    }
    @Test func aForgottenPinWindowCloses() async {
        await world.turnOn()
        let asking = Task { await mode.askToTurnOff() }
        await eventSettle()
        await world.clock.pass(30); mode.tick()
        await asking.value
        #expect(mode.pinPrompt == nil && mode.isOn)
    }
    @Test func theNextGuestStartsFreshAndTheStripIsKept() async throws {
        let event = world.addEvent()
        await world.turnOn()
        world.collector.strip = { EventStrip(shots: [UUID()], look: 1, layout: "strip", edition: "basic") { StubImage("strip", 1200, 3600) } }
        world.recovery.shotTaken(0, StubImage("s", 1, 1), session: .init(edition: "basic", cfg: FrameConfig(), selected: [], stickers: []))
        mode.moved(to: .finish)
        mode.nextGuest()
        await world.collector.written(); await world.recovery.written()
        #expect(world.store.photos(event).count == 1 && RecoveryStore(files: world.files).load() == nil && mode.place == .start)
    }
    @Test func survivesARestart() async {
        await world.turnOn(lock: true)
        let store = EventStore(store: world.values, secrets: world.secrets, files: world.files), stage = PreviewEventStage(), kiosk = PreviewKiosk(), system = PreviewSystem()
        let again = EventModeModel(store: store, plans: world.plans, announcer: world.say, kiosk: kiosk, system: system, stage: stage, isSignedIn: { false }, signIn: { false })
        #expect(again.entry == .on)
        again.resumeAfterLaunch()
        #expect(kiosk.isKiosk && system.awake == ["event mode"] && stage.startedOver == [EventStageFrame(edition: "basic", cfg: FrameConfig())])
        again.blockedBack()
        #expect(world.say.said.last == "행사 모드에서는 뒤로 갈 수 없어요")
    }
}

@MainActor @Suite struct EventRecoveryTests {
    let world = EventWorld()
    var recovery: RecoveryModel { world.recovery }
    private func session(_ selected: [Int] = [], layout: String = "strip") -> RecoveryStore.Session {
        var cfg = FrameConfig(); cfg.layout = layout
        return .init(edition: "basic", cfg: cfg, selected: selected, stickers: [])
    }
    /// The model after a restart, with `count` shots on disk.
    private func after(_ count: Int, _ session: RecoveryStore.Session, seconds: Double) async -> RecoveryModel {
        for i in 0..<count { recovery.shotTaken(i, StubImage("\(i)", 1600, 1200), session: session) }
        await recovery.written(); await world.clock.pass(seconds)
        return RecoveryModel(files: world.files, events: world.store, tools: world.tools, announcer: world.say, now: { [clock = world.clock] in clock.now }, sleep: world.clock.sleep)
    }
    private let plan: (String) -> (plan: Int, needed: Int) = { $0 == "grid9" ? (12, 9) : (8, 4) }

    @Test func continuesWithTheMissingShots() async {
        let model = await after(3, session(), seconds: 70)
        model.check(openedByLink: false, isBusy: false)
        #expect(model.offer?.detail == "3장 · 1분 전")
        let back = model.resume(plan: plan)
        #expect(back?.shots.count == 3 && back?.missing == 1 && world.say.said.last == "3장을 불러왔어요. 이어서 찍어요")
        #expect(model.continuing?.label == "4 / 8 · 이어서 찍어요" && model.continuing?.button == "4번째 컷 찍기")
        for _ in 4..<8 { #expect(!model.continued()) }
        #expect(model.continued() && model.continuing == nil && world.say.said.last == "8장을 다 찍었어요. 4장을 골라요")
    }
    @Test func opensChoosingWhenThereAreEnough() async {
        let model = await after(5, session([4, 9, 4, 1]), seconds: 7200)
        model.check(openedByLink: false, isBusy: false)
        #expect(model.offer?.detail == "5장 · 2시간 전")
        let back = model.resume(plan: plan)
        #expect(back?.missing == 0 && back?.session.selected == [4, 1] && world.say.said.last == "5장을 불러왔어요. 4장을 골라요" && model.continuing == nil)
    }
    @Test func asksOnlyWhenItFits() async {
        let model = await after(8, session(), seconds: 60)
        model.check(openedByLink: true, isBusy: false); model.check(openedByLink: false, isBusy: true)
        #expect(model.offer == nil)
        model.check(openedByLink: false, isBusy: false)
        model.discard()
        await model.written()
        #expect(model.offer == nil && world.say.said.last == "남은 사진을 지웠어요" && RecoveryStore(files: world.files).load() == nil)
        #expect(model.resume(plan: plan) == nil && world.say.said.last == "사진을 불러오지 못했어요")
        let old = await after(8, session(), seconds: 3 * 3600 + 1)
        old.check(openedByLink: false, isBusy: false); await old.written()
        #expect(old.offer == nil && RecoveryStore(files: world.files).load() == nil)
    }
    @Test func neverShowsAGuestsPhotosToTheNext() async {
        await world.turnOn(idle: 30)
        let soon = await after(4, session(), seconds: 20)
        soon.check(openedByLink: false, isBusy: false)
        #expect(soon.offer != nil)
        await world.clock.pass(60)
        #expect(soon.offer == nil && RecoveryStore(files: world.files).load() != nil)
        let late = RecoveryModel(files: world.files, events: world.store, tools: world.tools, announcer: world.say, now: { [clock = world.clock] in clock.now })
        late.check(openedByLink: false, isBusy: false); await late.written()
        #expect(late.offer == nil && RecoveryStore(files: world.files).load() == nil)
    }
    @Test func savesOnlyChanges() async {
        recovery.save(session([1]))
        await recovery.written()
        #expect(world.files.names(in: "recovery").isEmpty)
        recovery.shotTaken(0, StubImage("a", 1, 1), session: session(), background: Data([7]))
        await recovery.written()
        let first = RecoveryStore(files: world.files).load()?.session
        await world.clock.pass(5)
        recovery.save(session()); await recovery.written()
        #expect(RecoveryStore(files: world.files).load()?.session == first)
        recovery.save(session([0])); await recovery.written()
        #expect(RecoveryStore(files: world.files).load()?.session.selected == [0] && RecoveryStore(files: world.files).background == Data([7]))
        recovery.shotTaken(1, StubImage("b", 1, 1), session: session()); recovery.clear(); await recovery.written()
        #expect(world.files.names(in: "recovery").isEmpty)
    }
}

@MainActor @Suite struct EventPrintTests {
    let world = EventWorld()
    @Test func fitsEveryLayoutOnThePaper() {
        let sizes: [(String, Double, Double)] = [("strip", 1200, 3600), ("wide", 3640, 1010), ("square", 2400, 2400), ("grid6", 2400, 3200), ("grid6w", 3600, 2400), ("grid9", 2400, 2400)]
        let jobs = sizes.map { StripPrintJob(layout: $0, pictureWidth: $1, pictureHeight: $2) }
        #expect(jobs.map(\.isLandscape) == [false, true, false, false, true, false])
        #expect(jobs[0].copies == [.init(x: 0, y: 0, width: 2, height: 6), .init(x: 2, y: 0, width: 2, height: 6)])
        #expect(jobs[2].copies == [.init(x: 0, y: 1, width: 4, height: 4)] && jobs[4].copies == [.init(x: 0, y: 0, width: 6, height: 4)])
        #expect(jobs.allSatisfy { job in job.copies.allSatisfy { $0.x >= 0 && $0.y >= 0 && $0.x + $0.width <= job.width + 1e-9 && $0.y + $0.height <= job.height + 1e-9 } })
    }
    @Test func printsAndTellsWhatWentWrong() async {
        let model = StripPrintModel(printer: world.printer, store: world.store, announcer: world.say)
        world.printer.printer = "ipp://x"
        await model.pickPrinter()
        #expect(await model.print(layout: "strip") { StubImage("s", 1200, 3600) } && world.printer.strips.last?.printer == nil)
        await world.turnOn()
        #expect(await model.print(layout: "strip") { StubImage("s", 1200, 3600) } && world.printer.strips.last?.printer == "ipp://x" && !model.isPrinting)
        #expect(await !model.print(layout: "strip") { nil } && world.say.said.last == "인쇄할 사진을 만들지 못했어요")
        world.printer.prints = false
        #expect(await !model.print(layout: "strip") { StubImage("s", 1, 1) })
        world.printer.fails = true
        #expect(await !model.print(layout: "strip") { StubImage("s", 1, 1) } && world.say.said.last == "인쇄를 시작하지 못했어요")
        model.forgetPrinter()
        #expect(!model.hasPrinter)
    }
}
