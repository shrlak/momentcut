import Foundation
import MomentEngine
import Testing
@testable import MomentFeatures
@testable import MomentServices

/// A sleep that ends when the test says so.
final class Gate: @unchecked Sendable {
    private let lock = NSLock()
    private var waiting: [CheckedContinuation<Void, Never>] = [], asked: [Double] = []
    var seconds: [Double] { lock.withLock { asked } }
    @Sendable func sleep(_ seconds: Double) async { await withCheckedContinuation { c in lock.withLock { asked.append(seconds); waiting.append(c) } } }
    func open() { lock.withLock { let all = waiting; waiting = []; return all }.forEach { $0.resume() } }
}
@MainActor func settle(_ until: () -> Bool = { false }) async { for _ in 0..<60 where !until() { try? await Task.sleep(for: .milliseconds(5)) } }

@MainActor @Suite struct ShellAnnouncementTests {
    @Test func aNoticeStaysLongEnoughAndGoes() async {
        let gate = Gate(), a = Announcements(sleep: gate.sleep)
        a.say("")
        #expect(a.notice == nil)
        a.say("저장했어요")
        #expect(a.notice?.text == "저장했어요" && a.notice?.seconds == 2.3)
        a.say(String(repeating: "가", count: 40))
        #expect(a.notice!.seconds > 3 && Announcements.seconds(String(repeating: "가", count: 400)) == 6)
        await settle { gate.seconds.count == 2 }
        gate.open()
        await settle { a.notice == nil }
        #expect(a.notice == nil)
    }
    @Test func theFirstNoticeDoesNotTakeTheSecondAway() async {
        let gate = Gate(), a = Announcements(sleep: gate.sleep)
        a.say("하나"); await settle { gate.seconds.count == 1 }
        a.say("둘"); gate.open()
        await settle()
        #expect(a.notice?.text == "둘")
        a.hideNotice()
        #expect(a.notice == nil)
    }
    @Test func questionsComeOneAfterTheOther() async {
        let a = Announcements()
        async let first = a.ask(Question("하나", action: "네"))
        await settle { a.question != nil }
        async let second = a.ask(Question("둘", action: "네"))
        await settle()
        #expect(a.question?.title == "하나")
        a.answer(true)
        #expect(a.question?.title == "둘")
        a.answer(false); a.answer(true)
        let answers = await (first, second)
        #expect(answers.0 && !answers.1 && a.question == nil)
    }
}

@Suite struct ShellKeyTests {
    func state(_ change: (inout KeyState) -> Void = { _ in }) -> KeyState { var s = KeyState(); change(&s); return s }

