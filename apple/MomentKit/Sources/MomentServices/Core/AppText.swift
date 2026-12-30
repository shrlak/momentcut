import Foundation

/// Milliseconds since 1970, the unit of the server and of the website.
public typealias Millis = Int64

extension Date {
    public init(millis: Millis) { self.init(timeIntervalSince1970: Double(millis) / 1000) }
    public var millis: Millis { Millis((timeIntervalSince1970 * 1000).rounded(.down)) }
}

/// Dates, lengths and sizes as people read them, by the same rules as the website. Always the Gregorian calendar, whatever the phone shows.
public enum AppText {
    /// "0:07" (rounded like the website).
    public static func clock(_ ms: Double) -> String {
        let s = Int(max(0, ms / 1000 + 0.5).rounded(.down))
        return "\(s / 60):" + (s % 60 < 10 ? "0" : "") + "\(s % 60)"
    }

    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    private static func parts(_ date: Date) -> DateComponents { Day.calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date) }
    /// Korean and English are written as on the website, the other languages as the system writes them.
    private static func written(_ date: Date, _ language: AppLanguage, ko: (DateComponents) -> String, en: (DateComponents) -> String, _ style: (Date.FormatStyle) -> Date.FormatStyle) -> String {
        switch language {
        case .ko: ko(parts(date))
        case .en: en(parts(date))
        // "28 янв. 2027 г.": the sign for "year" is not needed in an app.
        default: date.formatted(style(Date.FormatStyle(locale: language.locale, calendar: Day.calendar, timeZone: Day.calendar.timeZone))).replacingOccurrences(of: "[ \u{a0}\u{202f}]г\\.", with: "", options: .regularExpression)
        }
    }
    private static var language: AppLanguage { Localizer.shared.language }

    /// "2026년 12월 29일" / "Dec 29, 2026"
    public static func day(_ date: Date, language: AppLanguage = Localizer.shared.language) -> String {
        written(date, language, ko: { "\($0.year!)년 \($0.month!)월 \($0.day!)일" }, en: { "\(months[$0.month! - 1]) \($0.day!), \($0.year!)" }) { $0.year().month(.abbreviated).day() }
    }
    public static func day(_ ms: Millis) -> String { day(Date(millis: ms)) }
    /// "12월 29일" / "Dec 29"
    public static func shortDay(_ date: Date) -> String {
        written(date, language, ko: { "\($0.month!)월 \($0.day!)일" }, en: { "\(months[$0.month! - 1]) \($0.day!)" }) { $0.month(.abbreviated).day() }
    }
    /// "2026년 12월" / "Dec 2026"
    public static func month(_ date: Date) -> String {
        written(date, language, ko: { "\($0.year!)년 \($0.month!)월" }, en: { "\(months[$0.month! - 1]) \($0.year!)" }) { $0.year().month(.abbreviated) }
    }
    /// "2026년 12월 29일 오후 3:05" / "Dec 29, 2026, 3:05 PM"
    public static func dayAndTime(_ date: Date) -> String {
        func time(_ p: DateComponents) -> String { "\(p.hour! % 12 == 0 ? 12 : p.hour! % 12):" + pad(p.minute!) }
        return written(date, language, ko: { "\(day(date)) \($0.hour! >= 12 ? "오후" : "오전") \(time($0))" }, en: { "\(day(date)), \(time($0)) \($0.hour! >= 12 ? "PM" : "AM")" }) {
            $0.year().month(.abbreviated).day().hour().minute()
        }
    }
    /// "2026. 12. 29.", in English "12/29/2026"
    public static func numbers(_ date: Date) -> String {
        written(date, language, ko: { "\($0.year!). \($0.month!). \($0.day!)." }, en: { "\($0.month!)/\($0.day!)/\($0.year!)" }) { $0.year().month(.defaultDigits).day() }
    }
    /// "20261229-150507", the time stamp in file names.
    public static func stamp(_ date: Date) -> String {
        let p = parts(date)
        return "\(p.year!)\(pad(p.month!))\(pad(p.day!))-\(pad(p.hour!))\(pad(p.minute!))\(pad(p.second!))"
    }
    static func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

    /// "1.2GB", "34MB", "1KB": GB with one decimal, MB whole, at least 1 KB; "0KB" only for nothing at all.
    public static func size(_ bytes: Int) -> String { size(bytes, language: language) }
    static func size(_ bytes: Int, language: AppLanguage) -> String {
        guard language.printed == language else {
            // The same rule, written as in the other languages: "1,2 ГБ".
            let plain = size(bytes, language: .en), unit = String(plain.suffix(2))
            let own = language == .ru ? ["KB": "КБ", "MB": "МБ", "GB": "ГБ"] : language == .fr ? ["KB": "Ko", "MB": "Mo", "GB": "Go"] : [:]
            return plain.dropLast(2).replacingOccurrences(of: ".", with: language.locale.decimalSeparator ?? ".") + "\u{a0}" + (own[unit] ?? unit)
        }
        if bytes <= 0 { return "0KB" }
        let b = Double(bytes)
        if b >= 1e9 { let tenths = Int((b / 1e8).rounded()); return "\(tenths / 10).\(tenths % 10)GB" }
        if b >= 1e6 { return "\(Int((b / 1e6).rounded()))MB" }
        return "\(max(1, Int((b / 1e3).rounded())))KB"
    }

    /// Sentences that were put together with spaces. Behind a full stop of Japanese or Chinese stands none.
    public static func flowing(_ text: String) -> String { text.replacingOccurrences(of: "。 ", with: "。") }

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
        description = "\(p.year!)-\(AppText.pad(p.month!))-\(AppText.pad(p.day!))"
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

// MARK: What people type

extension String {
    /// What JavaScript's `\s` matches.
    private static let spaces: Set<UInt32> = Set([9, 10, 11, 12, 13, 32, 0xA0, 0x1680, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF] + Array(0x2000...0x200A))

    /// The beginning, at most `max` UTF-16 units: the website and the server count so. An emoji is never cut in half.
    public func limited(_ max: Int) -> String {
        guard utf16.count > max else { return self }
        var out = "", used = 0
        for c in self { used += c.utf16.count; if used > max { break }; out.append(c) }
        return out
    }
    /// One line as the server keeps it: control characters and < > become a space, spaces are joined, the ends are trimmed, at most `max` long.
    /// The profile keeps < and >.
    public func oneLine(_ max: Int, keepsBrackets: Bool = false) -> String {
        var out = "", gap = false
        for u in unicodeScalars {
            if u.value < 32 || u.value == 127 || (u == "<" || u == ">") && !keepsBrackets || Self.spaces.contains(u.value) { gap = !out.isEmpty; continue }
            if gap { out += " "; gap = false }
            out.unicodeScalars.append(u)
        }
        let cut = out.limited(max)
        return cut.last == " " ? String(cut.dropLast()) : cut
    }
    public var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
