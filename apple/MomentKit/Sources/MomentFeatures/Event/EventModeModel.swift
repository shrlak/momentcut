import Foundation
import MomentEngine
import MomentServices
import Observation

/// 행사 모드: the device stands on a table and guests come one after another. Menus are hidden, the app returns to the start by itself, and only the
/// host's PIN ends it.
@MainActor @Observable public final class EventModeModel {
    /// The entry in 함께 › 행사 and in 설정. Signed out it is there too and asks for the login.
    public enum Entry { case needsLogin, off, on }
    /// Where the guest is.
    public enum Place: Sendable { case start, camera, choose, edit, finish }
    /// What the host types to turn the mode on. The view binds to it.
    public struct Setup: Equatable {
        /// Four digits each, typed hidden.
        public var pin = ""
        public var again = ""
        /// 30, 60 or 120 seconds.
        public var idle = 60
        /// "지금 프레임으로 고정해요 (바로 촬영)"
        public var lock = false
        public internal(set) var error: String?
    }
    public enum PinReason: Equatable { case turnOff, goHome, quit }
    public struct PinPrompt: Equatable {
        public let reason: PinReason
        /// The view binds to it.
        public var pin = ""
        public internal(set) var error: String?
        public var title: String {
            switch reason {
            case .turnOff: L("행사 모드를 끌까요?")
            case .goHome: L("처음 화면으로 갈까요?")
            case .quit: L("앱을 닫을까요?")
            }
        }
        public var message: String { reason == .goHome ? L("찍은 사진이 사라져요. 관리자 PIN을 넣어 주세요.") : L("관리자 PIN을 넣어 주세요.") }
    }

    /// The window that turns the mode on; nil while closed.
    public var setup: Setup?
    /// The PIN window; nil while closed.
    public var pinPrompt: PinPrompt?
    /// "다음 분을 위해 처음 화면으로 돌아가요": 10 … 0, nil while it does not show.
    public private(set) var countdown: Int?
    public private(set) var place = Place.start

    private let store: EventStore, plans: any PlanGate, announcer: any Announcer, kiosk: any KioskDevice, system: any SystemDevice, stage: any EventStage
    private let collector: EventCollector?, recovery: RecoveryModel?
    private let isSignedIn: () -> Bool, signIn: () async -> Bool, now: () -> Date
    private var lastInput: Date
    private var doneAt: Date?
    private var countdownEnd: Date?
    private var qrOpen = false
    private var qrBusy = false
    private var answer: CheckedContinuation<Bool, Never>?

    /// `isSignedIn`: with a real account, not only the anonymous one. `signIn` shows the login and answers whether it worked.
    public init(store: EventStore, plans: any PlanGate, announcer: any Announcer, kiosk: any KioskDevice, system: any SystemDevice, stage: any EventStage, collector: EventCollector? = nil,
                recovery: RecoveryModel? = nil, isSignedIn: @escaping () -> Bool, signIn: @escaping () async -> Bool, now: @escaping () -> Date = Date.init) {
        self.store = store; self.plans = plans; self.announcer = announcer; self.kiosk = kiosk; self.system = system; self.stage = stage; self.collector = collector; self.recovery = recovery
        self.isSignedIn = isSignedIn; self.signIn = signIn; self.now = now; lastInput = now()
    }

    // MARK: what the screens read

    /// While true: no tab bar, no way home without the PIN, no login or account, no 처음부터 다시, no saving of all shots, no edition line, no camera options
    /// sheet, no 함께, and no 사진 속 메시지, 선물 링크 and 타임캡슐 in 꾸미기 and 완성. Strips do not go into the host's 갤러리.
    /// Swipe back and closing a sheet that would leave the flow are off; `blockedBack()` says why.
    public var isOn: Bool { store.mode.on }
    /// The home screen shows only the locked frame: no swiping, no edition, no 컷 수 and 모양, no 전체 보기, no 친구와 찍기.
    public var isFrameLocked: Bool { store.mode.on && store.mode.lock }
    public var entry: Entry { store.mode.on ? .on : isSignedIn() ? .off : .needsLogin }
    /// 설정 › 행사 모드
    public var statusText: String { store.mode.on ? L("켜져 있어요") : L("꺼져 있어요") }
    public var idleText: String { L("{0}초", store.mode.idle) }
    public var frameText: String { store.mode.lock ? L("고정해요") : L("손님이 골라요") }
    public var idleChoices: [Int] { EventMode.idleChoices }
    /// A hint for the host in the setup: only 사용법 유도 keeps guests inside the app.
    public var suggestsGuidedAccess: Bool { !kiosk.isGuidedAccessOn }

    // MARK: on and off

