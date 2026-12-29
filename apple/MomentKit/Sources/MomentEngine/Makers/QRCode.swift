import Foundation

/// QR codes, module for module like those of the web app (lib/qrcode.js, byte mode, version and mask chosen automatically).
public struct QRCode: Equatable, Sendable {
    /// How much of the code may be dirty or covered: about 7, 15, 25 or 30 percent.
    public enum Correction: Int, Sendable { case medium = 0, low = 1, high = 2, quartile = 3 }

    /// Modules per side, without the quiet zone.
    public let count: Int
    /// Rows from top to bottom, one after the other.
    public let modules: [Bool]
    public func isDark(_ row: Int, _ column: Int) -> Bool { modules[row * count + column] }

    /// nil when the text is too long.
    public init?(_ text: String, correction: Correction = .low) {
        let bytes = text.utf16.map { UInt8($0 & 255) }
        guard let version = (1...40).first(where: { Self.bits(bytes.count, $0) <= Tables.dataCount($0, correction) * 8 }) else { return nil }
        let data = Self.codewords(bytes, version, correction)
        var best: Grid?
        var bestScore = 0.0
        for mask in 0..<8 {
            // the choice of the mask is made without the format information, as in the web app
            var trial = Grid(version)
            trial.drawFormat(correction, mask, visible: false)
            trial.fill(data, mask)
            let score = trial.score()
            if best == nil || bestScore > score {
                bestScore = score
                best = trial
                best?.drawFormat(correction, mask, visible: true)
            }
        }
        count = version * 4 + 17
        modules = best!.cells.map { $0 == true }
    }

    private static func bits(_ length: Int, _ version: Int) -> Int { 4 + (version < 10 ? 8 : 16) + length * 8 }

    // MARK: data

    private static func codewords(_ bytes: [UInt8], _ version: Int, _ correction: Correction) -> [UInt8] {
        let capacity = Tables.dataCount(version, correction)
        var bitList: [Bool] = []
        func put(_ value: Int, _ length: Int) {
            for i in stride(from: length - 1, through: 0, by: -1) { bitList.append(value >> i & 1 == 1) }
        }
        put(4, 4)
        put(bytes.count, version < 10 ? 8 : 16)
        for b in bytes { put(Int(b), 8) }
        if bitList.count + 4 <= capacity * 8 { put(0, 4) }
        while bitList.count % 8 != 0 { bitList.append(false) }
        var data = stride(from: 0, to: bitList.count, by: 8).map { i in bitList[i..<(i + 8)].reduce(UInt8(0)) { $0 << 1 | ($1 ? 1 : 0) } }
        var pad: UInt8 = 0xEC
        while data.count < capacity {
            data.append(pad)
            pad = pad == 0xEC ? 0x11 : 0xEC
        }
        return interleaved(data, version, correction)
    }

    /// Splits the data into blocks, adds the correction bytes and mixes the blocks.
    private static func interleaved(_ data: [UInt8], _ version: Int, _ correction: Correction) -> [UInt8] {
        let blocks = Tables.blockCount(version, correction), ecc = Tables.correctionBytes(version, correction)
        let short = Tables.totals[version - 1] / blocks - ecc, longBlocks = Tables.totals[version - 1] % blocks
        let divisor = Galois.divisor(ecc)
        var parts: [[UInt8]] = [], checks: [[UInt8]] = []
        var offset = 0
        for i in 0..<blocks {
            let length = short + (i >= blocks - longBlocks ? 1 : 0)
            let part = Array(data[offset..<(offset + length)])
            offset += length
            parts.append(part)
            checks.append(Galois.remainder(part, divisor))
        }
        var out: [UInt8] = []
        for i in 0...short { for part in parts where i < part.count { out.append(part[i]) } }
        for i in 0..<ecc { for check in checks { out.append(check[i]) } }
        return out
    }

    // MARK: modules

    private struct Grid {
        let version: Int
        let size: Int
        /// nil: free for data
        var cells: [Bool?]

