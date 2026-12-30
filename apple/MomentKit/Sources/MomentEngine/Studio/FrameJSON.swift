import Foundation

/// JSON as the web app reads and writes it.
///
/// A frame may come from a file or a chat, so it is checked value by value (`FrameConfig.sanitized`). That needs the real type of every
/// value, which Foundation hides (`true` and `1` look the same), and it must open texts that end in half an emoji, which the website
/// writes when it cuts a long name and which `JSONSerialization` refuses.
public enum FrameJSON: Equatable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([FrameJSON])
    case object(Object)

    /// Members in the order they were written.
    public struct Object: Equatable, Sendable {
        public private(set) var keys: [String] = []
        private var values: [String: FrameJSON] = [:]
        public init() {}
        public subscript(_ key: String) -> FrameJSON? {
            get { values[key] }
            set {
                if newValue == nil { keys.removeAll { $0 == key } } else if values[key] == nil { keys.append(key) }
                values[key] = newValue
            }
        }
    }

    /// A member of an object; nil when it is missing or this is no object.
    public subscript(_ key: String) -> FrameJSON? {
        if case .object(let o) = self { return o[key] }
        return nil
    }
    public var string: String? { if case .string(let s) = self { s } else { nil } }
    public var bool: Bool? { if case .bool(let b) = self { b } else { nil } }
    public var array: [FrameJSON]? { if case .array(let a) = self { a } else { nil } }
    /// The number itself, nil for every other type and for infinity.
    var finite: Double? { if case .number(let n) = self, n.isFinite { n } else { nil } }
    /// `typeof v === 'object'` without null.
    var isObject: Bool {
        switch self {
        case .object, .array: true
        default: false
        }
    }

    // MARK: from Foundation

    /// Takes what `JSONSerialization` returns, a JSON text (`String` or `Data`) or a `FrameJSON`. nil when it is no JSON.
    public init?(any value: Any) {
        switch value {
        case let v as FrameJSON: self = v
        case let v as Data: self.init(data: v)
        case let v as String: self.init(text: v)
        default: self.init(foundation: value)
        }
    }

    private init?(foundation value: Any) {
        if type(of: value) == Bool.self, let b = value as? Bool {
            self = .bool(b)
            return
        }
        switch value {
        case let v as FrameJSON: self = v
        case let v as String: self = .string(v)
        case is NSNull: self = .null
        case let v as [Any]: self = .array(v.compactMap(FrameJSON.init(foundation:)))
        case let v as [String: Any]:
            var o = Object()
            for key in v.keys.sorted() { o[key] = FrameJSON(foundation: v[key]!) }
            self = .object(o)
        case let v as NSNumber:
            // A boolean number has the C type "c" (Apple) or "B".
            let type = String(cString: v.objCType)
            self = type == "c" || type == "B" ? .bool(v.boolValue) : .number(v.doubleValue)
        case let v as Double: self = .number(v)
        case let v as Int: self = .number(Double(v))
        default: return nil
        }
    }

    // MARK: reading

    public init?(text: String) { self.init(bytes: Array(text.utf8)) }
    public init?(data: Data) { self.init(bytes: Array(data)) }
    public init?(bytes: [UInt8]) {
        var reader = Reader(bytes: bytes)
        guard let value = reader.document() else { return nil }
        self = value
    }

    private struct Reader {
        let bytes: [UInt8]
        var at = 0
        /// Deeper nesting is no frame; it would only exhaust the stack.
        static let maxDepth = 64

        mutating func document() -> FrameJSON? {
            guard let value = value(0) else { return nil }
            skipSpace()
            return at == bytes.count ? value : nil
        }

        private var next: UInt8? { at < bytes.count ? bytes[at] : nil }
        private mutating func skipSpace() {
            while let c = next, c == 0x20 || c == 0x0a || c == 0x0d || c == 0x09 { at += 1 }
        }
        private mutating func take(_ c: Character) -> Bool {
            skipSpace()
            guard next == c.asciiValue else { return false }
            at += 1
            return true
        }
        private mutating func word(_ text: String, _ value: FrameJSON) -> FrameJSON? {
            guard bytes[at...].starts(with: text.utf8) else { return nil }
            at += text.utf8.count
            return value
        }

        private mutating func value(_ depth: Int) -> FrameJSON? {
            guard depth < Self.maxDepth else { return nil }
            skipSpace()
            switch next.map({ Character(UnicodeScalar($0)) }) {
            case "{": return object(depth)
            case "[": return array(depth)
            case "\"": return text().map(FrameJSON.string)
            case "t": return word("true", .bool(true))
            case "f": return word("false", .bool(false))
            case "n": return word("null", .null)
            default: return number()
            }
        }

        private mutating func object(_ depth: Int) -> FrameJSON? {
            at += 1
            var o = Object()
            if take("}") { return .object(o) }
            repeat {
                skipSpace()
                guard next == 0x22, let key = text(), take(":"), let value = value(depth + 1) else { return nil }
                o[key] = value
            } while take(",")
            return take("}") ? .object(o) : nil
        }

        private mutating func array(_ depth: Int) -> FrameJSON? {
            at += 1
            var a: [FrameJSON] = []
            if take("]") { return .array(a) }
            repeat {
                guard let value = value(depth + 1) else { return nil }
                a.append(value)
            } while take(",")
            return take("]") ? .array(a) : nil
        }

        private mutating func digits() -> Bool {
            let start = at
            while let c = next, (0x30...0x39).contains(c) { at += 1 }
            return at > start
        }
        private mutating func number() -> FrameJSON? {
            let start = at
            if next == 0x2d { at += 1 }
            if next == 0x30 { at += 1 } else if !digits() { return nil }
            if next == 0x2e {
                at += 1
                if !digits() { return nil }
            }
            if next == 0x65 || next == 0x45 {
                at += 1
                if next == 0x2b || next == 0x2d { at += 1 }
                if !digits() { return nil }
            }
            return Double(String(decoding: bytes[start..<at], as: UTF8.self)).map(FrameJSON.number)
        }

        private mutating func text() -> String? {
            at += 1
            var start = at
            var out = ""
            /// Escaped UTF-16 units that wait for their other half.
            var units: [UInt16] = []
            func flush() {
                // Half an emoji without its other half is dropped, it would only show as a question mark.
                var decoder = UTF16()
                var rest = units.makeIterator()
                while true {
                    switch decoder.decode(&rest) {
                    case .scalarValue(let u): out.unicodeScalars.append(u)
                    case .error: continue
                    case .emptyInput:
                        units = []
                        return
                    }
                }
            }
            while let c = next {
                if c < 0x20 { return nil }
                if c != 0x22 && c != 0x5c {
                    at += 1
                    continue
                }
                if at > start {
                    flush()
                    guard let part = String(validating: bytes[start..<at], as: UTF8.self) else { return nil }
                    out += part
                }
                at += 1
                if c == 0x22 {
                    flush()
                    return out
                }
                guard let unit = escape() else { return nil }
                units.append(unit)
                start = at
            }
            return nil
        }
        /// The character after a backslash.
        private mutating func escape() -> UInt16? {
            guard let c = next else { return nil }
            at += 1
            switch Character(UnicodeScalar(c)) {
            case "\"", "\\", "/": return UInt16(c)
            case "b": return 8
            case "f": return 12
            case "n": return 10
            case "r": return 13
            case "t": return 9
            case "u":
                guard at + 4 <= bytes.count else { return nil }
                let hex = bytes[at..<at + 4]
                at += 4
                guard hex.allSatisfy({ UnicodeScalar($0).properties.isASCIIHexDigit }) else { return nil }
                return UInt16(String(decoding: hex, as: UTF8.self), radix: 16)
            default: return nil
            }
        }
    }

    // MARK: writing

    /// The text `JSON.stringify` gives.
    public var text: String {
        var out = ""
        write(to: &out)
        return out
    }

    private func write(to out: inout String) {
        switch self {
        case .null: out += "null"
        case .bool(let b): out += b ? "true" : "false"
        case .number(let n): out += n.isFinite ? Self.numberText(n) : "null"
        case .string(let s): Self.write(s, to: &out)
        case .array(let a):
            out += "["
            for (i, v) in a.enumerated() {
                if i > 0 { out += "," }
                v.write(to: &out)
            }
            out += "]"
        case .object(let o):
            out += "{"
            for (i, key) in o.keys.enumerated() {
                if i > 0 { out += "," }
                Self.write(key, to: &out)
                out += ":"
                o[key]!.write(to: &out)
            }
            out += "}"
        }
    }

    private static func write(_ s: String, to out: inout String) {
        out += "\""
        if s.utf8.contains(where: { $0 < 0x20 || $0 == 0x22 || $0 == 0x5c }) {
            for u in s.unicodeScalars {
                switch u {
                case "\"": out += "\\\""
                case "\\": out += "\\\\"
                case "\n": out += "\\n"
                case "\r": out += "\\r"
                case "\t": out += "\\t"
                case "\u{8}": out += "\\b"
                case "\u{c}": out += "\\f"
                default:
                    if u.value < 0x20 {
                        let hex = String(u.value, radix: 16)
                        out += "\\u" + String(repeating: "0", count: 4 - hex.count) + hex
                    } else {
                        out.unicodeScalars.append(u)
                    }
                }
            }
        } else {
            out += s
        }
        out += "\""
    }

    /// `String(n)`: plain digits from 0.000001 up to 1e21, otherwise with an exponent.
    static func numberText(_ n: Double) -> String {
        if n == 0 { return "0" }
        let sign = n < 0 ? "-" : ""
        // Swift finds the same shortest digits as JavaScript and only places the point differently.
        let parts = "\(abs(n))".lowercased().split(separator: "e")
        let mantissa = parts[0].split(separator: ".", omittingEmptySubsequences: false)
        let fraction = mantissa.count > 1 ? String(mantissa[1]) : ""
        var digits = String(mantissa[0]) + fraction
        var point = mantissa[0].count + (parts.count > 1 ? Int(parts[1])! : 0)
        while digits.first == "0" {
            digits.removeFirst()
            point -= 1
        }
        while digits.last == "0" { digits.removeLast() }
        let count = digits.count
        if point > 21 || point < -5 {
            let e = point - 1
            let rest = count > 1 ? "." + digits.dropFirst() : ""
            return sign + digits.prefix(1) + rest + "e" + (e < 0 ? "-" : "+") + "\(abs(e))"
        }
        if point <= 0 { return sign + "0." + String(repeating: "0", count: -point) + digits }
        if point >= count { return sign + digits + String(repeating: "0", count: point - count) }
        return sign + digits.prefix(point) + "." + digits.dropFirst(point)
    }
}