    @Test func spaceShootsOnlyOnTheCamera() {
        #expect(KeyCommand.from(.space, in: state()) == nil)
        #expect(KeyCommand.from(.space, in: state { $0.place = .camera }) == .shoot)
        #expect(KeyCommand.from(.space, in: state { $0.place = .camera; $0.isTyping = true }) == nil)
        #expect(KeyCommand.from(.space, in: state { $0.place = .camera; $0.isCovered = true }) == nil)
        #expect(KeyCommand.from(.space, in: state { $0.place = .camera; $0.mayShoot = false }) == nil)
        #expect(KeyCommand.from(.space, in: state { $0.place = .camera; $0.section = .gallery }) == nil)
    }
    @Test func escapeStopsOrLetsGo() {
        #expect(KeyCommand.from(.escape, in: state { $0.place = .camera; $0.isShooting = true }) == .stop)
        #expect(KeyCommand.from(.escape, in: state { $0.place = .camera; $0.isKiosk = true }) == nil)
        #expect(KeyCommand.from(.escape, in: state { $0.place = .edit; $0.hasSelection = true }) == .cancel)
        #expect(KeyCommand.from(.escape, in: state()) == nil)
    }
    @Test func returnGoesOnOnlyWithEnoughPhotos() {
        #expect(KeyCommand.from(.enter, in: state()) == .next)
        #expect(KeyCommand.from(.enter, in: state { $0.place = .choose }) == nil)
        #expect(KeyCommand.from(.enter, in: state { $0.place = .choose; $0.isComplete = true }) == .next)
        #expect(KeyCommand.from(.enter, in: state { $0.place = .edit }) == nil)
    }
    @Test func arrowsMoveTheStickerOrTurnThePage() {
        let chosen = state { $0.place = .edit; $0.hasSelection = true }
        #expect(KeyCommand.from(.up, shift: true, in: chosen) == .move(.up, far: true))
        #expect(KeyCommand.from(.left, in: chosen) == .move(.left, far: false))
        #expect(KeyCommand.from(.left, in: state()) == .previous)
        #expect(KeyCommand.from(.right, in: state { $0.section = .gallery; $0.hasOpenPhoto = true }) == .following)
        #expect(KeyCommand.from(.right, in: state { $0.section = .gallery }) == nil)
        #expect(KeyCommand.from(.delete, in: chosen) == .delete)
        #expect(KeyCommand.from(.delete, in: state { $0.hasSelection = true; $0.isTyping = true }) == nil)
    }
    @Test func stepsAndLimitsOfTheWebsite() {
        #expect(KeyCommand.moved(0.5, 0.5, .left, far: false) == (0.495, 0.5))
        #expect(KeyCommand.moved(0.5, 0.5, .down, far: true) == (0.5, 0.52))
        #expect(KeyCommand.moved(0.99, 0.001, .right, far: true).x == 1)
        #expect(KeyCommand.moved(0.99, 0.001, .up, far: false).y == 0)
    }
    @Test func commandKeys() {
        let edit = state { $0.place = .edit; $0.canUndo = true; $0.canRedo = true }
        #expect(KeyCommand.from(.character("z"), command: true, in: edit) == .undo)
        #expect(KeyCommand.from(.character("Z"), command: true, shift: true, in: edit) == .redo)
        #expect(KeyCommand.from(.character("s"), command: true, in: edit) == .save)
        #expect(KeyCommand.from(.character("p"), command: true, in: edit) == .print)
        #expect(KeyCommand.from(.character("z"), command: true, in: state { $0.canUndo = true; $0.isTyping = true }) == nil)
        #expect(KeyCommand.from(.character("s"), command: true, in: state()) == nil)
        #expect(KeyCommand.from(.character("s"), in: edit) == nil)
        #expect(KeyCommand.from(.character("3"), command: true, in: state()) == .section(.gallery))
        #expect(KeyCommand.from(.character("6"), command: true, in: state()) == nil)
        #expect(KeyCommand.from(.character(","), command: true, in: state()) == .settings)
        #expect(KeyCommand.from(.character(","), command: true, in: state { $0.isKiosk = true }) == nil)
        #expect(KeyCommand.from(.character("1"), command: true, in: state { $0.isShooting = true }) == nil)
    }
    @Test func keysOfTheStudio() {
        let studio = state { $0.section = .frame; $0.isStudio = true; $0.isTyping = true }, chosen = state { $0.section = .frame; $0.isStudio = true; $0.hasSelection = true }
        // Zooming goes on while a name is typed.
        for (key, command) in [("+", KeyCommand.zoomIn), ("=", .zoomIn), ("-", .zoomOut), ("0", .zoomToFit)] {
            #expect(KeyCommand.from(.character(Character(key)), command: true, in: studio) == command)
            #expect(KeyCommand.from(.character(Character(key)), command: true, in: state()) == nil)
            #expect(KeyCommand.from(.character(Character(key)), in: studio) == nil)
        }
        #expect(KeyCommand.from(.up, option: true, in: chosen) == .layerUp && KeyCommand.from(.down, option: true, in: chosen) == .layerDown)
        #expect(KeyCommand.from(.up, in: chosen) == .move(.up, far: false))
        #expect(KeyCommand.from(.up, option: true, in: studio) == nil)
    }
}

/// The same numbers every time.
struct SameRandom: RandomNumberGenerator, Sendable {
    var seed: UInt64 = 7
    mutating func next() -> UInt64 { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return seed }
}

