import Foundation

/// Writes a ZIP file without compression (JPEGs do not get smaller). It writes to disk piece by piece, so that an album of any size
/// needs little memory. The bytes are the same as the website's.
public final class ZipWriter {
    private let file: FileHandle
    private var directory = Data()
    private var offset = 0
    private var count = 0

    public init(_ url: URL) throws {
        try Data().write(to: url)
        file = try FileHandle(forWritingTo: url)
    }

    public func add(_ name: String, _ data: Data, date: Date) throws {
        // The format counts to 4 GB and to 65,535 files.
        guard offset + data.count < 0xffff_ff00, count < 0xffff else { throw CocoaError(.fileWriteOutOfSpace) }
        let name = Data(name.utf8), crc = Self.crc32(data)
        let d = Day.calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let time: Int = (d.hour! << 11) | (d.minute! << 5) | (d.second! >> 1)
        let year: Int = max(1980, d.year!) - 1980
        let day: Int = (year << 9) | (d.month! << 5) | d.day!
        // Version 2.0, names in UTF-8, stored.
        var common = Data()
        common.put16(20, 0x0800, 0, time, day); common.put32(crc, data.count, data.count); common.put16(name.count, 0)
        var head = Data(); head.put32(0x04034b50); head += common; head += name
        try file.write(contentsOf: head); try file.write(contentsOf: data)
        directory.put32(0x02014b50); directory.put16(20); directory += common; directory.put16(0, 0, 0); directory.put32(0, offset); directory += name
        offset += head.count + data.count; count += 1
    }

    public func finish() throws {
        var end = Data(); end.put32(0x06054b50); end.put16(0, 0, count, count); end.put32(directory.count, offset); end.put16(0)
        try file.write(contentsOf: directory); try file.write(contentsOf: end); try file.close()
    }

    private static let table: [UInt32] = (0..<256).map { n in
        var c = UInt32(n)
        for _ in 0..<8 { c = c & 1 == 1 ? 0xedb88320 ^ (c >> 1) : c >> 1 }
        return c
    }

    static func crc32(_ data: Data) -> Int {
        var c = UInt32.max
        for byte in data { c = table[Int((c ^ UInt32(byte)) & 255)] ^ (c >> 8) }
        return Int(c ^ .max)
    }
}

private extension Data {
    mutating func put16(_ values: Int...) { for v in values { append(UInt8(v & 255)); append(UInt8(v >> 8 & 255)) } }
    mutating func put32(_ values: Int...) { for v in values { put16(v & 0xffff, v >> 16) } }
}
