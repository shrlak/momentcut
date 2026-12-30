import Foundation

/// Writes animated GIFs, byte for byte like the web app (lib/gifenc.js).
///
/// One colour table for all frames; index 255 is transparent. From the second frame on only the pixels that changed by more than
/// `tolerance` are written, and the frame is cropped to the changed rectangle. A still strip with moving photos stays small that way.
public final class GifEncoder {
    public let width: Int
    public let height: Int
    /// Number of bytes written so far.
    public var size: Int { out.count }
    public private(set) var frames = 0

    private static let transparent: UInt8 = 255
    private let colorCount: Int
    private let colors: [Int]
    private let tolerance: Double
    /// Nearest colour of a 15-bit colour; -1 while unknown.
    private var cache = [Int16](repeating: -1, count: 32768)
    /// The colour index every pixel shows now.
    private var shown: [UInt8] = []
    private var out: [UInt8] = []
    private var lzw = LZW()

    /// - Parameters:
    ///   - palette: r, g, b, r, g, b … with at most 255 colours, see `palette(_:_:)`
    ///   - loop: how often the picture repeats, 0 for ever, nil for once
    public init(width: Int, height: Int, palette: [UInt8], loop: Int? = 0, tolerance: Double = 10) {
        precondition(width > 0 && height > 0 && width < 65536 && height < 65536, "GifEncoder: bad size")
        self.width = width
        self.height = height
        self.tolerance = tolerance
        let used = palette.prefix(255 * 3)
        colorCount = used.count / 3
        let table = [UInt8](used) + [UInt8](repeating: 0, count: 768 - used.count)
        colors = table.map(Int.init)
        out.reserveCapacity(1 << 16)
        out += Array("GIF89a".utf8)
        u16(width)
        u16(height)
        out += [0xF7, 0, 0]
        out += table
        if let loop {
            out += [0x21, 0xFF, 11]
            out += Array("NETSCAPE2.0".utf8)
            out += [3, 1]
            u16(loop)
            out.append(0)
        }
    }

    /// Adds a frame of straight RGBA pixels. `delay` is in milliseconds.
    public func addFrame(_ rgba: [UInt8], delay: Double = 100) {
        let count = width * height
        precondition(rgba.count >= count * 4, "GifEncoder: frame size")
        let first = shown.isEmpty
        if first { shown = [UInt8](repeating: 0, count: count) }
        var index = [UInt8](repeating: GifEncoder.transparent, count: count)
        let limit = tolerance * tolerance * 9
        var x0 = width, y0 = height, x1 = -1, y1 = -1
        rgba.withUnsafeBufferPointer { px in
            colors.withUnsafeBufferPointer { table in
                var p = 0
                for y in 0..<height {
                    for x in 0..<width {
                        defer { p += 1 }
                        let i = p << 2
                        let r = Int(px[i]), g = Int(px[i + 1]), b = Int(px[i + 2])
                        if !first {
                            let q = Int(shown[p]) * 3
                            let dr = table[q] - r, dg = table[q + 1] - g, db = table[q + 2] - b
                            if Double(dr * dr * 3 + dg * dg * 4 + db * db * 2) <= limit { continue }
                        }
                        let v = nearest(r, g, b, table)
                        if !first && v == shown[p] { continue }
                        index[p] = v
                        shown[p] = v
                        x0 = min(x0, x)
                        x1 = max(x1, x)
                        y0 = min(y0, y)
                        y1 = max(y1, y)
                    }
                }
            }
        }
        if first { (x0, y0, x1, y1) = (0, 0, width - 1, height - 1) }
        // nothing changed: one transparent pixel keeps the timing
        if x1 < 0 { (x0, y0, x1, y1) = (0, 0, 0, 0) }
        let w = x1 - x0 + 1, h = y1 - y0 + 1
        if w != width || h != height {
            var part: [UInt8] = []
            part.reserveCapacity(w * h)
            for y in y0...y1 { part += index[(y * width + x0)...(y * width + x1)] }
            index = part
        }
        out += [0x21, 0xF9, 4, (1 << 2) | (first ? 0 : 1)]
        u16(max(2, Int(jsRound(delay / 10))))
        out += [first ? 0 : GifEncoder.transparent, 0, 0x2C]
        u16(x0)
        u16(y0)
        u16(w)
        u16(h)
        out.append(0)
        lzw.write(index, to: &out)
        frames += 1
    }

    /// The finished file.
    public func finish() -> Data {
        out.append(0x3B)
        return Data(out)
    }

    private func u16(_ v: Int) {
        out.append(UInt8(v & 255))
        out.append(UInt8(v >> 8 & 255))
    }

    private func nearest(_ r: Int, _ g: Int, _ b: Int, _ table: UnsafeBufferPointer<Int>) -> UInt8 {
        let k = (r >> 3) << 10 | (g >> 3) << 5 | b >> 3
        if cache[k] >= 0 { return UInt8(cache[k]) }
        let cr = (r & 0xF8) + 4, cg = (g & 0xF8) + 4, cb = (b & 0xF8) + 4
        var best = Int.max, found = 0
        for i in 0..<colorCount {
            let dr = table[i * 3] - cr, dg = table[i * 3 + 1] - cg, db = table[i * 3 + 2] - cb
            let d = dr * dr * 3 + dg * dg * 4 + db * db * 2
            if d < best {
                best = d
                found = i
            }
        }
        cache[k] = Int16(found)
        return UInt8(found)
    }
}

// MARK: palette

extension GifEncoder {
    /// A box of 15-bit colours that is still to be split.
    private struct Box {
        var list: [Int]
        var n = 0.0
        var r = 0, g = 0, b = 0
        var volume = 0

