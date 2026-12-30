import Foundation

/// A country calling code: "KR", "82".
public struct DialCode: Identifiable, Hashable, Sendable {
    /// ISO 3166 code
    public let id: String
    public let code: String
    public var flag: String { String(String.UnicodeScalarView(id.unicodeScalars.compactMap { Unicode.Scalar(0x1f1e6 + $0.value - 65) })) }
    /// The country's name in the given language, from the system.
    public func name(_ language: AppLanguage) -> String { Locale(identifier: language.rawValue).localizedString(forRegionCode: id) ?? id }
    /// Example of a number, where the website shows one.
    public var example: String { ["KR": "10-1234-5678", "US": "412-555-0123", "CA": "416-555-0123"][id] ?? "" }

    /// Every country, the list of js/account.js. +1 countries with their own area code have it in the code (1264 = Anguilla).
    public static let all: [DialCode] = "AF93 AX358 AL355 DZ213 AS1684 AD376 AO244 AI1264 AG1268 AR54 AM374 AW297 AU61 AT43 AZ994 BS1242 BH973 BD880 BB1246 BY375 BE32 BZ501 BJ229 BM1441 BT975 BO591 BQ599 BA387 BW267 BR55 IO246 VG1284 BN673 BG359 BF226 BI257 KH855 CM237 CA1 CV238 KY1345 CF236 TD235 CL56 CN86 CX61 CC61 CO57 KM269 CG242 CD243 CK682 CR506 CI225 HR385 CU53 CW599 CY357 CZ420 DK45 DJ253 DM1767 DO1 EC593 EG20 SV503 GQ240 ER291 EE372 SZ268 ET251 FK500 FO298 FJ679 FI358 FR33 GF594 PF689 GA241 GM220 GE995 DE49 GH233 GI350 GR30 GL299 GD1473 GP590 GU1671 GT502 GG44 GN224 GW245 GY592 HT509 HN504 HK852 HU36 IS354 IN91 ID62 IR98 IQ964 IE353 IM44 IL972 IT39 JM1876 JP81 JE44 JO962 KZ7 KE254 KI686 XK383 KW965 KG996 LA856 LV371 LB961 LS266 LR231 LY218 LI423 LT370 LU352 MO853 MG261 MW265 MY60 MV960 ML223 MT356 MH692 MQ596 MR222 MU230 YT262 MX52 FM691 MD373 MC377 MN976 ME382 MS1664 MA212 MZ258 MM95 NA264 NR674 NP977 NL31 NC687 NZ64 NI505 NE227 NG234 NU683 NF672 KP850 MK389 MP1670 NO47 OM968 PK92 PW680 PS970 PA507 PG675 PY595 PE51 PH63 PN64 PL48 PT351 PR1 QA974 RE262 RO40 RU7 RW250 BL590 SH290 KN1869 LC1758 MF590 PM508 VC1784 WS685 SM378 ST239 SA966 SN221 RS381 SC248 SL232 SG65 SX1721 SK421 SI386 SB677 SO252 ZA27 KR82 SS211 ES34 LK94 SD249 SR597 SJ47 SE46 CH41 SY963 TW886 TJ992 TZ255 TH66 TL670 TG228 TK690 TO676 TT1868 TN216 TR90 TM993 TC1649 TV688 UG256 UA380 AE971 GB44 US1 UY598 VI1340 UZ998 VU678 VA39 VE58 VN84 WF681 EH212 YE967 ZM260 ZW263 AC247 AQ672"
        .split(separator: " ").map { DialCode(id: String($0.prefix(2)), code: String($0.dropFirst(2))) }
    public static func of(_ id: String) -> DialCode { all.first { $0.id == id } ?? all.first { $0.id == "KR" }! }
    /// Sorted by name for the menu.
    public static func sorted(_ language: AppLanguage) -> [DialCode] {
        let locale = Locale(identifier: language.rawValue)
        return all.map { ($0, $0.name(language)) }.sorted { $0.1.compare($1.1, locale: locale) == .orderedAscending }.map(\.0)
    }
}

