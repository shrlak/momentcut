import Foundation
import MomentServices
import Observation

/// 소식 받기: consent to advertising by text message and by e-mail, in 설정 › 계정 and once in a sheet after the first login.
/// Both are off until the person turns them on, and never tied together.
@MainActor @Observable public final class NewsModel {
    public enum Channel: CaseIterable, Sendable { case sms, email }

    public private(set) var state = Loadable<Consents>.loading
    /// The channel being saved; its switch is off meanwhile.
    public private(set) var saving: Channel?
    /// "2026. 12. 27. 문자 수신 동의 · 이메일 수신 거부로 저장했어요." The law asks for the result with its date.
    public private(set) var message = ""

    /// The sheet 소식 받기 (선택) is open. It closes only with 저장 or 건너뛰기.
    public private(set) var isAsking = false
    /// The two switches of the sheet
    public var wantsSMS = false
    public var wantsEmail = false
    public private(set) var isSavingSheet = false
    public private(set) var sheetError = ""

    @ObservationIgnored private let service: AccountService
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private let retry: Duration
    @ObservationIgnored private var uid: String?

    public init(service: AccountService, announcer: any Announcer, retry: Duration = .seconds(8)) { self.service = service; self.announcer = announcer; self.retry = retry }

    func change(to uid: String?) {
        guard uid != self.uid else { return }
        self.uid = uid
        state = .loading; message = ""; isAsking = false; wantsSMS = false; wantsEmail = false; sheetError = ""
    }
    public func load() async {
        guard let uid else { return }
        do {
            let answer = try await service.consents()
            if uid == self.uid { state = .ready(answer) }
        } catch { if uid == self.uid, state.value == nil { state = failed(error) } }
    }

    public static func name(_ channel: Channel) -> String { channel == .sms ? L("광고성 정보 문자(SMS) 수신 동의 (선택)") : L("광고성 정보 이메일 수신 동의 (선택)") }
    public func isOn(_ channel: Channel) -> Bool { answer(channel)?.on ?? false }
    private func answer(_ channel: Channel) -> Consents.Answer? { channel == .sms ? state.value?.sms : state.value?.email }
    /// "동의 · 2026. 12. 27."; "" before the first answer
    public func note(_ channel: Channel) -> String {
        guard let answer = answer(channel), let date = answer.date else { return "" }
        return (answer.on ? L("동의") : L("거부")) + " · " + AppText.numbers(date)
    }
    public var hint: String { L("문자는 프로필의 전화번호로, 이메일은 연락용 이메일(없으면 로그인 이메일)로 보내요. 체크를 풀면 바로 그만 받아요.") }

    /// Saves one switch at once. When that fails, the switch goes back.
    public func set(_ channel: Channel, _ on: Bool) async {
        guard saving == nil, let old = state.value, on != isOn(channel) else { return }
        let uid = uid
        var shown = old
        if channel == .sms { shown.sms.on = on } else { shown.email.on = on }
        state = .ready(shown); saving = channel; message = L("저장하는 중이에요…")
        defer { saving = nil }
        do {
            let new = try await service.setConsents(sms: channel == .sms ? on : nil, email: channel == .email ? on : nil)
            guard uid == self.uid else { return }
            state = .ready(new); message = Self.result(new)
        } catch {
            guard uid == self.uid else { return }
            state = .ready(old); message = accountErrorText(error)
        }
    }
    static func result(_ all: Consents) -> String {
        let date = [all.sms.date, all.email.date].compactMap { $0 }.max() ?? Date()
        let word = { (on: Bool) in on ? L("동의") : L("거부") }
        return L("{0} 문자 수신 {1} · 이메일 수신 {2}로 저장했어요.", AppText.numbers(date), word(all.sms.on), word(all.email.on))
    }

    // MARK: The sheet after the first login

    /// Opens the sheet once for each account and device, when nobody answered on another device yet. Waits while `isBusy` (shooting, 행사 모드, another sheet).
    public func askOnce(isBusy: () -> Bool) async {
        guard let uid, !service.wasAskedForConsent(uid) else { return }
        await load()
        guard uid == self.uid, let answer = state.value, !answer.asked else { return }
        while isBusy() {
            do { try await Task.sleep(for: retry) } catch { return }
            guard uid == self.uid else { return }
        }
        guard state.value?.asked == false else { return }
        isAsking = true
    }
    /// 저장: sends both answers, also when both are off; that records the refusal with its date.
    public func saveSheet() async {
        guard isAsking, !isSavingSheet, let uid else { return }
        isSavingSheet = true; sheetError = ""
        defer { isSavingSheet = false }
        do {
            let new = try await service.setConsents(sms: wantsSMS, email: wantsEmail)
            service.rememberAskedForConsent(uid)
            guard uid == self.uid else { return }
            state = .ready(new); isAsking = false
            announcer.say(Self.result(new))
        } catch { if uid == self.uid { sheetError = accountErrorText(error) } }
    }
    /// 건너뛰기, also Esc and swiping down: sends nothing. Another device asks once more.
    public func skipSheet() {
        guard isAsking, !isSavingSheet, let uid else { return }
        service.rememberAskedForConsent(uid)
        isAsking = false
    }
}
