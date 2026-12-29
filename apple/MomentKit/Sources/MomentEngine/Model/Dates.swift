import Foundation

/// Dates as they are printed into the picture, season windows, and the texts that depend on the year.
/// All years are Gregorian, whatever calendar the device uses.

/// Default texts drawn into the photo (not ones the user typed) follow the app language.
func _en() -> Bool { Engine.language == "en" }
func _t(_ s: String) -> String {
    guard _en() else { return s }
    let out = Engine.translate(s)
    return out.isEmpty ? s : out
}

/// A calendar day. `m` counts from 0 as in JavaScript.
struct Day {
    var y: Int
    var m: Int
    var d: Int

    /// Days since 1970-01-01. A day beyond the end of the month rolls over into the next one.
    var number: Int {
        let year = m < 2 ? y - 1 : y
        let era = (year >= 0 ? year : year - 399) / 400
        let yearOfEra = year - era * 400
        let dayOfYear = (153 * ((m + 10) % 12) + 2) / 5
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468 + d - 1
    }

    init(_ y: Int, _ m: Int, _ d: Int) {
        self.y = y
        self.m = m
        self.d = d
    }

    init(_ date: Date) {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = Engine.calendar.timeZone
        let c = gregorian.dateComponents([.year, .month, .day], from: date)
        self.init(c.year ?? 1970, (c.month ?? 1) - 1, c.day ?? 1)
    }

    static var today: Day { Day(Engine.now()) }
}

/// Seollal (Korean Lunar New Year's Day), month from 0. 2027: Feb 7 (publicholidays.co.kr)
let SEOLLAL: [Int: (m: Int, d: Int)] = [2027: (1, 7)]

private let MONTHS_EN = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
private let ZODIAC_EN = ["Rat", "Ox", "Tiger", "Rabbit", "Dragon", "Snake", "Horse", "Sheep", "Monkey", "Rooster", "Dog", "Pig"]

/// The date formats. The graduation one names the current class year.
public var DATE_FMTS: [FrameOption] {
    [
        FrameOption("dot", "2026.12.25"),
        FrameOption("en", "Dec 25, 2026"),
        FrameOption("ko", "12월 25일"),
        FrameOption("xmas", "크리스마스 D-day", "xmas"),
        FrameOption("seollal", "설날 D-day", "ny"),
        FrameOption("val", "발렌타인 D-day", "val"),
        FrameOption("classof", "CLASS OF \(gradYear())", "grad"),
        FrameOption("bday", "날짜 BIRTHDAY", "bday"),
    ]
}

/// Today in one of the formats of `DATE_FMTS`.
public func dateStr(_ fmt: String) -> String {
    let today = Day.today
    let y = today.y
    let plain = "\(y).\(pad2(today.m + 1)).\(pad2(today.d))"
    func countdown(_ text: String, _ days: Int) -> String {
        _t(text).replacingOccurrences(of: "{0}", with: "\(days)")
    }
    switch fmt {
    case "en":
        return "\(MONTHS_EN[today.m]) \(today.d), \(y)"
    case "ko":
        return _en() ? "\(MONTHS_EN[today.m]) \(today.d)" : "\(today.m + 1)월 \(today.d)일"
    case "xmas":
        let diff = Day(y, 11, 25).number - today.number
        if diff > 0 { return countdown("크리스마스 D-{0}", diff) }
        return diff == 0 ? "Christmas Day" : plain
    case "seollal":
        for yy in [y, y + 1] {
            guard let sd = SEOLLAL[yy] else { continue }
            let diff = Day(yy, sd.m, sd.d).number - today.number
            if diff > 0 { return countdown("설날 D-{0}", diff) }
            if diff == 0 { return _t("설날 · 새해 복 많이 받으세요") }
        }
        return plain
    case "val":
        var diff = Day(y, 1, 14).number - today.number
        if diff < 0 { diff = Day(y + 1, 1, 14).number - today.number }
        if diff == 0 { return "Happy Valentine's Day" }
        return diff <= 60 ? countdown("발렌타인 D-{0}", diff) : plain
    case "classof":
        return "CLASS OF \(gradYear())"
    case "bday":
        return plain + " BIRTHDAY"
    default:
        return plain
    }
}

/// Graduating class year: August to December counts toward next year's class
/// (Korean graduations are in January and February, US ones in May and June).
public func gradYear() -> Int {
    let today = Day.today
    return today.m >= 7 ? today.y + 1 : today.y
}

func gradMessage() -> String {
    _en() ? "Class of \(gradYear())" : "\(gradYear()) 졸업을 축하해요"
}

/// The year a new-year frame greets: next year in December, this year otherwise.
public func nextYear() -> Int {
    let today = Day.today
    return today.m == 11 ? today.y + 1 : today.y
}

private func wrap(_ v: Int, _ n: Int) -> Int { (v % n + n) % n }

/// The year's name in the sixty-year cycle: "정미년".
func ganji(_ y: Int) -> String {
    let stems = Array("갑을병정무기경신임계")
    let branches = Array("자축인묘진사오미신유술해")
    return "\(stems[wrap(y - 4, 10)])\(branches[wrap(y - 4, 12)])년"
}