/// A phone number as people type it: the country and the rest. The server stores "+821012345678" (E.164).
public struct PhoneNumber: Equatable, Sendable {
    public var country: String
    /// At most 24 characters.
    public var number: String { didSet { if number.count > 24 { number = String(number.prefix(24)) } } }
    public init(country: String, number: String = "") { self.country = country; self.number = String(number.prefix(24)) }

    /// Reads a stored number. Countries that share a code: the person's own country, else the main one.
    public init(stored: String, home: String) {
        self.init(country: home, number: stored)
        guard stored.hasPrefix("+") else { return }
        let digits = stored.dropFirst()
        let hits = DialCode.all.filter { digits.hasPrefix($0.code) }
        guard let longest = hits.map(\.code.count).max() else { return }
        let same = hits.filter { $0.code.count == longest }, code = same[0].code
        country = same.contains { $0.id == home } ? home : same.first { $0.id == Self.main[code] }?.id ?? same[0].id
        number = String(digits.dropFirst(longest))
    }

    /// What is sent to the server; "" when nothing is typed. A number typed with + keeps its own country code.
    public var stored: String {
        let typed = number.trimmingCharacters(in: .whitespacesAndNewlines)
        var digits = typed.filter { ("0"..."9").contains($0) }
        if digits.isEmpty { return "" }
        if typed.hasPrefix("+") { return "+" + digits }
        // The first 0 is dropped, except where it belongs to the number.
        if !["IT", "SM", "VA"].contains(country) { digits = String(digits.drop { $0 == "0" }) }
        return "+" + DialCode.of(country).code + digits
    }
    private static let main = ["1": "US", "7": "RU", "39": "IT", "44": "GB", "47": "NO", "61": "AU", "64": "NZ", "212": "MA", "262": "RE", "290": "SH", "358": "FI", "590": "GP", "599": "CW", "672": "NF"]

    /// The country the menu starts with: Korea or the US by time zone, else the first system language with a known region, else by the app's language.
    public static func homeCountry(timeZone: String = TimeZone.current.identifier, languages: [String] = Locale.preferredLanguages, language: AppLanguage) -> String {
        let regions = languages.compactMap(region)
        if timeZone == "Asia/Seoul" || timeZone == "ROK" { return "KR" }
        if usZone(timeZone) { return "US" }
        if ["", "UTC", "GMT", "Universal", "Zulu", "Factory"].contains(timeZone) || timeZone.hasPrefix("Etc/"), let first = regions.first, ["KR", "US"].contains(first) { return first }
        return regions.first { id in DialCode.all.contains { $0.id == id } } ?? (language == .ko ? "KR" : "US")
    }
    /// "zh-Hant-TW" → "TW"
    private static func region(_ tag: String) -> String? {
        let parts = tag.split(whereSeparator: { $0 == "-" || $0 == "_" })
        guard (2...3).contains(parts.first?.count ?? 0), parts.count > 1 else { return nil }
        let place = parts[1].count == 4 && parts.count > 2 ? parts[2] : parts[1]
        return place.count == 2 && place.allSatisfy(\.isLetter) ? place.uppercased() : nil
    }
    private static func usZone(_ zone: String) -> Bool {
        let parts = zone.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return false }
        let cities: Set = ["New_York", "Chicago", "Denver", "Los_Angeles", "Phoenix", "Anchorage", "Juneau", "Sitka", "Metlakatla", "Yakutat", "Nome", "Adak", "Boise", "Detroit", "Menominee", "Puerto_Rico"]
        return parts[0] == "US" || parts[0] == "America" && (cities.contains(parts[1]) || ["Indiana/", "Kentucky/", "North_Dakota/"].contains(where: parts[1].hasPrefix))
            || parts[0] == "Pacific" && ["Honolulu", "Guam", "Saipan", "Pago_Pago"].contains(parts[1])
    }
}
