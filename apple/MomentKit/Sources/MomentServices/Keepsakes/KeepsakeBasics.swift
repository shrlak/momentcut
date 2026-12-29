import Foundation

/// Milliseconds since 1970, the unit of the server and of the website.
public typealias Millis = Int64

extension Date {
    public init(millis: Millis) { self.init(timeIntervalSince1970: Double(millis) / 1000) }
    public var millis: Millis { Millis((timeIntervalSince1970 * 1000).rounded(.down)) }
}

/// Texts people type and dates they read, by the same rules as the website and the server.
public enum KeepsakeText {
    /// What JavaScript's `\s` matches.
    private static let spaces: Set<UInt32> = Set([9, 10, 11, 12, 13, 32, 0xA0, 0x1680, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF] + Array(0x2000...0x200A))

    /// Control characters and < > become a space, spaces collapse, the ends are trimmed. `max` counts like the web (UTF-16),
    /// so a text that fits here also fits on the server; an emoji is never cut in half.
    public static func clean(_ text: String, max: Int) -> String {
        var out = "", gap = false
        for u in text.unicodeScalars {
            if u.value < 32 || u.value == 127 || u == "<" || u == ">" || spaces.contains(u.value) { gap = !out.isEmpty; continue }
            if gap { out += " "; gap = false }
            out.unicodeScalars.append(u)
        }
        let cut = limited(out, max)
        return cut.last == " " ? String(cut.dropLast()) : cut
    }

    /// The text cut to `max` UTF-16 units, for a field while someone types.
    public static func limited(_ text: String, _ max: Int) -> String {
        guard text.utf16.count > max else { return text }
        var out = "", used = 0
        for c in text { let n = c.utf16.count; if used + n > max { break }; out.append(c); used += n }
        return out
    }

    /// "0:07" (rounded like the website).
    public static func clock(_ ms: Double) -> String {
        let s = Int(max(0, ms / 1000 + 0.5).rounded(.down))
        return "\(s / 60):" + (s % 60 < 10 ? "0" : "") + "\(s % 60)"
    }

    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    private static func parts(_ date: Date) -> DateComponents { Day.calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date) }

    /// "2026년 12월 29일" / "Dec 29, 2026"
    public static func day(_ date: Date, language: AppLanguage = Localizer.shared.language) -> String {
        let p = parts(date)
        return language == .ko ? "\(p.year!)년 \(p.month!)월 \(p.day!)일" : "\(months[p.month! - 1]) \(p.day!), \(p.year!)"
    }
    public static func day(_ ms: Millis) -> String { day(Date(millis: ms)) }
    /// "12월 29일" / "Dec 29"
    public static func shortDay(_ date: Date) -> String {
        let p = parts(date)
        return Localizer.shared.language == .ko ? "\(p.month!)월 \(p.day!)일" : "\(months[p.month! - 1]) \(p.day!)"
    }
    /// "2026년 12월" / "Dec 2026"
    public static func month(_ date: Date) -> String {
        let p = parts(date)
        return Localizer.shared.language == .ko ? "\(p.year!)년 \(p.month!)월" : "\(months[p.month! - 1]) \(p.year!)"
    }
    /// "2026년 12월 29일 오후 3:05" / "Dec 29, 2026, 3:05 PM"
    public static func dayAndTime(_ date: Date) -> String {
        let p = parts(date), h = p.hour! % 12 == 0 ? 12 : p.hour! % 12, time = "\(h):" + pad(p.minute!), late = p.hour! >= 12
        return Localizer.shared.language == .ko ? "\(day(date)) \(late ? "오후" : "오전") \(time)" : "\(day(date)), \(time) \(late ? "PM" : "AM")"
    }
    /// "20261229-150507", the time stamp in file names.
    public static func stamp(_ date: Date) -> String {
        let p = parts(date)
        return "\(p.year!)\(pad(p.month!))\(pad(p.day!))-\(pad(p.hour!))\(pad(p.minute!))\(pad(p.second!))"
    }
    static func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

    /// "1.2GB", "34MB", "1KB": GB with one decimal, MB whole, at least 1 KB.
    public static func size(_ bytes: Int) -> String {
        let b = Double(bytes)
        if b >= 1e9 { return String(format: "%.1fGB", b / 1e9) }
        if b >= 1e6 { return "\(Int((b / 1e6).rounded()))MB" }
        return "\(max(1, Int((b / 1e3).rounded())))KB"
    }

    /// `encodeURIComponent` of the web.
    static func encoded(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")) ?? ""
    }

    /// "p_mf3k2a1x9z8q7w": prefix, time in base 36, random letters. The same form as on the website.
    static func newID(_ prefix: String, letters: Int = 6, now: Date = Date()) -> String {
        prefix + String(now.millis, radix: 36) + String((0..<letters).map { _ in "0123456789abcdefghijklmnopqrstuvwxyz".randomElement()! })
    }
}