@MainActor @Suite struct ShellAmbienceTests {
    let music = PreviewMusic(), gate = Gate(), preferences = Preferences(store: MemoryStore(), deviceLanguages: ["ko"])
    func model() -> AmbienceModel { AmbienceModel(device: music, preferences: preferences, sleep: gate.sleep) }
    func frame(_ edition: String) -> FrameConfig { cfgFromPreset(MomentEngine.edition(edition).first, edition) }

    @Test func numbersOfTheWebsite() {
        let counts = ["xmas": 140, "ny": 47 + 34, "val": 30, "grad": 40, "bday": 60 + 14, "basic": 0]
        for (edition, count) in counts {
            let field = Particles(edition: edition, random: SameRandom())
            #expect(field.items(Ambience()).count == count, "\(edition)")
            #expect(field.isEmpty == (count == 0))
        }
    }
    @Test func theyFallAndComeBackAtTheTop() {
        var field = Particles(edition: "xmas", random: SameRandom())
        let before = field.items(Ambience())
        field.step(1 / 60)
        let after = field.items(Ambience())
        #expect(zip(before, after).allSatisfy { ($0.y...($0.y + 0.0012)).contains($1.y) || $1.y < 0 })
        for _ in 0..<4000 { field.step(1 / 60) }
        #expect(field.items(Ambience()).allSatisfy { (-0.021...1.021).contains($0.y) && (0...1).contains($0.opacity) })
        // After a pause they go on where they were, instead of jumping.
        let still = field.items(Ambience()); field.step(3600)
        #expect(zip(still, field.items(Ambience())).allSatisfy { abs($1.y - $0.y) < 0.01 || $1.y < 0.01 })
    }
    @Test func musicWaitsForTheFirstTouchAndFollowsTheFrame() async {
        let m = model()
        m.show(.frame, frame: frame("basic"), edition: "basic", photo: nil, strip: nil, isHome: true)
        gate.open(); await settle()
        #expect(music.log.isEmpty && m.song == nil)
        m.touched()
        #expect(music.log.count == 1 && m.song != nil)
        let first = m.song?.id
        await settle { !gate.seconds.isEmpty }
        #expect(gate.seconds.allSatisfy { $0 == 0.3 })
        m.show(.frame, frame: frame("bday"), edition: "bday", photo: nil, strip: nil, isHome: true)
        await settle(); gate.open(); await settle { m.song?.id != first }
        #expect(m.song?.id != first && music.log.last == m.song?.id)
    }
    @Test func switchBackgroundAndRecordingMakeItQuiet() {
        let m = model()
        m.touched()
        preferences.values.music = false; m.update()
        #expect(music.log.last == "stop" && m.song == nil)
        preferences.values.music = true; m.update()
        #expect(m.song != nil)
        m.quiet(.background, true); m.quiet(.recording, true); m.quiet(.background, false)
        #expect(music.log.last == "stop")
        m.quiet(.recording, false)
        #expect(music.log.last != "stop")
        music.otherMusicPlays = true; m.update()
        #expect(music.log.last == "stop")
    }
    @Test func pageColoursFollowTheFrameAndLeaveWithIt() {
        let m = model(), birthday = frame("bday")
        m.show(.frame, frame: birthday, edition: "bday", photo: nil, strip: nil, isHome: true)
        #expect(m.colors == pageColors(for: birthday) && m.colors != nil && m.fade == 0.6 && m.particles != nil)
        m.show(.plain, frame: birthday, edition: "bday", photo: nil, strip: nil, isHome: false)
        #expect(m.colors == nil && m.particles == nil && m.particleFrame(after: 1 / 60).isEmpty)
    }
    @Test func reducedMotionStopsEverythingThatMoves() {
        let m = model()
        m.reduceMotion = true
        m.show(.frame, frame: frame("bday"), edition: "bday", photo: nil, strip: nil, isHome: true)
        #expect(m.colors != nil && m.fade == 0 && m.particles == nil && m.particleFrame(after: 1 / 60).isEmpty)
        m.reduceMotion = false
        #expect(m.particleFrame(after: 1 / 60).count == 74)
    }
}

@Suite struct ShellPermissionTests {
    @Test func everyPermissionSaysWhereToAllowIt() {
        for permission in AppPermission.allCases { #expect(permission.deniedText.contains("설정 › Moment Cut")) }
    }
}
