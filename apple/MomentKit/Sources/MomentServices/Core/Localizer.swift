import Foundation
import Observation

/// The language of the app. Korean is the source language: every text in the code is Korean, English comes from en.json.
public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case ko, en
    public var name: String { self == .ko ? "한국어" : "English" }
}

/// Translates the app's texts. Changing `language` updates every open screen at once.
@Observable public final class Localizer: @unchecked Sendable {
    public static let shared = Localizer()
    public init() {}
    public var language: AppLanguage = .ko
    /// For everything the system writes by itself, such as the date fields: they follow the language of the app, not that of the device.
    public var locale: Locale { Locale(identifier: language == .ko ? "ko_KR" : "en_US") }
    /// Read once, by whichever thread asks first.
    static let english: [String: String] = {
        guard let url = Bundle.module.url(forResource: "en", withExtension: "json"), let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }()

    /// The text in the current language, with {0}, {1} … filled in. A text without a translation stays Korean and is reported in tests.
    public func text(_ korean: String, _ values: [String]) -> String {
        let template = language == .ko ? korean : Self.english[korean] ?? korean
        guard !values.isEmpty else { return template }
        return values.enumerated().reduce(template) { $0.replacingOccurrences(of: "{\($1.offset)}", with: $1.element) }
    }
    public func hasEnglish(_ korean: String) -> Bool { Self.english[korean] != nil }
}

/// The text in the app's language: `L("촬영 시작")`, `L("사진 {0}장", count)`.
public func L(_ korean: String, _ values: CustomStringConvertible...) -> String {
    Localizer.shared.text(korean, values.map(\.description))
}
