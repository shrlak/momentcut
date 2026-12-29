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
    diagnose(one)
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

/// Which step loses the person.
private func diagnose(_ person: CGImage) {
    let context = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()]), whole = CGRect(x: 0, y: 0, width: 200, height: 200)
    func at(_ image: CIImage, _ x: Int, _ y: Int) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: 4)
        context.render(image, toBitmap: &p, rowBytes: 4, bounds: CGRect(x: x, y: y, width: 1, height: 1), format: .RGBA8, colorSpace: nil)
        return p
    }
    let figure = CIImage(cgImage: person), k = 200 / figure.extent.height, cut = figure.transformed(by: CGAffineTransform(scaleX: k, y: k)), mid = Int(cut.extent.midX)
    print("diagnose: person", person.alphaInfo.rawValue, at(cut, mid, 60), "corner", at(cut, 2, 198))
    let alpha = CIVector(x: 0, y: 0, z: 0, w: 1), none = CIVector(x: 0, y: 0, z: 0, w: 0)
    let laid = cut.composited(over: CIImage(color: .clear).cropped(to: whole)).cropped(to: whole)
    print("diagnose: laid", at(laid, mid, 60), at(laid, 190, 60))
    let mask = laid.applyingFilter("CIColorMatrix", parameters: ["inputRVector": alpha, "inputGVector": alpha, "inputBVector": alpha, "inputAVector": none, "inputBiasVector": alpha])
    print("diagnose: mask", at(mask, mid, 60), at(mask, 190, 60), mask.extent)
    let red = CIImage(color: .red).cropped(to: whole), blue = CIImage(color: .blue).cropped(to: whole)
    for name in ["CIBlendWithRedMask", "CIBlendWithMask", "CIBlendWithAlphaMask"] {
        let used = name == "CIBlendWithAlphaMask" ? laid : mask
        let both = red.applyingFilter(name, parameters: [kCIInputBackgroundImageKey: blue, kCIInputMaskImageKey: used])
        print("diagnose:", name, at(both, mid, 60), at(both, 190, 60), CIFilter(name: name)?.inputKeys ?? [])
    }
    let white = CIImage(color: .white).cropped(to: whole)
    print("diagnose: red mask, plain white", at(red.applyingFilter("CIBlendWithRedMask", parameters: [kCIInputBackgroundImageKey: blue, kCIInputMaskImageKey: white]), 50, 50))
    var one: CVPixelBuffer?
    CVPixelBufferCreate(nil, 40, 40, kCVPixelFormatType_OneComponent8, [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary, &one)
    if let one {
        CVPixelBufferLockBaseAddress(one, []); memset(CVPixelBufferGetBaseAddress(one)!, 255, CVPixelBufferGetBytesPerRow(one) * 40); CVPixelBufferUnlockBaseAddress(one, [])
        let camera = CIImage(cvPixelBuffer: one, options: [.colorSpace: NSNull()])
        let soft = camera.clampedToExtent().transformed(by: CGAffineTransform(scaleX: 5, y: 5)).cropped(to: whole)
            .applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: 1.4, y: 0, z: 0, w: 0), "inputGVector": none, "inputBVector": none, "inputBiasVector": CIVector(x: -0.3, y: 0, z: 0, w: 0)])
            .applyingFilter("CIColorClamp")
        print("diagnose: camera mask", at(camera, 20, 20), "soft", at(soft, 50, 50), "blend", at(red.applyingFilter("CIBlendWithRedMask", parameters: [kCIInputBackgroundImageKey: blue, kCIInputMaskImageKey: soft]), 50, 50))
    }
}
#endif
