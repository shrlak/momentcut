import Foundation
import MomentEngine
@testable import MomentServices
import Testing

/// Every text of the app exists in English. When a test here fails: add the text to apple/tools/strings/new.json and run
/// `node apple/tools/strings/make-en.mjs`.
@Suite struct StringsTests {
    /// The package's own sources, except the engine, which has its few texts in both languages itself.
    private static var sources: [URL] {
        let folder = URL(fileURLWithPath: #filePath).resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources")
        return ["MomentServices", "MomentFeatures", "MomentPlatform"].flatMap { target -> [URL] in
            let start = folder.appendingPathComponent(target).resolvingSymlinksInPath()
            return (FileManager.default.enumerator(at: start, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []).filter { $0.pathExtension == "swift" }
        }
    }
    /// The first argument of every `L("…")`, without comments. Texts with `\(…)` are answered as they stand: they can never be found and so fail.
    static func texts(in code: String) -> [String] {
        var found: [String] = []
        for line in code.split(separator: "\n") where !line.drop(while: { $0 == " " }).hasPrefix("//") {
            var rest = Substring(line)
            while let start = rest.range(of: #"(?<![A-Za-z0-9_])L\(""#, options: .regularExpression) {
                var text = "", i = start.upperBound
                while i < rest.endIndex, rest[i] != "\"" {
                    if rest[i] == "\\" {
                        i = rest.index(after: i)
                        guard i < rest.endIndex else { break }
                        text += rest[i] == "n" ? "\n" : rest[i] == "(" ? "\\(" : String(rest[i])
                    } else { text.append(rest[i]) }
                    i = rest.index(after: i)
                }
                found.append(text)
                rest = i < rest.endIndex ? rest[rest.index(after: i)...] : ""
            }
        }
        return found
    }

    @Test func theScannerReadsSwift() {
        let code = #"""
            say(L("a {0}", 1) + L("b \"c\"\n")); URL("no"); XL("no")
            // L("no")
        """#
        #expect(Self.texts(in: code) == ["a {0}", "b \"c\"\n"])
    }
    @Test func everyTextHasEnglish() throws {
        let files = Self.sources
        #expect(files.count > 60)
        var count = 0, missing: Set<String> = []
        for file in files {
            for text in Self.texts(in: try String(contentsOf: file, encoding: .utf8)) {
                count += 1
                if !Localizer.shared.hasEnglish(text) { missing.insert("\(file.lastPathComponent): \(text)") }
            }
        }
        #expect(count > 1000)
        #expect(missing.sorted() == [])
    }
    /// Names that go through a variable, `L(preset.name)`.
    @Test func everyNameFromACatalogHasEnglish() {
        #expect(Self.catalogNames.filter { !Localizer.shared.hasEnglish($0) }.sorted() == [])
    }
    static var catalogNames: Set<String> {
        var names = LAYOUTS.map(\.name) + PRESETS.map(\.name) + FILTERS.map(\.name) + TITLE_FONTS.map(\.name) + SCENES.map(\.name) + POSES.flatMap { [$0.name, $0.cap] } + MISSIONS.flatMap { [$0.name, $0.cap] } + SONGS.map(\.name) + PET_STICKERS.map(\.name)
        // The official frames bring their English name themselves.
        names += BGS.filter { officialFrame($0.id) == nil }.map(\.name)
        names += (TOPS + CORNERS + BOTTOMS + BORDERS).map(\.name)
        names += CardKind.allCases.flatMap { CardTemplate.all($0).flatMap { [$0.korean, $0.title, $0.line, $0.message] } }
        names += EventKind.allCases.flatMap { [$0.korean] + EventKind.phraseKeys[$0]! }
        return Set(names).filter { $0.contains { ("가"..."힣").contains($0) } }
    }
    /// A number that is missing in the translation would silently disappear.
    @Test func everyValueIsInBothLanguages() {
        func values(_ text: String) -> [Int] { (0...9).filter { text.contains("{\($0)}") } }
        for language in AppLanguage.allCases where language != .ko {
            #expect(Localizer.table(language).filter { values($0.key) != values($0.value) }.map(\.key).sorted() == [], "\(language)")
        }
    }
    /// A new text may be there in Korean and English first, but only a few: node tools/strings/languages.mjs lists them.
    @Test func everyLanguageIsThere() throws {
        var texts = Self.catalogNames
        for file in Self.sources { texts.formUnion(Self.texts(in: try String(contentsOf: file, encoding: .utf8))) }
        for language in AppLanguage.allCases where language.printed != language {
            let table = Localizer.table(language)
            #expect(texts.filter { table[$0] == nil }.count < 40, "\(language)")
            #expect(table.filter { $0.value.isEmpty || $0.value.contains { ("가"..."힣").contains($0) } }.map(\.key) == [], "\(language)")
        }
    }
    /// The app cuts these off at the length of their field.
    @Test func readyMadeTextsFitTheirFields() {
        for language in AppLanguage.allCases where language != .ko {
            let table = Localizer.table(language)
            #expect(EventKind.phraseKeys.values.flatMap { $0 }.filter { (table[$0] ?? "").utf16.count > 28 } == [], "\(language)")
        }
    }
    /// "기본 · 아이보리": under a picture stands only what comes after the dot.
    @Test func namesOfFramesHaveTheirTwoParts() {
        let names = (officialFrames.map(\.name) + PRESETS.map(\.name)).filter { $0.contains(" · ") }
        #expect(names.count > 20)
        for language in AppLanguage.allCases where language.printed != language {
            let table = Localizer.table(language)
            #expect(names.filter { table[$0]?.components(separatedBy: " · ").count != 2 } == [], "\(language)")
        }
    }

    /// " · 다음 촬영에 바로 쓰여요" is put behind another text and brings its own space.
    @Test func textsThatFollowOthersKeepTheirSpace() {
        for language in AppLanguage.allCases where language != .ko && language != .ja {
            #expect(Localizer.table(language).filter { $0.key.hasPrefix(" ") != $0.value.hasPrefix(" ") }.map(\.key) == [], "\(language)")
        }
    }
}
