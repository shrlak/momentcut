import Foundation
import MomentEngine
import MomentServices
import Observation

/// 손짓으로 찍기 and 말로 찍기: a V sign, an open palm or "김치" does what the shutter does. Port of js/gesture.js.
@MainActor @Observable public final class HandsFreeModel {
    /// The line at the lower left of the camera picture.
    public enum Hint: Equatable {
        case none
        /// "브이나 손바닥, “김치”로 찍어요"
        case waiting(String)
        /// A sign is held; the ring fills up from 0 to 1.
        case holding(String, progress: Double)
        /// Shown for 1.3 seconds
        case done(String)
    }
    enum Press { case shot, started, busy }
    static let pause = SignHold.cooldownMs / 1000, doneTime = 1.3
    static let words = ["김치", "치즈", "kimchi", "cheese", "チーズ", "茄子", "patata", "сыр"]

    public private(set) var hint = Hint.none
    /// The rows are hidden when the device cannot do it.
    public var hasHand: Bool { hand.isAvailable }
    public var hasVoice: Bool { voice.isAvailable }

    private let preferences: Preferences, hand: any HandDevice, voice: any VoiceDevice, announcer: any Announcer, now: () -> Date, sleep: EventSleep
    @ObservationIgnored var press: () -> Press = { .busy }
    /// The camera screen is in front and shows a picture.
    private var isOpen = false
    /// A press would do something now: nothing is counted, no sheet is open.
    private var isReady = false
    private var handRuns = false
    private var voiceRuns = false
    /// The recogniser gave up; the switch off and on tries again.
    private var voiceGaveUp = false
    /// Half a second of the same sign; the hand has to go down before the next one counts.
    private var signs = SignHold()
    /// Phrases that have pressed already
    private var phrases: Set<Int> = []
    private var lastWord = Date.distantPast
    private var doneRound = 0

    init(preferences: Preferences, hand: any HandDevice, voice: any VoiceDevice, announcer: any Announcer, now: @escaping () -> Date, sleep: @escaping EventSleep) {
        self.preferences = preferences; self.hand = hand; self.voice = voice; self.announcer = announcer; self.now = now; self.sleep = sleep
    }

    func update(isOpen: Bool, isReady: Bool) {
        self.isOpen = isOpen; self.isReady = isReady
        let wantsHand = isOpen && isReady && preferences.values.handShutter && hand.isAvailable
        if wantsHand, !handRuns {
            handRuns = true; signs.reset()
            hand.start { [weak self] in self?.saw($0) }
        } else if !wantsHand, handRuns { handRuns = false; hand.stop() }
        // It goes on listening during the countdown, because starting takes a moment; what it hears then does not count.
        if !preferences.values.voiceShutter { voiceGaveUp = false }
        let wantsVoice = isOpen && preferences.values.voiceShutter && voice.isAvailable && !voiceGaveUp
        if wantsVoice, !voiceRuns {
            voiceRuns = true; phrases = []
            voice.start(language: Localizer.shared.language.listens, words: Self.words) { [weak self] in self?.heard($0) }
        } else if !wantsVoice, voiceRuns { voiceRuns = false; voice.stop() }
        if case .done = hint, isOpen { return }
        wait()
    }
    private func wait() {
        guard isOpen, isReady, handRuns || voiceRuns else { hint = .none; return }
        hint = .waiting(handRuns && voiceRuns ? L("브이나 손바닥, “김치”로 찍어요") : handRuns ? L("브이나 손바닥을 보이면 찍어요") : L("“김치”라고 말하면 찍어요"))
    }
    private func done(_ text: String) {
        hint = .done(text)
        doneRound += 1
        let mine = doneRound
        Task { [weak self, sleep] in
            await sleep(Self.doneTime)
            guard let self, mine == doneRound, case .done = hint else { return }
            wait()
        }
    }

    // MARK: hand

    private func saw(_ sign: HandSign?) {
        guard handRuns else { return }
        switch signs.feed(sign, now().timeIntervalSince1970 * 1000) {
        case .none: break
        case .lost: wait()
        case .hold(let sign, let progress): hint = .holding(sign == .victory ? L("브이 그대로…") : L("손바닥 그대로…"), progress: progress)
        case .fire:
            switch press() {
            case .shot: done(L("찰칵"))
            case .started: done(L("알아봤어요. 곧 찍어요"))
            case .busy: wait()
            }
        }
    }

    // MARK: voice

    private func heard(_ event: VoiceEvent) {
        guard voiceRuns else { return }
        switch event {
        case .heard(let phrase, let alternatives):
            guard !phrases.contains(phrase), alternatives.contains(where: saidCheese) else { return }
            phrases.insert(phrase)
            let time = now()
            guard isReady, time.timeIntervalSince(lastWord) >= Self.pause else { return }
            lastWord = time
            switch press() {
            case .shot: done(L("찰칵"))
            case .started: done(L("알아들었어요. 곧 찍어요"))
            case .busy: break
            }
        case .denied:
            voiceRuns = false; voice.stop()
            preferences.values.voiceShutter = false
            announcer.say(L("마이크를 쓸 수 없어서 말로 찍기를 껐어요. 설정에서 마이크와 음성 인식을 허용해 주세요."))
            wait()
        case .failed:
            voiceRuns = false; voiceGaveUp = true; voice.stop()
            announcer.say(L("지금은 말을 알아듣지 못해요. 버튼으로 찍어 주세요."))
            wait()
        }
    }
}

extension AppLanguage {
    /// What the recogniser listens in. The texts of the other languages ask for "cheese".
    var listens: String {
        switch self {
        case .ko: "ko-KR"
        case .ja: "ja-JP"
        case .zhHans: "zh-CN"
        case .zhHant: "zh-TW"
        case .es: "es-ES"
        case .ru: "ru-RU"
        default: "en-US"
        }
    }
}
