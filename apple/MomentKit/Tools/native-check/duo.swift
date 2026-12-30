#if canImport(CoreImage) && canImport(Vision) && canImport(UniformTypeIdentifiers)
import CoreImage
import Foundation
import ImageIO
import MomentEngine
import MomentFeatures
import MomentPlatform
import MomentServices
import UniformTypeIdentifiers

/// Draws the drawn couple as two people in two rooms, in the three ways of 멀리 있는 친구와 찍기, and looks whether both can be seen.
@MainActor func checkDuo(_ assets: URL, _ out: URL) async {
    func image(_ url: URL) -> CGImage? { CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }
    let samples = URL(fileURLWithPath: "../MomentCut/Preview Content"), rooms = URL(fileURLWithPath: "../MomentCut/Resources")
    func find(_ name: String, in folder: URL) -> CGImage? {
        FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL }.first { $0.lastPathComponent == name }.flatMap(image)
    }
    guard let one = find("person-1.png", in: samples), let two = find("person-2.png", in: samples), let room = find("backdrop-room.jpg", in: rooms),
          let studio = find("backdrop-studio.jpg", in: rooms), let sunset = find("backdrop-sunset.jpg", in: rooms),
          let host = StillFeed(person: one, room: room), let guest = StillFeed(person: two, room: studio) else { return print("duo: a picture is missing") }
    let painter = LiveDuoPainter()
    for mode in [DuoMode.one, .blend, .split] {
        var all = DuoArrangement(); all.mode = mode; all.background = .photo
        guard let made = await painter.photo(host: host, guest: guest, arrangement: all, background: Picture(sunset), mirror: false)?.bitmap else { print("duo \(mode): no picture"); continue }
        save(made, out.appendingPathComponent("duo-\(mode.rawValue).jpg"))
        if mode == .one {
            // The same with nobody in it: where both are the same, nobody stands.
            let empty = pixels(sunset, 160, 120, fill: true), full = pixels(made, 160, 120, fill: true)
            for (name, x) in [("host", all.host.x), ("guest", all.guest.x)] {
                let i = (90 * 160 + Int(x * 160)) * 4, d = (0..<3).reduce(0) { $0 + abs(Int(empty[i + $1]) - Int(full[i + $1])) }
                print("duo one: \(name) \(d > 40 ? "is there" : "IS MISSING") (\(d))")
            }
        }
    }
}

private func save(_ image: CGImage, _ url: URL) {
    guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary); CGImageDestinationFinalize(file)
}
private func pixels(_ image: CGImage, _ w: Int, _ h: Int, fill: Bool) -> [UInt8] {
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let c = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k = max(Double(w) / Double(image.width), Double(h) / Double(image.height)), iw = Double(image.width) * k, ih = Double(image.height) * k
    c.draw(image, in: CGRect(x: (Double(w) - iw) / 2, y: (Double(h) - ih) / 2, width: iw, height: ih))
    return data
}
#endif