func nyMessage(_ y: Int) -> String {
    _en() ? "\(y) · Year of the \(ZODIAC_EN[wrap(y - 4, 12)])" : "\(y) \(ganji(y))"
}

/// "1" → "1st"
private func ordinal(_ n: String) -> String {
    let v = (Int(n) ?? 0) % 100
    if (11...13).contains(v) { return n + "th" }
    return n + ([1: "st", 2: "nd", 3: "rd"][v % 10] ?? "th")
}

/// Title and line of a birthday frame. Name: at most 8 characters, age: at most 3 digits, both may be missing.
public func bdayTexts(_ name: String?, _ age: String?) -> (titleText: String, message: String) {
    let name = String(decoding: jsTrim(name ?? "").utf16.prefix(8), as: UTF16.self)
    let age = String((age ?? "").unicodeScalars.filter { ("0"..."9").contains($0) }.prefix(3).map(Character.init))
    let title = name.isEmpty ? "Happy Birthday" : "Happy Birthday " + name
    let message: String
    if _en() {
        let nth = age.isEmpty ? "" : ordinal(age)
        switch (name.isEmpty, age.isEmpty) {
        case (false, false): message = "\(name)'s \(nth) birthday"
        case (false, true): message = "Happy birthday, \(name)"
        case (true, false): message = "Happy \(nth) birthday"
        case (true, true): message = "Today's star"
        }
    } else {
        switch (name.isEmpty, age.isEmpty) {
        case (false, false): message = "\(name)의 \(age)번째 생일"
        case (false, true): message = "\(name)의 생일을 축하해요"
        case (true, false): message = "\(age)번째 생일을 축하해요"
        case (true, true): message = "오늘의 주인공"
        }
    }
    return (title, message)
}

/// `String.trim()`: removes exactly the characters JavaScript counts as white space.
func jsTrim(_ s: String) -> String {
    func isSpace(_ u: Unicode.Scalar) -> Bool {
        switch u.value {
        case 9...13, 0x20, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF: true
        default: false
        }
    }
    let scalars = s.unicodeScalars
    guard let first = scalars.firstIndex(where: { !isSpace($0) }), let last = scalars.lastIndex(where: { !isSpace($0) }) else { return "" }
    return String(scalars[first...last])
}

// MARK: seasons

/// Days of the year in which an edition is "in season". Months count from 0.
private enum SeasonEnd {
    case day(Int, Int)
    /// two days after Seollal
    case seollal
}

// 설날 runs from December 20 to two days after Seollal. Graduation covers the Korean (January, February) and the US (May, June)
// ceremonies. 생일 is always on, 일반 has no season and always comes last.
private let SEASONS: [String: [(m: Int, d: Int, end: SeasonEnd)]] = [
    "xmas": [(10, 15, .day(11, 26))],
    "ny": [(11, 20, .day(11, 31)), (0, 1, .seollal)],
    "val": [(0, 20, .day(1, 15))],
    "grad": [(0, 5, .day(1, 28)), (4, 1, .day(5, 30))],
]

public struct SeasonInfo: Equatable, Sendable {
    public let ed: String
    /// place in `EDS`
    public let i: Int
    /// true while the season runs
    public let now: Bool
    /// days until the running season ends and until the next one starts; 1000000000 means none
    public let endIn: Int
    public let startIn: Int
}

public func seasonInfo(_ now: Date? = nil) -> [SeasonInfo] {
    let day = Day(now ?? Engine.now())
    let today = day.number
    return EDS.enumerated().map { i, ed in
        var inSeason = false
        var endIn = 1_000_000_000
        var startIn = 1_000_000_000
        for w in SEASONS[ed] ?? [] {
            for yy in [day.y - 1, day.y, day.y + 1] {
                let start = Day(yy, w.m, w.d).number
                let end: Int
                switch w.end {
                case let .day(m, d):
                    end = Day(yy, m, d).number
                case .seollal:
                    end = SEOLLAL[yy].map { Day(yy, $0.m, $0.d + 2).number } ?? Day(yy, 1, 10).number
                }
                if today >= start && today <= end {
                    inSeason = true
                    endIn = min(endIn, end - today)
                } else if start > today {
                    startIn = min(startIn, start - today)
                }
            }
        }
        return SeasonInfo(ed: ed, i: i, now: inSeason, endIn: endIn, startIn: startIn)
    }
}

/// Editions in season first (the one ending soonest leads), then 생일, then the rest by how soon their season starts, 일반 last.
public func edOrder(_ now: Date? = nil) -> [SeasonInfo] {
    func rank(_ s: SeasonInfo) -> [Int] {
        [s.ed == "basic" ? 1 : 0, s.now ? 0 : 1, s.now ? s.endIn : 0, s.ed == "bday" ? 0 : 1, s.startIn, s.i]
    }
    return seasonInfo(now).sorted { rank($0).lexicographicallyPrecedes(rank($1)) }
}