    /// 행사 모드 켜기: login, plan, then the setup window. `lock` ticks the frame lock (행사 맞춤 › 행사 모드로 고정).
    public func open(lock: Bool? = nil) async {
        if store.mode.on { announcer.say(L("행사 모드가 이미 켜져 있어요")); return }
        if !isSignedIn() { guard await signIn() else { return } }
        guard await plans.require(.event) else { return }
        var new = Setup()
        new.idle = store.mode.idle; new.lock = lock ?? store.mode.lock
        setup = new
    }
    public func cancelSetup() { setup = nil }
    /// 행사 모드 켜기
    public func turnOn() {
        guard var typed = setup else { return }
        typed.error = nil
        if !EventStore.isPin(typed.pin) { typed.error = L("PIN 4자리를 숫자로 넣어 주세요") } else if typed.pin != typed.again { typed.error = L("두 PIN이 달라요"); typed.again = "" }
        guard typed.error == nil else { setup = typed; return }
        let frame = stage.frame
        store.turnOn(pin: typed.pin, idle: typed.idle, edition: frame.edition, cfg: typed.lock ? frame.cfg : nil, background: typed.lock ? frame.background : nil)
        setup = nil
        announcer.say(store.mode.lock ? L("행사 모드를 켰어요. 시작하면 바로 촬영해요") : L("행사 모드를 켰어요"))
        lock(true)
        startOver()
    }
    /// Once at start: when the mode was on, it still is, with the same edition and frame. Before `RecoveryModel.check`.
    public func resumeAfterLaunch() {
        guard store.mode.on else { return }
        lock(true)
        lastInput = now()
        stage.startOver(startFrame)
    }
    private func lock(_ on: Bool) { kiosk.setKiosk(on); system.keepAwake(on, reason: "event mode") }
    /// The badge "행사 모드".
    public func askToTurnOff() async {
        guard store.mode.on, await askPin(.turnOff) else { return }
        store.turnOff()
        endCountdown(); doneAt = nil; qrOpen = false; qrBusy = false
        lock(false)
        announcer.say(L("행사 모드를 껐어요"))
    }
    /// The logo: back to the start, with the PIN. Does nothing on the start screen.
    public func askToGoHome() async {
        guard store.mode.on, place != .start, await askPin(.goHome) else { return }
        startOver()
    }
    /// Mac, ⌘W and ⌘Q: true when the app may close.
    public func askToQuit() async -> Bool { store.mode.on ? await askPin(.quit) : true }
    /// Someone tried to go back.
    public func blockedBack() { announcer.say(L("행사 모드에서는 뒤로 갈 수 없어요")) }

    // MARK: PIN

    private func askPin(_ reason: PinReason) async -> Bool {
        answerPin(false)
        return await withCheckedContinuation { answer = $0; pinPrompt = PinPrompt(reason: reason) }
    }
    private func answerPin(_ right: Bool) { pinPrompt = nil; answer?.resume(returning: right); answer = nil }
    /// 확인 (or Enter)
    public func confirmPin() {
        guard var typed = pinPrompt else { return }
        guard EventStore.isPin(typed.pin) else { typed.error = L("PIN 4자리를 넣어 주세요"); pinPrompt = typed; return }
        switch store.check(pin: typed.pin) {
        case .right: return answerPin(true)
        case .wrong: typed.error = L("PIN이 맞지 않아요")
        case .locked: typed.error = L("여러 번 틀렸어요. 30초 뒤에 다시 해 주세요")
        }
        typed.pin = ""
        pinPrompt = typed
    }
    /// The way out for a forgotten PIN: Face ID or the passcode of this device.
    public func unlockAsOwner() async {
        guard pinPrompt != nil, await kiosk.unlockAsOwner(reason: L("행사 모드를 관리해요")), pinPrompt != nil else { return }
        answerPin(true)
    }
    /// 취소, Esc, or a tap outside.
    public func cancelPin() { answerPin(false) }

    // MARK: the guest

    /// A screen of the shooting flow appeared.
    public func moved(to place: Place) {
        self.place = place
        if place == .start { doneAt = nil; qrOpen = false; qrBusy = false }
        if place == .start || place == .camera { endCountdown() }
        touched()
    }
    /// Any touch, key, pointer or text input; the camera also calls it for every shot.
    public func touched() { lastInput = now() }
    /// 저장, 복사, 공유, 영상 was tapped or the print window closed, also when nothing was saved in the end: the guest is probably done.
    public func finished() { guard store.mode.on else { return }; doneAt = now() }
    /// The QR window. It has its own limit, so that a forgotten one does not block the device.
    public func qrOpened() { qrOpen = true; touched() }
    /// Photos are being sent now; nothing interrupts that.
    public func qrSending(_ busy: Bool) { qrBusy = busy; touched() }
    public func qrClosed() { qrOpen = false; qrBusy = false; finished() }

    /// Seconds without a touch that are allowed right now.
    var limit: Double {
        if qrOpen { return 120 }
        return doneAt == nil ? Double(store.mode.idle) : min(20, Double(store.mode.idle))
    }
    /// Once a second.
    public func tick() {
        guard store.mode.on, !qrBusy else { return }
        let time = now()
        if let end = countdownEnd {
            countdown = max(0, Int(end.timeIntervalSince(time).rounded(.up)))
            if time >= end { startOver() }
            return
        }
        guard time.timeIntervalSince(max(lastInput, doneAt ?? lastInput)) >= limit else { return }
        // On the start screen there is nothing to clean up but a forgotten PIN window.
        if place == .start { answerPin(false) } else { countdownEnd = time.addingTimeInterval(10); countdown = 10 }
    }
    /// Runs `tick` as long as the app is open (`.task` of the root view).
    public func run(sleep: EventSleep = eventSleep) async { while !Task.isCancelled { tick(); await sleep(1) } }
    /// "더 할게요"
    public func moreTime() { endCountdown(); doneAt = nil; touched() }
    private func endCountdown() { countdownEnd = nil; countdown = nil }

    /// "처음으로" on 완성: the guest is done and makes room for the next one, without a PIN.
    public func nextGuest() { if store.mode.on { startOver() } }
    /// Ready for the next guest: the finished strip goes into the event album, everything else of this guest is deleted.
    private func startOver() {
        endCountdown(); answerPin(false)
        doneAt = nil; qrOpen = false; qrBusy = false; place = .start; touched()
        collector?.finish()
        recovery?.clear()
        stage.startOver(startFrame)
    }
    private var startFrame: EventStageFrame { EventStageFrame(edition: store.mode.edition, cfg: store.mode.cfg, background: store.lockedBackground) }
}
