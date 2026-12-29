import Foundation
import MomentServices

/// The text for a failed call in the account area. The server's own message is never shown.
func accountErrorText(_ error: any Error) -> String {
    switch (error as? APIError)?.code {
    case "not_configured": L("아직 준비 중이에요.")
    case "auth", "login_required": L("로그인이 필요해요.")
    case "rate_limited": L("요청이 많아요. 잠시 뒤 다시 해 주세요.")
    case "network", "timeout": L("인터넷 연결을 확인해 주세요.")
    case "bad_email": L("이메일 주소를 확인해 주세요.")
    case "bad_phone": L("전화번호를 확인해 주세요.")
    case "bad_birthday": L("생일을 확인해 주세요.")
    case "bad_seller_name": L("판매자 이름은 2글자 이상이에요.")
    case "bad_image": L("JPEG 사진만 올릴 수 있어요.")
    case "too_large": L("사진이 너무 커요.")
    case "locked": L("한 번 저장한 이름·생일·이메일은 바꿀 수 없어요. 바꾸려면 고객센터에 문의해 주세요.")
    default: L("잠시 뒤 다시 해 주세요.")
    }
}
func failed<Value>(_ error: any Error) -> Loadable<Value> { .failed(accountErrorText(error), offline: (error as? APIError)?.isOffline ?? false) }

/// "1,234 Moments": the money has the same name in every language.
func momentsText(_ count: Int) -> String { grouped(count) + " " + AppConfig.moneyName }
func grouped(_ count: Int) -> String {
    let digits = String(abs(count))
    let text = digits.enumerated().map { ($0.offset > 0 && (digits.count - $0.offset) % 3 == 0 ? "," : "") + String($0.element) }.joined()
    return (count < 0 ? "-" : "") + text
}

/// Calendar dates of the texts, always counted in the Gregorian calendar like the server.
let gregorian = Calendar(identifier: .gregorian)
/// "1월 26일"
func monthDay(_ date: Date) -> String {
    let part = gregorian.dateComponents([.month, .day], from: date)
    return L("{0}월 {1}일", part.month!, part.day!)
}
/// "2026. 12. 27."
func fullDate(_ date: Date) -> String {
    let part = gregorian.dateComponents([.year, .month, .day], from: date)
    return "\(part.year!). \(part.month!). \(part.day!)."
}

extension Plan {
    public var name: String {
        switch self { case .free: L("무료"); case .basic: L("베이직"); case .event: L("행사"); case .pro: L("프로") }
    }
    public var fullName: String {
        switch self { case .free: L("무료"); case .basic: L("베이직 월 구독"); case .event: L("행사 7일 이용권"); case .pro: L("프로 월 구독") }
    }
}

extension Feature {
    /// The smallest plan that opens it.
    public var plan: Plan {
        switch self {
        case .nomark, .frames, .stickers: .basic
        case .studio, .event, .gallery: .event
        case .duo, .relay, .remote, .album: .pro
        }
    }
    /// Also opened by the old 플러스 subscription.
    var inPlus: Bool { [.nomark, .frames, .stickers, .duo, .relay, .remote].contains(self) }
    public var name: String {
        switch self {
        case .nomark: L("워터마크 없음")
        case .frames: L("모든 프레임")
        case .stickers: L("모든 스티커")
        case .studio: L("로고·행사 이름 프레임")
        case .event: L("행사 모드")
        case .gallery: L("손님 폰 갤러리")
        case .duo: L("친구와 같이 찍기")
        case .relay: L("릴레이 네컷")
        case .remote: L("폰을 리모컨으로")
        case .album: L("우리 앨범·공유 앨범")
        }
    }
    public var explanation: String {
        switch self {
        case .nomark: L("사진과 영상에 Moment Cut 표시가 없어요")
        case .frames: L("에디션마다 모든 기본 프레임")
        case .stickers: L("에디션마다 모든 스티커")
        case .studio: L("내 로고와 행사 이름을 넣은 프레임")
        case .event: L("무인 촬영, 자동 초기화, 키오스크 화면")
        case .gallery: L("행사 사진을 손님이 QR로 바로 받아 가요")
        case .duo: L("서로 다른 폰 두 대로 한 프레임에 같이 찍어요")
        case .relay: L("링크로 친구들이 한 컷씩 채워요")
        case .remote: L("다른 폰으로 셔터를 눌러요")
        case .album: L("사진을 모아 앨범으로 나눠요")
        }
    }
}