/// A calendar day without a time: "2027-12-29". Capsules open on a day, not at a moment, so a journey to another time zone changes nothing.
public struct Day: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    /// Always Gregorian: the dates are shared with the website and the printed pictures, whatever calendar the phone shows.
    public static var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c }

    public let description: String
    public init(_ date: Date) {
        let p = Self.calendar.dateComponents([.year, .month, .day], from: date)
        description = "\(p.year!)-\(KeepsakeText.pad(p.month!))-\(KeepsakeText.pad(p.day!))"
    }
    public init(from decoder: Decoder) throws { description = try decoder.singleValueContainer().decode(String.self) }
    public func encode(to encoder: Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(description) }

    /// Midnight at the start of the day, here.
    public var start: Date {
        let n = description.split(separator: "-").compactMap { Int($0) }
        guard n.count == 3 else { return .distantFuture }
        return Self.calendar.date(from: DateComponents(year: n[0], month: n[1], day: n[2])) ?? .distantFuture
    }
    public var next: Day { Day(Self.calendar.date(byAdding: .day, value: 1, to: start) ?? start) }
    /// Same month and day next year; 29 February becomes 28 February.
    public static func nextYear(after date: Date) -> Day { Day(calendar.date(byAdding: .year, value: 1, to: calendar.startOfDay(for: date)) ?? date) }
    /// Whole days from `date` to this day; 0 or less means the day has come.
    public func daysLeft(from date: Date) -> Int { Self.calendar.dateComponents([.day], from: Self.calendar.startOfDay(for: date), to: start).day ?? 0 }
    public static func < (a: Day, b: Day) -> Bool { a.description < b.description }
}

/// Links to a message, a gift or a capsule. The first two are web pages, so any phone can open them; both apps make exactly the same ones.
public enum KeepsakeLink: Equatable, Sendable {
    case message(String), gift(String), capsule(String)

    public var url: URL {
        switch self {
        case .message(let id): URL(string: AppConfig.website.absoluteString + "?msg=" + id)!
        case .gift(let id): URL(string: AppConfig.website.absoluteString + "?gift=" + id)!
        // A capsule lives only on this device; the website could not open it.
        case .capsule(let id): URL(string: AppConfig.callbackScheme + "://capsule/" + id)!
        }
    }

    /// Reads a link of the website (`?msg=`, `?gift=`, `?capsule=`) or of the app (`momentcut://capsule/<id>`, `momentcut://open?msg=<id>`).
    /// A malformed id is kept: the screen then says that the address is wrong.
    public init?(_ url: URL) {
        let parts = url.pathComponents.filter { $0 != "/" }
        if url.scheme == AppConfig.callbackScheme, url.host == "capsule", let id = parts.first { self = .capsule(id); return }
        let isOurs = url.scheme == AppConfig.callbackScheme || (url.host == AppConfig.website.host && url.path.hasPrefix("/momentcut"))
        guard isOurs, let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if let id = value("msg") { self = .message(id) } else if let id = value("gift") { self = .gift(id) } else if let id = value("capsule") { self = .capsule(id) } else { return nil }
    }

    /// Server ids: 16 random bytes in base64url.
    public static func isServerID(_ id: String) -> Bool {
        id.utf8.count == 22 && id.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 95 }
    }
}

/// A file on its way out of the app: to Photos, to the share sheet, to a folder.
public struct OutgoingFile: Equatable, Sendable, Identifiable {
    public var id: String { name }
    /// The name people see.
    public var name: String
    /// MIME type.
    public var type: String
    public var url: URL
}

/// Keeps copies of outgoing files under the name people see. Other apps may still read a file after the share sheet has closed,
/// so files are removed when the next ones are made, not right away.
public final class Outbox: Sendable {
    private let files: FileStore
    public init(files: FileStore) { self.files = files }
    public func empty() { files.remove("outbox") }
    public func put(_ data: Data, name: String, type: String) throws -> OutgoingFile {
        try files.write(data, "outbox/" + name)
        return OutgoingFile(name: name, type: type, url: files.url("outbox/" + name))
    }
    /// One file: the outbox then holds only this one.
    public func only(_ data: Data, name: String, type: String) throws -> OutgoingFile { empty(); return try put(data, name: name, type: type) }
}