extension FrameConfig {
    /// The frame as the web app writes it: the same members in the same order, so both apps produce the same text for the same frame.
    public var json: FrameJSON {
        var o = FrameJSON.Object()
        func text(_ key: String, _ v: String?) { if let v { o[key] = .string(v) } }
        func number(_ key: String, _ v: Double?) { if let v { o[key] = .number(v) } }
        text("layout", layout)
        text("preset", preset)
        text("bg", bg)
        text("bgColor", bgColor)
        o["top"] = .strings(top)
        text("corner", corner)
        text("bottom", bottom)
        text("border", border)
        text("borderColor", borderColor)
        text("titleText", titleText)
        text("titleFont", titleFont)
        text("titleColor", titleColor)
        text("textColor", textColor)
        text("message", message)
        o["dateOn"] = .bool(dateOn)
        text("dateFmt", dateFmt)
        o["brandOn"] = .bool(brandOn)
        text("brandText", brandText)
        text("filter", filter)
        text("edition", edition)
        text("mood", mood)
        number("v", v.map(Double.init))
        text("bdayName", bdayName)
        text("bdayAge", bdayAge)
        o["bgFx"] = bgFx?.json
        number("slotRadius", slotRadius)
        number("slotGap", slotGap)
        number("slotMargin", slotMargin)
        number("slotShadow", slotShadow)
        o["slotBorder"] = slotBorder.map { .members([("w", .number($0.w)), ("c", .string($0.c))]) }
        o["texts"] = texts.map { .array($0.map(\.json)) }
        o["frameStickers"] = frameStickers.map { .array($0.map(\.json)) }
        o["overlay"] = overlay?.json
        o["logo"] = logo?.json
        o["layers"] = layers?.json
        return .object(o)
    }
}