        init(_ version: Int) {
            self.version = version
            size = version * 4 + 17
            cells = [Bool?](repeating: nil, count: size * size)
            finder(0, 0)
            finder(size - 7, 0)
            finder(0, size - 7)
            alignment()
            for i in 8..<(size - 8) {
                if self[i, 6] == nil { self[i, 6] = i % 2 == 0 }
                if self[6, i] == nil { self[6, i] = i % 2 == 0 }
            }
        }

        subscript(row: Int, column: Int) -> Bool? {
            get { cells[row * size + column] }
            set { cells[row * size + column] = newValue }
        }

        private mutating func finder(_ row: Int, _ column: Int) {
            for r in -1...7 where (0..<size).contains(row + r) {
                for c in -1...7 where (0..<size).contains(column + c) {
                    let ring = max(abs(r - 3), abs(c - 3))
                    self[row + r, column + c] = ring == 3 || ring <= 1
                }
            }
        }
        private mutating func alignment() {
            let places = Tables.alignment(version)
            for row in places {
                for column in places where self[row, column] == nil {
                    for r in -2...2 { for c in -2...2 { self[row + r, column + c] = max(abs(r), abs(c)) != 1 } }
                }
            }
        }

        /// Correction level, mask and version. While the masks are compared these modules are light.
        mutating func drawFormat(_ correction: Correction, _ mask: Int, visible: Bool) {
            let data = correction.rawValue << 3 | mask
            let bits = (data << 10 | Self.remainder(data << 10, 0x537)) ^ 0x5412
            for i in 0..<15 {
                let dark = visible && bits >> i & 1 == 1
                self[i < 6 ? i : i < 8 ? i + 1 : size - 15 + i, 8] = dark
                self[8, i < 8 ? size - i - 1 : i < 9 ? 7 : 14 - i] = dark
            }
            self[size - 8, 8] = visible
            guard version >= 7 else { return }
            let versionBits = version << 12 | Self.remainder(version << 12, 0x1F25)
            for i in 0..<18 {
                let dark = visible && versionBits >> i & 1 == 1
                self[i / 3, i % 3 + size - 11] = dark
                self[i % 3 + size - 11, i / 3] = dark
            }
        }
        private static func remainder(_ value: Int, _ generator: Int) -> Int {
            func digits(_ v: Int) -> Int { Int.bitWidth - v.leadingZeroBitCount }
            var d = value
            while digits(d) >= digits(generator) { d ^= generator << (digits(d) - digits(generator)) }
            return d
        }

        mutating func fill(_ data: [UInt8], _ mask: Int) {
            var bit = 0, row = size - 1, step = -1, column = size - 1
            while column > 0 {
                if column == 6 { column -= 1 }
                while row >= 0 && row < size {
                    for c in [column, column - 1] where self[row, c] == nil {
                        let dark = bit >> 3 < data.count && data[bit >> 3] >> UInt8(7 - bit & 7) & 1 == 1
                        self[row, c] = dark != Self.isMasked(mask, row, c)
                        bit += 1
                    }
                    row += step
                }
                row -= step
                step = -step
                column -= 2
            }
        }
        private static func isMasked(_ mask: Int, _ i: Int, _ j: Int) -> Bool {
            switch mask {
            case 0: (i + j) % 2 == 0
            case 1: i % 2 == 0
            case 2: j % 3 == 0
            case 3: (i + j) % 3 == 0
            case 4: (i / 2 + j / 3) % 2 == 0
            case 5: (i * j) % 2 + (i * j) % 3 == 0
            case 6: ((i * j) % 2 + (i * j) % 3) % 2 == 0
            default: ((i * j) % 3 + (i + j) % 2) % 2 == 0
            }
        }

