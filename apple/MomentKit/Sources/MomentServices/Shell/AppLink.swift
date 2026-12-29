import Foundation

/// Every address that opens the app: links and QR codes of the website, and the app's own `momentcut://`.
///
/// The website asks its parts in a fixed order and the first one that accepts gets the link (`MC.hooks.route` in index.html). The app keeps
/// that order, so a link with several parts opens the same thing on both sides.
public enum AppLink: Equatable, Sendable {
    /// The end of a login; `AccountParts.open` reads it.
    case login(URL)
    /// 사진 받기, 손님 폰으로 찍기, 멀리 있는 친구와 찍기, 릴레이 네컷, 폰을 리모컨으로
    case together(TogetherLink)
    /// 공유 앨범
    case album(String)
    /// 목소리·영상 메시지, 선물, 타임캡슐
    case keepsake(KeepsakeLink)
    /// Back from a payment on the website. The page is where the result shows.
    case payment(PaymentPage)
    /// 친구 초대
    case invite(String)
    /// 프레임 공유 코드
    case frameCode(String)
    /// `?demo`: the drawn camera, for a device without one
    case demo

    public enum PaymentPage: Equatable, Sendable { case plans, moments }

    /// Reads a scanned or pasted text, or an address that opened the app. The link may stand in the middle of a message.
    /// nil: nothing that belongs to Moment Cut.
    public init?(_ text: String) {
        if let code = Self.frameCode(in: text) { self = .frameCode(code); return }
        guard let link = Self.address(in: text), let parts = URLComponents(string: link) else { return nil }
        let isOwn = parts.scheme?.lowercased() == AppConfig.callbackScheme
        guard isOwn || Self.isWebsite(parts) else { return nil }
        if isOwn, parts.host == "auth", let url = URL(string: link) { self = .login(url); return }
        if isOwn, parts.host == "capsule", let id = parts.path.split(separator: "/").first { self = .keepsake(.capsule(String(id))); return }

        let query = Self.query(parts.percentEncodedQuery ?? "")
        func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
        func filled(_ name: String) -> String? { value(name).flatMap { $0.isEmpty ? nil : $0 } }
        if parts.path.hasSuffix("/photos.html"), let id = value("album") { self = .album(id); return }
        let edition = TogetherLink.known(value("ed") ?? "")

        if let id = filled("get") { self = .together(.receive(peerID: id, edition: edition)) }
        else if filled("mc_bill") != nil { self = .payment(.plans) }
        else if let host = filled("join") { self = .together(.gallery(host: host, edition: edition)) }
        else if let code = value("duo")?.filter({ $0.isASCII && $0.isNumber }), code.count == 6 { self = .together(.duo(code: code)) }
        else if let id = value("msg") { self = .keepsake(.message(id)) }
        else if let id = value("album"), OnlineAlbumService.isAlbumID(id) { self = .album(id) }
        else if let id = value("remote") { self = .together(.remote(peerID: id)) }
        else if let id = value("relay") { self = .together(.relay(id: id)) }
        else if let id = value("gift") { self = .keepsake(.gift(id)) }
        else if let id = value("capsule") { self = .keepsake(.capsule(id)) }
        else if filled("mc_pay") != nil { self = .payment(.moments) }
        else if let code = value("invite").flatMap(InviteService.code) { self = .invite(code) }
        else if value("demo") != nil { self = .demo }
        else { return nil }
    }

    /// The friend's invite in a link that also opens something else. It is kept for the first login, so no friend loses the gift.
    public static func invite(in text: String) -> String? {
        guard let link = address(in: text), let parts = URLComponents(string: link), isWebsite(parts) || parts.scheme == AppConfig.callbackScheme else { return nil }
        return query(parts.percentEncodedQuery ?? "").first { $0.name == "invite" }.flatMap { InviteService.code(in: $0.value) }
    }

    /// Guests who come through these links see only the one page they need: no tabs, no login, no music.
    public var isForGuests: Bool {
        switch self {
        case .together, .album, .keepsake(.message), .keepsake(.gift): true
        default: false
        }
    }

    // MARK: Reading

    /// The first address in a text: ours first, also without "https://" as some messengers cut it.
    private static func address(in text: String) -> String? {
        let site = AppConfig.website.host! + "/momentcut"
        for word in text.split(whereSeparator: { $0.isWhitespace || "<>\"“”'‘’".contains($0) }).map(String.init) {
            if let start = word.range(of: AppConfig.callbackScheme + "://", options: .caseInsensitive) { return clean(String(word[start.lowerBound...])) }
            if let start = word.range(of: site, options: .caseInsensitive) { return "https://" + clean(String(word[start.lowerBound...])) }
        }
        return nil
    }
    /// A bracket or a full stop after a link belongs to the sentence.
    private static func clean(_ link: String) -> String {
        var link = link
        while let last = link.last, ").,!?]".contains(last) { link.removeLast() }
        // Letters that a messenger left unescaped would make the whole address unreadable.
        return link.unicodeScalars.map { $0.isASCII ? String($0) : String($0).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "" }.joined()
    }
    private static func isWebsite(_ parts: URLComponents) -> Bool {
        ["https", "http"].contains(parts.scheme?.lowercased() ?? "") && parts.host?.lowercased() == AppConfig.website.host
            && (parts.path == "/momentcut" || parts.path.hasPrefix("/momentcut/"))
    }
    /// Like `URLSearchParams`: "+" is a space, the first of several equal names counts, a name without "=" has an empty value.
    static func query(_ text: String) -> [(name: String, value: String)] {
        func plain(_ part: Substring) -> String {
            let spaced = part.replacing("+", with: " ")
            return spaced.removingPercentEncoding ?? String(spaced)
        }
        return text.split(separator: "&").map { part in
            let pair = part.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            return (plain(pair[0]), pair.count > 1 ? plain(pair[1]) : "")
        }
    }
    /// A frame code, also with line breaks from a chat. It has to be the whole text, because its letters could be part of a word.
    private static func frameCode(in text: String) -> String? {
        let clean = text.filter { !$0.isWhitespace && $0 != "\u{feff}" }
        return clean.count <= ShareCode.maxLength && clean.wholeMatch(of: #/MC[12]\.[A-Za-z0-9_\-]{8,}/#) != nil ? clean : nil
    }
}
