import Foundation
import MomentServices
import Observation

/// The values in the toolbar: account button, plan, and the badge of 행사 모드.
@MainActor @Observable public final class HeaderModel {
    @ObservationIgnored private let account: AccountParts
    @ObservationIgnored private let event: EventModeModel
    public init(account: AccountParts, event: EventModeModel) { self.account = account; self.event = event }

    /// The badge "행사 모드" with a lock. A tap turns the mode off with the PIN (`AppModel.tapEventBadge`).
    public var showsEventBadge: Bool { event.isOn }
    public var eventBadge: String { L("행사 모드") }
    public var eventBadgeLabel: String { L("행사 모드 끄기 (PIN)") }

    /// Guests of an event see neither account nor plan.
    public var showsAccount: Bool { !event.isOn }
    /// First letter of the name for the round button; "" shows the person symbol.
    public var initial: String { account.initial }
    public var photo: Data? { account.photo }
    public var accountLabel: String { account.account.isSignedIn ? L("계정: {0}", account.displayName) : L("로그인") }
    /// "프로 플랜" while something is paid for; nil in the free plan, where a word would only take room.
    public var plan: String? { !event.isOn && account.plans.isActive ? account.offers.currentName : nil }
}