        /// Penalty points of a mask: the lower, the easier to scan.
        func score() -> Double {
            let on = cells.map { $0 == true }
            func dark(_ r: Int, _ c: Int) -> Bool { on[r * size + c] }
            var points = 0, darkCount = 0
            for row in 0..<size {
                for column in 0..<size {
                    let own = dark(row, column)
                    if own { darkCount += 1 }
                    var same = -1
                    for r in max(0, row - 1)...min(size - 1, row + 1) {
                        for c in max(0, column - 1)...min(size - 1, column + 1) where dark(r, c) == own { same += 1 }
                    }
                    if same > 5 { points += same - 2 }
                    if row < size - 1 && column < size - 1 && own == dark(row + 1, column) && own == dark(row, column + 1) && own == dark(row + 1, column + 1) { points += 3 }
                }
            }
            let finderLike = [true, false, true, true, true, false, true]
            for a in 0..<size {
                for b in 0..<(size - 6) {
                    if (0..<7).allSatisfy({ dark(a, b + $0) == finderLike[$0] }) { points += 40 }
                    if (0..<7).allSatisfy({ dark(b + $0, a) == finderLike[$0] }) { points += 40 }
                }
            }
            let ratio = abs(100 * Double(darkCount) / Double(size) / Double(size) - 50) / 5
            return Double(points) + ratio * 10
        }
    }
}

/// Arithmetic of the correction bytes.
private enum Galois {
    static func multiply(_ a: UInt8, _ b: UInt8) -> UInt8 {
        var z = 0
        for i in stride(from: 7, through: 0, by: -1) {
            z = z << 1 ^ (z >> 7) * 0x11D
            z ^= Int(b >> UInt8(i) & 1) * Int(a)
        }
        return UInt8(z)
    }
    static func divisor(_ degree: Int) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: degree - 1) + [1]
        var root: UInt8 = 1
        for _ in 0..<degree {
            for j in 0..<degree {
                out[j] = multiply(out[j], root)
                if j + 1 < degree { out[j] ^= out[j + 1] }
            }
            root = multiply(root, 2)
        }
        return out
    }
    static func remainder(_ data: [UInt8], _ divisor: [UInt8]) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: divisor.count)
        for b in data {
            let factor = b ^ out.removeFirst()
            out.append(0)
            for (i, d) in divisor.enumerated() { out[i] ^= multiply(d, factor) }
        }
        return out
    }
}

/// Sizes by version (1…40) from the QR standard.
private enum Tables {
    /// all bytes of a code
    static let totals = [
        26, 44, 70, 100, 134, 172, 196, 242, 292, 346, 404, 466, 532, 581, 655, 733, 815, 901, 991, 1085,
        1156, 1258, 1364, 1474, 1588, 1706, 1828, 1921, 2051, 2185, 2323, 2465, 2611, 2761, 2876, 3034, 3196, 3362, 3532, 3706]
    private static let corrections: [QRCode.Correction: [Int]] = [
        .low: [7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28,
               28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
        .medium: [10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26,
                  26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28],
        .quartile: [13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30,
                    28, 30, 30, 30, 30, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30],
        .high: [17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28,
                30, 24, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30]]
    private static let blocks: [QRCode.Correction: [Int]] = [
        .low: [1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8,
               8, 9, 9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25],
        .medium: [1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16,
                  17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49],
        .quartile: [1, 1, 2, 2, 4, 4, 6, 6, 8, 8, 8, 10, 12, 16, 12, 17, 16, 18, 21, 20,
                    23, 23, 25, 27, 29, 34, 34, 35, 38, 40, 43, 45, 48, 51, 53, 56, 59, 62, 65, 68],
        .high: [1, 1, 2, 4, 4, 4, 5, 6, 8, 8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25,
                25, 34, 30, 32, 35, 37, 40, 42, 45, 48, 51, 54, 57, 60, 63, 66, 70, 74, 77, 81]]

    /// correction bytes of one block
    static func correctionBytes(_ version: Int, _ c: QRCode.Correction) -> Int { corrections[c]![version - 1] }
    static func blockCount(_ version: Int, _ c: QRCode.Correction) -> Int { blocks[c]![version - 1] }
    static func dataCount(_ version: Int, _ c: QRCode.Correction) -> Int { totals[version - 1] - correctionBytes(version, c) * blockCount(version, c) }

    /// Rows and columns of the small squares.
    static func alignment(_ version: Int) -> [Int] {
        if version == 1 { return [] }
        let number = version / 7 + 2
        let step = version == 32 ? 26 : (version * 4 + number * 2 + 1) / (number * 2 - 2) * 2
        var out: [Int] = []
        for i in 0..<(number - 1) { out.insert(version * 4 + 10 - i * step, at: 0) }
        return [6] + out
    }
}
