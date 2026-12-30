import Foundation

/// Raw deflate, zlib and the two checksums a frame PNG and a share code need. Written out here because Foundation has none of them,
/// and so that the format is the same code on every platform it is tested on.
enum Deflate {
    struct Damaged: Error {}

    private static let lengthBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    private static let lengthExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    private static let distanceBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
    private static let distanceExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]

    // MARK: writing

    /// One block with the fixed code table: enough for short JSON, and base64 pictures do not get smaller anyway.
    static func compress(_ input: [UInt8]) -> [UInt8] {
        var out: [UInt8] = [], bits: UInt32 = 0, count: UInt32 = 0
        out.reserveCapacity(input.count + 16)
        func put(_ value: Int, _ n: Int) {
            bits |= UInt32(value) << count
            count += UInt32(n)
            while count >= 8 { out.append(UInt8(truncatingIfNeeded: bits)); bits >>= 8; count -= 8 }
        }
        // Huffman codes go in with their first bit first.
        func putCode(_ code: Int, _ n: Int) {
            var turned = 0
            for i in 0..<n where code >> i & 1 == 1 { turned |= 1 << (n - 1 - i) }
            put(turned, n)
        }
        func symbol(_ s: Int) {
            switch s {
            case ..<144: putCode(0x30 + s, 8)
            case ..<256: putCode(0x190 + s - 144, 9)
            case ..<280: putCode(s - 256, 7)
            default: putCode(0xC0 + s - 280, 8)
            }
        }
        put(1, 1); put(1, 2)
        var heads = [Int](repeating: -1, count: 1 << 15), before = [Int](repeating: -1, count: input.count)
        func remember(_ i: Int) -> Int {
            let slot = (Int(input[i]) << 10 ^ Int(input[i + 1]) << 5 ^ Int(input[i + 2])) & 0x7fff, last = heads[slot]
            before[i] = last; heads[slot] = i
            return last
        }
        var i = 0
        while i < input.count {
            var best = 0, distance = 0
            if i + 3 <= input.count {
                var at = remember(i), tries = 32
                let most = min(258, input.count - i)
                while at >= 0, i - at <= 32768, tries > 0 {
                    var n = 0
                    while n < most, input[at + n] == input[i + n] { n += 1 }
                    if n > best { best = n; distance = i - at }
                    at = before[at]; tries -= 1
                }
            }
            guard best >= 3 else { symbol(Int(input[i])); i += 1; continue }
            let l = lengthBase.lastIndex { $0 <= best }!, d = distanceBase.lastIndex { $0 <= distance }!
            symbol(257 + l); put(best - lengthBase[l], lengthExtra[l])
            putCode(d, 5); put(distance - distanceBase[d], distanceExtra[d])
            for k in i + 1..<i + best where k + 3 <= input.count { _ = remember(k) }
            i += best
        }
        symbol(256)
        if count > 0 { put(0, Int(8 - count)) }
        return out
    }

    // MARK: reading

    /// A code table: how many codes of each length there are, and the symbols in the order of their codes.
    private struct Table {
        var counts = [Int](repeating: 0, count: 16), symbols: [Int] = []
        init(_ lengths: [Int]) {
            for n in lengths { counts[n] += 1 }
            counts[0] = 0
            for n in 1...15 { for (symbol, length) in lengths.enumerated() where length == n { symbols.append(symbol) } }
        }
    }

    /// Unpacks and returns the bytes and how much of the input was read. Stops with an error when more than `limit` bytes come out.
    static func expand(_ input: [UInt8], from start: Int = 0, limit: Int) throws -> (bytes: [UInt8], end: Int) {
        var out: [UInt8] = [], at = start, bits = 0, count = 0
        func take(_ n: Int) throws -> Int {
            while count < n {
                guard at < input.count else { throw Damaged() }
                bits |= Int(input[at]) << count; at += 1; count += 8
            }
            defer { bits >>= n; count -= n }
            return bits & (1 << n - 1)
        }
        func symbol(_ table: Table) throws -> Int {
            var code = 0, first = 0, index = 0
            for n in 1...15 {
                code |= try take(1)
                let c = table.counts[n]
                if code - c < first { return table.symbols[index + code - first] }
                index += c; first = (first + c) << 1; code <<= 1
            }
            throw Damaged()
        }
        var last = false
        while !last {
            last = try take(1) == 1
            let kind = try take(2)
            if kind == 0 {
                bits = 0; count = 0
                guard at + 4 <= input.count else { throw Damaged() }
                let n = Int(input[at]) | Int(input[at + 1]) << 8, check = Int(input[at + 2]) | Int(input[at + 3]) << 8
                at += 4
                guard n ^ 0xffff == check, at + n <= input.count, out.count + n <= limit else { throw Damaged() }
                out += input[at..<at + n]; at += n
                continue
            }
            let literals: Table, distances: Table
            if kind == 1 {
                literals = Table((0..<288).map { $0 < 144 ? 8 : $0 < 256 ? 9 : $0 < 280 ? 7 : 8 })
                distances = Table([Int](repeating: 5, count: 30))
            } else if kind == 2 {
                let nl = try take(5) + 257, nd = try take(5) + 1, nc = try take(4) + 4
                var sizes = [Int](repeating: 0, count: 19)
                for k in [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15].prefix(nc) { sizes[k] = try take(3) }
                let coder = Table(sizes)
                var lengths: [Int] = []
                while lengths.count < nl + nd {
                    let s = try symbol(coder)
                    switch s {
                    case ..<16: lengths.append(s)
                    case 16:
                        guard let again = lengths.last else { throw Damaged() }
                        lengths += [Int](repeating: again, count: 3 + (try take(2)))
                    case 17: lengths += [Int](repeating: 0, count: 3 + (try take(3)))
                    default: lengths += [Int](repeating: 0, count: 11 + (try take(7)))
                    }
                }
                guard lengths.count == nl + nd else { throw Damaged() }
                literals = Table(Array(lengths[..<nl])); distances = Table(Array(lengths[nl...]))
            } else { throw Damaged() }
            while true {
                let s = try symbol(literals)
                if s == 256 { break }
                if s < 256 { out.append(UInt8(s)) } else {
                    guard s - 257 < lengthBase.count else { throw Damaged() }
                    let n = lengthBase[s - 257] + (try take(lengthExtra[s - 257])), d = try symbol(distances)
                    guard d < distanceBase.count else { throw Damaged() }
                    let back = distanceBase[d] + (try take(distanceExtra[d]))
                    guard back <= out.count else { throw Damaged() }
                    for _ in 0..<n { out.append(out[out.count - back]) }
                }
                guard out.count <= limit else { throw Damaged() }
            }
        }
        return (out, at)
    }

    // MARK: zlib and checksums

    static func zlib(_ input: [UInt8]) -> [UInt8] { [0x78, 0x01] + compress(input) + bigEndian(adler32(input)) }
    static func unzlib(_ input: [UInt8], limit: Int) throws -> [UInt8] {
        guard input.count > 6, input[0] & 15 == 8, (Int(input[0]) << 8 | Int(input[1])) % 31 == 0, input[1] & 32 == 0 else { throw Damaged() }
        let (bytes, end) = try expand(input, from: 2, limit: limit)
        guard end + 4 == input.count, Array(input[end...]) == bigEndian(adler32(bytes)) else { throw Damaged() }
        return bytes
    }
    static func bigEndian(_ v: UInt32) -> [UInt8] { [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: v >> $0) } }
    private static func adler32(_ bytes: [UInt8]) -> UInt32 {
        var a: UInt32 = 1, b: UInt32 = 0
        for v in bytes { a = (a + UInt32(v)) % 65521; b = (b + a) % 65521 }
        return b << 16 | a
    }
    private static let crcTable: [UInt32] = (0..<256).map { n in (0..<8).reduce(UInt32(n)) { c, _ in c & 1 == 1 ? 0xedb88320 ^ c >> 1 : c >> 1 } }
    static func crc32(_ bytes: ArraySlice<UInt8>) -> UInt32 {
        ~bytes.reduce(~UInt32(0)) { crcTable[Int(($0 ^ UInt32($1)) & 255)] ^ $0 >> 8 }
    }
}
