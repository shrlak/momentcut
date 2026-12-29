import Foundation

/// JSON text messages between two devices. Reading is forgiving, because old web pages and newer apps talk to this one:
/// unknown fields and unknown messages are ignored, wrong types count as missing.
enum Wire {
    static func text(_ values: [String: Any]) -> String {
        (try? JSONSerialization.data(withJSONObject: values, options: [.sortedKeys, .withoutEscapingSlashes])).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }
    static func read(_ text: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] }
    static func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }
    static func int(_ value: Any?) -> Int? { number(value).flatMap { $0.isFinite && abs($0) < 1e15 ? Int($0) : nil } }
    static func flag(_ value: Any?) -> Bool { (value as? NSNumber)?.boolValue ?? false }
    /// A text; numbers are written out as JavaScript's `String()` does.
    static func string(_ value: Any?) -> String { value as? String ?? int(value).map(String.init) ?? "" }
    static func ints(_ value: Any?) -> [Int] { (value as? [Any] ?? []).compactMap(int) }

    static func object<T: Encodable>(_ value: T) -> [String: Any] {
        (try? JSONEncoder().encode(value)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    }
    static func value<T: Decodable>(_ object: Any?, as type: T.Type = T.self) -> T? {
        guard let object = object as? [String: Any], let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
