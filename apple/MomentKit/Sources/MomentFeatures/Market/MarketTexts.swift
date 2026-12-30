import Foundation
import MomentEngine
import MomentServices

// Texts that several market screens share.

enum MarketTexts {
    /// What went wrong, from the server's error word ("errText" in js/market.js).
    static func error(_ error: any Error) -> String {
        switch (error as? APIError)?.code {
        case "bad_frame": L("이 프레임은 올릴 수 없어요. 글자에 링크나 기호(<, >)가 있으면 빼 주세요.")
        case "bad_title": L("제목을 2글자 이상 적어 주세요.")
        case "bad_seller_name": L("판매자 이름은 2글자 이상이에요.")
        case "bad_price": L("가격을 다시 골라 주세요.")
        case "bad_image": L("미리보기를 만들지 못했어요.")
        case "own_item": L("내가 올린 프레임이에요.")
        case "seller_required": L("판매자 이름과 판매자 약관 동의가 먼저 필요해요.")
        case "forbidden": L("권한이 없어요.")
        case "license_required": L("먼저 받거나 사야 해요.")
        case "insufficient_credits": shortage((error as? APIError)?.need)
        case "not_found": L("프레임을 찾지 못했어요.")
        case "not_available": L("지금은 받을 수 없는 프레임이에요.")
        case "price_changed": L("가격이 바뀌었어요. 다시 확인해 주세요.")
        case "too_many_items": L("올릴 수 있는 프레임 수를 다 썼어요. 안 쓰는 프레임을 내려 주세요.")
        case "too_large": L("프레임 파일이 너무 커요. 그림이나 로고를 더 작은 이미지로 바꿔 주세요.")
        case "daily_cap": L("오늘은 더 올릴 수 없어요. 내일 다시 해 주세요.")
        case "rate_limited": L("요청이 많아요. 잠시 뒤 다시 해 주세요.")
        case "blocked": L("운영 정책에 따라 내려간 프레임이에요.")
        case "storage_full": L("마켓 저장 공간이 가득 찼어요.")
        case "not_configured": L("아직 준비 중이에요.")
        case "login_required", "auth": L("로그인이 필요해요.")
        case "network", "timeout": L("인터넷 연결을 확인해 주세요.")
        default: L("잠시 뒤 다시 해 주세요.")
        }
    }
    static func isOffline(_ error: any Error) -> Bool { (error as? APIError)?.isOffline == true }
    static func failed<Value>(_ error: any Error) -> Loadable<Value> { .failed(self.error(error), offline: isOffline(error)) }

    static func shortage(_ need: Int?) -> String {
        guard let need, need > 0 else { return L("Moments가 모자라요.") }
        return L("Moments가 모자라요. {0}가 더 필요해요.", moments(need))
    }
    /// "1,200 Moments", "1 Moment"
    static func moments(_ n: Int) -> String { number(n) + " " + (n == 1 ? String(AppConfig.moneyName.dropLast()) : AppConfig.moneyName) }
    static func number(_ n: Int) -> String { n.formatted(.number.locale(Localizer.shared.locale)) }
    /// "4.5", and "4" for a whole number
    static func rating(_ r: Double) -> String { r == r.rounded() ? String(Int(r)) : String(r) }
    static func line(_ parts: [String]) -> String { parts.filter { !$0.isEmpty }.joined(separator: " · ") }
    static func shape(_ layout: String) -> String { FrameShape.of(layout).name }
    /// What became of a listing that is not in the market; empty for a live one.
    static func status(_ s: MarketItem.Status) -> String {
        switch s { case .live: ""; case .hidden: L("숨김(검토 중)"); case .blocked: L("차단됨"); case .deleted: L("내려감") }
    }
}

extension MarketItem {
    /// "무료" or "1 Moment"
    public var priceText: String { price > 0 ? MarketTexts.moments(price) : L("무료") }
    /// The price on a card, or that the person has it already.
    public var tagText: String { mine ? L("내가 올림") : isOwned ? L("받음") : priceText }
    /// "판매자 · 생일 · ♥ 3 · ★ 4.5"
    public var cardText: String {
        MarketTexts.line([sellerName, FrameEdition.name(edition), likes > 0 ? "♥ \(likes)" : "", rating.map { "★ " + MarketTexts.rating($0) } ?? ""])
    }
}

extension OfficialFrame {
    /// Name in the language of the app; the frame is saved under it.
    public var title: String { Localizer.shared.text(name, english: nameEn) }
    /// "음력 1월 1일"
    public var day: String { Localizer.shared.text(when, english: whenEn) }
    public var about: String { Localizer.shared.text(desc, english: descEn) }
    /// The frame as in frames/official/<id>.momentcut-frame.json.
    public var config: FrameConfig {
        let usual = EDDEF(edition)
        var c = FrameConfig()
        c.edition = edition; c.mood = mood; c.bg = bg; c.v = usual.v; c.bdayName = usual.bdayName; c.bdayAge = usual.bdayAge
        c.border = text.border; c.borderColor = text.borderColor ?? "#ffffff"
        c.titleText = text.titleText; c.titleFont = text.titleFont; c.titleColor = text.titleColor; c.textColor = text.textColor
        c.message = text.message; c.brandText = text.brandText
        return c
    }
    func matches(_ search: String) -> Bool {
        search.isEmpty || ([title, about, name, nameEn, desc, descEn, when, whenEn, "moment cut", "공식"] + tags).contains { $0.lowercased().contains(search.lowercased()) }
    }
}