extension FrameJSON {
    static func strings(_ list: [String]) -> FrameJSON { .array(list.map(FrameJSON.string)) }
    /// An object of the members that are there, in this order.
    public static func members(_ list: [(String, FrameJSON?)]) -> FrameJSON {
        var o = Object()
        for (key, value) in list { o[key] = value }
        return .object(o)
    }
}

extension FrameConfig.BackgroundFx {
    var json: FrameJSON {
        .members([("mode", .string(mode)), ("c1", .string(c1)), ("c2", .string(c2)), ("angle", .number(angle)), ("size", .number(size)),
                  ("on", on.map(FrameJSON.bool))])
    }
}
extension FrameConfig.Logo {
    var json: FrameJSON {
        .members([("src", .string(src)), ("pos", .string(pos)), ("size", .number(size)), ("opacity", .number(opacity))])
    }
}
extension FrameConfig.Overlay {
    var json: FrameJSON { .members([("pos", .string(pos))] + LAYOUTS.map { ($0.id, pictures[$0.id].map(FrameJSON.string)) }) }
}
extension FrameConfig.FreeText {
    var json: FrameJSON {
        .members([("id", .string(id)), ("t", .string(t)), ("font", .string(font)), ("size", .number(size)), ("c", .string(c)), ("o", .string(o)),
                  ("ow", .number(ow)), ("x", .number(x)), ("y", .number(y)), ("r", .number(r))])
    }
}
extension FrameConfig.Pin {
    var json: FrameJSON {
        let place: [(String, FrameJSON?)] = [("id", .string(id)), ("x", .number(x)), ("y", .number(y)), ("s", .number(s)), ("r", .number(r)), ("k", .number(k))]
        return .members(place + [("t", t), ("a", a), ("e", e), ("c", c)].map { ($0.0, $0.1.map(FrameJSON.string)) })
    }
}
extension FrameConfig.Layers {
    var json: FrameJSON {
        let named = names.map { list in FrameJSON.array(list.map { .members([("k", .string($0.k)), ("n", .string($0.n))]) }) }
        return .members([("order", order.map(FrameJSON.strings)), ("hide", hide.map(FrameJSON.strings)), ("lock", lock.map(FrameJSON.strings)),
                         ("names", named), ("stash", stash?.json)])
    }
}
extension FrameConfig.Layers.Stash {
    var json: FrameJSON {
        let kept = deco.map { FrameJSON.members([("top", .strings($0.top)), ("corner", .string($0.corner)), ("bottom", .string($0.bottom))]) }
        return .members([("deco", kept), ("title", title.map(FrameJSON.string)), ("msg", msg.map(FrameJSON.string))])
    }
}
