import Foundation

/// The links of the website that connect two devices. The app writes exactly these, because the other side may only have the website.
public enum TogetherLink: Equatable, Sendable {
    /// 멀리 있는 친구와 찍기, 6 digits
    case duo(code: String)
    /// 릴레이 네컷
    case relay(id: String)
    /// 폰을 리모컨으로; the secret id, not the code
    case remote(peerID: String)
    /// 손님 폰으로 찍기: a 6-digit code or (old QR codes) the secret id
    case gallery(host: String, edition: String)
    /// 사진 받기
    case receive(peerID: String, edition: String)

    static let editions: Set<String> = ["xmas", "ny", "val", "grad", "bday", "basic"]

    public var url: URL {
        let query = switch self {
        case .duo(let code): "duo=" + code
        case .relay(let id): "relay=" + id
        case .remote(let id): "remote=" + Self.escaped(id)
        case .gallery(let host, let edition): "join=" + Self.escaped(host) + "&ed=" + Self.known(edition)
        case .receive(let id, let edition): "get=" + Self.escaped(id) + "&ed=" + edition
        }
        return URL(string: AppConfig.website.absoluteString + "?" + query)!
    }

    /// Reads a scanned or pasted text: a link, also in the middle of a message ("같이 네컷 찍어요 … https://…").
    public init?(_ text: String) {
        guard let start = text.range(of: "?") else { return nil }
        let query = text[start.upperBound...].prefix { !$0.isWhitespace && $0 != "#" }
        var values: [String: String] = [:]
        for part in query.split(separator: "&") {
            let pair = part.split(separator: "=", maxSplits: 1)
            if pair.count == 2 { values[String(pair[0])] = String(pair[1]).removingPercentEncoding ?? String(pair[1]) }
        }
        let edition = Self.known(values["ed"] ?? "")
        if let code = values["duo"]?.filter(\.isASCIIDigit), code.count == 6 { self = .duo(code: code) }
        else if let id = values["relay"] { self = .relay(id: id) }
        else if let id = values["remote"] { self = .remote(peerID: id) }
        else if let host = values["join"], !host.isEmpty { self = .gallery(host: host, edition: edition) }
        else if let id = values["get"], !id.isEmpty { self = .receive(peerID: id, edition: edition) }
        else { return nil }
    }

    /// The code in a text a person typed or pasted: six digits, or a link with a code.
    public static func code(in text: String) -> String {
        switch TogetherLink(text) {
        case .duo(let code): code
        case .gallery(let host, _) where isCode(host): host
        default: String(text.filter(\.isASCIIDigit).prefix(6))
        }
    }
    public static func isCode(_ text: String) -> Bool { text.count == 6 && text.allSatisfy(\.isASCIIDigit) }
    public static func isRelayID(_ text: String) -> Bool { text.count == 22 && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") } }
    /// `mc` or `mcrc` and 32 hexadecimal digits.
    public static func isRemoteID(_ text: String) -> Bool {
        let rest = text.hasPrefix("mcrc") ? text.dropFirst(4) : text.hasPrefix("mc") ? text.dropFirst(2) : ""
        return rest.count == 32 && rest.allSatisfy { $0.isASCII && ($0.isNumber || ("a"..."f").contains($0)) }
    }
    /// A new secret id for a remote without a server room.
    public static func newRemoteID() -> String { "mcrc" + (0..<16).map { _ in String(UInt8.random(in: 0...255), radix: 16) }.map { $0.count == 1 ? "0" + $0 : $0 }.joined() }

    static func known(_ edition: String) -> String { editions.contains(edition) ? edition : "xmas" }
    /// Like `encodeURIComponent`.
    static func escaped(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")) ?? text
    }
}
