import Foundation
import Observation

/// The language of the app. Korean is the source language: every text in the code is Korean, the others come from en.json, ja.json …
/// A new language needs its line here, its file (tools/strings/languages.mjs), CFBundleLocalizations and knownRegions.
public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case ko, en, ja
    case zhHans = "zh-Hans", zhHant = "zh-Hant"
    case vi, th, id, hi, es
    case ptBR = "pt-BR"
    case fr, de, it, tr, ru

    /// Every language under its own name, so that everybody finds theirs.
    public var name: String {
        switch self {
        case .ko: "한국어"
        case .en: "English"
        case .ja: "日本語"
        case .zhHans: "简体中文"
        case .zhHant: "繁體中文"
        case .vi: "Tiếng Việt"
        case .th: "ไทย"
        case .id: "Bahasa Indonesia"
        case .hi: "हिन्दी"
        case .es: "Español"
        case .ptBR: "Português (Brasil)"
        case .fr: "Français"
        case .de: "Deutsch"
        case .it: "Italiano"
        case .tr: "Türkçe"
        case .ru: "Русский"
        }
    }
    public var locale: Locale { Locale(identifier: self == .ko ? "ko_KR" : self == .en ? "en_US" : rawValue) }
    /// Korean or English: the ready-made words on the photos, the gift file and the server know no other language.
    public var printed: AppLanguage { self == .ko ? .ko : .en }

    /// The first of the device's languages ("ko-KR", "zh-Hant-TW", "pt-PT") that the app has, else English.
    public static func best(for wanted: [String]) -> AppLanguage {
        for one in wanted {
            let parts = one.lowercased().split { $0 == "-" || $0 == "_" }.map(String.init)
            if parts.first == "zh" { return parts.contains { ["hant", "tw", "hk", "mo"].contains($0) } && !parts.contains("hans") ? .zhHant : .zhHans }
            if let same = allCases.first(where: { $0.rawValue.prefix(2) == parts.first ?? "" }) { return same }
        }
        return .en
    }
}

/// Translates the app's texts. Changing `language` updates every open screen at once.
@Observable public final class Localizer: @unchecked Sendable {
    public static let shared = Localizer()
    public init() {}
    public var language: AppLanguage = .ko
    /// For everything the system writes by itself, such as the date fields: they follow the language of the app, not that of the device.
    public var locale: Locale { language.locale }

    nonisolated(unsafe) private static var tables: [AppLanguage: [String: String]] = [:]
    private static let lock = NSLock()
    /// The translations of a language, read when they are needed for the first time, by whichever thread asks first. Empty for Korean.
    static func table(_ language: AppLanguage) -> [String: String] {
        lock.lock(); defer { lock.unlock() }
        if let known = tables[language] { return known }
        let data = Bundle.module.url(forResource: language.rawValue, withExtension: "json").flatMap { try? Data(contentsOf: $0) }
        let table = data.flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
        tables[language] = table
        return table
    }

    /// The text in the current language, with {0}, {1} … filled in. Without a translation it is English; without English it stays Korean, which the tests report.
    public func text(_ korean: String, _ values: [String]) -> String {
        let template = language == .ko ? korean : Self.table(language)[korean] ?? Self.english(korean)
        guard !values.isEmpty else { return template }
        return values.enumerated().reduce(template) { text, value in
            let place = "{\(value.offset)}"
            // A short date ("28 янв.") brings its own dot to the end of a sentence.
            let text = value.element.hasSuffix(".") && language.printed != language ? text.replacingOccurrences(of: place + ".", with: value.element) : text
            return text.replacingOccurrences(of: place, with: value.element)
        }
    }
    static func english(_ korean: String) -> String { table(.en)[korean] ?? korean }
    public func hasEnglish(_ korean: String) -> Bool { Self.table(.en)[korean] != nil }
    /// For a text that brings its English itself.
    public func text(_ korean: String, english: String) -> String { language == .ko ? korean : language == .en ? english : Self.table(language)[korean] ?? english }
}

/// The text in the app's language: `L("촬영 시작")`, `L("사진 {0}장", count)`.
public func L(_ korean: String, _ values: CustomStringConvertible...) -> String {
    Localizer.shared.text(korean, values.map(\.description))
}
