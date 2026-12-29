import Foundation
import MomentServices
import Observation

/// 친구 초대: my link, how many friends came, and the gift for a link I got from a friend.
@MainActor @Observable public final class InviteModel {
    public private(set) var state = Loadable<InviteInfo>.loading
    /// Result of the last action, one line.
    public private(set) var message = ""
    /// A friend's code waits for the login.
    public private(set) var isWaiting: Bool

    @ObservationIgnored private let service: InviteService
    @ObservationIgnored private let device: any AccountDevice
    @ObservationIgnored private let announcer: any Announcer
    /// The balance changed.
    @ObservationIgnored var onReceived: () async -> Void = {}
    @ObservationIgnored private var uid: String?
    @ObservationIgnored private var claiming = false

    public init(service: InviteService, device: any AccountDevice, announcer: any Announcer) {
        self.service = service; self.device = device; self.announcer = announcer
        isWaiting = service.waiting != nil
    }
    func change(to uid: String?) {
        guard uid != self.uid else { return }
        self.uid = uid
        state = .loading; message = ""
    }

    // MARK: My link

    public func load() async {
        guard let uid else { return }
        do {
            let info = try await service.info()
            if uid == self.uid { state = .ready(info) }
        } catch { if uid == self.uid, state.value == nil { state = failed(error) } }
    }
    /// The server gives no link while invites are switched off.
    public var isOff: Bool { state.value.map { !$0.enabled || $0.code == nil } ?? false }
    /// All friends came; the link goes away.
    public var isFull: Bool { state.value.map { $0.invited >= $0.max } ?? false }
    /// nil while loading, when invites are off and when all friends came
    public var link: URL? { isOff || isFull ? nil : state.value?.link }

    public var explanation: String {
        L("친구가 내 링크로 처음 가입하면 친구와 나 모두 {0}를 받아요. 최대 {1}명까지예요.", momentsText(state.value?.perInvite ?? AppConfig.inviteMoments), state.value?.max ?? AppConfig.inviteFriends)
    }
    public var hint: String { L("새로 가입한 계정만, 한 계정은 한 번만 세요. Moments는 프레임 마켓에서 프레임을 살 때 써요.") }
    /// "2/5명 초대함"
    public var progress: String { state.value.map { L("{0}/{1}명 초대함", $0.invited, $0.max) } ?? "" }
    /// "받은 10 Moments"
    public var received: String { state.value.map { L("받은 {0}", momentsText($0.earned)) } ?? "" }
    public var fullText: String { L("{0}명을 모두 초대했어요. 고마워요.", state.value?.max ?? AppConfig.inviteFriends) }

    public func copyLink() {
        guard let link else { return }
        message = device.copy(link.absoluteString) ? L("링크를 복사했어요.") : L("복사하지 못했어요. 링크를 길게 눌러 복사해 주세요.")
    }
    /// The text that goes with `link` into the share sheet.
    public var shareText: String { L("Moment Cut으로 같이 네컷 찍어요. 이 링크로 가입하면 {0}를 받아요.", momentsText(state.value?.perInvite ?? AppConfig.inviteMoments)) }

    // MARK: A friend's link

    /// A link that opened the app, or a link or code that was typed or pasted. false when there is no invite in it.
    @discardableResult public func accept(_ text: String) async -> Bool {
        guard let code = InviteService.code(in: text) else { message = L("초대 링크를 확인해 주세요."); return false }
        service.keep(code)
        isWaiting = true; message = ""
        if uid == nil { announcer.say(L("친구가 초대했어요. 로그인하면 {0}를 받아요.", momentsText(AppConfig.inviteMoments))) } else { await claim() }
        return true
    }
    /// Runs right after every login, before anything else is recorded for the account: only a new account gets the gift.
    func claim() async {
        guard uid != nil, !claiming else { return }
        claiming = true
        defer { claiming = false; isWaiting = service.waiting != nil }
        do {
            guard let moments = try await service.claim() else { return }
            announcer.say(L("친구 초대 선물로 {0}를 받았어요", momentsText(moments)))
            await onReceived()
        } catch {
            switch (error as? APIError)?.code {
            case "not_new": announcer.say(L("초대 선물은 새로 가입한 계정에만 드려요."))
            case "invite_full": announcer.say(L("이 초대 링크는 이미 다 썼어요."))
            // The person typed it just now or opened it: a wrong code should not vanish without a word.
            case "invalid_invite", "not_found": message = L("초대 링크를 확인해 주세요.")
            case "self_invite": message = L("내 초대 링크예요. 친구에게 보내 주세요.")
            case "already_claimed": message = L("초대 선물은 이미 받았어요.")
            default: break
            }
        }
    }
}
