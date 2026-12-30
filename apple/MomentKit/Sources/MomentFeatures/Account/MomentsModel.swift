import Foundation
import MomentServices
import Observation

/// Moments: what the person has, what frames earned, and the history. Also greets on the birthday.
@MainActor @Observable public final class MomentsModel {
    /// One line of the history, ready to show.
    public struct Line: Identifiable, Equatable, Sendable {
        public var id: String
        /// "프레임 구매", "친구 초대" …
        public var title: String
        /// "+5" or "-1"
        public var amount: String
        public var isIncome: Bool
        /// "2026. 12. 27.", with the name of the frame when there is one
        public var note: String
        /// "잔액 1,234" or ""
        public var balance: String
        /// Tag 수익: counts to the earnings, not to the Moments to spend
        public var isEarning: Bool
        /// Tag 테스트
        public var isTest: Bool
    }

    /// Everything loaded so far; stays while it is read again.
    public private(set) var state = Loadable<Wallet>.loading
    public private(set) var isSignedIn = false
    public private(set) var isLoadingMore = false
    /// Error of 더 보기; the lines already shown stay.
    public private(set) var moreError = ""

    @ObservationIgnored private let wallet: WalletService
    @ObservationIgnored private let account: AccountService
    @ObservationIgnored private let announcer: any Announcer
    @ObservationIgnored private var uid: String?
    @ObservationIgnored private var greeted: Int?

    public init(wallet: WalletService, account: AccountService, announcer: any Announcer) { self.wallet = wallet; self.account = account; self.announcer = announcer }

    func change(to uid: String?) {
        guard uid != self.uid else { return }
        self.uid = uid
        isSignedIn = uid != nil; state = .loading; moreError = ""; greeted = nil
    }

    /// Reads balance and newest history. Call it when the page appears, after anything that changes Moments, and for 다시 시도.
    public func load() async {
        guard let uid else { return }
        do {
            let new = try await wallet.load()
            if uid == self.uid { state = .ready(new); moreError = "" }
        } catch { if uid == self.uid, state.value == nil { state = failed(error) } }
    }
    public var hasMore: Bool { state.value?.next != nil }
    /// 더 보기: the next 30 older lines.
    public func loadMore() async {
        guard let uid, !isLoadingMore, let shown = state.value, let next = shown.next else { return }
        isLoadingMore = true; moreError = ""
        defer { isLoadingMore = false }
        do {
            let older = try await wallet.load(before: next)
            // The list may have been read again meanwhile; then the older part does not fit any more.
            guard uid == self.uid, var now = state.value, now.next == next else { return }
            let known = Set(now.history.map(\.id))
            now.history += older.history.filter { !known.contains($0.id) }
            now.next = older.next
            state = .ready(now)
        } catch { if uid == self.uid { moreError = accountErrorText(error) } }
    }

    /// nil while it is not known
    public var balance: Int? { state.value?.balance }
    /// "1,234 Moments"; "" while it is not known
    public var balanceText: String { balance.map(momentsText) ?? "" }
    /// Earnings of own market frames. They can neither be spent nor paid out yet.
    public var earnedText: String { state.value.map { momentsText($0.earned) } ?? "" }
    /// The server runs in test mode.
    public var isTest: Bool { state.value.map { $0.mode != "live" } ?? false }
    public var lines: [Line] { state.value?.history.map(Self.line) ?? [] }

    static func line(_ entry: WalletEntry) -> Line {
        let own = entry.memo.flatMap(memoName)
        let extra = entry.kind == "topup" || own != nil ? "" : entry.memo ?? ""
        return Line(id: entry.id, title: own ?? kindName(entry.kind), amount: (entry.amount > 0 ? "+" : "") + grouped(entry.amount), isIncome: entry.amount > 0,
                    note: [AppText.numbers(entry.date), extra].filter { !$0.isEmpty }.joined(separator: " · "), balance: entry.balanceAfter.map { L("잔액 {0}", grouped($0)) } ?? "",
                    isEarning: entry.bucket == "earned", isTest: entry.test)
    }
    private static func memoName(_ memo: String) -> String? {
        switch memo { case "invite": L("친구 초대"); case "invite_welcome": L("초대 선물"); case "birthday": L("생일 선물"); default: nil }
    }
    private static func kindName(_ kind: String) -> String {
        switch kind {
        case "topup": L("충전")
        case "purchase": L("프레임 구매")
        case "sale": L("판매 수익")
        case "commission": L("수수료")
        case "refund": L("환불")
        case "clawback": L("환불 회수")
        default: L("조정")
        }
    }

    /// After a login and when the page opens: the server gives the birthday gift, the app congratulates once.
    public func checkBirthday() async {
        guard let uid, let gift = try? await account.birthday(), uid == self.uid else { return }
        if gift.justGranted { await load() }
        guard let given = gift.granted, !given.seen, greeted != given.year, uid == self.uid else { return }
        greeted = given.year
        announcer.say(L("생일 축하해요. {0}를 선물로 드렸어요", momentsText(given.credits)))
        do { _ = try await account.birthday(seen: given.year) } catch { greeted = nil }
    }
}
