import Foundation
import MomentServices
import Observation

/// The cards of 함께 that belong to people who shoot together. 행사, 포즈 미션 and 반려동물 모드 have their own models.
public enum TogetherCard: String, CaseIterable, Identifiable, Sendable {
    case duo, relay, remote, guests
    public var id: String { rawValue }
    public enum Group: String, CaseIterable, Sendable { case friends, event }
    public var group: Group { self == .guests ? .event : .friends }
    /// What the person who starts it needs. Friends and guests who only join never need anything.
    public var feature: Feature { switch self { case .duo: .duo; case .relay: .relay; case .remote: .remote; case .guests: .gallery } }
}

/// The 함께 section: which cards there are, what they say, and which one a scanned link opens.
@MainActor @Observable public final class TogetherModel {
    @ObservationIgnored private let plans: any PlanGate
    private let guests: GuestsHostModel
    /// 행사 모드 is running: guests of an event see none of these cards.
    @ObservationIgnored private let isEventMode: @MainActor () -> Bool
    public init(plans: any PlanGate, guests: GuestsHostModel, isEventMode: @escaping @MainActor () -> Bool) { self.plans = plans; self.guests = guests; self.isEventMode = isEventMode }

    /// The cards of a group; an empty group is not shown, not even its title.
    public func cards(_ group: TogetherCard.Group) -> [TogetherCard] { isEventMode() ? [] : TogetherCard.allCases.filter { $0.group == group } }
    /// Everybody sees the cards; without the plan they carry a small mark and open the plans.
    public func needsPlan(_ card: TogetherCard) -> Bool { !plans.isOpen(card.feature) }
    public func title(_ group: TogetherCard.Group) -> String { group == .friends ? L("친구와") : L("행사") }
    public func title(_ card: TogetherCard) -> String {
        switch card {
        case .duo: L("멀리 있는 친구와 찍기")
        case .relay: L("릴레이 네컷")
        case .remote: L("폰을 리모컨으로")
        case .guests: guests.isOpen ? L("손님 폰 갤러리 열기") : L("손님 폰으로 찍기")
        }
    }
    public func text(_ card: TogetherCard) -> String {
        switch card {
        case .duo: L("코드 하나로 두 카메라를 한 프레임에 담아요")
        case .relay: L("링크를 보내면 친구들이 각자 시간 날 때 한 컷씩 채워요")
        case .remote: L("아이패드로 찍을 때 이 폰으로 셔터를 눌러요")
        case .guests: guests.isOpen ? L("받은 사진 {0}장 · 다시 열어 QR을 보여 줘요", guests.photos.count) : L("QR 하나로 손님 사진이 이 화면에 모여요")
        }
    }
    /// The gallery is receiving.
    public func isRunning(_ card: TogetherCard) -> Bool { card == .guests && guests.isOpen }

    /// What a scanned QR code, an opened link or a pasted text means for this area; nil: nothing here.
    public static func destination(_ text: String) -> TogetherLink? { TogetherLink(text) }
}