        init(_ list: [Int], _ count: [Double]) {
            self.list = list
            var r0 = 31, r1 = 0, g0 = 31, g1 = 0, b0 = 31, b1 = 0
            for k in list {
                let r = k >> 10, g = k >> 5 & 31, b = k & 31
                r0 = min(r0, r)
                r1 = max(r1, r)
                g0 = min(g0, g)
                g1 = max(g1, g)
                b0 = min(b0, b)
                b1 = max(b1, b)
                n += count[k]
            }
            r = r1 - r0
            g = g1 - g0
            b = b1 - b0
            volume = (r + 1) * (g + 1) * (b + 1)
        }

        /// Orders the colours by one channel. Colours with the same value keep their order.
        mutating func sort(by shift: Int) {
            var buckets = [[Int]](repeating: [], count: 32)
            for k in list { buckets[k >> shift & 31].append(k) }
            list = buckets.flatMap { $0 }
        }
    }

    /// The best colours for some pictures (straight RGBA), by median cut: r, g, b, r, g, b …
    public static func palette(_ sources: [[UInt8]], _ maxColors: Int = 255) -> [UInt8] {
        let limit = max(2, min(256, maxColors))
        var count = [Double](repeating: 0, count: 32768)
        var sr = count, sg = count, sb = count
        for px in sources {
            let n = px.count >> 2, step = max(1, n / 120000)
            var p = 0
            while p < n {
                let i = p << 2
                p += step
                if px[i + 3] < 128 { continue }
                let r = Int(px[i]), g = Int(px[i + 1]), b = Int(px[i + 2])
                let k = (r >> 3) << 10 | (g >> 3) << 5 | b >> 3
                count[k] += 1
                sr[k] += Double(r)
                sg[k] += Double(g)
                sb[k] += Double(b)
            }
        }
        let bins = count.indices.filter { count[$0] > 0 }
        if bins.isEmpty { return [0, 0, 0, 255, 255, 255] }

        var boxes = [Box(bins, count)]
        while boxes.count < limit {
            // first by population, later by population × volume, which keeps rare but distinct colours
            let byVolume = Double(boxes.count) > Double(limit) * 0.6
            var chosen = -1, best = -1.0
            for (i, box) in boxes.enumerated() where box.list.count >= 2 {
                let score = byVolume ? box.n * Double(box.volume) : box.n
                if score > best {
                    best = score
                    chosen = i
                }
            }
            if chosen < 0 { break }
            var box = boxes[chosen]
            box.sort(by: box.r >= box.g && box.r >= box.b ? 10 : box.g >= box.b ? 5 : 0)
            var sum = 0.0, cut = 1
            for i in 0..<(box.list.count - 1) {
                sum += count[box.list[i]]
                cut = i + 1
                if sum >= box.n / 2 { break }
            }
            boxes.replaceSubrange(chosen...chosen, with: [Box(Array(box.list[..<cut]), count), Box(Array(box.list[cut...]), count)])
        }

        var out: [UInt8] = []
        for box in boxes {
            var n = 0.0, r = 0.0, g = 0.0, b = 0.0
            for k in box.list {
                n += count[k]
                r += sr[k]
                g += sg[k]
                b += sb[k]
            }
            out += [r, g, b].map { UInt8(jsRound($0 / n)) }
        }
        return out
    }
}

// MARK: compression

/// The compression of GIF pictures with 8-bit colours.
private struct LZW {
    // The tables are never cleared: a new generation makes the old entries invalid.
    private var code = [Int16](repeating: 0, count: 1 << 20)
    private var generationOf = [UInt32](repeating: 0, count: 1 << 20)
    private var generation: UInt32 = 1

    /// Packs codes of 9 to 12 bits into blocks of at most 255 bytes.
    private struct Packer {
        var size = 9
        var current: UInt32 = 0
        var bits = 0
        var block: [UInt8] = []

        mutating func emit(_ code: Int, _ out: inout [UInt8]) {
            current |= UInt32(code) << UInt32(bits)
            bits += size
            while bits >= 8 { takeByte(&out) }
        }
        mutating func takeByte(_ out: inout [UInt8]) {
            block.append(UInt8(current & 255))
            current >>= 8
            bits = max(0, bits - 8)
            if block.count == 255 { flush(&out) }
        }
        mutating func flush(_ out: inout [UInt8]) {
            if block.isEmpty { return }
            out.append(UInt8(block.count))
            out += block
            block.removeAll(keepingCapacity: true)
        }
    }

    mutating func write(_ indices: [UInt8], to out: inout [UInt8]) {
        let clear = 256, end = 257
        var pack = Packer(), next = end + 1
        generation += 1
        out.append(8)
        pack.emit(clear, &out)
        var prefix = Int(indices[0])
        for i in 1..<max(1, indices.count) {
            let c = Int(indices[i]), key = prefix << 8 | c
            if generationOf[key] == generation {
                prefix = Int(code[key])
                continue
            }
            pack.emit(prefix, &out)
            if next < 4096 {
                generationOf[key] = generation
                code[key] = Int16(next)
                next += 1
                if next > 1 << pack.size && pack.size < 12 { pack.size += 1 }
            } else {
                pack.emit(clear, &out)
                generation += 1
                pack.size = 9
                next = end + 1
            }
            prefix = c
        }
        pack.emit(prefix, &out)
        // the point at which the reader widens its codes
        if next == 1 << pack.size && pack.size < 12 { pack.size += 1 }
        pack.emit(end, &out)
        while pack.bits > 0 { pack.takeByte(&out) }
        pack.flush(&out)
        out.append(0)
    }
}
